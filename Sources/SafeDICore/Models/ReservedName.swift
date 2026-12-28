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

import SwiftSyntax

/// A name that SafeDI’s generated code introduces into a scope where it also binds, or refers to, the names it is
/// given: property labels, `fulfilledByDependencyNamed:` names, `instantiate(…)` parameter names, and the argument
/// labels a generated `mock()` takes. A name SafeDI is given that is reserved would collide with the generated one,
/// so the `@Instantiable` macro rejects it.
///
/// Generated code spells each of these names through this type, so a name cannot be generated without being reserved.
public enum ReservedName: Hashable, Sendable {
	/// A name that begins with `builderFunctionNamePrefix`, the prefix of each builder function a generated `init()`
	/// or `mock()` declares (`__safeDI_<label>`, next to the `let <label>` it builds), of the locals a `@Sendable`
	/// builder function captures, of the local a `mock()` reads each `@Sendable` autoclosure parameter into, of the
	/// `__safeDI_<Seam>_<hash>` enum a seam's module generates beside the seam's initializers, and of the argument
	/// labels of the initializer of a seam that only generated code calls (`seamGeneratedOnlyArgumentLabel(of:)`).
	case builderFunctionName
	/// `mockOverridesParameterName`, the parameter through which a generated `mock()` takes its overrides. A mock
	/// parameter of the same name redeclares it, and a binding of the same name in the mock's body hides it from the
	/// reads of the overrides that follow.
	case mockOverridesParameter
	/// `configurationBuilderPropertyName`, the property and initializer parameter of each generated
	/// `SafeDIMockConfiguration` that overrides how its type is built, beside one property for each dependency the
	/// configured type instantiates and each of its default-valued parameters, which a name of the same spelling
	/// redeclares.
	case configurationBuilderProperty
	/// The name of a type that generated code constructs by name (`Instantiator<T>(…)`). A binding of the same name
	/// hides the type from the code generated in its scope.
	case constructedType(String)

	// MARK: Initialization

	/// The reserved name `name` collides with, or `nil` when it collides with none. Backticks only quote a name, so
	/// `name` is read without them: `` `__safeDI_editor` `` and `__safeDI_editor` name one property.
	public init?(reserving name: String) {
		let name = name.spelledWithoutBackticks
		if name.utf8.starts(with: Self.builderFunctionNamePrefix.utf8) {
			self = .builderFunctionName
		} else if name == Self.mockOverridesParameterName {
			self = .mockOverridesParameter
		} else if name == Self.configurationBuilderPropertyName {
			self = .configurationBuilderProperty
		} else if Self.constructedTypeNames.contains(name) {
			self = .constructedType(name)
		} else {
			return nil
		}
	}

	// MARK: Public

	/// The prefix of the name of each builder function generated code declares. The prefix keeps these names out of
	/// the namespace of the names SafeDI is given.
	public static let builderFunctionNamePrefix = "__safeDI_"
	/// The name of the parameter through which a generated `mock()` takes its overrides. Callers of a generated
	/// `mock()` spell it, so it never changes.
	public static let mockOverridesParameterName = "safeDIOverrides"
	/// The name of the `static func` a mocked type's extension declares that builds the type as every `mock()` of its
	/// module builds it, which each of those mocks calls (`MockHomes`): its home.
	static let mockBuilderFunctionName = "__safeDI_mockBuilder"
	/// The name of the argument through which a function on a cycle of a generated mock's tree takes its configuration
	/// with the places the functions above it entered, and of the value `mock()` binds with none entered.
	public static let mockEnteredPlacesParameterName = "__safeDI_entered"
	/// What precedes a place's label in the name under which the functions of the types inside fills read its builder.
	public static let mockFillPlaceBuilderNamePrefix = "__safeDI_placeBuilder_"
	/// Whether a public mock's configuration overrides nothing, as one that a test leaves out or writes as `.init()`, for a
	/// type whose override comes before the value the mock is passed.
	public static let mockConfigurationIsUnsetPropertyName = "__safeDI_isUnset"
	/// Whether a public mock's configuration was made with an initializer that takes a value which can't tell whether a test
	/// set it.
	public static let mockConfigurationMayHoldSetValuePropertyName = "__safeDI_mayHoldSetValue"
	/// Makes a public mock's overrides without those of the values that its `mock()` is passed itself.
	public static let mockOverridesLeavingOutFunctionName = "__safeDI_leavingOut"
	/// Whether another module's public mock that a mock builds inline stands above the type a function of the mock builds.
	public static let mockIsBeneathPublicMockParameterName = "__safeDI_isBeneathPublicMock"
	/// The name of the root declaration that stands for the overrides the body that places a node record hands its
	/// children (`ValuePath.handedToChildrenByPlacingBody`), which that body resolves before anything is spelled: no
	/// generated code declares or spells it.
	static let handedToChildrenByPlacingBody = "__safeDI_handedToChildrenByPlacingBody"
	/// The name of the property, and initializer parameter, of each generated `SafeDIMockConfiguration` that
	/// overrides how its type is built, and of the binding of that override in a construction expression.
	public static let configurationBuilderPropertyName = "safeDIBuilder"

	/// `name`, which must begin with `builderFunctionNamePrefix`, without the prefix.
	public static func removingBuilderFunctionNamePrefix(from name: String) -> String {
		String(String.UnicodeScalarView(name.unicodeScalars.dropFirst(builderFunctionNamePrefix.unicodeScalars.count)))
	}

	/// The prefix among `reservedTypeNamePrefixes` that `typeName`, spelled without backticks, begins with, or `nil` when
	/// it begins with none. No prefix begins another, so a name begins with one at most.
	public static func reservedTypeNamePrefix(of typeName: String) -> String? {
		reservedTypeNamePrefixes.first { typeName.utf8.starts(with: $0.utf8) }
	}

	/// The error at a type named `typeName`, or at a spelling of it, which begins with `prefix`, one of
	/// `reservedTypeNamePrefixes`. The `@Instantiable` macro and SafeDITool both report it, so its wording is spelled once.
	public static func reservedTypeNameMessage(typeName: String, prefix: String) -> String {
		"The type name `\(typeName)` begins with `\(prefix)`, a prefix SafeDI reserves for names in the code it generates. Rename the type so that its name does not begin with `\(prefix)`."
	}

	// MARK: Internal

	/// The prefix of the name of a seam's plain root enum, `SafeDIScope_<Stem>`, which the seam's module declares in an
	/// extension of the seam, and of the payload structs it declares there.
	static let seamScopeTypeNamePrefix = "SafeDIScope_"

	/// The prefix of the name of a seam's `@Sendable` root enum, `SafeDISendableScope_<Stem>`.
	static let sendableSeamScopeTypeNamePrefix = "SafeDISendableScope_"

	/// The prefix of the name of a seam's plain root enum whose levels are carriers, `SafeDICarrierScope_<Stem>`, which no
	/// generated code spells: the seam declares a carrier for each of its levels (`seamCarrier(ofEnum:)`).
	static let seamCarrierScopeTypeNamePrefix = "SafeDICarrierScope_"

	/// The prefix of the name of a seam's `@Sendable` root enum whose levels are carriers, `SafeDISendableCarrierScope_<Stem>`.
	static let sendableSeamCarrierScopeTypeNamePrefix = "SafeDISendableCarrierScope_"

	/// The prefix of the name of a public mock's plain root enum, `SafeDIMockScope_<Stem>`, which the mocked type's module
	/// declares in an extension of the mocked type.
	static let publicMockScopeTypeNamePrefix = "SafeDIMockScope_"

	/// The prefix of the name of a public mock's `@Sendable` root enum, `SafeDISendableMockScope_<Stem>`.
	static let sendablePublicMockScopeTypeNamePrefix = "SafeDISendableMockScope_"

	/// The prefixes of the names of the types SafeDI's generated code declares beside the types a person declares, each
	/// reserved whole so that no generated name can collide with a person's type: a seam's root enums and a public
	/// mock's, and `builderFunctionNamePrefix`, the prefix of the builder struct `__safeDI_Builder` a seam's enums declare,
	/// of the guard enums a seam's and a public mock's module declares, and of a public mock's module-level configuration.
	/// Not every name with one of these prefixes collides with a name SafeDI generates, and which ones do changes with the
	/// generator, so each prefix is reserved whole.
	static let reservedTypeNamePrefixes = [
		seamScopeTypeNamePrefix,
		sendableSeamScopeTypeNamePrefix,
		publicMockScopeTypeNamePrefix,
		sendablePublicMockScopeTypeNamePrefix,
		builderFunctionNamePrefix,
	]

	/// The argument label under which the initializer of a seam that only generated code calls takes the parameter or
	/// builder labeled `label`, which is in `spelledAsIdentifier` spelling. A person's call uses the readable label on the
	/// plain initializer beside it, which a module generates when its configuration sets
	/// `generatePlainDependencyTreeInitializers`, and no name SafeDI is given begins with this prefix, so the two
	/// initializers never share a label.
	static func seamGeneratedOnlyArgumentLabel(of label: String) -> String {
		"\(builderFunctionNamePrefix)\(label)".spelledAsJoinedIdentifier
	}

	/// The name of the function a scope declares beside the builder function named `functionName` of a member of a loop of
	/// builders whose function takes parameters a lazy cycle needs: the function of no such parameters that every wrapper of
	/// the member hands, which passes them (see `ScopeGenerator.ReceivedBuilderLoops`).
	static func receivedBuilderFunctionName(of functionName: String) -> String {
		"\(functionName)_received".spelledAsJoinedIdentifier
	}

	/// The name of the parameter under which a mock's function of a member of a loop of builders takes the overrides of the
	/// loop's level, a node of the type `typeIdentifier` names, or `mock()` itself, whose overrides every member's
	/// configuration is a field of (`NodeRecords.mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`).
	static func loopLevelConfigurationParameterName(ofTypeIdentifier typeIdentifier: String) -> String {
		"\(builderFunctionNamePrefix)\(typeIdentifier)_loopConfiguration".spelledAsJoinedIdentifier
	}

	/// The name of the `Sendable` struct a generated `mock()` declares for the overrides a level, a node of the type
	/// `typeIdentifier` names, hands the `@Sendable` members of its loops of builders, whose functions cannot take the
	/// level's configuration (`NodeRecords.SendableLoopStruct`).
	static func sendableLoopOverridesTypeName(ofTypeIdentifier typeIdentifier: String) -> String {
		"\(builderFunctionNamePrefix)\(typeIdentifier)_LoopOverrides".spelledAsJoinedIdentifier
	}

	/// The name a function of a public mock's loop binds the wrapper that enters it again under, its re-entry, and the one
	/// each function beneath it takes that re-entry under (`LoopReentryPlan`): after the label of the property the function
	/// builds and, where the loop builds another type under that label too or the label of a function spells the name, that
	/// property's type.
	static func reentryName(ofLabel label: String, typeIdentifier: String?) -> String {
		"\(builderFunctionNamePrefix)\(label)_reenter\(typeIdentifier.map { "_\($0)" } ?? "")".spelledAsJoinedIdentifier
	}

	/// The name a function of a public mock's loop takes a builder value under where its calls bind the value, or its body
	/// reads it, under more than one (`NodeRecords.LoopValueNames`): after the label and type of what the function builds.
	static func loopValueName(ofLabel label: String, typeIdentifier: String) -> String {
		"\(builderFunctionNamePrefix)\(label)_\(typeIdentifier)_builder".spelledAsJoinedIdentifier
	}

	/// The name a body of a public mock's loop binds the value the loop's second function builds for `label` under, which
	/// takes no builder value, where the body may hold the re-entries that function takes; after the type built too where the
	/// label of a function spells the name.
	static func valueOfSecondFunctionName(ofLabel label: String, typeIdentifier: String?) -> String {
		"\(builderFunctionNamePrefix)\(label)_known\(typeIdentifier.map { "_\($0)" } ?? "")".spelledAsJoinedIdentifier
	}

	/// The name a body of a public mock's loop binds whether the call that builds `label` needs the re-entry `reentryName`
	/// under, where it is unneeded beside more than one other; the call of the loop's second function, where
	/// `takingNoValue`, needs it apart. The type built is in it too where the label of a function spells the name.
	static func reentryNeedName(of reentryName: String, byCallBuilding label: String, typeIdentifier: String?, takingNoValue: Bool) -> String {
		"\(reentryName)_for_\(label)\(takingNoValue ? "_known" : "")\(typeIdentifier.map { "_\($0)" } ?? "")".spelledAsJoinedIdentifier
	}

	/// The name of the closure a function of a seam's builder loop takes in place of the payload bound under
	/// `bindingName` where only some calls of the function bind the payload that payload is made from: each call makes it
	/// from what it holds (`NodeRecords.SeamPayloadMaker`).
	static func seamPayloadMakerName(of bindingName: String) -> String {
		"\(bindingName)_make".spelledAsJoinedIdentifier
	}

	/// The name of the function a fill of a seam call that reads nothing of the code around the call calls with what it binds
	/// (`ScopeGenerator.generateFillCode`), after the hash of the function's text: every fill whose tree writes that text
	/// calls one function, which the root declares once (`RootFunctionHoisting`).
	static func fillBodyFunctionName(hash: String) -> String {
		"\(fillBodyFunctionNamePrefix)\(hash)"
	}

	/// What the name of each struct of the values that a seam is forwarded starts with, after the seam's stem
	/// (`SeamCarrierValues.Level`).
	static func forwardedValuesTypeNameStem(ofSeamStem seamStem: String) -> String {
		"\(builderFunctionNamePrefix)\(seamStem)Forwarded"
	}

	/// What every `fillBodyFunctionName(hash:)` starts with.
	static let fillBodyFunctionNamePrefix = "\(builderFunctionNamePrefix)fillBody_"

	/// The name of the class a generated `mock()` whose tree holds a cycle declares: a place a function on a path has
	/// entered, which points at the one above it (`MockEnteredSlot.mockEnteredPlacesDeclaration`).
	static let mockEnteredPlaceTypeName = "\(builderFunctionNamePrefix)Place"
	/// The name of the struct such a `mock()` declares to box a place's configuration, generic over it.
	static let mockEnteredConfiguredTypeName = "\(builderFunctionNamePrefix)Configured"
	/// The name of the class the plain form of that struct holds a configuration in, which makes it the first time it
	/// is read.
	static let mockEnteredMadeTypeName = "\(builderFunctionNamePrefix)Made"
	/// The name of the struct such a `mock()` declares beside it, generic over a configuration: what a function on a
	/// cycle is handed, its configuration with the nearest place entered.
	static let mockEnteredTypeName = "\(builderFunctionNamePrefix)Entered"
	/// The names of the `Sendable` twins of those three types, which such a `mock()` declares beside them where the
	/// places of some of its cycles take their `Sendable` form and the places of others do not
	/// (`MockEnteredPlacesDeclarationForm.sendableBesidePlain`).
	static let mockEnteredSendablePlaceTypeName = "\(builderFunctionNamePrefix)SendablePlace"
	static let mockEnteredSendableConfiguredTypeName = "\(builderFunctionNamePrefix)SendableConfigured"
	static let mockEnteredSendableTypeName = "\(builderFunctionNamePrefix)SendableEntered"
	/// The value of the `Sendable` twin with none entered, which such a `mock()` binds beside `__safeDI_entered`.
	static let mockEnteredSendablePlacesName = "\(builderFunctionNamePrefix)enteredSendable"
	/// The member of that struct that holds the configuration.
	static let mockEnteredConfigurationMemberName = "configuration"
	/// The function of that struct a call of a function a path can close on hands the function its value with: the place
	/// entered before under the call's slot where there is one, and otherwise a new place.
	static let mockEnteringFunctionName = "entering"
	/// The label under which that function is told to enter a new place with the nearest configuration of its type.
	static let mockEnteringNearestOfTypeArgumentLabel = "nearestOfType"
	/// The function of that struct a call of a function a path can close on hands the function its value with, in a world
	/// whose cycles build one concrete type as two types: the place entered before under the call's slot where there is
	/// one, as `entering` finds it; otherwise, as the walk reads a node no node around it builds as its property and type,
	/// its own field, and the nearest configuration of its type only where that field is left out
	/// (`MockEnteredSlots.readsFieldBeforeNearest`).
	static let mockEnteringFieldFirstFunctionName = "enteringFieldFirst"
	/// The label under which that function is told that the configuration it is handed is not its node's own field.
	static let mockEnteringOwnFieldLeftOutArgumentLabel = "ownFieldLeftOut"
	/// The label under which that function is handed the number that the call's slot has in common with each other slot whose
	/// nodes the walk keys as the call's node (`MockEnteredSlot.numbersOfSharedWalkKeys(_:)`): a place of one of them entered
	/// above makes the node one that repeats a node around it, which reads the nearest configuration of its type.
	static let mockEnteringSharingWalkKeyArgumentLabel = "sharedWalkKey"
	/// The label under which that function is handed a configuration with no overrides, for a call that repeats one above it
	/// and finds no nearest configuration of its type.
	static let mockEnteringWithoutOverridesArgumentLabel = "withoutOverrides"
	/// The label under which that function is handed the first slot that builds the type the way the call does, with its
	/// initializer or with its hand-written mock method, where loops build it both ways, and the member of a place that keeps
	/// it: only a place entered with the same one is a nearest place of the type.
	static let mockEnteringBuiltAlikeArgumentLabel = "builtAlike"
	/// The function a call of a function on no cycle hands the function its value with, where its configuration is the
	/// nearest of its type for a place entered beneath it.
	static let mockEnteringNearestFunctionName = "enteringNearest"
	/// The function a call of a function that only hands the places on hands the function its value with.
	static let mockPassingFunctionName = "passing"
	/// The member of that struct that says whether its place was entered along an edge the configurations leave out, or
	/// from a place entered so, which `mock()` declares where some place may be.
	static let mockEnteredIsLeftOutMemberName = "isLeftOut"
	/// The name of the argument through which the function of a node that takes no places, though its place may be entered
	/// left out, takes whether it was (`MockEnteredSlots.readsLeftOutAsParameterByDeclaration`).
	static let mockIsLeftOutParameterName = "__safeDI_isLeftOut"
	/// The member of that struct a call along an edge the configurations leave out reads the value it enters a place
	/// with from: the same configuration and places, entered left out.
	static let mockEnteredLeavingOutMemberName = "leavingOut"

	/// The name of the static function in a type's extension that a public mock builds the type with when it is built with
	/// its hand-written mock, and of the function of a public mock that only generated code calls, which takes builder
	/// structs where `mock()` takes plain builders. The two overloads differ by the construction function's required
	/// `safeDIBuilder:` label.
	static let publicMockFunctionName = "\(builderFunctionNamePrefix)mock"

	/// The name of the struct a generated mock declares for the overrides of its tree, which its `mock()` takes as
	/// `mockOverridesParameterName`.
	static let mockOverridesTypeName = "SafeDIOverrides"

	/// The name of the struct a seam's scope type declares for each of its levels, generic over what the builder returns:
	/// one stored function per member, each called where the seam binds that level.
	static let builderStructTypeName = "\(builderFunctionNamePrefix)Builder"

	/// The name of the type alias a seam's module declares for the seam's type, by which generated code spells the types nested
	/// in it (`SeamSignature.ScopeEnum.type`). A module that calls the seam may see another type of the seam's name – one of
	/// its own, or one of another module it imports, that SafeDI may know nothing of – and Swift reads the bare name as that
	/// type or as ambiguous. The module's name in front of the type's is no way out: a module can declare a type of its own
	/// name, which hides it. An underscore in a name is written `_0`, and the zero that a name in backticks can begin with `_1`,
	/// so no two types share an alias: a nested type `Plans.Block` and a type `Plans_Block`, `A_.B` and `A._B`, or ``A.`0B` ``
	/// and `A_B`, have names apart.
	///
	/// A project raises SafeDI in all its modules at once, so these names can be removed again.
	static func seamTypeAliasName(ofSeamType seamType: TypeDescription, inModuleNamed moduleName: String) -> String {
		let names = [moduleName] + seamType.strippingGenerics.asSource.spelledWithoutBackticks.split(separator: ".").map(String.init)
		let spelledNames = names.map { name in
			let spelledName = name.split(separator: "_", omittingEmptySubsequences: false).joined(separator: "_0")
			return spelledName.hasPrefix("0") ? "_1\(spelledName.dropFirst())" : spelledName
		}
		return "\(builderFunctionNamePrefix)\(spelledNames.joined(separator: "_"))".spelledAsIdentifier
	}

	/// The name of the module that declares the type alias `seamTypeAliasName(ofSeamType:inModuleNamed:)` of `seam`: `nil` where
	/// the seam's module is unknown, where no other module's code can name the seam, where the alias itself would be a warning
	/// or an error (`Instantiable.refusesTypeAlias`), and for the scope enums of a public mock, whose module declares no alias.
	static func moduleNameOfSeamTypeAlias(ofSeam seam: Instantiable, rootEnumNamed rootEnumName: String) -> String? {
		guard seam.effectiveTypeAccess >= .package, !seam.refusesTypeAlias, stem(ofSeamsRootEnumNamed: rootEnumName) != nil else { return nil }
		return seam.moduleName
	}

	/// The name of the type alias, declared in the seam's extension, of what the builders of a hole type build, by which
	/// another module's code spells it where a type of its own may have the name (`SeamSignature.ScopeEnum.builtTypeAlias`).
	static func builtTypeAliasName(ofRootEnumNamed rootEnumName: String) -> String? {
		stem(ofSeamsRootEnumNamed: rootEnumName).map { "\(builderFunctionNamePrefix)\($0)Built" }
	}

	/// What the name of a seam's root enum has after its prefix, the same for both families of a hole type, or `nil` for a
	/// public mock's.
	private static func stem(ofSeamsRootEnumNamed name: String) -> Substring? {
		[sendableSeamCarrierScopeTypeNamePrefix, seamCarrierScopeTypeNamePrefix, sendableSeamScopeTypeNamePrefix, seamScopeTypeNamePrefix]
			.first(where: name.hasPrefix)
			.map { Substring(name.utf8.dropFirst($0.utf8.count)) }
	}

	/// The type of a level of a seam's or a public mock's scope enum `enumType`, which hands its members to the generated
	/// code that fills the level's places, over `builtType`: for a seam, the carrier of the level, a final class declared
	/// in the seam's extension beside its initializers; for a public mock, the enum's builder struct.
	static func levelType(ofEnum enumType: TypeDescription, built builtType: TypeDescription) -> TypeDescription {
		guard let carrier = seamCarrier(ofEnum: enumType) else {
			return .nested(name: builderStructTypeName, parentType: enumType, generics: [builtType])
		}
		if let seamType = carrier.seamType {
			return .nested(name: carrier.name, parentType: seamType, generics: [builtType])
		} else {
			return .simple(name: carrier.name, generics: [builtType])
		}
	}

	/// What a function of a library type's own tree takes the level that holds the places beneath its type as.
	static let levelParameterName = "up"

	/// The name of the parameter through which the function that forms a level of a library another library calls takes what
	/// the level's places hold, a closure of the function's caller.
	static let levelPlaceBuilderParameterName = "\(builderFunctionNamePrefix)placeBuilder"
	/// The name of the generic parameter of such a function: the type the closure returns.
	static let levelBuiltTypeName = "\(builderFunctionNamePrefix)Built"

	/// The name of such a function where the module's file scope declares it, after the library whose level it forms and the
	/// hash of the level and of the library call that reaches it.
	static func levelFunctionName(ofLevelOf seamType: TypeDescription, hash: String) -> String {
		"\(builderFunctionNamePrefix)level_\(seamType.simpleNameAndGenerics?.name ?? "")_\(hash)"
	}

	/// Whether `name` names the type of a level `levelType(ofEnum:built:)` spells: a builder struct, or a seam's carrier.
	static func namesLevelType(_ name: String) -> Bool {
		name == builderStructTypeName || (name.hasPrefix(builderFunctionNamePrefix) && (name.hasSuffix("Carrier") || name.contains("Carrier_")))
	}

	/// The carrier of a seam's level, as its scope enum's name gives it. Most readers ask only whether an enum has one, so the
	/// names are spelled where they are read.
	struct SeamCarrier {
		/// The name of the enum's root enum, or of the enum where it is the root.
		fileprivate let rootName: String
		/// The name of an enum nested in the root.
		fileprivate let nestedName: String?
		/// The seam's type, where the enum is spelled qualified by it.
		let seamType: TypeDescription?
		/// Whether the carrier is of the seam's `@Sendable` family.
		let isSendable: Bool

		/// `__safeDI_<Stem>Carrier` for a root enum `SafeDICarrierScope_<Stem>`, `…SendableCarrier` for
		/// `SafeDISendableCarrierScope_<Stem>`, followed by `_<type>` for an enum nested in the root.
		var name: String {
			let prefix = isSendable ? sendableSeamCarrierScopeTypeNamePrefix : seamCarrierScopeTypeNamePrefix
			let stem = rootName.utf8.dropFirst(prefix.utf8.count)
			return "\(builderFunctionNamePrefix)\(Substring(stem))\(isSendable ? "Sendable" : "")Carrier\(describedTypeName.map { "_\($0)" } ?? "")"
		}

		/// The name of the type whose level the enum describes, or `nil` for the root enum.
		var describedTypeName: String? {
			nestedName.map { $0.hasSuffix(Self.nestedEnumNameSuffix) ? String(Substring($0.utf8.dropLast(Self.nestedEnumNameSuffix.utf8.count))) : $0 }
		}

		/// What the name of an enum nested in the root adds to the name of the type it describes.
		private static let nestedEnumNameSuffix = "_Scope"
	}

	/// The carrier of a seam's level whose scope enum is `enumType` (`seamCarrier(ofEnumNamed:nestedIn:)`); `nil` where
	/// `enumType` is no seam's scope enum.
	static func seamCarrier(ofEnum enumType: TypeDescription) -> SeamCarrier? {
		enumType.simpleNameAndGenerics.flatMap { seamCarrier(ofEnumNamed: $0.name, nestedIn: $0.parentType) }
	}

	/// The carrier of a seam's level whose scope enum is named `name`, nested in `parentType`; `nil` where the enum is no
	/// seam's scope enum. A scope enum is nominal, so it is read by its name and the type it is nested in, never by the shape
	/// of a type spelling.
	static func seamCarrier(ofEnumNamed name: String, nestedIn parentType: TypeDescription?) -> SeamCarrier? {
		func isSendable(rootNamed name: String) -> Bool? {
			if name.hasPrefix(sendableSeamCarrierScopeTypeNamePrefix) {
				true
			} else if name.hasPrefix(seamCarrierScopeTypeNamePrefix) {
				false
			} else {
				nil
			}
		}
		if let parent = parentType?.simpleNameAndGenerics, let isSendable = isSendable(rootNamed: parent.name) {
			return SeamCarrier(rootName: parent.name, nestedName: name, seamType: parent.parentType, isSendable: isSendable)
		} else if let isSendable = isSendable(rootNamed: name) {
			return SeamCarrier(rootName: name, nestedName: nil, seamType: parentType, isSendable: isSendable)
		} else {
			return nil
		}
	}

	/// The name of a builder struct's generic parameter: the type its builder returns, prefixed so that no type a struct's
	/// member spells can be hidden by it.
	static let builderStructGenericParameterName = "\(builderFunctionNamePrefix)Built"

	/// The argument label of the initializer of a level's builder struct that wraps a builder that takes nothing, which a
	/// seam's readable initializer passes the builder a person wrote to.
	static let noScopeArgumentLabel = "\(builderFunctionNamePrefix)noScope"
	/// The builder generated code passes, and a mock defaults to, for places instantiated only if available that nothing
	/// fulfills: it returns `nil`, the value production binds there.
	static let nilBuilderSource = "{ nil }"

	/// The parameter name under which that initializer takes the builder: apart from every property label, since a
	/// member can be named `builder`.
	static let noScopeParameterName = "\(builderFunctionNamePrefix)builder"

	/// The name a member that returns the level an actor keeps binds the closure that builds the level to
	/// (`ScopeGenerator.LevelsWithoutScope`): apart from `noScopeParameterName`, the only name that closure reads.
	static let levelSentToActorName = "\(builderFunctionNamePrefix)level"

	/// The name of the local function that builds the level of a seam's scope enum `enumType`, as a module that does not
	/// declare it spells it, from one builder, where code needs that level with no scope (`ScopeGenerator.LevelsWithoutScope`).
	static func levelWithoutScopeFunctionName(ofEnum enumType: TypeDescription) -> String {
		"\(noScopeArgumentLabel)_\(enumType.asIdentifier)"
	}

	/// The name under which a generated initializer reads the parameter that sets a member labeled `self`
	/// (`String.spelledAsAssigningParameterName`): a parameter named `self` would hide the instance the initializer assigns
	/// to.
	static let selfParameterName = "\(builderFunctionNamePrefix)self"

	/// The name of the final class each generated configuration (`SafeDIOverrides`, `SafeDIMockConfiguration`, a public
	/// mock's module-level configuration) keeps its fields in, so that a copy of the configuration is one reference.
	static let configurationStorageTypeName = "\(builderFunctionNamePrefix)Storage"

	/// The name of the property through which a generated configuration holds its `configurationStorageTypeName`.
	static let configurationStoragePropertyName = "\(builderFunctionNamePrefix)storage"

	/// The names of the types generated code constructs by name: the wrapper of each kind of property that is not
	/// a constant, which generated code builds with its builder function.
	static let constructedTypeNames = Set(Property.PropertyType.allCases.compactMap(\.wrapperTypeName))
}

// MARK: - ReservedTypeNameDeclaration

/// A declaration of a type whose name begins with one of `ReservedName.reservedTypeNamePrefixes` that the `@Instantiable`
/// macro does not see: one that is neither `@Instantiable` itself nor declared inside an `@Instantiable` type or
/// extension, at any depth. SafeDITool reports each one in the module's own files, as the macro reports those it sees.
public struct ReservedTypeNameDeclaration: Codable, Hashable, Sendable {
	public init(typeName: String, prefix: String, location: Dependency.DeclarationLocation?) {
		self.typeName = typeName
		self.prefix = prefix
		self.location = location
	}

	/// The declared type's own name, spelled without backticks.
	public let typeName: String
	/// The reserved prefix `typeName` begins with.
	public let prefix: String
	/// Where the declaration's name is written.
	public let location: Dependency.DeclarationLocation?

	/// The record of the type `name` declares, when its name begins with a reserved prefix.
	/// - Parameter sourceLocationConverter: A converter for the tree `name` is in, with which the record names where the
	///   name is written.
	static func declaredBy(_ name: TokenSyntax, sourceLocationConverter: SourceLocationConverter?) -> ReservedTypeNameDeclaration? {
		let typeName = name.text.spelledWithoutBackticks
		return ReservedName.reservedTypeNamePrefix(of: typeName).map { prefix in
			ReservedTypeNameDeclaration(
				typeName: typeName,
				prefix: prefix,
				location: sourceLocationConverter?.declarationLocation(for: name.positionAfterSkippingLeadingTrivia),
			)
		}
	}

	/// The records of the type aliases and associated types among the members of `protocolDeclaration`, in every clause of
	/// each `#if` block among them, in source order: a protocol's body declares no other type.
	static func declaredAmongMembers(of protocolDeclaration: ProtocolDeclSyntax, sourceLocationConverter: SourceLocationConverter?) -> [ReservedTypeNameDeclaration] {
		func typeNames(in members: MemberBlockItemListSyntax) -> [TokenSyntax] {
			members.flatMap { member -> [TokenSyntax] in
				if let typeAlias = TypeAliasDeclSyntax(member.decl) {
					[typeAlias.name]
				} else if let associatedType = AssociatedTypeDeclSyntax(member.decl) {
					[associatedType.name]
				} else if let ifConfigDeclaration = IfConfigDeclSyntax(member.decl) {
					ifConfigDeclaration.clauses.flatMap { clause in
						MemberBlockItemListSyntax(clause.elements).map(typeNames(in:)) ?? []
					}
				} else {
					[]
				}
			}
		}
		return typeNames(in: protocolDeclaration.memberBlock.members).compactMap {
			declaredBy($0, sourceLocationConverter: sourceLocationConverter)
		}
	}
}
