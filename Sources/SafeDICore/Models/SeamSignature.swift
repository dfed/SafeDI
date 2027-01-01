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

/// The initializer SafeDI generates for a seam: a type declared with `generateDependencyTree: true`, whose
/// dependency tree the module that declares it generates, and which every other tree calls instead of building the
/// tree again.
///
/// The signature is computed from the seam's declaration, its tree, and the declarations the seam's module can see,
/// by the seam's module and by every module that calls the seam alike, so the generated call matches the generated
/// initializer. `guardTypeName` names an empty enum the seam's module generates beside the initializer and every
/// generated call refers to, so two computations that disagree fail to compile at the call rather than pass `nil`
/// where a value was expected. That is a different job from the `__safeDI_`-prefixed labels of the initializer only
/// generated code calls, which keep it apart from the plain initializer people call, which a module generates only
/// when its configuration sets `generatePlainDependencyTreeInitializers`: labels name no type and no availability, so a
/// stale call that writes the right labels still compiles without the enum. Nothing a signature holds depends on that
/// setting, so no caller reads another module's.
///
/// The signature and its parameters and receivers carry diagnostic payload – where each receive is declared – so none
/// is `Equatable`: a comparison for meaning goes through a projection that states what it compares, `callShape` for
/// what a call depends on and `settledContent` for what settling a module's seams solves for.
public struct SeamSignature: Sendable {
	/// A receive inside a seam's tree that a pass-through parameter fulfills: what a seam that passes the parameter
	/// on reports when a tier of its own cannot take it.
	public struct Receiver: Codable, Hashable, Sendable {
		public init(property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, access: AccessLevel, aliasProperty: Property? = nil, isInstantiateMethodParameter: Bool = false) {
			self.property = property
			self.declaringType = declaringType
			self.declarationLocation = declarationLocation
			self.access = access
			self.aliasProperty = aliasProperty
			self.isInstantiateMethodParameter = isInstantiateMethodParameter
		}

		/// The property the receive takes from outside the seam: the received property, or an alias's fulfilling
		/// property.
		public let property: Property
		/// The alias's own property, when the receive is an alias's fulfilling property, or `nil` for a `@Received`
		/// declaration: a seam that passes the parameter on reports a read of it as the alias or receive it is. In
		/// memory only, as the whole signature is: each module computes a seam's signature from the declarations it
		/// reads, and module info carries no signature.
		public let aliasProperty: Property?
		/// The type that declares the receive.
		public let declaringType: TypeDescription
		public let declarationLocation: Dependency.DeclarationLocation?
		/// The access the proof gives the parameter that passes the receive, over the declarations the signature is
		/// computed from: what a caller can pass it at.
		public let access: AccessLevel
		/// Whether the receive is a parameter of an extension's `instantiate(…)` method, which is always required: it
		/// has no only-if-available form.
		public let isInstantiateMethodParameter: Bool
	}

	/// The call of a nested seam's tier that omits a parameter on no tier of the seam whose tree makes the call, which
	/// an error about a caller holding a value for that parameter names.
	public struct NestedSeamCall: Codable, Equatable, Sendable {
		public init(seamType: TypeDescription, seamModuleName: String?, tier: AccessLevel, requirement: AccessRequirement, callerModuleName: String?, parameterTierAccess: AccessLevel?, receivingTypes: [TypeDescription]) {
			self.seamType = seamType
			self.seamModuleName = seamModuleName
			self.tier = tier
			self.requirement = requirement
			self.callerModuleName = callerModuleName
			self.parameterTierAccess = parameterTierAccess
			self.receivingTypes = receivingTypes
		}

		/// The nested seam's concrete type.
		public let seamType: TypeDescription
		/// The module that declares the nested seam, as far as SafeDI knows it.
		public let seamModuleName: String?
		/// The level of the nested seam's tier the call reaches.
		public let tier: AccessLevel
		/// What the module that makes the call needs of the nested seam's declarations.
		public let requirement: AccessRequirement
		/// The module that makes the call, as far as SafeDI knows it.
		public let callerModuleName: String?
		/// The level of the nested seam's tier that takes the parameter, or `nil` when none of its tiers does.
		public let parameterTierAccess: AccessLevel?
		/// The types inside the nested seam that receive the parameter, in tree order, each once.
		public let receivingTypes: [TypeDescription]
	}

	/// A parameter of the generated initializer.
	public struct Parameter: Codable, Equatable, Sendable {
		/// A value holding each stored property as given, which a module info file reads back.
		public init(storing property: Property, isPassThrough: Bool, access: AccessLevel, accessCause: TypeAccessProof.Cause?, tierAccess: AccessLevel, isOnlyIfAvailable: Bool, requiredThroughAlias: Bool, receivers: [Receiver], nestedSeamCall: NestedSeamCall?, deferral: Deferral, internalName: String, otherInitializerArgumentsAccess: AccessLevel, isSameInLaterRounds: Bool) {
			self.property = property
			self.isPassThrough = isPassThrough
			self.access = access
			self.accessCause = accessCause
			self.tierAccess = tierAccess
			self.isOnlyIfAvailable = isOnlyIfAvailable
			self.requiredThroughAlias = requiredThroughAlias
			self.receivers = receivers
			self.nestedSeamCall = nestedSeamCall
			self.deferral = deferral
			self.internalName = internalName
			self.otherInitializerArgumentsAccess = otherInitializerArgumentsAccess
			self.isSameInLaterRounds = isSameInLaterRounds
		}

		public init(property: Property, isPassThrough: Bool, access: AccessLevel, tierAccess: AccessLevel? = nil, isOnlyIfAvailable: Bool, requiredThroughAlias: Bool = false, deferral: Deferral = .none, internalName: String? = nil, receivers: [Receiver] = [], accessCause: TypeAccessProof.Cause? = nil, nestedSeamCall: NestedSeamCall? = nil, otherInitializerArgumentsAccess: AccessLevel = .public, isSameInLaterRounds: Bool = false) {
			self.property = property
			self.isPassThrough = isPassThrough
			self.access = access
			self.tierAccess = tierAccess ?? access
			self.isOnlyIfAvailable = isOnlyIfAvailable
			self.requiredThroughAlias = isOnlyIfAvailable && requiredThroughAlias
			self.deferral = deferral
			self.internalName = internalName ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
			self.receivers = receivers
			self.accessCause = accessCause
			self.nestedSeamCall = nestedSeamCall
			self.otherInitializerArgumentsAccess = otherInitializerArgumentsAccess
			self.isSameInLaterRounds = isSameInLaterRounds
		}

		/// The parameter's label and type. A pass-through that some receiver in the tree requires has the type the
		/// receiver declares – the optional type it is declared with where every receiver that requires it declares
		/// it optional, since the property the caller's tree declares may be optional too; one every receiver
		/// receives only if available has the optional form of that type. No parameter has a default, so every call
		/// writes every argument.
		public let property: Property
		/// Whether the parameter passes a property the tree receives from outside the seam, rather than one of the
		/// seam's own `@Received` or `@Forwarded` properties.
		public let isPassThrough: Bool
		/// How visible the parameter's type is, as far as SafeDI can prove it from the declarations the signature is
		/// computed from (`TypeAccessProof`): the narrowest proof among the types it names. Uncapped by the seam's
		/// type, so a seam reached through another, whose computation proves the parameter again over its own
		/// declarations, can tell what its own tiers can take.
		public let access: AccessLevel
		/// How the narrowest type the parameter names is proven, which a diagnostic explains, or `nil` when every type it
		/// names is `public`.
		public let accessCause: TypeAccessProof.Cause?
		/// The access that decides which tiers take the parameter and the guard: `access`, capped at the seam's
		/// type, since no tier is wider than the type. A tier of the generated initializer takes the parameter only
		/// when the tier's level is no wider.
		public let tierAccess: AccessLevel

		/// Whether the parameter is received only if available: a pass-through every receiver receives only if
		/// available, or the seam's own `@Received(onlyIfAvailable: true)` property, which a generated caller passes
		/// `nil` where its tree holds nothing, and a wider tier passes `nil` where it omits the parameter. A
		/// pass-through some receiver requires, an own required `@Received` and an own `@Forwarded` are not, optional
		/// type or not: a caller must hold a value for each.
		public let isOnlyIfAvailable: Bool
		/// Whether a receiver in the seam's tree requires an `onlyIfAvailable` alias that is bound from this pass-through,
		/// which is received only if available: the alias is `nil` where the caller holds nothing, but where the caller
		/// builds the property, it builds it before calling the seam, as it would build it before the receiver's tree
		/// inline. Never `true` for a parameter that is not received only if available, which every caller passes.
		public let requiredThroughAlias: Bool
		/// The receives inside the seam's tree that a pass-through fulfills, in tree order, each with the access the
		/// proof gives the parameter; a seam that passes the parameter on names them in its notes, and admits their
		/// modules' mentions to the proof. Empty for one of the seam's own properties, which its own initializer
		/// receives.
		public let receivers: [Receiver]
		/// For a parameter on no tier (`SeamSignature.noTierParameters`), the nested seam call that omits it, else `nil`.
		public let nestedSeamCall: NestedSeamCall?
		/// Whether the initializer only generated code calls takes the parameter by value or defers it: a by-value
		/// pass-through – a constant, or its optional form – is taken as an `@autoclosure`, which the narrowest tier's body
		/// holds in a `LazilyInstantiated` under the parameter's label, so the tree reads the caller's value where it would
		/// read it inline, when a receiver is first built. The plain initializer for people, when the seam's module
		/// generates one, takes every parameter by value (`plainSpelling`), so a call cannot capture its caller.
		public let deferral: Deferral
		/// The name the generated initializer binds a deferred parameter's autoclosure to: `__safeDI_<label>`, renamed
		/// past every builder function name in the seam's tree, which would shadow it. Unused for a parameter taken by
		/// value.
		public let internalName: String

		/// How the generated initializer takes a parameter.
		public enum Deferral: Codable, Hashable, Sendable {
			/// Taken by value, as spelled.
			case none
			/// Taken by generated code as `@autoclosure @escaping () -> T`, held in a `LazilyInstantiated<T>` the tree reads
			/// where it reads the label; `@Sendable`, held in a `SendableLazilyInstantiated<T>`, when a `@Sendable` function
			/// inside the seam's tree reads it, or a nested seam takes it `@Sendable`.
			case deferred(isSendable: Bool)
		}

		/// Whether the initializer only generated code calls takes the parameter as an `@autoclosure`.
		public var isDeferred: Bool {
			deferral != .none
		}

		/// The parameter as a tier's plain initializer declares it: by value, under its label alone. An underscored name
		/// would keep the initializer out of the module's symbol graph, which is what documentation is generated from. No
		/// parameter has a default, so every call passes every one.
		func plainSpelling(amongTypesDeclaredEscaping typesDeclaredEscaping: Set<TypeDescription>) -> String {
			// The closure of the initializer only generated code calls captures a deferred parameter, so a function type is
			// `@escaping` here even though that initializer takes it behind an `@autoclosure`.
			property.functionParameterSource(amongTypesDeclaredEscaping: typesDeclaredEscaping)
		}

		/// The parameter as the initializer only generated code calls declares it: under `generatedOnlyArgumentLabel`, a
		/// deferred parameter as an `@autoclosure` bound to `internalName`, which a call passes `nil` for where it holds
		/// nothing.
		func generatedOnlySpelling(amongTypesDeclaredEscaping typesDeclaredEscaping: Set<TypeDescription>) -> String {
			switch deferral {
			case .none:
				"\(generatedOnlyArgumentLabel) \(property.functionParameterSource(amongTypesDeclaredEscaping: typesDeclaredEscaping))"
			case let .deferred(isSendable):
				"\(internalName == generatedOnlyArgumentLabel ? internalName : "\(generatedOnlyArgumentLabel) \(internalName)"): @autoclosure @escaping\(isSendable ? " @Sendable" : "") () -> \(property.typeDescription.asSource)"
			}
		}

		/// The argument label of the initializer only generated code calls (`ReservedName.seamGeneratedOnlyArgumentLabel(of:)`).
		public var generatedOnlyArgumentLabel: String {
			ReservedName.seamGeneratedOnlyArgumentLabel(of: property.label)
		}

		/// For one of the seam's own properties, the narrowest access the declarations prove for the types of the seam's
		/// own initializer's other arguments: widening that initializer makes it more visible only up to that access, so a
		/// remedy offers it only for a level no wider. `public` for a pass-through.
		public let otherInitializerArgumentsAccess: AccessLevel
		/// Whether every later round of a loop that builds the seam again within its module hands it the value that the caller
		/// handed the first: no type in the tree of the seam, or of a seam it calls that calls it again, declares the parameter's
		/// label anew (`TypeFactsGraph.labelsDeclaredAnew(in:ofLoopOf:)`). `false` wherever it isn't known. Neither the call shape
		/// nor the guard covers it, since a call passes the same arguments either way.
		public fileprivate(set) var isSameInLaterRounds: Bool
	}

	/// A build site in the seam's tree of an `@Instantiated` property whose type no production `@Instantiable`
	/// declaration the seam's module can see fulfills, or one an inner seam's tree holds that this seam passes up: the
	/// generated initializer takes a builder for it, which a caller that can see a fulfilling declaration fills. Each
	/// site is its own hole, with its own builder and scope struct, never grouped with another site of the property.
	public struct Hole: Codable, Equatable, Sendable {
		/// A value holding each stored property as given, which a module info file reads back.
		public init(storing ownerType: TypeDescription, declaringModuleNames: [String], property: Property, instantiatedType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, erasedToConcreteExistential: Bool, sitePath: [Property], declaredSitePath: [DeclaredProperty], fillPropertyStack: [Property], fillConcreteTypeStack: [TypeDescription], builderLabel: String, narrowerTierBuilderLabels: [AccessLevel: String], internalName: String, scopeSeamType: TypeDescription, scopeSeamModule: ModuleIdentity, typesToOwner: [PathType], scopeTypeName: String, enumPlace: EnumPlace?, wrapperFunctionName: String?, fields: [Field], tierAccess: AccessLevel, accessCause: TypeAccessProof.Cause?, uncarriedDeclarations: [UncarriedDeclaration], cycleReentryDeclarations: [CycleReentryDeclaration], reenteringCallDeclarations: [ReenteringCallDeclaration], reenteringPlaceFields: [ReenteringPlaceField], declarationsHiddenByFields: [DeclarationHiddenByField], factsOfOtherWays: [FactsOfOtherWay], hidesWayWithoutValue: Bool = false, innerSeamType: TypeDescription?, passedUpRoute: [DeclaredProperty], isSendable: Bool) {
			storage = Storage(Fields(storing: ownerType, declaringModuleNames: declaringModuleNames, property: property, instantiatedType: instantiatedType, declarationLocation: declarationLocation, erasedToConcreteExistential: erasedToConcreteExistential, sitePath: sitePath, declaredSitePath: declaredSitePath, fillPropertyStack: fillPropertyStack, fillConcreteTypeStack: fillConcreteTypeStack, builderLabel: builderLabel, narrowerTierBuilderLabels: narrowerTierBuilderLabels, internalName: internalName, scopeSeamType: scopeSeamType, scopeSeamModule: scopeSeamModule, typesToOwner: typesToOwner, scopeTypeName: scopeTypeName, enumPlace: enumPlace, wrapperFunctionName: wrapperFunctionName, fields: fields, tierAccess: tierAccess, accessCause: accessCause, uncarriedDeclarations: uncarriedDeclarations, cycleReentryDeclarations: cycleReentryDeclarations, reenteringCallDeclarations: reenteringCallDeclarations, reenteringPlaceFields: reenteringPlaceFields, declarationsHiddenByFields: declarationsHiddenByFields, factsOfOtherWays: factsOfOtherWays, hidesWayWithoutValue: hidesWayWithoutValue, innerSeamType: innerSeamType, passedUpRoute: passedUpRoute, isSendable: isSendable))
		}

		/// A value in scope at the site, which the scope struct the builder is handed carries.
		public struct Field: Codable, Hashable, Sendable {
			public init(property: Property, access: AccessLevel, accessCause: TypeAccessProof.Cause? = nil, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, isReceivedOnlyIfAvailable: Bool = false, parameterTakingType: TypeDescription? = nil, deferral: Parameter.Deferral = .none, bindsMemo: Bool = false, isSeamParameter: Bool = false, isBoundByPublicMockRoot: Bool = false, seamParameterOrigin: SeamParameterOrigin? = nil) {
				storage = Storage(Values(
					property: property,
					access: access,
					accessCause: accessCause,
					declaringType: declaringType,
					declarationLocation: declarationLocation,
					isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
					parameterTakingType: parameterTakingType,
					deferral: deferral,
					bindsMemo: bindsMemo,
					isSeamParameter: isSeamParameter,
					isBoundByPublicMockRoot: isBoundByPublicMockRoot,
					seamParameterOrigin: seamParameterOrigin,
				))
			}

			/// What a field bound from a parameter of a seam says about that parameter: which seam it is and where it is
			/// declared, whether the parameter passes a receive through or is the seam's own property, and the receives in
			/// its tree the parameter passes its value to (the seam's own receive, for its own property). The seam is the one
			/// whose tree holds the site, or, for a field a fill on the site's path binds from the struct of a seam it fills,
			/// that seam, whose parameter the field still is. A fill whose tree receives the label in a form no one parameter
			/// takes together with the parameter's gives that seam's tree the label in two forms, which the seam reports
			/// where it sees both.
			public struct SeamParameterOrigin: Codable, Hashable, Sendable {
				public init(seamType: TypeDescription, seamDeclarationLocation: Dependency.DeclarationLocation?, isPassThrough: Bool, receivers: [Receiver]) {
					self.seamType = seamType
					self.seamDeclarationLocation = seamDeclarationLocation
					self.isPassThrough = isPassThrough
					self.receivers = receivers
				}

				/// The origin of `parameter`, a parameter of `seam` that a fill's reader is told `declaringType` declares at
				/// `declarationLocation`: the seam's own property is received by the seam itself, where it declares it. `receivers`,
				/// where given, are the declarations that receive the parameter's form instead, as a public mock's root level
				/// records them.
				init(of parameter: Parameter, of seam: Instantiable, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, receivers: [Receiver]? = nil) {
					self.init(
						seamType: seam.concreteInstantiable,
						seamDeclarationLocation: seam.declarationLocation,
						isPassThrough: parameter.isPassThrough,
						receivers: receivers ?? (parameter.receivers.isEmpty
							? [Receiver(property: parameter.property, declaringType: declaringType, declarationLocation: declarationLocation, access: parameter.access)]
							: parameter.receivers),
					)
				}

				public let seamType: TypeDescription
				public let seamDeclarationLocation: Dependency.DeclarationLocation?
				public let isPassThrough: Bool
				public let receivers: [Receiver]
			}

			/// The value's label and the type of its declaration.
			public var property: Property {
				storage.values.property
			}

			/// The access the struct declares the field at: as visible as the narrowest type the field names, as the
			/// declarations the signature is computed from prove it (`TypeAccessProof`), capped at the seam's type.
			public var access: AccessLevel {
				storage.values.access
			}

			/// How the narrowest type the field names is proven, which a diagnostic explains, or `nil` when every type it
			/// names is `public`.
			public var accessCause: TypeAccessProof.Cause? {
				storage.values.accessCause
			}

			/// The type whose declaration of the value the field carries: for a parameter that passes a receive through
			/// the seam, the first type in the tree that receives it, and for a parameter of a builder function a lazy cycle
			/// closes on, the first type in the function's body that receives it.
			public var declaringType: TypeDescription {
				storage.values.declaringType
			}

			public var declarationLocation: Dependency.DeclarationLocation? {
				storage.values.declarationLocation
			}

			/// Whether the field passes through a parameter the seam's tree receives only if available, so a caller
			/// may pass `nil` for it.
			public var isReceivedOnlyIfAvailable: Bool {
				storage.values.isReceivedOnlyIfAvailable
			}

			/// For a parameter of a builder function a lazy cycle closes on (`CycleParameter`), the type whose builder
			/// function takes it, else `nil`.
			public var parameterTakingType: TypeDescription? {
				storage.values.parameterTakingType
			}

			/// How the seam takes the parameter the field is bound from (`SeamSignature.Parameter.deferral`): `.none` for a
			/// field bound from a declaration inside the seam's tree, or from a parameter taken by value. The seam's tree
			/// holds a deferred parameter in a `LazilyInstantiated` (`SendableLazilyInstantiated` when `@Sendable`), which
			/// it hands the struct, so the value is created when a fill first reads the field, as inline.
			public var deferral: Parameter.Deferral {
				storage.values.deferral
			}

			/// Whether a fill that reads this deferred parameter's field from the struct binds its memo, read under `memoName`,
			/// whose instance the fill's tree reads where it reads the value. The field keeps its own property, which decides
			/// what it satisfies.
			public var bindsMemo: Bool {
				storage.values.bindsMemo
			}

			/// Whether the field is bound from a parameter of the seam, which the seam's caller passes: a call that opens the
			/// seam again inside a fill passes it the nearest declaration of its label there, which a place of the seam opened
			/// again carries too.
			public var isSeamParameter: Bool {
				storage.values.isSeamParameter
			}

			/// Whether the field is bound by a public mock's root, before its tree, from a value it receives: a parameter of
			/// `mock()`, or a received dependency the mock builds where its caller passes `nil`. A call of the mock from another
			/// module's generated mock hands it such a value from the caller's scope, whose own declaration a fill then reads.
			public var isBoundByPublicMockRoot: Bool {
				storage.values.isBoundByPublicMockRoot
			}

			/// For a field bound from a parameter of a seam, or a value a public mock's root level binds from what it receives
			/// (`isBoundByPublicMockRoot`), that parameter's receives and the seam's or mocked type's declaration; `nil` for a
			/// field bound from a declaration inside the tree.
			public var seamParameterOrigin: SeamParameterOrigin? {
				storage.values.seamParameterOrigin
			}

			/// A field's stored values, in the order the field declared them when it stored them itself.
			fileprivate struct Values: Codable, Hashable, Sendable {
				let property: Property
				let access: AccessLevel
				let accessCause: TypeAccessProof.Cause?
				let declaringType: TypeDescription
				let declarationLocation: Dependency.DeclarationLocation?
				let isReceivedOnlyIfAvailable: Bool
				let parameterTakingType: TypeDescription?
				let deferral: Parameter.Deferral
				let bindsMemo: Bool
				let isSeamParameter: Bool
				let isBoundByPublicMockRoot: Bool
				let seamParameterOrigin: SeamParameterOrigin?
			}

			/// The immutable holder of a field's values, which every copy of the field shares: a signature, each place's
			/// fields and each fill's case fields (`ScopeRecord.caseFieldsByCaseKey`) repeat one field many times, and a copy
			/// holds one reference rather than every value. Held for as long as any copy of the field is.
			private final class Storage: Sendable {
				init(_ values: Values) {
					self.values = values
				}

				let values: Values
			}

			/// What tells the field's shared values from those of one made apart from it, equal or not.
			var identity: ObjectIdentifier {
				ObjectIdentifier(storage)
			}

			private let storage: Storage

			public init(from decoder: any Decoder) throws {
				storage = try Storage(Values(from: decoder))
			}

			public func encode(to encoder: any Encoder) throws {
				try storage.values.encode(to: encoder)
			}

			public static func == (lhs: Field, rhs: Field) -> Bool {
				lhs.storage === rhs.storage || lhs.storage.values == rhs.storage.values
			}

			public func hash(into hasher: inout Hasher) {
				storage.values.hash(into: &hasher)
			}

			/// Whether the field is bound from a deferred parameter (`SeamSignature.Parameter.isDeferred`).
			public var isDeferredParameter: Bool {
				deferral != .none
			}

			/// The type of the `LazilyInstantiated` (or `SendableLazilyInstantiated`) a deferred parameter's field holds,
			/// or `nil` for a field held by value: a wrapper of the parameter's type, as the seam's tree holds it.
			public var memoType: TypeDescription? {
				guard case let .deferred(isSendable) = deferral else { return nil }
				return .simple(name: isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [property.typeDescription])
			}

			/// The name of the stored property that holds a deferred parameter's memo inside the struct, beside the field's
			/// own name, which the struct reads the memo's instance through.
			var memoName: String {
				ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
			}
		}

		/// A declaration on the site's path whose label a fill cannot read from the scope struct: the nearest declaration
		/// of its label is bound after the site. A fill whose tree receives such a label is an error, since inline the
		/// receive reads that declaration.
		public struct UncarriedDeclaration: Codable, Hashable, Sendable {
			/// A value holding each stored property as given, which a module info file reads back.
			public init(storing property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, parameterTakingType: TypeDescription?, builtAfter: Property?, reason: Reason, isBoundFromCallersArgument: Bool, isBuildableAboveSeam: Bool, labelsHeldAboveSeam: Set<String>, placesInTree: [Site], holdsPlaceFilledElsewhere: Bool, isHandedOn: Bool) {
				storage = Storage(Values(
					property: property,
					declaringType: declaringType,
					declarationLocation: declarationLocation,
					parameterTakingType: parameterTakingType,
					builtAfter: builtAfter,
					reason: reason,
					isBoundFromCallersArgument: isBoundFromCallersArgument,
					isBuildableAboveSeam: isBuildableAboveSeam,
					labelsHeldAboveSeam: labelsHeldAboveSeam,
					placesInTree: placesInTree,
					holdsPlaceFilledElsewhere: holdsPlaceFilledElsewhere,
					isHandedOn: isHandedOn,
				))
			}

			public init(property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, parameterTakingType: TypeDescription? = nil, builtAfter: Property?, reason: Reason, isBoundFromCallersArgument: Bool = false, isBuildableAboveSeam: Bool = false, labelsHeldAboveSeam: Set<String> = []) {
				storage = Storage(Values(
					property: property,
					declaringType: declaringType,
					declarationLocation: declarationLocation,
					parameterTakingType: parameterTakingType,
					builtAfter: builtAfter,
					reason: reason,
					isBoundFromCallersArgument: isBoundFromCallersArgument,
					isBuildableAboveSeam: isBuildableAboveSeam,
					labelsHeldAboveSeam: labelsHeldAboveSeam,
				))
			}

			/// Why the declaration is bound after the site.
			public enum Reason: Codable, Hashable, Sendable {
				/// Its type receives `builtAfter`, the scope on the site's path, only if available.
				case receivesPathScopeOnlyIfAvailable(type: TypeDescription)
				/// Its type requires `carrier`, a sibling that holds another site.
				case requiresOtherCarrier(type: TypeDescription, carrier: Property)
				/// It is an instantiator on the site's path, still being built where the site is: the hole itself, or the
				/// property of a scope on the path.
				case instantiatorBuildingSite
				/// Any other reason: a scope on the site's path that is no instantiator, still being built, the hole itself where
				/// it is no instantiator, or a declaration bound after the site.
				case other
				/// `seam`, declared in `module`, binds it in its tree on a path to a call that presents `place`, whose builder
				/// `seam` passes up: inline, a receive of its label would read it, and `seam`'s caller, which fills the builder,
				/// does not hold it.
				case boundByPassingUpSeam(seam: TypeDescription, module: ModuleIdentity, place: PresentedPlace)
				/// It is bound outside the innermost `@Sendable` function that builds the site – `functionProperty`'s, of the kind
				/// `function` says – and a place is handed only what that function binds. `isForwarded` says the declaring type
				/// forwards it. Where it is a parameter of a builder function a lazy cycle closes on, `cycleParameter` says whose,
				/// and what the cycle passes it. Where the declaring type, the seam or a type in its tree, receives it under an
				/// alias, `alias` says what fulfills it.
				case boundOutsideSendableFunction(functionProperty: Property, function: SendableFunction, isForwarded: Bool, cycleParameter: CycleParameterOrigin?, alias: AliasOrigin?)
				/// It is bound in `seam`’s tree above `place`, a place of `seam`, whose levels alone hand it to what fills `place`. The
				/// place it is told of stands beneath that fill, which another module writes.
				case handedByLevelsAlone(seam: TypeDescription, place: PresentedPlace)
			}

			/// The `@Sendable` function a place is built inside, which decides whether a value can be forwarded into it.
			public enum SendableFunction: Codable, Hashable, Sendable {
				/// The builder function of an instantiator, which builds `builtType` and takes its forwarded properties.
				case instantiator(builtType: TypeDescription)
				/// The builder function of a `SendableLazilyInstantiated`, which builds `builtType`, and would take its forwarded
				/// properties as an instantiator: a lazy wrapper is handed none.
				case sendableLazyWrapper(builtType: TypeDescription)
				/// A function no forwarded value can reach: a `@Sendable` fill, whose fulfiller takes what the hole's type, which
				/// another module declares, forwards; the `Sendable` wrapper the place is held in; the builder function of a
				/// value built by value, which a cycle makes `@Sendable`, where a forwarded property would need an instantiator the
				/// cycle cannot build by value; or the builder function of a type that another property of the module builds
				/// without an instantiator, which would pass it no forwarded value.
				case other
			}

			/// An alias that binds a label to another property than the one of its own label: `fulfillingProperty`, the
			/// caller's where `isSeams`, the seam's own alias, and otherwise a property of the seam's tree.
			public struct AliasOrigin: Codable, Hashable, Sendable {
				public init(fulfillingProperty: Property, isSeams: Bool) {
					self.fulfillingProperty = fulfillingProperty
					self.isSeams = isSeams
				}

				public let fulfillingProperty: Property
				public let isSeams: Bool
			}

			/// A parameter of the builder function of `takingType` that a lazy cycle closes on: a cycle inside `takingType`'s
			/// tree passes it the `property` that `declaringType` declares, or forwards where `isForwarded`, at
			/// `declarationLocation`.
			public struct CycleParameterOrigin: Codable, Hashable, Sendable {
				public init(takingType: TypeDescription, property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, isForwarded: Bool) {
					self.takingType = takingType
					self.property = property
					self.declaringType = declaringType
					self.declarationLocation = declarationLocation
					self.isForwarded = isForwarded
				}

				public let takingType: TypeDescription
				public let property: Property
				public let declaringType: TypeDescription
				public let declarationLocation: Dependency.DeclarationLocation?
				public let isForwarded: Bool
			}

			/// The place a call presents whose builder a seam passes up, which a message about a declaration bound on the path
			/// to that call names: a place inside a fill inherits what the place the fill fills does not carry.
			public struct PresentedPlace: Codable, Hashable, Sendable {
				/// A value holding each stored property as given, which a module info file reads back.
				public init(storing seamType: TypeDescription, ownerType: TypeDescription, property: Property, instantiatedType: TypeDescription, builderLabel: String, caseName: String?, isBuiltBySendableBuilder: Bool) {
					self.seamType = seamType
					self.ownerType = ownerType
					self.property = property
					self.instantiatedType = instantiatedType
					self.builderLabel = builderLabel
					self.caseName = caseName
					self.isBuiltBySendableBuilder = isBuiltBySendableBuilder
				}

				init(_ hole: Hole) {
					seamType = hole.scopeSeamType
					ownerType = hole.ownerType
					property = hole.property
					instantiatedType = hole.instantiatedType
					builderLabel = hole.builderLabel
					caseName = hole.enumPlace?.caseName
					isBuiltBySendableBuilder = hole.enumPlace?.isBuiltBySendableBuilder ?? false
				}

				/// The seam whose tree holds the place.
				public let seamType: TypeDescription
				public let ownerType: TypeDescription
				public let property: Property
				public let instantiatedType: TypeDescription
				/// The label of the builder the place's seam takes, and the name of the place's case in that builder's enum, if it has
				/// one, unqualified: a diagnostic names no generated type.
				public let builderLabel: String
				public let caseName: String?
				/// Whether a `@Sendable` function builds the place, which is then handed only what that function binds.
				public let isBuiltBySendableBuilder: Bool

				/// Whether this is `hole`'s own place as a call presents it, by whichever seam presents it (a seam's call of itself, or
				/// of a seam that passes the place back, as in a cycle of seams), rather than another place a declaration reaches it
				/// through, such as the hole of a fill on its path. Two places of one owner type and property count as one, so a
				/// declaration that could be either is judged as the place's own.
				func isPresentation(of hole: Hole) -> Bool {
					ownerType == hole.ownerType && property == hole.property
				}
			}

			public var property: Property {
				storage.values.property
			}

			public var declaringType: TypeDescription {
				storage.values.declaringType
			}

			public var declarationLocation: Dependency.DeclarationLocation? {
				storage.values.declarationLocation
			}

			/// For a parameter of a builder function a lazy cycle closes on (`CycleParameter`), the type whose builder
			/// function takes it, else `nil`: `declaringType` is then the first type in the function's body that receives it.
			public var parameterTakingType: TypeDescription? {
				storage.values.parameterTakingType
			}

			/// The property of the scope on the site's path that the declaration's scope builds before it, or `nil`.
			public var builtAfter: Property? {
				storage.values.builtAfter
			}

			public var reason: Reason {
				storage.values.reason
			}

			/// Whether it is a received value a public mock binds at its root from the optional parameter its caller passes
			/// its own nearest declaration of the label to: a fill of the call reads the caller's declaration where the caller
			/// binds this declaration's form, which is then the value the mock binds (`Scope.fillUnderConstruction`). A seam or
			/// public mock that calls the mock and passes the place up keeps it so: the mock binds what that type's tree passes
			/// it, which is the passing type's own caller's where nothing on the path to the call declares the label, and a
			/// declaration on that path is reported where the place is filled (`boundByPassingUpSeam`).
			public var isBoundFromCallersArgument: Bool {
				storage.values.isBoundFromCallersArgument
			}

			/// Whether the seam's tree instantiates it with a tree that receives only labels a type above the seam would hold
			/// for it (`labelsHeldAboveSeam`), so that such a type could build it and the seam receive it instead. Where that
			/// tree holds places, whose fills the seam's module does not see, the module that fills them keeps it only where
			/// each place's fill receives only those labels too (`resolvingBuildabilityAboveSeam(fillsOfCall:)`).
			public internal(set) var isBuildableAboveSeam: Bool {
				get {
					storage.values.isBuildableAboveSeam
				}
				set {
					changeValues { $0.isBuildableAboveSeam = newValue }
				}
			}

			/// Where `isBuildableAboveSeam`, the labels a type above the seam would hold for the declaration's tree: those the
			/// seam receives from its caller, and the declaration's own, which that type would then declare.
			public internal(set) var labelsHeldAboveSeam: Set<String> {
				get {
					storage.values.labelsHeldAboveSeam
				}
				set {
					changeValues { $0.labelsHeldAboveSeam = newValue }
				}
			}

			/// Where `isBuildableAboveSeam`, the sites of the places the declaration's tree holds or passes up.
			public internal(set) var placesInTree: [Site] {
				get {
					storage.values.placesInTree
				}
				set {
					changeValues { $0.placesInTree = newValue }
				}
			}

			/// Whether a module whose fill the reading module does not see fills one of `placesInTree`
			/// (`resolvingBuildabilityAboveSeam(fillsOfCall:)`), so that no remedy moves the declaration.
			public internal(set) var holdsPlaceFilledElsewhere: Bool {
				get {
					storage.values.holdsPlaceFilledElsewhere
				}
				set {
					changeValues { $0.holdsPlaceFilledElsewhere = newValue }
				}
			}

			/// The labels that the fills of `placesInTree` receive and no type above the seam would hold
			/// (`resolvingBuildabilityAboveSeam(fillsOfCall:)`). The declaration can still move within its type, before any sibling
			/// that has none of them. Empty in a module's file, since only the module that fills the places knows its fills.
			var labelsOnlySeamHolds: Set<String> {
				get {
					storage.values.labelsOnlySeamHolds
				}
				set {
					changeValues { $0.labelsOnlySeamHolds = newValue }
				}
			}

			/// Whether a fill of the place may read it all the same, since a library type on the way hands it on, or the
			/// level of the type that declares it (`DependencyTreeGenerator.NearestDeclarationsOnPath`). A library that passes the place up again tells
			/// of a value of the label that nothing hands on instead, if another way to the place holds one.
			public internal(set) var isHandedOn: Bool {
				get {
					storage.values.isHandedOn
				}
				set {
					changeValues { $0.isHandedOn = newValue }
				}
			}

			/// Whether the declaration was read from another module's file, which holds its label alone: `declaringType` is then
			/// the type that holds the place, not the one that declares the label.
			var isReadFromRecord: Bool {
				get {
					storage.values.isReadFromRecord
				}
				set {
					changeValues { $0.isReadFromRecord = newValue }
				}
			}

			/// What tells the declaration's shared values from those of one made apart from it, equal or not.
			var identity: ObjectIdentifier {
				ObjectIdentifier(storage)
			}

			/// A declaration's stored values, in the order the declaration declared them when it stored them itself.
			fileprivate struct Values: Codable, Hashable, Sendable {
				let property: Property
				let declaringType: TypeDescription
				let declarationLocation: Dependency.DeclarationLocation?
				let parameterTakingType: TypeDescription?
				let builtAfter: Property?
				let reason: Reason
				let isBoundFromCallersArgument: Bool
				var isBuildableAboveSeam = false
				var labelsHeldAboveSeam = Set<String>()
				var placesInTree = [Site]()
				var holdsPlaceFilledElsewhere = false
				var labelsOnlySeamHolds = Set<String>()
				var isHandedOn = false
				var isReadFromRecord = false
			}

			/// The immutable holder of a declaration's values, which every copy of the declaration shares: each way to a place
			/// lists every value bound above it that the place can't be handed, so a copy holds one reference rather than every
			/// value, which grew with the ways times what they bind. Held for as long as any copy of the declaration is.
			private final class Storage: Sendable {
				init(_ values: Values) {
					self.values = values
				}

				let values: Values
			}

			private var storage: Storage

			private mutating func changeValues(_ change: (inout Values) -> Void) {
				var values = storage.values
				change(&values)
				storage = Storage(values)
			}

			public init(from decoder: any Decoder) throws {
				storage = try Storage(Values(from: decoder))
			}

			public func encode(to encoder: any Encoder) throws {
				try storage.values.encode(to: encoder)
			}

			public static func == (lhs: Self, rhs: Self) -> Bool {
				lhs.storage === rhs.storage || lhs.storage.values == rhs.storage.values
			}

			public func hash(into hasher: inout Hasher) {
				storage.values.hash(into: &hasher)
			}
		}

		/// A declaration a cycle in the seam's tree hands the site's owner when it builds it again: the site lies in the body
		/// of a builder function a cycle-closing scope calls, and a scope between that function and the cycle-closing scope
		/// declares the label, while the label's nearest declaration at the site is outside the function. Inline, the type
		/// built again receives that declaration through the function's parameter; a fill, which reads the scope struct or
		/// the caller's scope, reads the same value at every level of the cycle.
		public struct CycleReentryDeclaration: Codable, Equatable, Sendable {
			public init(property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, parameterTakingType: TypeDescription?, closedOnProperty: Property, closedOnBuiltType: TypeDescription, closedOnDeclaringType: TypeDescription, reenteringType: TypeDescription, calledSeamType: TypeDescription? = nil, placeIsInFurtherSendableFunction: Bool = false, isHandedToOptionalReads: Bool = false) {
				storage = Storage(Values(
					property: property,
					declaringType: declaringType,
					declarationLocation: declarationLocation,
					parameterTakingType: parameterTakingType,
					closedOnProperty: closedOnProperty,
					closedOnBuiltType: closedOnBuiltType,
					closedOnDeclaringType: closedOnDeclaringType,
					reenteringType: reenteringType,
					calledSeamType: calledSeamType,
					placeIsInFurtherSendableFunction: placeIsInFurtherSendableFunction,
					isHandedToOptionalReads: isHandedToOptionalReads,
				))
			}

			/// Where a loop leaves the place that `ownerType` declares for `property` `nil` (`declarationLeavingNil`).
			/// - Parameter closedOnDeclaringType: The type that declares `closedOnProperty`, or `nil` for a scope beneath a fill.
			static func leavingNil(_ property: Property, of ownerType: TypeDescription, declaredAt declarationLocation: Dependency.DeclarationLocation?, closedOnProperty: Property, closedOnBuiltType: TypeDescription, closedOnDeclaringType: TypeDescription?, reenteringType: TypeDescription) -> Self {
				Self(
					property: property,
					declaringType: ownerType,
					declarationLocation: declarationLocation,
					parameterTakingType: nil,
					closedOnProperty: closedOnProperty,
					closedOnBuiltType: closedOnBuiltType,
					closedOnDeclaringType: closedOnDeclaringType ?? reenteringType,
					reenteringType: reenteringType,
					placeIsInFurtherSendableFunction: true,
				)
			}

			/// The declaration between the function and the cycle-closing scope, or, where a scope between takes the label as
			/// a parameter of a builder function a cycle nested inside closes on, the declaration that cycle passes it.
			public var property: Property {
				storage.values.property
			}

			public var declaringType: TypeDescription {
				storage.values.declaringType
			}

			public var declarationLocation: Dependency.DeclarationLocation? {
				storage.values.declarationLocation
			}

			/// The type whose builder function takes the label as a parameter between the function and the cycle-closing
			/// scope, when a cycle nested inside passes it `property`, or `nil` when `declaringType` is between itself.
			public var parameterTakingType: TypeDescription? {
				storage.values.parameterTakingType
			}

			/// The property whose builder function the cycle closes on, the concrete type it builds, which an erased instantiator's
			/// type does not name, and the type that declares it.
			public var closedOnProperty: Property {
				storage.values.closedOnProperty
			}

			public var closedOnBuiltType: TypeDescription {
				storage.values.closedOnBuiltType
			}

			public var closedOnDeclaringType: TypeDescription {
				storage.values.closedOnDeclaringType
			}

			/// The type that instantiates `closedOnProperty` again, closing the cycle.
			public var reenteringType: TypeDescription {
				storage.values.reenteringType
			}

			/// Where the cycle is in the tree of a seam that passes the place up, around its call of the seam the place came
			/// from, the seam whose scope the place's builder takes: that seam's tree, not the cycle's, hands the builder its
			/// values, so the label reaches each level's builder only as a value that seam receives. `nil` for a cycle in the
			/// tree of the seam that holds the place.
			public var calledSeamType: TypeDescription? {
				storage.values.calledSeamType
			}

			/// Whether a `@Sendable` function beneath the closed-on scope's own builds the place. A value the closed-on type
			/// received would be bound outside that function, which hands the place's builder no value bound outside it, so
			/// the message does not offer that receive. It is `true` as well where the cycle closes beneath what fills another
			/// library type's place: the scope built again hands on the level it was handed for its own round, which holds
			/// what the closed-on type received in that one.
			public var placeIsInFurtherSendableFunction: Bool {
				storage.values.placeIsInFurtherSendableFunction
			}

			/// Whether a fill that takes an optional value reads the one of its own level all the same: a library type on the way takes
			/// it as an optional value itself and hands it on, while a fill that requires the value reads its caller’s own.
			public var isHandedToOptionalReads: Bool {
				storage.values.isHandedToOptionalReads
			}

			/// Whether the place stands beneath a place of another library type, which tells this of its own loops. Read while the
			/// seam’s places are listed, and never written.
			var isToldByCalledType: Bool {
				get {
					storage.values.isToldByCalledType
				}
				set {
					var values = storage.values
					values.isToldByCalledType = newValue
					storage = Storage(values)
				}
			}

			/// What tells the declaration's shared values from those of one made apart from it, equal or not.
			var identity: ObjectIdentifier {
				ObjectIdentifier(storage)
			}

			public init(from decoder: any Decoder) throws {
				storage = try Storage(Values(from: decoder))
			}

			public func encode(to encoder: any Encoder) throws {
				try storage.values.encode(to: encoder)
			}

			public static func == (lhs: Self, rhs: Self) -> Bool {
				lhs.storage === rhs.storage || lhs.storage.values == rhs.storage.values
			}

			private struct Values: Codable, Equatable {
				let property: Property
				let declaringType: TypeDescription
				let declarationLocation: Dependency.DeclarationLocation?
				let parameterTakingType: TypeDescription?
				let closedOnProperty: Property
				let closedOnBuiltType: TypeDescription
				let closedOnDeclaringType: TypeDescription
				let reenteringType: TypeDescription
				let calledSeamType: TypeDescription?
				let placeIsInFurtherSendableFunction: Bool
				let isHandedToOptionalReads: Bool
				var isToldByCalledType = false
			}

			/// The immutable holder of a declaration's values, which every copy of the declaration shares: each way round a loop tells
			/// a place of the same few.
			private final class Storage: Sendable {
				init(_ values: Values) {
					self.values = values
				}

				let values: Values
			}

			private var storage: Storage
		}

		/// A declaration on the path from the root of a fill of the seam call whose tree holds this place, inside another fill
		/// of that call, to a call inside it that builds the filled seam again and passes the fill on: inline, a receive of its
		/// label beneath the place would read it on the route through that call, while the module that fills this place
		/// hands the one fill the value of the outer call. Recorded by the seam whose call fills the place built again, for a
		/// label the visible build rejects a read of (`declarationBoundOnPathToReenteringCall`): one the fill built again holds
		/// no field of, nor any scope between that fill's root and the place declares. A field of the label bound above the
		/// seam call does not lift it, a deliberate loss of a shape inline builds correctly, until each route is handed its own
		/// value.
		public struct ReenteringCallDeclaration: Codable, Hashable, Sendable {
			public init(property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, pathPlace: UncarriedDeclaration.PresentedPlace, callingType: TypeDescription, callProperty: Property, canBeDeclaredBeforeCall: Bool, calledSeam: TypeDescription, reenteredPlace: UncarriedDeclaration.PresentedPlace, reenteredSeamModule: ModuleIdentity, fillingModule: ModuleIdentity) {
				self.property = property
				self.declaringType = declaringType
				self.declarationLocation = declarationLocation
				self.pathPlace = pathPlace
				self.callingType = callingType
				self.callProperty = callProperty
				self.canBeDeclaredBeforeCall = canBeDeclaredBeforeCall
				self.calledSeam = calledSeam
				self.reenteredPlace = reenteredPlace
				self.reenteredSeamModule = reenteredSeamModule
				self.fillingModule = fillingModule
			}

			/// The declaration, by the type that declares it, and where.
			public let property: Property
			public let declaringType: TypeDescription
			public let declarationLocation: Dependency.DeclarationLocation?
			/// The place whose fill's tree holds the path.
			public let pathPlace: UncarriedDeclaration.PresentedPlace
			/// The type whose scope makes the call, the property it builds the seam under, and the seam it calls: the filled seam,
			/// or a seam that builds it again, such as one that passes its place up, which the message names as written.
			public let callingType: TypeDescription
			public let callProperty: Property
			/// Whether the calling type declares the value itself, after `callProperty`, and could declare it before, for the call to
			/// hand on.
			public let canBeDeclaredBeforeCall: Bool
			public let calledSeam: TypeDescription
			/// The place of the fill the call is passed, which holds this place, and the module of its seam.
			public let reenteredPlace: UncarriedDeclaration.PresentedPlace
			public let reenteredSeamModule: ModuleIdentity
			/// The module that fills `reenteredPlace`: the module of the seam whose call the fills are.
			public let fillingModule: ModuleIdentity
		}

		/// A field, not bound from a seam parameter, of the place whose fill makes a call that builds the filled seam again and
		/// passes a fill of the same seam call on, with that call: inline, the seam built again sits beneath that place, so a
		/// read of the label the passed fill makes from the caller's scope finds the field.
		public struct FieldOfReenteringPlace: Codable, Hashable, Sendable {
			public init(field: Field, reenteringPlace: UncarriedDeclaration.PresentedPlace, callProperty: Property, calledSeam: TypeDescription, isBehindSendableFunction: Bool) {
				self.field = field
				self.reenteringPlace = reenteringPlace
				self.callProperty = callProperty
				self.calledSeam = calledSeam
				self.isBehindSendableFunction = isBehindSendableFunction
			}

			public let field: Field
			/// The place whose fill makes the call.
			public let reenteringPlace: UncarriedDeclaration.PresentedPlace
			/// The property the call builds the seam under, and the seam it calls: the filled seam, or a seam that builds it
			/// again, such as one that passes its place up, which the message names as written.
			public let callProperty: Property
			public let calledSeam: TypeDescription
			/// Whether some way from the place to the call leads through a `@Sendable` function, which hands no such value on to
			/// what the passed fill opens.
			public let isBehindSendableFunction: Bool
		}

		/// A field of a place whose fill builds the filled seam again (`FieldOfReenteringPlace`), recorded on a place inside the
		/// fill that call is passed, which a caller fills: by the seam whose call fills the place built again, for a label the
		/// visible build rejects a read of from the caller's scope (`fieldOfReenteringPlace`), one the fill built again holds no
		/// field, cycle re-entry or uncarried declaration of, that no scope between that fill's root and the place declares, and
		/// that no declaration on the path to the call hides (`ReenteringCallDeclaration`, which the visible build reports
		/// first). A field of the label bound above the seam call does not lift it, as for `ReenteringCallDeclaration`.
		public struct ReenteringPlaceField: Codable, Hashable, Sendable {
			public init(carried: FieldOfReenteringPlace, reenteredPlace: UncarriedDeclaration.PresentedPlace, reenteredSeamModule: ModuleIdentity, fillingModule: ModuleIdentity) {
				storage = Storage(Values(carried: carried, reenteredPlace: reenteredPlace, reenteredSeamModule: reenteredSeamModule, fillingModule: fillingModule))
			}

			public var carried: FieldOfReenteringPlace {
				storage.values.carried
			}

			/// The place of the fill the call is passed, which holds this place, and the module of its seam.
			public var reenteredPlace: UncarriedDeclaration.PresentedPlace {
				storage.values.reenteredPlace
			}

			public var reenteredSeamModule: ModuleIdentity {
				storage.values.reenteredSeamModule
			}

			/// The module that fills `reenteredPlace`: the module of the seam whose call the fills are.
			public var fillingModule: ModuleIdentity {
				storage.values.fillingModule
			}

			/// What tells the field’s shared values from those of one made apart from it, equal or not.
			var storageIdentity: ObjectIdentifier {
				ObjectIdentifier(storage)
			}

			public init(from decoder: any Decoder) throws {
				storage = try Storage(Values(from: decoder))
			}

			public func encode(to encoder: any Encoder) throws {
				try storage.values.encode(to: encoder)
			}

			public static func == (lhs: Self, rhs: Self) -> Bool {
				lhs.storage === rhs.storage || lhs.storage.values == rhs.storage.values
			}

			public func hash(into hasher: inout Hasher) {
				storage.values.hash(into: &hasher)
			}

			private struct Values: Codable, Hashable {
				let carried: FieldOfReenteringPlace
				let reenteredPlace: UncarriedDeclaration.PresentedPlace
				let reenteredSeamModule: ModuleIdentity
				let fillingModule: ModuleIdentity
			}

			/// The immutable holder of a field's values, which every copy of the field shares: each way round a loop tells a place of
			/// the same few.
			private final class Storage: Sendable {
				init(_ values: Values) {
					self.values = values
				}

				let values: Values
			}

			private let storage: Storage
		}

		/// A declaration on the site's path that a fill's field of its label hides, where that field is a parameter of the seam
		/// whose values struct carries it: a seam on the route to the place, or the seam whose tree holds the fill, declares the
		/// label above its call of the seam that receives it, and the fill of the place the called seam passes up binds the
		/// struct's field, nearer the place. Inline, a receive of the declaration's form beneath the place reads the declaration;
		/// the struct carries only the field, so a fill of this place that reads that form finds no value of the declaration's
		/// (`declarationHiddenByField`). Kept apart from `uncarriedDeclarations`, which a field of the same label lifts.
		public struct DeclarationHiddenByField: Codable, Hashable, Sendable {
			public init(property: Property, declaringType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, calledSeam: TypeDescription, receivingSeam: TypeDescription) {
				self.property = property
				self.declaringType = declaringType
				self.declarationLocation = declarationLocation
				self.calledSeam = calledSeam
				self.receivingSeam = receivingSeam
			}

			public let property: Property
			public let declaringType: TypeDescription
			public let declarationLocation: Dependency.DeclarationLocation?
			/// The seam `declaringType` calls on the route to the place, which the message names as written.
			public let calledSeam: TypeDescription
			/// The seam whose parameter the field that hides the declaration is.
			public let receivingSeam: TypeDescription
		}

		/// A type on the way from the seam that takes a hole's builder to the hole's owner, with the module that declares it.
		public struct PathType: Codable, Hashable, Sendable {
			public init(type: TypeDescription, moduleName: String?) {
				self.type = type
				self.moduleName = moduleName
			}

			public let type: TypeDescription
			public let moduleName: String?
		}

		public init(
			ownerType: TypeDescription,
			declaringModuleNames: [String],
			property: Property,
			instantiatedType: TypeDescription,
			declarationLocation: Dependency.DeclarationLocation?,
			erasedToConcreteExistential: Bool,
			sitePath: [Property],
			declaredSitePath: [DeclaredProperty],
			fillPropertyStack: [Property],
			fillConcreteTypeStack: [TypeDescription],
			builderLabel: String,
			internalName: String,
			scopeSeamType: TypeDescription,
			scopeSeamModule: ModuleIdentity,
			typesToOwner: [PathType],
			scopeTypeName: String,
			fields: [Field],
			tierAccess: AccessLevel,
			accessCause: TypeAccessProof.Cause? = nil,
			uncarriedDeclarations: [UncarriedDeclaration],
			cycleReentryDeclarations: [CycleReentryDeclaration],
			innerSeamType: TypeDescription? = nil,
			passedUpRoute: [DeclaredProperty] = [],
			isSendable: Bool = false,
			enumPlace: EnumPlace? = nil,
		) {
			storage = Storage(Fields(
				ownerType: ownerType,
				declaringModuleNames: declaringModuleNames,
				property: property,
				instantiatedType: instantiatedType,
				declarationLocation: declarationLocation,
				erasedToConcreteExistential: erasedToConcreteExistential,
				sitePath: sitePath,
				declaredSitePath: declaredSitePath,
				fillPropertyStack: fillPropertyStack,
				fillConcreteTypeStack: fillConcreteTypeStack,
				builderLabel: builderLabel,
				internalName: internalName,
				scopeSeamType: scopeSeamType,
				scopeSeamModule: scopeSeamModule,
				typesToOwner: typesToOwner,
				scopeTypeName: scopeTypeName,
				fields: fields,
				tierAccess: tierAccess,
				accessCause: accessCause,
				uncarriedDeclarations: uncarriedDeclarations,
				cycleReentryDeclarations: cycleReentryDeclarations,
				innerSeamType: innerSeamType,
				passedUpRoute: passedUpRoute,
				isSendable: isSendable,
				enumPlace: enumPlace,
			))
		}

		/// Every stored property of a hole, held once behind `Storage`, so that a copy of a hole retains one reference rather than
		/// each of its many fields: shaping, emitting and storing builders copies holes many times over.
		fileprivate struct Fields: Codable, Equatable, Sendable {
			init(storing ownerType: TypeDescription, declaringModuleNames: [String], property: Property, instantiatedType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, erasedToConcreteExistential: Bool, sitePath: [Property], declaredSitePath: [DeclaredProperty], fillPropertyStack: [Property], fillConcreteTypeStack: [TypeDescription], builderLabel: String, narrowerTierBuilderLabels: [AccessLevel: String], internalName: String, scopeSeamType: TypeDescription, scopeSeamModule: ModuleIdentity, typesToOwner: [PathType], scopeTypeName: String, enumPlace: EnumPlace?, wrapperFunctionName: String?, fields: [Field], tierAccess: AccessLevel, accessCause: TypeAccessProof.Cause?, uncarriedDeclarations: [UncarriedDeclaration], cycleReentryDeclarations: [CycleReentryDeclaration], reenteringCallDeclarations: [ReenteringCallDeclaration], reenteringPlaceFields: [ReenteringPlaceField], declarationsHiddenByFields: [DeclarationHiddenByField], factsOfOtherWays: [FactsOfOtherWay], hidesWayWithoutValue: Bool = false, innerSeamType: TypeDescription?, passedUpRoute: [DeclaredProperty], isSendable: Bool) {
				self.ownerType = ownerType
				self.declaringModuleNames = declaringModuleNames
				self.property = property
				self.instantiatedType = instantiatedType
				self.declarationLocation = declarationLocation
				self.erasedToConcreteExistential = erasedToConcreteExistential
				self.sitePath = sitePath
				self.declaredSitePath = declaredSitePath
				self.fillPropertyStack = fillPropertyStack
				self.fillConcreteTypeStack = fillConcreteTypeStack
				self.builderLabel = builderLabel
				self.narrowerTierBuilderLabels = narrowerTierBuilderLabels
				self.internalName = internalName
				self.scopeSeamType = scopeSeamType
				self.scopeSeamModule = scopeSeamModule
				self.typesToOwner = typesToOwner
				self.scopeTypeName = scopeTypeName
				self.enumPlace = enumPlace
				self.wrapperFunctionName = wrapperFunctionName
				self.fields = fields
				self.tierAccess = tierAccess
				self.accessCause = accessCause
				self.uncarriedDeclarations = uncarriedDeclarations
				self.cycleReentryDeclarations = cycleReentryDeclarations
				self.reenteringCallDeclarations = reenteringCallDeclarations
				self.reenteringPlaceFields = reenteringPlaceFields
				self.declarationsHiddenByFields = declarationsHiddenByFields
				self.factsOfOtherWays = factsOfOtherWays
				self.hidesWayWithoutValue = hidesWayWithoutValue
				self.innerSeamType = innerSeamType
				self.passedUpRoute = passedUpRoute
				self.isSendable = isSendable
			}

			init(
				ownerType: TypeDescription,
				declaringModuleNames: [String],
				property: Property,
				instantiatedType: TypeDescription,
				declarationLocation: Dependency.DeclarationLocation?,
				erasedToConcreteExistential: Bool,
				sitePath: [Property],
				declaredSitePath: [DeclaredProperty],
				fillPropertyStack: [Property],
				fillConcreteTypeStack: [TypeDescription],
				builderLabel: String,
				internalName: String,
				scopeSeamType: TypeDescription,
				scopeSeamModule: ModuleIdentity,
				typesToOwner: [PathType],
				scopeTypeName: String,
				fields: [Field],
				tierAccess: AccessLevel,
				accessCause: TypeAccessProof.Cause? = nil,
				uncarriedDeclarations: [UncarriedDeclaration],
				cycleReentryDeclarations: [CycleReentryDeclaration],
				innerSeamType: TypeDescription? = nil,
				passedUpRoute: [DeclaredProperty] = [],
				isSendable: Bool = false,
				enumPlace: EnumPlace? = nil,
			) {
				self.ownerType = ownerType
				self.declaringModuleNames = declaringModuleNames
				self.property = property
				self.instantiatedType = instantiatedType
				self.declarationLocation = declarationLocation
				self.erasedToConcreteExistential = erasedToConcreteExistential
				self.sitePath = sitePath
				self.declaredSitePath = declaredSitePath
				self.fillPropertyStack = fillPropertyStack
				self.fillConcreteTypeStack = fillConcreteTypeStack
				self.builderLabel = builderLabel
				self.internalName = internalName
				self.scopeSeamType = scopeSeamType
				self.scopeSeamModule = scopeSeamModule
				self.typesToOwner = typesToOwner
				self.scopeTypeName = scopeTypeName
				self.fields = fields
				self.tierAccess = tierAccess
				self.accessCause = accessCause
				self.uncarriedDeclarations = uncarriedDeclarations
				self.cycleReentryDeclarations = cycleReentryDeclarations
				self.innerSeamType = innerSeamType
				self.passedUpRoute = passedUpRoute
				self.isSendable = isSendable
				self.enumPlace = enumPlace
			}

			/// The type whose `@Instantiated` property the site builds.
			let ownerType: TypeDescription
			/// The module of the seam whose tree holds the site, when it also declares the owner and no seam passes the site up,
			/// which a spelling of the property's type or of the fulfiller's `@Forwarded` property may qualify a type with, since
			/// the fulfiller is in another module. Empty otherwise: generated code spells the property's type in the module that
			/// generates the fill, where a bare name may mean a type of that module, which its `.safedi` records only if a
			/// declaration of that module mentions it.
			let declaringModuleNames: [String]
			/// The property the site builds, as its owner declares it: the builder returns its type without its wrapper
			/// (`builtType`).
			let property: Property
			/// The type a declaration must fulfill to fill the builder: the property's instantiated type, or the type an
			/// erased property names with `fulfilledByType:`.
			let instantiatedType: TypeDescription
			/// Where the owner declares the property.
			let declarationLocation: Dependency.DeclarationLocation?
			/// Whether the property is `erasedToConcreteExistential`, which a fill wraps the fulfilling type in.
			let erasedToConcreteExistential: Bool
			/// The properties from the root of the tree that holds the site down to the owner's property, outermost first:
			/// the site's identity in that tree, which generated names are made from. Inside a fill of a passed-up hole it holds
			/// a stand-in for the seam that holds that hole (`pathBeforePropertyInItsFill`), no declaration, so a diagnostic
			/// prints `declaredSitePath` instead.
			let sitePath: [Property]
			/// The properties the code declares from the root of the tree that holds the site down to the owner's property,
			/// outermost first, inside a fill of a passed-up hole through the calls that passed it up.
			let declaredSitePath: [DeclaredProperty]
			/// The stack a fill builds the property's tree with: the properties from the root of the seam whose tree holds
			/// the site to the owner's property, innermost first, each lazily instantiated one preceded by its instance, as
			/// `Scope.createScopeGenerator` stacks them.
			let fillPropertyStack: [Property]
			/// The concrete type each entry of `fillPropertyStack` is built for, beside it: a fill's scope closes a cycle only where it
			/// repeats an entry of the same property built for the same concrete type, as inline's does.
			let fillConcreteTypeStack: [TypeDescription]
			/// The label the generated initializer takes the place's builder under: for a place in a seam's plain scope enum, that
			/// enum's builder's label.
			var builderLabel: String
			/// The label each narrower tier takes the place's builder under, where it differs from `builderLabel`
			/// (`Builder.narrowerTierLabels`).
			var narrowerTierBuilderLabels = [AccessLevel: String]()
			/// The name the generated initializer binds the builder to.
			var internalName: String
			/// The seam whose extension declares the scope struct: this seam, or the inner seam a passed-up hole is from.
			let scopeSeamType: TypeDescription
			/// The module that declares `scopeSeamType`, which a module the hole reaches through a view knows only from here.
			let scopeSeamModule: ModuleIdentity
			/// The types from the seam that takes this builder, itself excluded, to the hole's owner, outermost first: for a
			/// passed-up hole, every seam it passes through on the way to `scopeSeamType`. Empty when that seam owns the hole.
			/// Each type's module is a fact of the hole, so no order among modules decides which one a diagnostic names.
			let typesToOwner: [PathType]
			/// The name of the enum whose case the place is (`enumPlace`), or, before the builders are shaped, a name made from the
			/// place's owner and property.
			var scopeTypeName: String
			/// Where a scope enum of the seam or the public mock carries this place, once its builders are shaped.
			var enumPlace: EnumPlace?
			/// The name of the function that builds the wrapper this place is held in, or `nil` for one held by value and for a
			/// public mock's, whose function the generator names (see `SeamBuilderNames`).
			var wrapperFunctionName: String?
			/// The values a fill of the place can read from what its builder is handed: the nearest declaration of each label on
			/// the site's path that is bound before the site, inside the innermost `@Sendable` function that builds the site where
			/// one does. The seam's parameters are no field of a place built in a `@Sendable` function: a fill reads them from the
			/// caller's own scope.
			var fields: [Field]
			/// The access each tier that takes the builder must have no more than: the builder's type is as visible as the
			/// narrowest type it names – the scope struct at the access of the seam that declares it, and the property's type
			/// as the declarations the signature is computed from prove it (`TypeAccessProof`) – capped at the seam's type.
			let tierAccess: AccessLevel
			/// How the narrowest type the builder's type names is proven, which a diagnostic explains, or `nil` when every
			/// type it names is `public`.
			let accessCause: TypeAccessProof.Cause?
			/// The declarations on the site's path a fill cannot read from the scope struct.
			var uncarriedDeclarations: [UncarriedDeclaration]
			/// The declarations a cycle in the tree of the seam that holds the site hands the site's owner when it builds it
			/// again, which a fill cannot read, the first of each label.
			var cycleReentryDeclarations: [CycleReentryDeclaration]
			/// The declarations on the paths to calls inside fills of the seam call whose tree holds the place that build the
			/// filled seam again, which a fill of this place cannot read (see `ReenteringCallDeclaration`), every path's, in the
			/// order of their declarations. A copy a seam passes up keeps them all.
			var reenteringCallDeclarations = [ReenteringCallDeclaration]()
			/// The fields of places whose fills build the filled seam again that a fill of this place cannot read in their place
			/// (see `ReenteringPlaceField`), every place's, in the order of their declarations. A copy a seam passes up keeps them all.
			var reenteringPlaceFields = [ReenteringPlaceField]()
			/// The declarations on the site's path that a fill's field of their label hides (see `DeclarationHiddenByField`), each
			/// label once, the declaration the field hides. A copy a seam passes up keeps them.
			var declarationsHiddenByFields = [DeclarationHiddenByField]()
			/// What the place holds of single labels on the other ways that lead to it (see `FactsOfOtherWay`). A copy a seam
			/// passes up keeps them.
			var factsOfOtherWays = [FactsOfOtherWay]()
			/// Whether some way to a place filled around this one lacks a value that the seam takes only if available, and the hole
			/// doesn’t say so. A copy a seam passes up keeps it.
			var hidesWayWithoutValue = false
			/// The types that take a field of the hole as a parameter, where the hole is made of another way's facts
			/// (`FactsOfOtherWay.typesTakingParameters`). Never stored.
			var typesTakingParametersOnThisWay = [PathType]()
			/// The hole of the ways to the place from the seam's other root enum, plain or `Sendable`, whose builder is another
			/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`): one, or none. Made for the module that calls the seam, never stored.
			var waysFromOtherRoot = [SeamSignature.Hole]()
			/// The sites of the other places of the hole's case, which the hole's fill fills too
			/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`). Made for the module that calls the seam, never stored.
			var sitesOfOtherPlaces = [Site]()
			/// The declarations that stand above the place on its other ways alone and that its fill's tree may build again
			/// (`SeamPlaceWays.declarationsOnOtherWays(to:filledBy:)`). Made for the module that fills the place, never stored.
			var declarationsOnOtherWays = [ScopeGenerator.BuiltDeclaration]()
			/// The seam the tree calls that presented the hole first, when this one passes it up, or `nil` for a site of this
			/// seam's own tree.
			let innerSeamType: TypeDescription?
			/// When this seam passes the hole up, the properties from its root to the call of the seam whose tree holds the
			/// site, through the calls of every seam between, outermost first; empty for a site of this seam's own tree.
			var passedUpRoute: [DeclaredProperty]
			/// Whether the builder is `@Sendable`: the seam's tree passes it on from inside a `@Sendable` function, which
			/// captures it.
			var isSendable: Bool
		}

		/// The immutable holder of a hole's fields, which every copy of the hole shares until one of them sets a field, and of
		/// its keys (`fillCaseKey`, `fillKey`), spelled once when the fields they are made of are set: a module that calls
		/// seams asks the keys of every fill of every call in every world, and spelling them each time grew with the length of
		/// each site's path.
		/// Tells two copies of one hole, which hold everything alike, from two holes, for as long as either lives.
		var identity: ObjectIdentifier {
			ObjectIdentifier(storage)
		}

		private final class Storage: Sendable {
			convenience init(_ fields: Fields) {
				let fillCaseKey = "\(fields.scopeSeamType.asSource) \(fields.enumPlace.map(\.enumType.asSource) ?? fields.scopeTypeName) \(fields.enumPlace?.caseName ?? "")"
				self.init(fields, fillKey: "\(fillCaseKey) \(fields.sitePath.map(\.asSource).joined(separator: " "))", fillCaseKeyLength: fillCaseKey.utf8.count)
			}

			/// A holder of `fields`, which differ from `storage`'s in no field a key is made of, sharing its keys.
			convenience init(_ fields: Fields, keysOf storage: Storage) {
				self.init(fields, fillKey: storage.fillKey, fillCaseKeyLength: storage.fillCaseKeyLength, labelsToldByPlacesOfCase: storage.labelsToldByPlacesOfCase, wayInModulesFile: storage.wayInModulesFile)
			}

			/// A holder of what `storage` holds, of a place whose case’s places tell `labelsToldByPlacesOfCase` together.
			convenience init(_ storage: Storage, labelsToldByPlacesOfCase: LabelsTold) {
				self.init(storage.fields, fillKey: storage.fillKey, fillCaseKeyLength: storage.fillCaseKeyLength, labelsToldByPlacesOfCase: labelsToldByPlacesOfCase, wayInModulesFile: storage.wayInModulesFile)
			}

			/// A holder of what `storage` holds, of a place to which the file of its module lists `wayInModulesFile`.
			convenience init(_ storage: Storage, wayInModulesFile: ListedWay) {
				self.init(storage.fields, fillKey: storage.fillKey, fillCaseKeyLength: storage.fillCaseKeyLength, labelsToldByPlacesOfCase: storage.labelsToldByPlacesOfCase, wayInModulesFile: wayInModulesFile)
			}

			private init(_ fields: Fields, fillKey: String, fillCaseKeyLength: Int, labelsToldByPlacesOfCase: LabelsTold? = nil, wayInModulesFile: ListedWay? = nil) {
				self.fields = fields
				self.fillKey = fillKey
				self.fillCaseKeyLength = fillCaseKeyLength
				self.labelsToldByPlacesOfCase = labelsToldByPlacesOfCase
				self.wayInModulesFile = wayInModulesFile
			}

			let fields: Fields
			let fillKey: String
			/// How many UTF-8 bytes of `fillKey` spell the fill's case key, which it starts with: the hole holds one key's text,
			/// not two.
			let fillCaseKeyLength: Int
			/// See `Hole.labelsToldByPlacesOfCase`.
			let labelsToldByPlacesOfCase: LabelsTold?
			/// See `Hole.wayOrderingPlaces`.
			let wayInModulesFile: ListedWay?
		}

		/// A way from a library's type to a place of its tree, by the declarations and the levels it passes.
		struct ListedWay: Equatable {
			init(to hole: SeamSignature.Hole) {
				passedUpRoute = hole.passedUpRoute
				declaredSitePath = hole.declaredSitePath
				typesToOwner = hole.typesToOwner
				rootKey = ScopeEnum.rootKey(of: hole)
				caseNames = hole.enumPlace?.route.map(\.caseName) ?? []
			}

			let passedUpRoute: [DeclaredProperty]
			let declaredSitePath: [DeclaredProperty]
			let typesToOwner: [PathType]
			/// The level the way starts at.
			let rootKey: ScopeEnum.Key
			/// The case the way takes at each level it passes.
			let caseNames: [String]

			/// How many declarations the way passes, with the place's own.
			var declarationCount: Int {
				passedUpRoute.count + declaredSitePath.count
			}
		}

		/// The way to the place that decides where it stands among the places, builders and levels of a call. The plan of a public
		/// mock lists a place by a way of the mock's tree, and its module's file by the shortest: a run that computes the plan orders
		/// what it writes by the file's way, so that it writes what a run that reads the file does.
		var wayOrderingPlaces: ListedWay {
			storage.wayInModulesFile ?? ListedWay(to: self)
		}

		/// The hole as a place that its module's file lists as `listed`.
		func inModulesFile(listedAs listed: Self) -> Self {
			let way = ListedWay(to: listed)
			guard way != ListedWay(to: self) else { return self }
			var hole = self
			hole.storage = Storage(storage, wayInModulesFile: way)
			return hole
		}

		/// The labels that the ways to all places of the hole’s case tell of, where the case has several and one fill fills them all
		/// (`labelsTold`). Made for the module that calls the seam, never stored.
		var labelsToldByPlacesOfCase: LabelsTold? {
			storage.labelsToldByPlacesOfCase
		}

		/// The hole as one of several places of its case, whose ways tell of `labelsTold` together.
		func ofCase(whosePlacesTell labelsTold: LabelsTold) -> Self {
			var hole = self
			hole.storage = Storage(storage, labelsToldByPlacesOfCase: labelsTold)
			return hole
		}

		/// What identifies the case a fill of this place fills (`ScopeGenerator.fillCaseKey(of:)`).
		var fillCaseKey: String {
			String(decoding: storage.fillKey.utf8.prefix(storage.fillCaseKeyLength), as: UTF8.self)
		}

		/// What identifies a fill of this place (`ScopeGenerator.fillKey(of:)`).
		var fillKey: String {
			storage.fillKey
		}

		private var storage: Storage

		/// Copies of one hole share a storage, so most pairs are told alike without a look at the lists.
		public static func == (left: Self, right: Self) -> Bool {
			left.storage === right.storage || left.storage.fields == right.storage.fields
		}

		public init(from decoder: any Decoder) throws {
			storage = try Storage(Fields(from: decoder))
		}

		public func encode(to encoder: any Encoder) throws {
			try storage.fields.encode(to: encoder)
		}

		/// The type whose `@Instantiated` property the site builds.
		public var ownerType: TypeDescription {
			storage.fields.ownerType
		}

		/// The module of the seam whose tree holds the site, when it also declares the owner and no seam passes the site up,
		/// which a spelling of the property's type or of the fulfiller's `@Forwarded` property may qualify a type with, since
		/// the fulfiller is in another module. Empty otherwise: generated code spells the property's type in the module that
		/// generates the fill, where a bare name may mean a type of that module, which its `.safedi` records only if a
		/// declaration of that module mentions it.
		public var declaringModuleNames: [String] {
			storage.fields.declaringModuleNames
		}

		/// The property the site builds, as its owner declares it: the builder returns its type without its wrapper
		/// (`builtType`).
		public var property: Property {
			storage.fields.property
		}

		/// The type a declaration must fulfill to fill the builder: the property's instantiated type, or the type an
		/// erased property names with `fulfilledByType:`.
		public var instantiatedType: TypeDescription {
			storage.fields.instantiatedType
		}

		/// Where the owner declares the property.
		public var declarationLocation: Dependency.DeclarationLocation? {
			storage.fields.declarationLocation
		}

		/// Whether the property is `erasedToConcreteExistential`, which a fill wraps the fulfilling type in.
		public var erasedToConcreteExistential: Bool {
			storage.fields.erasedToConcreteExistential
		}

		/// The properties from the root of the tree that holds the site down to the owner's property, outermost first:
		/// the site's identity in that tree, which generated names are made from. Inside a fill of a passed-up hole it holds
		/// a stand-in for the seam that holds that hole (`pathBeforePropertyInItsFill`), no declaration, so a diagnostic
		/// prints `declaredSitePath` instead.
		public var sitePath: [Property] {
			storage.fields.sitePath
		}

		/// The properties the code declares from the root of the tree that holds the site down to the owner's property,
		/// outermost first, inside a fill of a passed-up hole through the calls that passed it up.
		public var declaredSitePath: [DeclaredProperty] {
			storage.fields.declaredSitePath
		}

		/// The stack a fill builds the property's tree with: the properties from the root of the seam whose tree holds
		/// the site to the owner's property, innermost first, each lazily instantiated one preceded by its instance, as
		/// `Scope.createScopeGenerator` stacks them.
		public var fillPropertyStack: [Property] {
			storage.fields.fillPropertyStack
		}

		/// How many declarations of the path this place's fill is built beneath lie beneath `declaration`, which a scope of
		/// the fill's tree closes a cycle on: `0` when it is the property whose type declares the hole, and `nil` when the path
		/// holds no such declaration. A lazily instantiated declaration's instance is its own entry of the stack, and no
		/// declaration. A scope closes on the innermost entry of its property and concrete type, which is the innermost one
		/// that equals the declaration closed on.
		func fillPathDeclarationsBeneath(_ declaration: ScopeGenerator.BuiltDeclaration) -> Int? {
			let propertyStack = fillPropertyStack
			let concreteTypeStack = fillConcreteTypeStack
			return propertyStack.indices.first { propertyStack[$0] == declaration.property && concreteTypeStack[$0] == declaration.concreteType }.map { declarationIndex in
				propertyStack[..<declarationIndex].indices.count { propertyStack[$0 + 1].asLazilyInstantiatedInstanceProperty != propertyStack[$0] }
			}
		}

		/// The concrete type each entry of `fillPropertyStack` is built for, beside it: a fill's scope closes a cycle only where it
		/// repeats an entry of the same property built for the same concrete type, as inline's does.
		public var fillConcreteTypeStack: [TypeDescription] {
			storage.fields.fillConcreteTypeStack
		}

		/// The label the generated initializer takes the place's builder under: for a place in a seam's plain scope enum, that
		/// enum's builder's label.
		public var builderLabel: String {
			storage.fields.builderLabel
		}

		/// The label each narrower tier takes the place's builder under, where it differs from `builderLabel`
		/// (`Builder.narrowerTierLabels`).
		public var narrowerTierBuilderLabels: [AccessLevel: String] {
			storage.fields.narrowerTierBuilderLabels
		}

		/// The name the generated initializer binds the builder to.
		public var internalName: String {
			storage.fields.internalName
		}

		/// Gives the place the names of the builder that builds it, and whether that builder is `@Sendable`, with one copy of the
		/// place's fields: each of the setters copies them all.
		mutating func setBuilder(_ builder: BuilderNames) {
			var fields = storage.fields
			fields.builderLabel = builder.label
			fields.narrowerTierBuilderLabels = builder.narrowerTierLabels
			fields.internalName = builder.internalName
			fields.isSendable = fields.isSendable || builder.isSendable
			storage = Storage(fields, keysOf: storage)
		}

		/// Puts the place in its case of an enum, by whose name a fill of the place is keyed, with one copy of its fields.
		mutating func setEnumPlace(_ enumPlace: EnumPlace) {
			var fields = storage.fields
			fields.enumPlace = enumPlace
			fields.scopeTypeName = enumPlace.enumTypeName
			storage = Storage(fields)
		}

		/// Puts the place in the case and gives it the names that `place`, the same one told of less, got when the builders were
		/// shaped, with one copy of its fields.
		mutating func takeShape(of place: Self) {
			var fields = storage.fields
			fields.enumPlace = place.enumPlace
			fields.scopeTypeName = place.scopeTypeName
			fields.builderLabel = place.builderLabel
			fields.narrowerTierBuilderLabels = place.narrowerTierBuilderLabels
			fields.internalName = place.internalName
			fields.isSendable = place.isSendable
			fields.wrapperFunctionName = place.wrapperFunctionName
			storage = Storage(fields)
		}

		/// What the places one builder builds are given of it.
		struct BuilderNames {
			let label: String
			let narrowerTierLabels: [AccessLevel: String]
			let internalName: String
			let isSendable: Bool
		}

		/// The seam whose extension declares the scope struct: this seam, or the inner seam a passed-up hole is from.
		public var scopeSeamType: TypeDescription {
			storage.fields.scopeSeamType
		}

		/// The module that declares `scopeSeamType`, which a module the hole reaches through a view knows only from here.
		public var scopeSeamModule: ModuleIdentity {
			storage.fields.scopeSeamModule
		}

		/// The types from the seam that takes this builder, itself excluded, to the hole's owner, outermost first: for a
		/// passed-up hole, every seam it passes through on the way to `scopeSeamType`. Empty when that seam owns the hole.
		/// Each type's module is a fact of the hole, so no order among modules decides which one a diagnostic names.
		public var typesToOwner: [PathType] {
			storage.fields.typesToOwner
		}

		/// The name of the enum whose case the place is (`enumPlace`), or, before the builders are shaped, a name made from the
		/// place's owner and property.
		public var scopeTypeName: String {
			storage.fields.scopeTypeName
		}

		/// Where a scope enum of the seam or the public mock carries this place, once its builders are shaped.
		public internal(set) var enumPlace: EnumPlace? {
			get { storage.fields.enumPlace }
			set {
				var fields = storage.fields
				fields.enumPlace = newValue
				storage = Storage(fields)
			}
		}

		/// The name of the function that builds the wrapper this place is held in, or `nil` for one held by value and for a
		/// public mock's, whose function the generator names (see `SeamBuilderNames`).
		public internal(set) var wrapperFunctionName: String? {
			get { storage.fields.wrapperFunctionName }
			set {
				var fields = storage.fields
				fields.wrapperFunctionName = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The values a fill of the place can read from what its builder is handed: the nearest declaration of each label on
		/// the site's path that is bound before the site, inside the innermost `@Sendable` function that builds the site where
		/// one does. The seam's parameters are no field of a place built in a `@Sendable` function: a fill reads them from the
		/// caller's own scope.
		public internal(set) var fields: [Field] {
			get { storage.fields.fields }
			set {
				var fields = storage.fields
				fields.fields = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The access each tier that takes the builder must have no more than: the builder's type is as visible as the
		/// narrowest type it names – the scope struct at the access of the seam that declares it, and the property's type
		/// as the declarations the signature is computed from prove it (`TypeAccessProof`) – capped at the seam's type.
		public var tierAccess: AccessLevel {
			storage.fields.tierAccess
		}

		/// How the narrowest type the builder's type names is proven, which a diagnostic explains, or `nil` when every
		/// type it names is `public`.
		public var accessCause: TypeAccessProof.Cause? {
			storage.fields.accessCause
		}

		/// The declarations on the site's path a fill cannot read from the scope struct.
		public internal(set) var uncarriedDeclarations: [UncarriedDeclaration] {
			get { storage.fields.uncarriedDeclarations }
			set {
				var fields = storage.fields
				fields.uncarriedDeclarations = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The declarations a cycle in the tree of the seam that holds the site hands the site's owner when it builds it
		/// again, which a fill cannot read, the first of each label.
		public internal(set) var cycleReentryDeclarations: [CycleReentryDeclaration] {
			get { storage.fields.cycleReentryDeclarations }
			set {
				var fields = storage.fields
				fields.cycleReentryDeclarations = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The declarations on the paths to calls inside fills of the seam call whose tree holds the place that build the
		/// filled seam again, which a fill of this place cannot read (see `ReenteringCallDeclaration`), every path's, in the
		/// order of their declarations. A copy a seam passes up keeps them all.
		public internal(set) var reenteringCallDeclarations: [ReenteringCallDeclaration] {
			get { storage.fields.reenteringCallDeclarations }
			set {
				var fields = storage.fields
				fields.reenteringCallDeclarations = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The fields of places whose fills build the filled seam again that a fill of this place cannot read in their place
		/// (see `ReenteringPlaceField`), every place's, in the order of their declarations. A copy a seam passes up keeps them all.
		public internal(set) var reenteringPlaceFields: [ReenteringPlaceField] {
			get { storage.fields.reenteringPlaceFields }
			set {
				var fields = storage.fields
				fields.reenteringPlaceFields = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The declarations on the site's path that a fill's field of their label hides (see `DeclarationHiddenByField`), each
		/// label once, the declaration the field hides. A copy a seam passes up keeps them.
		public internal(set) var declarationsHiddenByFields: [DeclarationHiddenByField] {
			get { storage.fields.declarationsHiddenByFields }
			set {
				var fields = storage.fields
				fields.declarationsHiddenByFields = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// What the place holds of single labels on the other ways that lead to it, where that differs from what the hole holds
		/// of them (see `FactsOfOtherWay`). A copy a seam passes up keeps them.
		public internal(set) var factsOfOtherWays: [FactsOfOtherWay] {
			get { storage.fields.factsOfOtherWays }
			set {
				var fields = storage.fields
				fields.factsOfOtherWays = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// Whether the place lies inside the fill of another library’s place, some way to that place lacks a value that another way
		/// has and that the seam takes only if available, and the hole doesn’t say so: what fills the hole would silently get `nil`
		/// or an outer value there. A copy a seam passes up keeps it. It can go once `factsOfOtherWays` tells of such ways.
		public internal(set) var hidesWayWithoutValue: Bool {
			get { storage.fields.hidesWayWithoutValue }
			set {
				var fields = storage.fields
				fields.hidesWayWithoutValue = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The types that take a field of the hole as a parameter, where the hole is made of another way's facts
		/// (`FactsOfOtherWay.typesTakingParameters`). Only a hole that stands for one of several ways (`ways`) holds them.
		var typesTakingParametersOnThisWay: [PathType] {
			get { storage.fields.typesTakingParametersOnThisWay }
			set {
				var fields = storage.fields
				fields.typesTakingParametersOnThisWay = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The hole of the ways to the place from the seam's other root enum, plain or `Sendable`, whose builder is another
		/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`): one, or none. Only a hole handed to a call of the seam holds it.
		var waysFromOtherRoot: [SeamSignature.Hole] {
			get { storage.fields.waysFromOtherRoot }
			set {
				var fields = storage.fields
				fields.waysFromOtherRoot = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The sites of the other places of the hole's case, which the hole's fill fills too
		/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`). Only a hole handed to a call of the seam holds them.
		var sitesOfOtherPlaces: [Site] {
			get { storage.fields.sitesOfOtherPlaces }
			set {
				var fields = storage.fields
				fields.sitesOfOtherPlaces = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The declarations that stand above the place on its other ways alone and that its fill's tree may build again
		/// (`SeamPlaceWays.declarationsOnOtherWays(to:filledBy:)`). Only a hole that a call fills holds them.
		var declarationsOnOtherWays: [ScopeGenerator.BuiltDeclaration] {
			get { storage.fields.declarationsOnOtherWays }
			set {
				var fields = storage.fields
				fields.declarationsOnOtherWays = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// The declarations the place's fill is built beneath on any way to it, which a scope of the fill closes a cycle on:
		/// those of `fillPropertyStack` and `fillConcreteTypeStack`, then those of its other ways.
		var declarationsAboveFill: [ScopeGenerator.BuiltDeclaration] {
			zip(fillPropertyStack, fillConcreteTypeStack).map { ScopeGenerator.BuiltDeclaration(property: $0, concreteType: $1) } + declarationsOnOtherWays
		}

		/// The seam the tree calls that presented the hole first, when this one passes it up, or `nil` for a site of this
		/// seam's own tree.
		public var innerSeamType: TypeDescription? {
			storage.fields.innerSeamType
		}

		/// When this seam passes the hole up, the properties from its root to the call of the seam whose tree holds the
		/// site, through the calls of every seam between, outermost first; empty for a site of this seam's own tree.
		public internal(set) var passedUpRoute: [DeclaredProperty] {
			get { storage.fields.passedUpRoute }
			set {
				var fields = storage.fields
				fields.passedUpRoute = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// Whether the builder is `@Sendable`: the seam's tree passes it on from inside a `@Sendable` function, which
		/// captures it.
		public internal(set) var isSendable: Bool {
			get { storage.fields.isSendable }
			set {
				var fields = storage.fields
				fields.isSendable = newValue
				storage = Storage(fields, keysOf: storage)
			}
		}

		/// Where a scope enum carries a place.
		public struct EnumPlace: Codable, Equatable, Sendable {
			public init(nestedByTypeIn enumTypeName: String, levelKey: ScopeEnum.Key, rootEnumTypeName: String?, caseName: String, valuesTypeName: String?, memberValuesTypeName: String? = nil, isBuiltBySendableBuilder: Bool, route: [RouteStep], values: [Field]) {
				self.levelKey = levelKey
				self.enumTypeName = enumTypeName
				self.caseName = caseName
				self.valuesTypeName = valuesTypeName
				self.memberValuesTypeName = memberValuesTypeName
				self.isBuiltBySendableBuilder = isBuiltBySendableBuilder
				self.rootEnumTypeName = rootEnumTypeName
				self.route = route
				self.values = values
			}

			public let enumTypeName: String
			/// The key of the enum whose case the place is.
			public let levelKey: ScopeEnum.Key
			/// The case's name, spelled as Swift requires.
			public let caseName: String
			/// The name of the case's payload struct, or `nil` for a case that carries no values, as a place held in a `Sendable`
			/// wrapper does (`ScopeEnum.Case.values`).
			public let valuesTypeName: String?
			/// The name of the struct the place's member takes where its enum declares a builder struct: the payload struct's,
			/// or the empty `Sendable` struct of a case of a `@Sendable` enum (`ScopeEnum.Case.memberValuesTypeName`); `nil`
			/// where the enum declares none, and the seam's tree hands the builder the case.
			public let memberValuesTypeName: String?
			/// The name of the root enum `enumTypeName` is nested in, or `nil` where the place's case is the root enum's own.
			public let rootEnumTypeName: String?
			/// The cases that lead from the root enum to the place's own, outermost first: each wraps the next.
			public let route: [RouteStep]
			/// What the place's owner binds before the property: the fields of the case's payload.
			public let values: [Field]

			/// Whether the place is built inside a `@Sendable` function, which the `@Sendable` builder builds: its route starts
			/// at the `@Sendable` root enum, whatever enum its own case is in.
			public let isBuiltBySendableBuilder: Bool

			/// The type of the enum whose case the place is.
			var enumType: TypeDescription {
				let rootType = TypeDescription.simple(name: rootEnumTypeName ?? enumTypeName, generics: [])
				if rootEnumTypeName == nil {
					return rootType
				} else {
					return .nested(name: enumTypeName, parentType: rootType, generics: [])
				}
			}
		}

		/// A case on the way from a root enum nested by type to a place, which wraps the next: its name, and what it carries
		/// before the value it wraps.
		public struct RouteStep: Codable, Equatable, Sendable {
			public init(caseName: String, values: Values?, innerScope: InnerScope? = nil, leadsIntoFill: Bool = false) {
				self.caseName = caseName
				self.values = values
				self.innerScope = innerScope
				self.leadsIntoFill = leadsIntoFill
			}

			public let caseName: String
			/// The case's payload, or `nil` for a case of a `@Sendable` enum: a place is handed only what the innermost
			/// `@Sendable` function that builds it binds. A case of such an enum that leads into another seam's call carries what
			/// that seam is forwarded, which the call hands on each time.
			public let values: Values?
			/// For a case of a call whose fill builds a type that leads to the place (`ScopeEnum.Case.Kind.fill`), the scope value
			/// the inner seam handed the fill, which the case carries after its payload; `nil` for every other case, and for such
			/// a case of a `@Sendable` enum that a `@Sendable` function inside the fill leads through, which carries no value
			/// bound outside that function.
			public let innerScope: InnerScope?
			/// Whether the case is a call's for a builder it fills, which leads into what the fill builds.
			public let leadsIntoFill: Bool

			/// This step with its inner scope bound at the property `length` properties from the seam's root lead to: the only
			/// part of a step the path it is on decides.
			public func atBindingPathLength(_ length: Int) -> Self {
				Self(
					caseName: caseName,
					values: values,
					innerScope: innerScope.map { InnerScope(callPathLength: length, innerKey: $0.innerKey, enumType: $0.enumType, builderLabel: $0.builderLabel, name: $0.name) },
					leadsIntoFill: leadsIntoFill,
				)
			}

			/// A case's payload on a route: the name the seam's tree binds it under, before the case's property is built, the
			/// type of its struct, as the seam's extension spells it, and its fields, what the case's type binds before its
			/// property.
			public struct Values: Codable, Equatable, Sendable {
				public init(bindingName: String, type: TypeDescription, fields: [Field]) {
					self.bindingName = bindingName
					self.type = type
					self.fields = fields
				}

				public let bindingName: String
				public let type: TypeDescription
				public let fields: [Field]
			}

			/// The scope value an inner seam hands a fill its caller declares, as a place inside the fill's tree reads it: the
			/// call's path, the inner seam's root enum the builder the fill is passed for is handed, and the name of the
			/// parameter the fill, and each dispatcher that leads to it, take the value under.
			public struct InnerScope: Codable, Equatable, Sendable {
				public init(callPathLength: Int, innerKey: ScopeEnum.Key, enumType: TypeDescription, builderLabel: String, name: String) {
					self.callPathLength = callPathLength
					self.innerKey = innerKey
					self.enumType = enumType
					self.builderLabel = builderLabel
					self.name = name
				}

				/// How many properties of the path of the place or call the route leads to, from the seam's root, lead to the
				/// call. A length, not the path: a route holds a step per level, so a path per step would grow with the square of
				/// the place's depth.
				public let callPathLength: Int
				public let innerKey: ScopeEnum.Key
				public let enumType: TypeDescription
				/// The label of the builder the fill is passed for, which the name is made from.
				public let builderLabel: String
				public let name: String

				/// The call's path, from the seam's root, on the route to the place or call at `sitePath`.
				public func callPath(onRouteTo sitePath: [Property]) -> [Property] {
					Array(sitePath.prefix(callPathLength))
				}
			}

			/// The step with its payload bound under `bindingName`, and its inner scope named `innerScopeName`.
			func named(_ bindingName: String?, innerScopeName: String? = nil) -> RouteStep {
				RouteStep(
					caseName: caseName,
					values: values.map { Values(bindingName: bindingName ?? $0.bindingName, type: $0.type, fields: $0.fields) },
					innerScope: innerScope.map { InnerScope(callPathLength: $0.callPathLength, innerKey: $0.innerKey, enumType: $0.enumType, builderLabel: $0.builderLabel, name: innerScopeName ?? $0.name) },
					leadsIntoFill: leadsIntoFill,
				)
			}
		}

		/// What a seam takes one builder of per family: the type a declaration must fulfill and the type the builder returns,
		/// spelled canonically, so `Box<any P>` and `Box<P>`, or `P & Q` and `Q & P`, are one hole type.
		public var holeType: HoleType {
			HoleType(instantiatedType: instantiatedType.spelledCanonically, builtType: builtType.spelledCanonically)
		}

		/// The `holeType` of the place that `property` is, declared by `dependency`.
		static func holeType(of property: Property, declaredBy dependency: Dependency?) -> HoleType {
			HoleType(
				instantiatedType: (dependency?.asInstantiatedType ?? property.typeDescription.asInstantiatedType).spelledCanonically,
				builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically,
			)
		}

		/// The label the tier at `tier` takes the place's builder under.
		func builderLabel(inTierAt tier: AccessLevel) -> String {
			narrowerTierBuilderLabels[tier] ?? builderLabel
		}

		/// The place as the tier at `tier` takes its builder, which a call of that tier passes by `builderLabel`.
		func atTier(_ tier: AccessLevel) -> Hole {
			// Where no tier takes the place's builder under another label, every tier takes the place as it is.
			guard !narrowerTierBuilderLabels.isEmpty || waysFromOtherRoot.contains(where: { !$0.narrowerTierBuilderLabels.isEmpty }) else { return self }
			var hole = self
			hole.setBuilder(BuilderNames(label: builderLabel(inTierAt: tier), narrowerTierLabels: [:], internalName: internalName, isSendable: isSendable))
			hole.waysFromOtherRoot = waysFromOtherRoot.map { $0.atTier(tier) }
			return hole
		}

		/// A property on the way to a site, the type that declares it, and where, when that is known. For a property of a
		/// protocol's fulfiller, the type is the fulfiller, which the property's type does not name.
		public struct DeclaredProperty: Codable, Hashable, Sendable {
			public init(property: Property, declaringType: TypeDescription?, declarationLocation: Dependency.DeclarationLocation?) {
				self.property = property
				self.declaringType = declaringType
				self.declarationLocation = declarationLocation
			}

			public let property: Property
			public let declaringType: TypeDescription?
			public let declarationLocation: Dependency.DeclarationLocation?
		}

		/// What identifies a hole: its site, by the seam whose tree holds it and its path there, which a passed-up hole
		/// keeps. A seam takes one builder per site, whatever route presents it.
		public struct Site: Codable, Hashable, Sendable {
			public init(seamType: TypeDescription, path: [Property]) {
				self.seamType = seamType
				self.path = path
			}

			public let seamType: TypeDescription
			public let path: [Property]
		}

		/// The hole's site.
		public var site: Site {
			Site(seamType: scopeSeamType, path: sitePath)
		}

		/// What the path of a site inside a fill of this hole holds before the hole's property, in the tree of the seam whose
		/// call the fill is passed to: the seam that holds the hole, when the seam called passes it up, and the properties
		/// from that seam's root to the hole's owner. One call's holes can share a property, and each has a fill of its own.
		var pathBeforePropertyInItsFill: [Property] {
			(innerSeamType == nil ? [] : [Property(label: scopeSeamType.asIdentifier, typeDescription: scopeSeamType)]) + sitePath.dropLast()
		}

		/// What `declaredSitePath` holds before the hole's property for a site inside a fill of this hole: the calls that
		/// passed the hole up, and the properties from the root of the seam that holds it to the hole's owner.
		var declaredPathBeforePropertyInItsFill: [DeclaredProperty] {
			passedUpRoute + declaredSitePath.dropLast()
		}

		/// What the builder returns: the property's declared type without its wrapper, which the tree that holds the site
		/// builds around the builder.
		public var builtType: TypeDescription {
			property.typeDescription.builtTypeOfWrapper
		}

		/// The value an instantiator hands the builder, which the place's case carries after its values, or
		/// `nil` when the property is no instantiator, or is one spelled as forwarding `()` or `Void`.
		public var forwardedType: TypeDescription? {
			property.typeDescription.forwardedTypeOfWrapper
		}
	}

	public init(seamType: TypeDescription, parameters: [Parameter], tiers: [AccessLevel], noTierParameters: [Parameter] = [], holes: [Hole] = [], builders: [Builder] = [], scopeEnums: [ScopeEnum] = [], typesDeclaredEscaping: Set<TypeDescription> = [], isOfModuleWithRequiredPlaceBeneathFulfillersLevel: Bool = false, holeTypesEmptyInLaterRounds: [HoleType]? = nil, holeTypesRefusedWhereFilled: [HoleType]? = nil) {
		self.seamType = seamType
		self.isOfModuleWithRequiredPlaceBeneathFulfillersLevel = isOfModuleWithRequiredPlaceBeneathFulfillersLevel
		self.holeTypesEmptyInLaterRounds = holeTypesEmptyInLaterRounds
		self.holeTypesRefusedWhereFilled = holeTypesRefusedWhereFilled
		self.parameters = parameters
		self.tiers = tiers
		self.noTierParameters = noTierParameters
		self.holes = holes
		self.builders = builders
		self.scopeEnums = scopeEnums
		self.typesDeclaredEscaping = typesDeclaredEscaping
		callShapeOfAllButHoles = Self.callShapeOfAllButHoles(parameters: parameters, holes: holes, builders: builders, scopeEnums: scopeEnums, tiers: tiers)
		guardTypeName = Self.guardTypeName(of: seamType, callShape: callShapeOfAllButHoles)
	}

	/// Tells of each parameter whether every later round hands the seam the same value (`Parameter.isSameInLaterRounds`), from the
	/// labels that some type on the seam's loops declares anew.
	mutating func markParametersSameInLaterRounds(whereLabelsDeclaredAnewAre labelsDeclaredAnew: Set<String>) {
		for index in parameters.indices {
			parameters[index].isSameInLaterRounds = !labelsDeclaredAnew.contains(parameters[index].property.label)
		}
	}

	/// The route from a root enum nested by type to a call's case: the cases on it hold the scope values its fills take, whose
	/// names the seam's own generation settles. No caller reads a route, so it is no field of a signature.
	struct CallRoute {
		/// The properties from the seam's root to the call's property.
		let sitePath: [Property]
		/// The root enum the route starts at.
		let rootKey: ScopeEnum.Key
		let route: [Hole.RouteStep]
	}

	/// The seam's concrete type.
	public let seamType: TypeDescription
	/// The parameters of the narrowest tier, which takes every one: the seam's own `@Received` and `@Forwarded`
	/// properties in declaration order, then the pass-throughs in label order.
	public private(set) var parameters: [Parameter]
	/// Every place the seam's generated initializer's builders reach: the seam's own and each inner seam's it passes up, one
	/// per site. In the order the builders reach them. Kept apart from `parameters`, so a builder is never receivable in the
	/// seam's own tree.
	public let holes: [Hole]
	/// Whether the module that declares the seam has a library type with a required place beneath a fulfiller’s own level
	/// (`hasRequiredPlaceBeneathFulfillersLevel`) or a loop of library types that SafeDI 2.4.6 refused (`LoopsRefusedBefore`), or
	/// its library types call one of such a module. A module that sees the seam then leaves no place `nil` where filling it is an
	/// error (`PlacesLeftNil`). It says nothing of how the seam is called, so neither the call shape nor the guard
	/// covers it.
	public internal(set) var isOfModuleWithRequiredPlaceBeneathFulfillersLevel: Bool
	/// The hole types of the places built only if available that a later round of a loop finds empty, whatever a caller builds for
	/// them, in the order of `holes`: a module that fills such a place is told so instead of working out this module’s code once
	/// more. Known once the module's own run has made its code, so `nil` in a signature that another module’s run worked out. A
	/// caller only reads it to report the place, so neither the call shape nor the guard covers it.
	public internal(set) var holeTypesEmptyInLaterRounds: [HoleType]?
	/// Those of the hole types built only if available whose places this module's code can't hand every type that a loop builds
	/// again: a module that fills one is refused, whatever SafeDI 2.4.6 did with it. Known, and `nil`, as
	/// `holeTypesEmptyInLaterRounds` is.
	public internal(set) var holeTypesRefusedWhereFilled: [HoleType]?
	/// The sites of the places the builders reach, by what SafeDI 2.4.6 wrote there. A site that several ways lead to can be in
	/// more than one set.
	struct SitesBefore {
		/// Those that SafeDI 2.4.6 asked for: reached without the level of a library type that fills a place and is filled itself.
		/// Such a level describes a library type and holds the fills of that type's own builders, while any other level holds
		/// fills only of the library types its type calls, so the signature alone tells them apart: a module that reads it can
		/// declare another type of the described type's name. What the own fills lead to is the rest of what the builders reach
		/// (`Builder.leadsOnlyThroughFulfillersLevels`). Nor did SafeDI 2.4.6 ask for what a fill of a called library type’s place
		/// leads to where it never asked for that place, since it gave the place `nil`.
		let askedFor: Set<Hole.Site>
		/// Those that such a level holds, whatever its library type fills and is filled with itself.
		let beneathFulfillersLevels: Set<Hole.Site>

		/// Whether `hole` can stay `nil` where its fill is an error: a place built only if available that is reached only as those
		/// are that `askedFor` leaves out.
		func canStayNil(_ hole: Hole) -> Bool {
			hole.builtType.isOptional && !askedFor.contains(hole.site)
		}
	}

	/// Whether the seam passes up a required place that its tree reaches through the own level of a library type that fills a
	/// place and is filled itself (`SitesBefore.beneathFulfillersLevels`).
	var hasRequiredPlaceBeneathFulfillersLevel: Bool {
		// Read of every seam a run computes, so the places are found only for one that has such a level at all, which few do.
		GenerationWork.record(scopeEnums.reduce(0) { $0 + $1.cases.count }, by: .lookingForFulfillersLevels)
		guard scopeEnums.contains(where: { !$0.keysOfFulfillersOwnLevels.isEmpty }) else { return false }
		let requiredSites = Set(holes.lazy.filter { !$0.builtType.isOptional }.map(\.site))
		return !requiredSites.isEmpty && !sitesBefore().beneathFulfillersLevels.isDisjoint(with: requiredSites)
	}

	/// Whether a module that calls the seam can leave one of its places `nil` (`SitesBefore.canStayNil(_:)`).
	var hasPlaceThatCanStayNil: Bool {
		let optionalSites = Set(holes.lazy.filter(\.builtType.isOptional).map(\.site))
		return !optionalSites.isEmpty && !optionalSites.isSubset(of: sitesBefore().askedFor)
	}

	/// The places SafeDI 2.4.6 asked for, and those beneath a fulfiller’s own level.
	func sitesBefore() -> SitesBefore {
		Self.sitesBefore(ofPlacesReachedFrom: builders, enumsByKey: Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first }))
	}

	/// Each scope enum with the enums that SafeDI 2.4.6 made its level lead to, in the order the signature lists them: not one
	/// beneath a fulfiller’s own level, nor one that leads through a place it never asked for (`sitesBefore()`).
	/// `carriedLevels` are those of a type that fills a place of a library type called, which that library type’s own level holds.
	func levelsLedToBefore() -> [(key: ScopeEnum.Key, levels: [ScopeEnum.Key], carriedLevels: [ScopeEnum.Key])] {
		let enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		let keysLeadingToPlaces = Self.keysLeadingToPlacesBesideFulfillersLevels(in: enumsByKey)
		return scopeEnums.map { scopeEnum in
			var levels = [ScopeEnum.Key]()
			var carriedLevels = [ScopeEnum.Key]()
			for enumCase in scopeEnum.cases {
				switch enumCase.kind {
				case .place:
					break
				case let .nested(innerKey, _, _),
				     let .inner(innerKey, _, _):
					levels.append(innerKey)
				case let .fill(filledKey, filledEnumType, innerKey, _, _):
					if filledKey.seamType != scopeEnum.key.describedType, Self.fillsPlaceAskedForBefore(enumCase, placeKey: filledKey, in: enumsByKey, keysLeadingToPlaces: keysLeadingToPlaces) {
						levels.append(innerKey)
						if filledEnumType != nil {
							carriedLevels.append(innerKey)
						}
					}
				}
			}
			return (scopeEnum.key, levels, carriedLevels)
		}
	}

	/// A place of the tree of the library type that holds it, whichever library types pass it up.
	struct PlaceOfLibraryType: Hashable {
		init(of hole: Hole) {
			seamType = hole.scopeSeamType
			holeType = hole.holeType
		}

		init(seamType: TypeDescription, holeType: HoleType) {
			self.seamType = seamType
			self.holeType = holeType
		}

		let seamType: TypeDescription
		let holeType: HoleType
	}

	/// What the levels that SafeDI 2.4.6 made of the seam say of other library types’ places.
	struct PlacesOfOthersBefore {
		/// Those that the seam passed up from a call that its own tree holds.
		var passedUp = Set<PlaceOfLibraryType>()
		/// Those that it passed up from a call inside its fill of a third type’s place.
		var passedUpThroughFills = Set<PlaceOfLibraryType>()
		/// Those that it filled with a type whose tree led on to a place of the seam.
		var filledWithPlaceBeneath = Set<PlaceOfLibraryType>()
		var visitedCaseCount = 0
	}

	/// The places of other library types on the levels that SafeDI 2.4.6 made of the seam.
	func placesOfOthersBefore() -> PlacesOfOthersBefore {
		struct LevelOnWay: Hashable {
			let key: ScopeEnum.Key
			let isInFill: Bool
		}
		let enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		let keysLeadingToPlaces = Self.keysLeadingToPlacesBesideFulfillersLevels(in: enumsByKey)
		var places = PlacesOfOthersBefore()
		let ownKeys = Set(builders.map(\.enumKey))
		var levelsToVisit = ownKeys.map { LevelOnWay(key: $0, isInFill: false) }
		var visitedLevels = Set(levelsToVisit)
		while let level = levelsToVisit.popLast() {
			let cases = enumsByKey[level.key]?.cases ?? []
			places.visitedCaseCount += 1 + cases.count
			for enumCase in cases {
				let next: LevelOnWay
				switch enumCase.kind {
				case .place:
					continue
				case let .nested(innerKey, _, _),
				     let .inner(innerKey, _, _):
					next = LevelOnWay(key: innerKey, isInFill: level.isInFill)
				case let .fill(filledKey, filledLevel, innerKey, _, _):
					guard filledKey.seamType != level.key.describedType, Self.fillsPlaceAskedForBefore(enumCase, placeKey: filledKey, in: enumsByKey, keysLeadingToPlaces: keysLeadingToPlaces) else { continue }
					if keysLeadingToPlaces.contains(innerKey) {
						places.filledWithPlaceBeneath.insert(PlaceOfLibraryType(seamType: filledKey.seamType, holeType: filledKey.holeType))
					}
					// Behind a `@Sendable` function the level holds nothing of the fill.
					next = LevelOnWay(key: innerKey, isInFill: level.isInFill || filledLevel != nil)
				}
				if next.key.describedType == nil, !ownKeys.contains(next.key) {
					let place = PlaceOfLibraryType(seamType: next.key.seamType, holeType: next.key.holeType)
					if next.isInFill {
						places.passedUpThroughFills.insert(place)
					} else {
						places.passedUp.insert(place)
					}
				}
				// A fill that builds the seam again hands it a level of its own, which SafeDI 2.4.6 told apart.
				if !ownKeys.contains(next.key), visitedLevels.insert(next).inserted {
					levelsToVisit.append(next)
				}
			}
		}
		return places
	}

	/// Whether a case fills a place of a called library type that SafeDI 2.4.6 asked for: the enum of the place filled answers, or
	/// the case for one that no caller is handed.
	private static func fillsPlaceAskedForBefore(_ enumCase: ScopeEnum.Case, placeKey: ScopeEnum.Key, in enumsByKey: [ScopeEnum.Key: ScopeEnum], keysLeadingToPlaces: Set<ScopeEnum.Key>) -> Bool {
		enumsByKey[placeKey] == nil ? !enumCase.fillsPlaceNeverAskedForBefore : keysLeadingToPlaces.contains(placeKey)
	}

	/// `sitesBefore()` of the signature whose builders and scope enums a call holds (`CalledBuilders`): one rule for the
	/// driver, which leaves a refused fill out, and for the facts, which then ask the caller for nothing the fill reads
	/// (`FillsOfCall.edgesOfPlacesThatCanStayNil()`).
	static func sitesBefore(ofPlacesReachedFrom builders: [Builder], enumsByKey: [ScopeEnum.Key: ScopeEnum]) -> SitesBefore {
		let keysLeadingToPlaces = keysLeadingToPlacesBesideFulfillersLevels(in: enumsByKey)
		func sitesReached(from keys: [ScopeEnum.Key]) -> Set<Hole.Site> {
			var sites = Set<Hole.Site>()
			var visitedKeys = Set<ScopeEnum.Key>()
			var keysToVisit = keys
			var visitedCases = 0
			while let visitedKey = keysToVisit.popLast() {
				guard visitedKeys.insert(visitedKey).inserted, let scopeEnum = enumsByKey[visitedKey] else { continue }
				visitedCases += scopeEnum.cases.count
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case let .place(placeSites):
						sites.formUnion(placeSites)
					case let .nested(innerKey, _, _),
					     let .inner(innerKey, _, _):
						keysToVisit.append(innerKey)
					case let .fill(filledKey, _, innerKey, _, _):
						if filledKey.seamType != visitedKey.describedType, fillsPlaceAskedForBefore(enumCase, placeKey: filledKey, in: enumsByKey, keysLeadingToPlaces: keysLeadingToPlaces) {
							keysToVisit.append(innerKey)
						}
					}
				}
			}
			GenerationWork.record(visitedKeys.count + visitedCases, by: .findingPlacesAskedForBefore)
			return sites
		}
		return SitesBefore(
			askedFor: sitesReached(from: builders.map(\.enumKey)),
			beneathFulfillersLevels: sitesReached(from: enumsByKey.values.flatMap(\.keysOfFulfillersOwnLevels)),
		)
	}

	/// For each place that SafeDI 2.4.6 asked for, the labels of the values that it never handed what fills the place: those that a
	/// called library type is forwarded, where the place stands inside a `@Sendable` function of that type. The case of a
	/// `Sendable` level that leads into the call takes them now, unless a level beneath hands its own (`ValuesNeverHandedBefore`).
	static func labelsNeverHandedBefore(toPlacesReachedFrom builders: [Builder], enumsByKey: [ScopeEnum.Key: ScopeEnum]) -> [Hole.Site: Set<String>] {
		struct LabelOfLevel: Hashable {
			let label: String
			let key: ScopeEnum.Key
		}
		func labels(_ enumCase: ScopeEnum.Case, declaredBy type: TypeDescription) -> [String] {
			(enumCase.values?.fields ?? []).filter { $0.declaringType == type }.map(\.property.label)
		}
		var visitedCases = 0
		var toVisit = [LabelOfLevel]()
		for scopeEnum in enumsByKey.values where scopeEnum.key.isSendable {
			visitedCases += scopeEnum.cases.count
			for enumCase in scopeEnum.cases {
				switch enumCase.kind {
				case let .inner(key, _, _), let .fill(_, _, key, _, _):
					toVisit += labels(enumCase, declaredBy: key.seamType).map { LabelOfLevel(label: $0, key: key) }
				case .place, .nested:
					break
				}
			}
		}
		var labelsBySite = [Hole.Site: Set<String>]()
		var visited = Set(toVisit)
		while let next = toVisit.popLast() {
			let cases = enumsByKey[next.key]?.cases ?? []
			visitedCases += cases.count
			for enumCase in cases where enumCase.values?.fields.contains(where: { $0.property.label == next.label }) != true {
				switch enumCase.kind {
				case let .place(sites):
					for site in sites {
						labelsBySite[site, default: []].insert(next.label)
					}
				case let .nested(key, _, _), let .inner(key, _, _), let .fill(_, _, key, _, _):
					let beneath = LabelOfLevel(label: next.label, key: key)
					if visited.insert(beneath).inserted {
						toVisit.append(beneath)
					}
				}
			}
		}
		GenerationWork.record(visitedCases, by: .findingPlacesAskedForBefore)
		guard !labelsBySite.isEmpty else { return [:] }
		let sitesAskedFor = sitesBefore(ofPlacesReachedFrom: builders, enumsByKey: enumsByKey).askedFor
		return labelsBySite.filter { sitesAskedFor.contains($0.key) }
	}

	/// The keys of the enums that lead to a place SafeDI 2.4.6 asked for: beside every fulfiller’s own level
	/// (`SitesBefore.askedFor`), and through the fill of another library type’s place only where the enum of
	/// that place, which the case names, leads to one too: a case whose enum no caller is handed says so itself
	/// (`ScopeEnum.Case.fillsPlaceNeverAskedForBefore`). Found from the enums that hold a place up, with each case read a
	/// fixed number of times, so that a chain of fills inside fills costs no more than its cases.
	static func keysLeadingToPlacesBesideFulfillersLevels(in enumsByKey: [ScopeEnum.Key: ScopeEnum]) -> Set<ScopeEnum.Key> {
		// Each case that leads on, with the keys that have to lead to a place before its enum does through it.
		var casesLeadingOn = [(key: ScopeEnum.Key, awaitedKeyCount: Int)]()
		var casesAwaitingKey = [ScopeEnum.Key: [Int]]()
		var keysLeadingToPlaces = Set<ScopeEnum.Key>()
		var keysToVisit = [ScopeEnum.Key]()
		func lead(_ key: ScopeEnum.Key, throughEvery awaitedKeys: [ScopeEnum.Key]) {
			for awaitedKey in awaitedKeys {
				casesAwaitingKey[awaitedKey, default: []].append(casesLeadingOn.count)
			}
			casesLeadingOn.append((key, awaitedKeys.count))
		}
		for (key, scopeEnum) in enumsByKey {
			GenerationWork.record(scopeEnum.cases.count, by: .findingPlacesAskedForBefore)
			for enumCase in scopeEnum.cases {
				switch enumCase.kind {
				case .place:
					if keysLeadingToPlaces.insert(key).inserted {
						keysToVisit.append(key)
					}
				case let .nested(innerKey, _, _),
				     let .inner(innerKey, _, _):
					lead(key, throughEvery: [innerKey])
				case let .fill(filledKey, _, innerKey, _, _):
					if filledKey.seamType == key.describedType {
						break
					} else if enumsByKey[filledKey] != nil {
						lead(key, throughEvery: [filledKey, innerKey])
					} else if !enumCase.fillsPlaceNeverAskedForBefore {
						lead(key, throughEvery: [innerKey])
					}
				}
			}
		}
		while let visitedKey = keysToVisit.popLast() {
			for index in casesAwaitingKey[visitedKey] ?? [] {
				casesLeadingOn[index].awaitedKeyCount -= 1
				if casesLeadingOn[index].awaitedKeyCount == 0, keysLeadingToPlaces.insert(casesLeadingOn[index].key).inserted {
					keysToVisit.append(casesLeadingOn[index].key)
				}
			}
		}
		return keysLeadingToPlaces
	}

	/// What a module that calls the seam builds its call from: the signature's places and scope enums as it holds them
	/// where `onePlacePerCase` is `false`, and otherwise one place for each case of the seam's enums (`Hole.fillCaseKey`:
	/// the seam, the enum and the case), and the scope enums, each case of a place with that place's site alone.
	///
	/// A case's place is its first in builder order, the one a name made from a path is made from, with
	/// what the case's other places hold of each label beside it (`Hole.joining(_:)`). Those of the other root enum, whose
	/// builder is another, are joined apart from it (`Hole.waysFromOtherRoot`). A place of another library that the seam
	/// fills is none of the seam's own: its case keeps its first site. So what the caller does for each place it holds grows
	/// with the seam's cases. Choosing them is one look at each place the signature publishes, as decoding it is.
	func placesHandedToCallers(onePlacePerCase: Bool) -> (holes: [Hole], scopeEnums: [ScopeEnum]) {
		guard onePlacePerCase else { return (holes, scopeEnums) }
		var indicesByCase = [String: [Int]]()
		var kept = [Int]()
		for index in holes.indices {
			let caseKey = holes[index].fillCaseKey
			if indicesByCase[caseKey] == nil {
				kept.append(index)
			}
			indicesByCase[caseKey, default: []].append(index)
		}
		guard kept.count < holes.count else { return (holes, scopeEnums) }
		let keptSites = Set(kept.map { holes[$0].site })
		let keptEnums = scopeEnums.map { scopeEnum in
			var scopeEnum = scopeEnum
			for (index, enumCase) in scopeEnum.cases.enumerated() {
				if case let .place(sites) = enumCase.kind {
					let keptSitesOfCase = sites.filter(keptSites.contains)
					scopeEnum.cases[index].kind = .place(sites: keptSitesOfCase.isEmpty ? Array(sites.prefix(1)) : keptSitesOfCase)
				}
			}
			return scopeEnum
		}
		let keptHoles = kept.map { index in
			let first = holes[index]
			let places = (indicesByCase[first.fillCaseKey] ?? [index]).map { holes[$0] }
			let isOfFirstRoot = { (place: Hole) in ScopeEnum.rootKey(of: place) == ScopeEnum.rootKey(of: first) }
			var handed = Hole.joining(places.filter(isOfFirstRoot)) ?? first
			handed.waysFromOtherRoot = Hole.joining(places.filter { !isOfFirstRoot($0) }).map { [$0] } ?? []
			handed.sitesOfOtherPlaces = places.dropFirst().map(\.site)
			return handed
		}
		return (keptHoles, keptEnums)
	}

	/// The builders the generated initializer takes, after every parameter and on every tier: per hole type in label order,
	/// a plain builder over its enum, then a `@Sendable` builder over its enum.
	public let builders: [Builder]
	/// This seam's scope enums, then every enum their cases reach, each once.
	public internal(set) var scopeEnums: [ScopeEnum] {
		didSet {
			callShapeOfAllButHoles = Self.callShapeOfAllButHoles(parameters: parameters, holes: holes, builders: builders, scopeEnums: scopeEnums, tiers: tiers)
			guardTypeName = Self.guardTypeName(of: seamType, callShape: callShapeOfAllButHoles)
		}
	}

	/// What a seam takes one builder of per family (see `Hole.holeType`).
	public struct HoleType: Codable, Hashable, Sendable {
		public init(instantiatedType: TypeDescription, builtType: TypeDescription) {
			self.instantiatedType = instantiatedType
			self.builtType = builtType
			var hasher = Hasher()
			hasher.combine(instantiatedType)
			hasher.combine(builtType)
			hashOfTypes = hasher.finalize()
		}

		public init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			try self.init(
				instantiatedType: container.decode(TypeDescription.self, forKey: .instantiatedType),
				builtType: container.decode(TypeDescription.self, forKey: .builtType),
			)
		}

		public let instantiatedType: TypeDescription
		public let builtType: TypeDescription

		public static func == (lhs: HoleType, rhs: HoleType) -> Bool {
			// Equal hole types hash alike, so the hash each computes once rejects nearly every unequal pair before the type
			// descriptions, whose comparison walks their trees, are compared.
			guard lhs.hashOfTypes == rhs.hashOfTypes else { return false }
			return lhs.instantiatedType == rhs.instantiatedType && lhs.builtType == rhs.builtType
		}

		/// Feeds the hash of the two types, computed once when the hole type is created: a seam's signature keys its places,
		/// builders and enums by hole type many times over, and hashing a type description walks its whole tree.
		public func hash(into hasher: inout Hasher) {
			hasher.combine(hashOfTypes)
		}

		enum CodingKeys: String, CodingKey {
			case instantiatedType
			case builtType
		}

		/// The hash of `instantiatedType` and `builtType`, computed once by the initializer every hole type is created
		/// through. Not encoded, and not compared by `==`.
		private let hashOfTypes: Int
	}

	/// The enum a family's builder of one hole type is handed: which place of the seam, or which inner seam, wants a value.
	///
	/// A seam's or a public mock's plain enum is nested by type: the root enum, `SafeDIScope_<Stem>` or `SafeDIMockScope_<Stem>`,
	/// describes what the seam or the mocked type itself builds, and each other type of its tree that leads to a place has
	/// an enum of its own, `<Type>_Scope`, nested in the root. A case is a property of the type its enum describes – a place,
	/// a property that builds a type with an enum, a call of an inner seam or another module's public mock, or such a call
	/// and a builder it fills with a type whose tree leads to a place – and carries what that type binds before the property
	/// (`Case.values`).
	public struct ScopeEnum: Codable, Equatable, Sendable {
		/// The declaration whose level an enum is: `describedType` as the module that declares the library type `libraryType`
		/// names it, or that library type itself.
		struct LevelDeclaration: Hashable {
			let libraryType: TypeDescription
			let describedType: TypeDescription?

			/// The name of the type whose level it is, which two libraries can each give a type.
			var typeName: TypeDescription {
				describedType ?? libraryType
			}
		}

		public struct Key: Codable, Hashable, Sendable {
			public init(seamType: TypeDescription, holeType: HoleType, isSendable: Bool, describedType: TypeDescription? = nil) {
				var hasher = Hasher()
				hasher.combine(seamType)
				hasher.combine(holeType)
				hasher.combine(isSendable)
				hasher.combine(describedType)
				storage = Storage(seamType: seamType, holeType: holeType, isSendable: isSendable, describedType: describedType, hashOfFields: hasher.finalize())
			}

			public init(from decoder: Decoder) throws {
				let container = try decoder.container(keyedBy: CodingKeys.self)
				try self.init(
					seamType: container.decode(TypeDescription.self, forKey: .seamType),
					holeType: container.decode(HoleType.self, forKey: .holeType),
					isSendable: container.decode(Bool.self, forKey: .isSendable),
					describedType: container.decodeIfPresent(TypeDescription.self, forKey: .describedType),
				)
			}

			public var seamType: TypeDescription {
				storage.seamType
			}

			/// The key of the `@Sendable` enum of the same places, whose builder can be handed on where this one's isn't given.
			var ofSendableFamily: Key {
				isSendable ? self : Key(seamType: seamType, holeType: holeType, isSendable: true, describedType: describedType)
			}

			public var holeType: HoleType {
				storage.holeType
			}

			public var isSendable: Bool {
				storage.isSendable
			}

			/// The type of the seam's tree whose enum this is, or `nil` for a root enum, which a builder is handed.
			public var describedType: TypeDescription? {
				storage.describedType
			}

			/// The declaration whose level this enum is. Another module can declare a type of the same name, so what one
			/// declaration is or holds is looked up by this and never by the type's name alone.
			var declaration: LevelDeclaration {
				LevelDeclaration(libraryType: seamType, describedType: describedType)
			}

			public func encode(to encoder: any Encoder) throws {
				var container = encoder.container(keyedBy: CodingKeys.self)
				try container.encode(seamType, forKey: .seamType)
				try container.encode(holeType, forKey: .holeType)
				try container.encode(isSendable, forKey: .isSendable)
				try container.encodeIfPresent(describedType, forKey: .describedType)
			}

			public static func == (lhs: Key, rhs: Key) -> Bool {
				// Equal keys hash alike, so the hash each computes once rejects nearly every unequal pair before the type
				// descriptions, whose comparison walks their trees, are compared.
				// Copies of one key share its storage, and are equal without a comparison.
				guard lhs.storage !== rhs.storage else { return true }
				guard lhs.storage.hashOfFields == rhs.storage.hashOfFields else { return false }
				return lhs.isSendable == rhs.isSendable && lhs.holeType == rhs.holeType && lhs.seamType == rhs.seamType && lhs.describedType == rhs.describedType
			}

			/// Feeds the hash of the fields, computed once when the key is created: a seam's signature keys its enums, levels
			/// and cases by enum key many times over, and hashing a type description walks its whole tree.
			public func hash(into hasher: inout Hasher) {
				hasher.combine(storage.hashOfFields)
			}

			enum CodingKeys: String, CodingKey {
				case seamType
				case holeType
				case isSendable
				case describedType
			}

			/// The immutable holder of a key's fields, which every copy of the key shares: a call's dispatchers, made by several
			/// tasks at once from one signature's enums, copy and compare its keys many times, and a copy holds one reference
			/// rather than each type description, which every task would otherwise retain and release in turn.
			private final class Storage: Sendable {
				init(seamType: TypeDescription, holeType: HoleType, isSendable: Bool, describedType: TypeDescription?, hashOfFields: Int) {
					self.seamType = seamType
					self.holeType = holeType
					self.isSendable = isSendable
					self.describedType = describedType
					self.hashOfFields = hashOfFields
				}

				let seamType: TypeDescription
				let holeType: HoleType
				let isSendable: Bool
				let describedType: TypeDescription?
				/// The hash of the fields, computed once by the initializer every key is created through. Not encoded, and
				/// not compared by `==`.
				let hashOfFields: Int
			}

			private let storage: Storage

			/// The key's spelling, which orders the enums a guard hashes.
			var spelling: String {
				"\(seamType.asSource) \(holeType.instantiatedType.asSource) \(holeType.builtType.asSource) \(isSendable ? "@Sendable" : "plain")" + (describedType.map { " \($0.asSource)" } ?? "")
			}
		}

		/// What the type an enum nested by type describes binds before a case's property: its `@Forwarded` properties, then
		/// the children it builds before the property, and, for the seam itself, its parameters first. The case's payload
		/// struct holds them.
		public struct Values: Codable, Equatable, Sendable {
			public init(typeName: String, fields: [Hole.Field], labelsBoundLater: Set<String> = [], runs: [ValuesRun] = []) {
				self.typeName = typeName
				self.fields = fields
				self.labelsBoundLater = labelsBoundLater
				self.runs = runs
			}

			public let typeName: String
			public let fields: [Hole.Field]
			/// The labels the type declares that it binds from the case's property on, the property's own among them: none is
			/// a field, and each hides every farther declaration of its label from the places beneath the property, as Swift's
			/// lookup would. A public mock's caller reads no value of such a label from a type further out, so whether it fills
			/// or passes a place up depends on them: a public mock's guard hashes them (`CallShape.ScopeEnum.Case`). A seam's
			/// caller reads none, and a seam's guard leaves them out.
			public let labelsBoundLater: Set<String>
			/// Every run of the values that the case's are the first of, by where each ends, or none where the case takes its
			/// values positionally: decided once, by the seam's own module (`SeamCarrierValues.recordHowMembersTakeValues(in:memberAccess:)`), and recorded
			/// here. The struct of a run holds the run before it, and a caller sees only the cases that still lead to a place, so
			/// it can't tell from them where the other runs end. The cases of one sequence of values share the list.
			public internal(set) var runs: [ValuesRun]
		}

		/// A run of a level's values, which a struct holds (`SeamCarrierValues`).
		public struct ValuesRun: Codable, Hashable, Sendable {
			public init(end: Int, typeName: String) {
				self.end = end
				self.typeName = typeName
			}

			/// Where the run ends among the values.
			public let end: Int
			/// The name of the run's struct.
			public let typeName: String
		}

		public struct Case: Codable, Equatable, Sendable {
			public init(name: String, kind: Kind, values: Values? = nil, memberValuesTypeName: String? = nil) {
				self.name = name
				self.kind = kind
				self.values = values
				self.memberValuesTypeName = memberValuesTypeName ?? values?.typeName
			}

			/// The case of each field as given, as a module info file stores it.
			public init(storing name: String, kind: Kind, values: Values?, memberValuesTypeName: String?, fillsPlaceNeverAskedForBefore: Bool) {
				self.name = name
				self.kind = kind
				self.values = values
				self.memberValuesTypeName = memberValuesTypeName
				self.fillsPlaceNeverAskedForBefore = fillsPlaceNeverAskedForBefore
			}

			/// The property is the module's own, so nothing encodes it.
			enum CodingKeys: String, CodingKey {
				case name
				case kind
				case values
				case memberValuesTypeName
				case fillsPlaceNeverAskedForBefore
				case labelBeingMade
			}

			public enum Kind: Codable, Equatable, Sendable {
				/// A place of the enum's seam: every site at which the type the enum describes builds the property, in the order
				/// the builders reach them.
				case place(sites: [Hole.Site])
				/// A property that builds the type whose enum, `enumKey`'s, the case holds, of the type `enumType` as the seam's
				/// extension spells it: a root enum where the type is the seam's, which a public mock's tree builds again inline.
				case nested(enumKey: Key, enumType: TypeDescription, isIndirect: Bool)
				/// A call of a seam whose enum the case holds.
				case inner(enumKey: Key, enumType: TypeDescription, isIndirect: Bool)
				/// A call of a seam, one of whose builders the seam's tree fills with a type whose tree leads to a place: one case
				/// per call and builder filled. It holds the scope value the inner seam handed the
				/// fill, of the type `innerEnumType` of the inner seam's root enum `innerKey` – or no such value, where
				/// `innerEnumType` is `nil`: a `@Sendable` function inside the fill leads to the place – then the enum of the
				/// fill's type, `enumKey`'s, of the type `enumType` as the seam's extension spells it.
				case fill(innerKey: Key, innerEnumType: TypeDescription?, enumKey: Key, enumType: TypeDescription, isIndirect: Bool)
			}

			/// Whether a seam's carrier holds the case's child carrier as a `let`: a nested level whose member is handed no value,
			/// outside every loop of levels (`isIndirect`, which the cases carry once every seam of the module settles, loops
			/// through other seams' carriers included), so forming it once where the parent is formed ends and captures
			/// nothing; a `Sendable` carrier holds only a `Sendable` child.
			public func isLetChildOfCarrier(inSendableEnum: Bool) -> Bool {
				switch kind {
				case let .nested(enumKey, _, isIndirect), let .inner(enumKey, _, isIndirect):
					!isIndirect && (values?.fields.isEmpty ?? true) && (!inSendableEnum || enumKey.isSendable)
				case .place, .fill:
					false
				}
			}

			/// Whether the case holds the level of a call of another library type.
			var holdsLevelOfAnotherLibraryType: Bool {
				switch kind {
				case .inner: true
				case .place, .nested, .fill: false
				}
			}

			/// Whether code of every module can read the member of the case, though it takes a struct: the struct is empty, and its
			/// initializer is `public`. A module that sees this one's library makes the levels of a loop's later rounds from the
			/// members that a fill is read through, inside `@Sendable` functions, where nothing hands it a struct that this module
			/// made.
			func isReadByOtherModules(inSendableEnum: Bool) -> Bool {
				guard case .fill = kind else { return false }
				return inSendableEnum && values == nil
			}

			/// The sites of the place the case is, or none where it holds a level.
			var placeSites: [Hole.Site] {
				switch kind {
				case let .place(sites): sites
				case .nested, .inner, .fill: []
				}
			}

			/// The instantiator of the seam's tree that holds the value of the place the case is; `nil` for any other case.
			private var instantiatorHoldingPlace: Property? {
				switch kind {
				case let .place(sites): sites.first?.path.last.flatMap { $0.propertyType.isAnyInstantiator ? $0 : nil }
				case .nested, .inner, .fill: nil
				}
			}

			/// Whether the case is a place whose value an instantiator of the seam's tree holds.
			var isHeldInInstantiator: Bool {
				instantiatorHoldingPlace != nil
			}

			/// Whether the instantiator that holds the place's value takes one of its own, which it forwards.
			var isHandedValueByInstantiator: Bool {
				instantiatorHoldingPlace?.typeDescription.forwardedTypeOfWrapper != nil
			}

			public let name: String
			public internal(set) var kind: Kind
			/// What the type the enum describes binds before the case's property; for a case of a `@Sendable` enum, what the seam
			/// that its call builds is forwarded, or `nil`.
			public internal(set) var values: Values?
			/// The name of the struct the member of the case in the enum's builder struct takes: the payload struct's, or, for a
			/// case of a `@Sendable` enum that carries no values, an empty `Sendable` struct's, named apart as a payload struct
			/// is.
			public let memberValuesTypeName: String?
			/// Whether a `fill` case fills a place that SafeDI 2.4.6 never asked for (`SitesBefore.askedFor`), said here only where
			/// callers aren't handed the enum of that place, which says it otherwise: a `@Sendable` function inside the fill
			/// leads on, so no level carries the enum's value.
			public internal(set) var fillsPlaceNeverAskedForBefore = false
			/// The property the case is for, in the module that generates the seam; `nil` in an enum read from a file.
			var property: Property? {
				didSet {
					// Asked of the kind, since the sites of a place are listed after its property is set.
					labelBeingMade = switch kind {
					case .place: nil
					case .nested, .inner, .fill: property.flatMap { ScopeGenerator.isBuilder($0) ? nil : $0.label }
					}
				}
			}

			/// The label of the value in whose own tree the places stand that the case leads to, or `nil` for a place and for a case of
			/// a builder, which is there already. The value isn't made yet there, and hides every one of its label further out, so
			/// nothing beneath the case is handed one.
			public var labelBeingMade: String?
			/// Whether the level the case holds goes to an actor, so that the member returns it as `sending`
			/// (`DependencyTreeGenerator.markLevelsKeptByActors(in:instantiables:)`). An app that makes the level reads it too, from the
			/// library’s file: its member has to give the level away (`RootCode`).
			public var isLevelSentToActor = false
			/// Whether an actor takes the level that a `fill` case’s scope value holds in its place. The scope value is another
			/// library’s, whose member can’t say `sending`, so the seam gives that level to the actor unchecked
			/// (`TypeBodies.markLevelsSentToActors()`), and only the app that makes the level can check what its objects share.
			public var isLevelInPlaceTakenByActor = false
			/// Whether the level the case holds goes to an actor in a loop that leads from the actor back through another library
			/// type (`DependencyTreeGenerator.markingLevelsTakenInLoops(of:libraryTypesOfLoop:)`): the seam reads a level that is
			/// handed values before the actor’s builder, which would keep them. Only the seam’s own module, which calls the member,
			/// reads it: `false` in an enum read from a file.
			var isLevelOfLoopTakenByActor = false
			/// The labels of the case’s values that the seam declares as a plain `LazilyInstantiated` and creates in what it shares
			/// between threads, sorted (`DependencyTreeGenerator.markLazyValuesSharedWithActors(in:instantiables:)`): what fills a
			/// place that an actor keeps takes that out of the wrapper, where Swift lets it take no plain wrapper.
			public var labelsOfSharedLazyValues = [String]()
		}

		public init(key: Key, moduleNameOfSeamTypeAlias: String?, typeName: String, rootTypeName: String? = nil, builderLabel: String, cases: [Case], describesActor: Bool, takesValuesPositionally: Bool = false) {
			self.key = key
			self.moduleNameOfSeamTypeAlias = moduleNameOfSeamTypeAlias
			seamTypeAliasName = moduleNameOfSeamTypeAlias.map { ReservedName.seamTypeAliasName(ofSeamType: key.seamType, inModuleNamed: $0) }
			self.typeName = typeName
			self.rootTypeName = rootTypeName
			self.builderLabel = builderLabel
			self.cases = cases
			self.describesActor = describesActor
			self.takesValuesPositionally = takesValuesPositionally
		}

		public let key: Key
		/// The name of the module that declares a type alias of the seam's type
		/// (`ReservedName.moduleNameOfSeamTypeAlias(ofSeam:rootEnumNamed:)`), or `nil` where it declares none. A file holds it in
		/// place of the alias's name, which is longer and follows from it.
		public let moduleNameOfSeamTypeAlias: String?
		/// The name of that type alias, or `nil` where the seam's module declares none.
		let seamTypeAliasName: String?
		public let typeName: String
		/// The name of the root enum this one is nested in, or `nil` for a root enum.
		public let rootTypeName: String?
		/// The label of the builder this enum is handed to, which names its dispatcher.
		public let builderLabel: String
		public internal(set) var cases: [Case]
		/// Whether the type whose level this enum is, the seam or a type of its tree, is an `actor`, as the seam’s own module
		/// says. A module that calls the seam may not know the type, or know another by its name.
		public let describesActor: Bool
		/// Whether this carrier enum's level hands its members their values positionally rather than in run structs: decided
		/// once, by the seam's own module (`SeamCarrierValues.recordHowMembersTakeValues(in:memberAccess:)`), and recorded here, so a
		/// caller reads the decision and never computes it again. `false` for every other enum.
		public internal(set) var takesValuesPositionally: Bool
		/// The labels the file of the module that declares the enum says its level withholds (`LevelsRecord.Level.labelsWithheld`),
		/// sorted. None in an enum this run made: its places say which declarations they don't carry.
		var labelsWithheld = [String]()
		/// The enum's type, as a module that does not declare it spells it: qualified by the seam's type, by the name no
		/// other module's type can hide (`seamTypeAliasName`), through the root enum.
		var type: TypeDescription {
			type(nestedIn: seamTypeAliasName.map { .simple(name: $0, generics: []) } ?? key.seamType)
		}

		/// The enum's type qualified by the seam's type as its own module names it, which generated names are made of.
		var typeForGeneratedNames: TypeDescription {
			type(nestedIn: key.seamType)
		}

		private func type(nestedIn seamType: TypeDescription) -> TypeDescription {
			let rootType: TypeDescription = .nested(name: rootTypeName ?? typeName, parentType: seamType, generics: [])
			if rootTypeName == nil {
				return rootType
			} else {
				return .nested(name: typeName, parentType: rootType, generics: [])
			}
		}

		static func heldKey(of enumCase: Case) -> Key? {
			switch enumCase.kind {
			case .place:
				nil
			case let .nested(enumKey, _, _),
			     let .inner(enumKey, _, _),
			     let .fill(_, _, enumKey, _, _):
				enumKey
			}
		}

		/// The key of the inner seam's root enum whose value `enumCase` carries, for a case of a call whose fill leads to a
		/// place: the enum a reader of the inner seam's levels walks. `nil` for every other case.
		static func carriedInnerKey(of enumCase: Case) -> Key? {
			if case let .fill(innerKey, innerEnumType, _, _, _) = enumCase.kind, innerEnumType != nil {
				innerKey
			} else {
				nil
			}
		}

		/// The sites of the places the enum of `key` reaches among `enumsByKey`, its own and those of the enums its cases hold,
		/// each once, found with an explicit stack: cases can recurse.
		static func sitesReached(from key: Key, in enumsByKey: [Key: ScopeEnum]) -> Set<Hole.Site> {
			var sites = Set<Hole.Site>()
			var visitedKeys = Set<Key>()
			var keysToVisit = [key]
			while let visitedKey = keysToVisit.popLast() {
				guard visitedKeys.insert(visitedKey).inserted, let scopeEnum = enumsByKey[visitedKey] else { continue }
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case let .place(placeSites):
						sites.formUnion(placeSites)
					case let .nested(innerKey, _, _),
					     let .inner(innerKey, _, _),
					     let .fill(_, _, innerKey, _, _):
						keysToVisit.append(innerKey)
					}
				}
			}
			return sites
		}
	}

	/// A builder of the generated initializer, over a root scope enum.
	public struct Builder: Codable, Equatable, Sendable {
		public init(enumKey: ScopeEnum.Key, label: String, internalName: String, parameterType: TypeDescription, readableParameterType: TypeDescription, takesBuilderStruct: Bool, tierAccess: AccessLevel, accessCause: TypeAccessProof.Cause?, narrowingInnerSeam: TypeDescription?, narrowerTierLabels: [AccessLevel: String] = [:], leadsOnlyThroughFulfillersLevels: Bool = false) {
			self.enumKey = enumKey
			self.label = label
			self.internalName = internalName
			self.parameterType = parameterType
			parameterTypeWithoutAny = parameterType.withoutAny
			self.readableParameterType = readableParameterType
			self.takesBuilderStruct = takesBuilderStruct
			self.tierAccess = tierAccess
			self.accessCause = accessCause
			self.narrowingInnerSeam = narrowingInnerSeam
			self.narrowerTierLabels = narrowerTierLabels
			self.leadsOnlyThroughFulfillersLevels = leadsOnlyThroughFulfillersLevels
		}

		/// The key of the root enum the builder is handed.
		public let enumKey: ScopeEnum.Key
		/// The label the widest tier takes the builder under.
		public let label: String
		public let internalName: String
		/// The parameter's type, as the initializer only generated code calls spells it: the root enum's builder struct.
		public let parameterType: TypeDescription
		/// `parameterType` without `any` at every depth, which the guard hashes: made by the same function, so nothing can be
		/// emitted and not hashed.
		public let parameterTypeWithoutAny: TypeDescription
		/// The parameter's type, as the initializer people call spells it, which a diagnostic names: the builder a person
		/// writes, from which the readable initializer builds the root level in a local function (`ScopeGenerator.LevelsWithoutScope`).
		public let readableParameterType: TypeDescription
		/// Whether the generated-only initializer takes the root enum's builder struct: every builder's does.
		public let takesBuilderStruct: Bool
		/// The access each tier that takes the builder must have no more than: the narrowest of what its type names.
		public let tierAccess: AccessLevel
		/// How the narrowest type the builder's type names is proven, or `nil` when every type it names is `public`.
		public let accessCause: TypeAccessProof.Cause?
		/// The inner seam whose enum narrows the builder, or `nil` when a place does.
		public let narrowingInnerSeam: TypeDescription?
		/// The label each narrower tier takes the builder under, where it differs from `label`: each tier names its builders
		/// apart from its own parameters and those of the tiers wider than it, so a narrower parameter never renames a wider
		/// tier's builder.
		public internal(set) var narrowerTierLabels = [AccessLevel: String]()
		/// Whether every place the builder builds lies beneath the level of a library type that fills another library's place,
		/// here or in a library type this one calls. SafeDI 2.4.6 asked for no such builder and gave the places `nil`, so the
		/// seam keeps an initializer without them for the code people wrote (`SeamRoot.buildersBesideFulfillersLevels`).
		public let leadsOnlyThroughFulfillersLevels: Bool

		/// The label the initializer only generated code calls takes the builder under.
		public var generatedOnlyArgumentLabel: String {
			ReservedName.seamGeneratedOnlyArgumentLabel(of: label)
		}

		/// The label the tier at `tier` takes the builder under.
		func label(inTierAt tier: AccessLevel) -> String {
			narrowerTierLabels[tier] ?? label
		}

		/// The label the initializer only generated code calls at `tier` takes the builder under.
		func generatedOnlyArgumentLabel(inTierAt tier: AccessLevel) -> String {
			ReservedName.seamGeneratedOnlyArgumentLabel(of: label(inTierAt: tier))
		}

		/// The builder as the tier at `tier` takes it, which a call of that tier passes by `label`.
		func atTier(_ tier: AccessLevel) -> Builder {
			Builder(
				enumKey: enumKey,
				label: label(inTierAt: tier),
				internalName: internalName,
				parameterType: parameterType,
				readableParameterType: readableParameterType,
				takesBuilderStruct: takesBuilderStruct,
				tierAccess: tierAccess,
				accessCause: accessCause,
				narrowingInnerSeam: narrowingInnerSeam,
				leadsOnlyThroughFulfillersLevels: leadsOnlyThroughFulfillersLevels,
			)
		}
	}

	/// The access level of each generated initializer, widest first: the widest is at the seam type's effective
	/// access, as its enclosing types limit it, and each narrower one at a narrower `tierAccess` among the parameters.
	/// Each tier but the narrowest omits every parameter whose `tierAccess` is narrower than the tier and calls the
	/// next narrower tier; the narrowest tier builds the tree and calls the seam's own initializer, which may be
	/// narrower than it: Swift checks a member's signature against its access, never its body.
	public let tiers: [AccessLevel]

	/// The properties the seam's tree receives only through a nested seam's call that omits them – a tier of that seam
	/// that does not take them, or a parameter on none of its tiers – which no tier of this seam takes either: a caller
	/// holding a value for one would have it dropped, which is reported at the caller. Each is received only if
	/// available, takes no part in the guard or a call's shape, and is never in scope inside the seam's own tree, which
	/// passes the nested seam `nil` for it, as the tier it calls does.
	public let noTierParameters: [Parameter]

	/// The types of `parameters` that the seam's tree declares `@escaping` (`ScopeGenerator.typesDeclaredEscaping`): a
	/// tree that calls the seam has no scopes for what is beneath it, so `SeamCall.typesDeclaredEscaping` hands them to
	/// it. No call depends on them, since Swift accepts the same arguments either way, so neither the call shape nor the
	/// guard holds them.
	public let typesDeclaredEscaping: Set<TypeDescription>

	/// The parameters the tier at `level` takes.
	public func parameters(ofTierAt level: AccessLevel) -> [Parameter] {
		parameters.filter { $0.tierAccess >= level }
	}

	/// What a call of the generated initializer depends on: each parameter's label, type spelled without `any`, tier
	/// access, whether it is received only if available, whether it is deferred and `@Sendable` (`deferral`), and
	/// whether the caller builds it first (`requiredThroughAlias`), and the tiers. Two signatures with one call shape generate the same guard and the same
	/// calls, whatever their receivers and uncapped access. The guard hashes the parameters' fields and not the tiers:
	/// both sides derive the tiers from the parameters' tier accesses, which it hashes, and from the level of the seam's
	/// own initializer, which both read from the seam's declaration.
	public struct CallShape: Hashable, Sendable {
		public struct Parameter: Hashable, Sendable {
			public init(_ parameter: SeamSignature.Parameter) {
				label = parameter.property.label
				type = parameter.property.typeDescription.withoutAny.asSource
				tierAccess = parameter.tierAccess
				isOnlyIfAvailable = parameter.isOnlyIfAvailable
				requiredThroughAlias = parameter.requiredThroughAlias
				deferral = parameter.deferral
			}

			public let label: String
			public let type: String
			public let tierAccess: AccessLevel
			public let isOnlyIfAvailable: Bool
			public let requiredThroughAlias: Bool
			public let deferral: SeamSignature.Parameter.Deferral
		}

		/// A place a builder the call passes reaches: the builder's label, the place's tier access, and each of its fields –
		/// label, type spelled without `any`, and access – in field order.
		public struct Hole: Hashable, Sendable {
			public init(_ hole: SeamSignature.Hole) {
				builderLabel = hole.builderLabel
				narrowerTierBuilderLabels = TierLabel.sorted(hole.narrowerTierBuilderLabels)
				tierAccess = hole.tierAccess
				fields = hole.fields.map(Field.init)
			}

			public struct Field: Hashable, Sendable {
				public let label: String
				public let type: String
				public let access: AccessLevel

				init(_ field: SeamSignature.Hole.Field) {
					label = field.property.label
					type = field.property.typeDescription.withoutAny.asSource
					access = field.access
				}
			}

			public let builderLabel: String
			public let narrowerTierBuilderLabels: [TierLabel]
			public let tierAccess: AccessLevel
			public let fields: [Field]
		}

		/// A label a narrower tier takes a builder under, where it differs from the widest tier's.
		public struct TierLabel: Hashable, Sendable {
			public let tier: AccessLevel
			public let label: String

			/// `labels`, widest tier first.
			static func sorted(_ labels: [AccessLevel: String]) -> [TierLabel] {
				labels.map { TierLabel(tier: $0.key, label: $0.value) }.sorted { $0.tier > $1.tier }
			}
		}

		/// A builder the initializer takes: its label, the type its signature spells without `any`, and its tier access.
		public struct Builder: Hashable, Sendable {
			public init(_ builder: SeamSignature.Builder) {
				label = builder.label
				narrowerTierLabels = TierLabel.sorted(builder.narrowerTierLabels)
				type = builder.parameterTypeWithoutAny.asSource
				tierAccess = builder.tierAccess
			}

			public let label: String
			public let narrowerTierLabels: [TierLabel]
			public let type: String
			public let tierAccess: AccessLevel
		}

		/// A scope enum, by its key: each case's name, and what the case carries.
		public struct ScopeEnum: Hashable, Sendable {
			public struct Case: Hashable, Sendable {
				public let name: String
				/// The key of the enum the case holds, or the values and forwarded type of the place it builds.
				public let payload: String
				/// The labels the case's type binds from the case's property on (`ScopeEnum.Values.labelsBoundLater`), sorted.
				public let labelsBoundLater: [String]
			}

			public let key: String
			public let typeName: String
			public let cases: [Case]
		}

		public let parameters: [Parameter]
		public let holes: [Hole]
		public let builders: [Builder]
		public let scopeEnums: [ScopeEnum]
		public let tiers: [AccessLevel]
	}

	/// What a call depends on of the signature (`CallShape`). Its holes are found where it is read, which only a seam's own
	/// module does, comparing its run's signature with its callers' (`computeSeamRoots`): a module that reads a signature
	/// from another module's file to call the seam reads its guard and settled content, which the rest of the shape gives,
	/// and finding the holes for each of the many signatures a module reads cost as much as reading their holes.
	public var callShape: CallShape {
		CallShape(
			parameters: callShapeOfAllButHoles.parameters,
			holes: Self.callShapeHoles(of: holes),
			builders: callShapeOfAllButHoles.builders,
			scopeEnums: callShapeOfAllButHoles.scopeEnums,
			tiers: callShapeOfAllButHoles.tiers,
		)
	}

	/// `callShape` with no holes, computed once per signature: its guard and settled content read it.
	private var callShapeOfAllButHoles: CallShape

	private static func callShapeOfAllButHoles(parameters: [Parameter], holes: [Hole], builders: [Builder], scopeEnums: [ScopeEnum], tiers: [AccessLevel]) -> CallShape {
		CallShape(
			parameters: parameters.map(CallShape.Parameter.init),
			holes: [],
			builders: builders.map(CallShape.Builder.init),
			scopeEnums: scopeEnumShapes(of: scopeEnums, holes: holes),
			tiers: tiers,
		)
	}

	/// What a call depends on of `holes`: every place of a signature is a hole of its own, since no signature holds a place
	/// graph with cases.
	static func callShapeHoles(of holes: [Hole]) -> [CallShape.Hole] {
		holes.map { CallShape.Hole($0) }
	}

	/// What a call depends on of `scopeEnums`, whose own cases build `holes`: each enum by its key's spelling, in that
	/// order, with each case's name and payload – the fields and forwarded type of the place it builds, or the key of the
	/// enum it holds.
	static func scopeEnumShapes(of scopeEnums: [ScopeEnum], holes: [Hole]) -> [CallShape.ScopeEnum] {
		let holesBySite = Dictionary(holes.map { ($0.site, $0) }, uniquingKeysWith: { first, _ in first })
		func spelled(_ fields: some Sequence<Hole.Field>) -> [String] {
			fields.map { "\($0.property.label): \($0.property.typeDescription.withoutAny.asSource) \($0.access.spelledOnGeneratedDeclaration)" }
		}
		// The payload struct of a case nested by type is named, and its fields listed, first.
		func valuesPayload(of enumCase: ScopeEnum.Case) -> [String] {
			enumCase.values.map { [$0.typeName] + spelled($0.fields) } ?? []
		}
		func payload(of enumCase: ScopeEnum.Case) -> String {
			switch enumCase.kind {
			case let .place(sites):
				// Every site of a place builds one property, so each forwards one type.
				let forwardedType = sites.first.flatMap { holesBySite[$0] }?.forwardedType
				return (valuesPayload(of: enumCase) + [forwardedType?.withoutAny.asSource ?? ""]).joined(separator: ", ")
			case let .nested(enumKey, _, _),
			     let .inner(enumKey, _, _):
				return (valuesPayload(of: enumCase) + [enumKey.spelling]).joined(separator: ", ")
			case let .fill(innerKey, innerEnumType, enumKey, _, _):
				// The inner seam's root enum only where the case carries its value.
				var payload = valuesPayload(of: enumCase)
				if innerEnumType != nil {
					payload.append("inner \(innerKey.spelling)")
				}
				payload.append(enumKey.spelling)
				return payload.joined(separator: ", ")
			}
		}
		// Each key spelled once, then sorted by its spelling.
		return scopeEnums.map { (spelling: $0.key.spelling, scopeEnum: $0) }.sorted { $0.spelling < $1.spelling }.map { spelling, scopeEnum in
			CallShape.ScopeEnum(key: spelling, typeName: scopeEnum.typeName, cases: scopeEnum.cases.map { CallShape.ScopeEnum.Case(name: $0.name, payload: payload(of: $0), labelsBoundLater: $0.values?.labelsBoundLater.sorted() ?? []) })
		}
	}

	/// Hashes into `hash`, after a signature's builders, every enum they reach: each case's payload, its fields included,
	/// since a caller that computed a payload without a field would resolve the label from its own scope instead. A seam's
	/// guard and a public mock's guard both end with it.
	/// - Parameter hashesLabelsBoundLater: Whether each case's `labelsBoundLater` is hashed too: a public mock's caller
	///   decides from them whether a route fills a place or passes it up, so a caller that computed them otherwise would
	///   take another set of builders. A seam's caller reads none.
	static func combine(scopeEnums: [CallShape.ScopeEnum], hashesLabelsBoundLater: Bool = false, into hash: inout SeamSignatureHash) {
		for scopeEnum in scopeEnums {
			hash.combine(scopeEnum.key)
			hash.combine(scopeEnum.typeName)
			for enumCase in scopeEnum.cases {
				hash.combine(enumCase.name)
				hash.combine(enumCase.payload)
				if hashesLabelsBoundLater {
					// Counted first, so the labels end where the next case begins.
					hash.combine("\(enumCase.labelsBoundLater.count)")
					for label in enumCase.labelsBoundLater {
						hash.combine(label)
					}
				}
			}
		}
	}

	/// What settling a module's seams solves for: each parameter – its property, whether it is a pass-through, its
	/// access, tier access and whether it is received only if available – with its receivers as a set, the tiers, and
	/// the types its tree declares `@escaping`.
	/// Never the receivers' order, which a seam's tree meets differently on every pass when it carries the receivers of
	/// a seam that carries its own, nor where a receive is declared, which a diagnostic reads and the declaring type and
	/// property already decide.
	public struct SettledContent: Hashable, Sendable {
		public struct Parameter: Hashable, Sendable {
			public let property: Property
			public let isPassThrough: Bool
			public let access: AccessLevel
			public let tierAccess: AccessLevel
			public let isOnlyIfAvailable: Bool
			public let requiredThroughAlias: Bool
			public let deferral: SeamSignature.Parameter.Deferral
			/// A seam that calls another reads whether that one's loops hand the value on, and a loop can lead through both.
			public let isSameInLaterRounds: Bool
			public let receivers: Set<Receiver>
		}

		public struct Receiver: Hashable, Sendable {
			public let property: Property
			public let declaringType: TypeDescription
			public let access: AccessLevel
		}

		/// A hole's call shape, which a hole that changes changes what the seam's callers and the seams that pass it up
		/// compute, and its uncarried, cycle re-entry and re-entering call declarations and re-entering place fields, whose labels only accumulate
		/// where a seam's tree reaches the seam again and hands the builder back.
		public struct Hole: Hashable, Sendable {
			public let callShape: CallShape.Hole
			public let uncarried: Set<Property>
			/// Those of `uncarried` that a library type on the way or their own level hands on (`UncarriedDeclaration.isHandedOn`).
			public let handedOn: Set<Property>
			public let reenteredByCycle: Set<Property>
			public let reenteredByCall: Set<Property>
			public let reenteringPlaceFields: Set<Property>
			/// The same of each label whose facts another way to the place tells differently.
			public let factsOfOtherWays: Set<FactsOfOtherWay>
			public let hidesWayWithoutValue: Bool
			/// The way from the seam to the place, which the module's file lists. A seam of a loop passes up the way of the seam it
			/// calls, as that seam was read last.
			public let passedUpRoute: [SeamSignature.Hole.DeclaredProperty]
			public let typesToOwner: [SeamSignature.Hole.PathType]
		}

		/// Which declarations of `label` another way to a hole's place tells of.
		public struct FactsOfOtherWay: Hashable, Sendable {
			public let label: String
			public let uncarried: Set<Property>
			public let isHandedOn: Bool
			public let reenteredByCycle: Set<Property>
			public let reenteredByCall: Set<Property>
			public let reenteringPlaceFields: Set<Property>
		}

		public let parameters: [Parameter]
		public let holes: [Hole]
		public let builders: [CallShape.Builder]
		public let scopeEnums: [CallShape.ScopeEnum]
		public let tiers: [AccessLevel]
		public let noTierParameters: [Parameter]
		public let typesDeclaredEscaping: Set<TypeDescription>
	}

	/// Whether the seam's initializer takes no builder: its module's run read every type its tree builds, so a caller needs
	/// nothing beneath the seam for it.
	public var takesNoBuilder: Bool {
		holes.isEmpty && builders.isEmpty
	}

	/// Whether all that a caller of the seam copies from `other` it would copy from this signature too, the declarations behind
	/// its labels included, which `settledContent` leaves out: a caller read from `other` then needs no other reading.
	func isCopiedAlike(_ other: Self) -> Bool {
		holes == other.holes
			&& parameters == other.parameters
			&& noTierParameters == other.noTierParameters
			&& builders == other.builders
			&& scopeEnums == other.scopeEnums
			&& tiers == other.tiers
			&& typesDeclaredEscaping == other.typesDeclaredEscaping
			&& isOfModuleWithRequiredPlaceBeneathFulfillersLevel == other.isOfModuleWithRequiredPlaceBeneathFulfillersLevel
	}

	public var settledContent: SettledContent {
		func settledContent(of parameters: [Parameter]) -> [SettledContent.Parameter] {
			parameters.map { parameter in
				SettledContent.Parameter(
					property: parameter.property,
					isPassThrough: parameter.isPassThrough,
					access: parameter.access,
					tierAccess: parameter.tierAccess,
					isOnlyIfAvailable: parameter.isOnlyIfAvailable,
					requiredThroughAlias: parameter.requiredThroughAlias,
					deferral: parameter.deferral,
					isSameInLaterRounds: parameter.isSameInLaterRounds,
					receivers: Set(parameter.receivers.map { receiver in
						SettledContent.Receiver(property: receiver.property, declaringType: receiver.declaringType, access: receiver.access)
					}),
				)
			}
		}
		let callShape = callShapeOfAllButHoles
		return SettledContent(
			parameters: settledContent(of: parameters),
			holes: holes.map { hole in
				SettledContent.Hole(
					callShape: CallShape.Hole(hole),
					uncarried: Set(hole.uncarriedDeclarations.map(\.property)),
					handedOn: Set(hole.uncarriedDeclarations.lazy.filter(\.isHandedOn).map(\.property)),
					reenteredByCycle: Set(hole.cycleReentryDeclarations.map(\.property)),
					reenteredByCall: Set(hole.reenteringCallDeclarations.map(\.property)),
					reenteringPlaceFields: Set(hole.reenteringPlaceFields.map(\.carried.field.property)),
					factsOfOtherWays: Set(hole.factsOfOtherWays.map { facts in
						SettledContent.FactsOfOtherWay(
							label: facts.label,
							uncarried: Set(facts.uncarriedDeclarations.map(\.property)),
							isHandedOn: facts.uncarriedDeclarations.contains(where: \.isHandedOn),
							reenteredByCycle: Set(facts.cycleReentryDeclarations.map(\.property)),
							reenteredByCall: Set(facts.reenteringCallDeclarations.map(\.property)),
							reenteringPlaceFields: Set(facts.reenteringPlaceFields.map(\.carried.field.property)),
						)
					}),
					hidesWayWithoutValue: hole.hidesWayWithoutValue,
					passedUpRoute: hole.passedUpRoute,
					typesToOwner: hole.typesToOwner,
				)
			},
			builders: callShape.builders,
			scopeEnums: callShape.scopeEnums,
			tiers: tiers,
			noTierParameters: settledContent(of: noTierParameters),
			typesDeclaredEscaping: typesDeclaredEscaping,
		)
	}

	/// The name of the empty enum the seam's module generates in an extension of the seam, which every generated
	/// call refers to. It hashes each parameter's fields of `callShape` – label, type spelled without `any` (as the
	/// compiler and `TypeDescription ==` treat `any P` and `P` as one type), tier access, whether it is received only
	/// if available, whether it is deferred and `@Sendable`, and whether it is required through an alias – so a call generated from another computation of the
	/// signature names an enum the seam's module did not generate. The receivers are not hashed: they name
	/// declarations, and change nothing a call passes.
	public private(set) var guardTypeName: String

	private static func guardTypeName(of seamType: TypeDescription, callShape: CallShape) -> String {
		var hash = SeamSignatureHash()
		for parameter in callShape.parameters {
			hash.combine(parameter.label)
			hash.combine(parameter.type)
			hash.combine(parameter.tierAccess.spelledOnGeneratedDeclaration)
			// The flag's hash input is spelled as the default the generated initializer once gave the parameter: another
			// spelling would rename every guard of a seam with a parameter received only if available.
			hash.combine(parameter.isOnlyIfAvailable ? "= nil" : "")
			// The deferral only where the parameter is deferred, so a seam that takes every parameter by value hashes what it
			// always hashed.
			if case let .deferred(isSendable) = parameter.deferral {
				hash.combine(isSendable ? "deferred @Sendable" : "deferred")
			}
			// Only where it is set, so a seam without it hashes what it always hashed, and a caller that computed the
			// signature without it names an enum the seam's module did not generate.
			if parameter.requiredThroughAlias {
				hash.combine("required through alias")
			}
		}
		// Each builder after every parameter, so a seam without one hashes what it always hashed: the label, the type the
		// signature spells, attributes included, and the tier access. Then every enum the builders reach.
		for builder in callShape.builders {
			hash.combine(builder.label)
			hash.combine(builder.type)
			hash.combine(builder.tierAccess.spelledOnGeneratedDeclaration)
			// Only where a narrower tier takes the builder under another label, so every other seam hashes what it always hashed.
			for tierLabel in builder.narrowerTierLabels {
				hash.combine("\(tierLabel.tier.spelledOnGeneratedDeclaration) \(tierLabel.label)")
			}
		}
		combine(scopeEnums: callShape.scopeEnums, into: &hash)
		return "\(ReservedName.builderFunctionNamePrefix)\(seamType.asIdentifier)_\(hash.hexadecimal)".spelledAsJoinedIdentifier
	}
}

extension SeamSignature: Codable {
	public init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		try self.init(
			seamType: container.decode(TypeDescription.self, forKey: .seamType),
			parameters: container.decode([Parameter].self, forKey: .parameters),
			tiers: container.decode([AccessLevel].self, forKey: .tiers),
			noTierParameters: container.decode([Parameter].self, forKey: .noTierParameters),
			holes: container.decode([Hole].self, forKey: .holes),
			builders: container.decode([Builder].self, forKey: .builders),
			scopeEnums: container.decode([ScopeEnum].self, forKey: .scopeEnums),
			typesDeclaredEscaping: container.decode(Set<TypeDescription>.self, forKey: .typesDeclaredEscaping),
			isOfModuleWithRequiredPlaceBeneathFulfillersLevel: container.decode(Bool.self, forKey: .isOfModuleWithRequiredPlaceBeneathFulfillersLevel),
			holeTypesEmptyInLaterRounds: container.decodeIfPresent([HoleType].self, forKey: .holeTypesEmptyInLaterRounds),
			holeTypesRefusedWhereFilled: container.decodeIfPresent([HoleType].self, forKey: .holeTypesRefusedWhereFilled),
		)
	}

	public func encode(to encoder: any Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(seamType, forKey: .seamType)
		try container.encode(parameters, forKey: .parameters)
		try container.encode(tiers, forKey: .tiers)
		try container.encode(noTierParameters, forKey: .noTierParameters)
		try container.encode(holes, forKey: .holes)
		try container.encode(builders, forKey: .builders)
		try container.encode(scopeEnums, forKey: .scopeEnums)
		try container.encode(typesDeclaredEscaping.sorted(), forKey: .typesDeclaredEscaping)
		try container.encode(isOfModuleWithRequiredPlaceBeneathFulfillersLevel, forKey: .isOfModuleWithRequiredPlaceBeneathFulfillersLevel)
		try container.encodeIfPresent(holeTypesEmptyInLaterRounds, forKey: .holeTypesEmptyInLaterRounds)
		try container.encodeIfPresent(holeTypesRefusedWhereFilled, forKey: .holeTypesRefusedWhereFilled)
	}

	/// The fields a signature is written as: `callShape` and `guardTypeName` are computed from them.
	private enum CodingKeys: String, CodingKey {
		case seamType
		case parameters
		case tiers
		case noTierParameters
		case holes
		case builders
		case scopeEnums
		case typesDeclaredEscaping
		case isOfModuleWithRequiredPlaceBeneathFulfillersLevel
		case holeTypesEmptyInLaterRounds
		case holeTypesRefusedWhereFilled
	}
}

/// A seam's signature as the run of `generate` of the module that declares it computed it, which the module's module
/// info file carries so that a module calling the seam reads the signature rather than computes it again.
// A synthesized `Codable` conformance writes a set's elements, and a dictionary whose keys are not strings, in hash order,
// which changes between runs. The conformances in this module call these overloads instead, so that `SafeDITool dump` prints
// a seam signature the same on every run. Each writes what the synthesized conformance reads back.
extension KeyedEncodingContainer {
	mutating func encode(_ labels: Set<String>, forKey key: Key) throws {
		try encode(labels.sorted(), forKey: key)
	}

	/// Writes the labels widest tier first, each tier followed by its label, as a dictionary writes its pairs.
	mutating func encode(_ labelsByTier: [AccessLevel: String], forKey key: Key) throws {
		var container = nestedUnkeyedContainer(forKey: key)
		for (tier, label) in labelsByTier.sorted(by: { $0.key > $1.key }) {
			try container.encode(tier)
			try container.encode(label)
		}
	}
}

/// The signatures a module info file carries of the seams of one module, read only when a run reaches one of those seams:
/// a module's file carries those of every seam it declares, and a run reaches the seams of few of the modules it reads.
public struct StoredSeamSignatures: Sendable {
	/// - Parameter read: Returns the signatures, as `SafeDITool` decodes them from the module info file, with the names that
	///   the marker’s module hides marked.
	public init(read: @escaping @Sendable (NamesHiddenByModule?) throws -> [StoredSeamSignature]) {
		self.read = read
	}

	/// The signatures, each of one seam, decoded each time this is called.
	public let read: @Sendable (NamesHiddenByModule?) throws -> [StoredSeamSignature]
}

public struct StoredSeamSignature: Codable, Sendable {
	public init(seamType: TypeDescription, signature: SeamSignature?) {
		self.seamType = seamType
		self.signature = signature
	}

	/// The seam, as its module's run names it.
	public let seamType: TypeDescription
	/// The seam's signature, or `nil` for a seam whose generated signature equals its own initializer's (see
	/// `ScopeGenerator.SeamRoot`), which every tree builds with that initializer.
	public let signature: SeamSignature?
}

/// A 64-bit FNV-1a hash, which is the same on every platform and in every process, unlike `Hasher`, which Swift
/// seeds per process.
struct SeamSignatureHash {
	private(set) var value: UInt64 = 0xCBF29CE484222325

	mutating func combine(_ text: String) {
		for byte in text.utf8 {
			value ^= UInt64(byte)
			value = value &* 0x00000100000001B3
		}
		// A separator, so that `ab` then `c` differs from `a` then `bc`.
		value ^= 0xFF
		value = value &* 0x00000100000001B3
	}

	/// The hash as sixteen uppercase hexadecimal digits.
	var hexadecimal: String {
		let digits = String(value, radix: 16, uppercase: true)
		return String(repeating: "0", count: 16 - digits.count) + digits
	}
}

/// How a tree that reaches a seam calls it: the parameters of the tier it calls, the enum the call refers to, and
/// the comment the call carries saying what to do when it does not compile. A seam whose module SafeDI does not know
/// is built inline and gets no call.
public struct SeamCall: Sendable {
	/// The properties of the parameters a receiver in the seam's tree requires through an `onlyIfAvailable` alias
	/// (`SeamSignature.Parameter.requiredThroughAlias`), which the calling tree builds before the call where it builds
	/// them, as it would build them before the receiver's tree inline.
	public var requiredThroughAliasProperties: Set<Property> {
		Set(parameters.filter(\.requiredThroughAlias).map(\.property))
	}

	public init(
		parameters: [SeamSignature.Parameter],
		holes: [SeamSignature.Hole] = [],
		builders: [SeamSignature.Builder] = [],
		scopeEnums: [SeamSignature.ScopeEnum] = [],
		guardTypeName: String,
		comment: SeamCallComment,
		unreachableTierIsReported: Bool = false,
		omittedParameters: [SeamSignature.Parameter] = [],
		noTierParameters: [SeamSignature.Parameter] = [],
		typesDeclaredEscaping: Set<TypeDescription> = [],
		tier: AccessLevel = .internal,
		requirement: AccessRequirement = .internal,
		seamModuleName: String? = nil,
		callerModuleName: String? = nil,
		seamPackageName: String? = nil,
		callerPackageName: String? = nil,
	) {
		self.parameters = parameters
		calledBuilders = CalledBuilders(holes: holes, builders: builders, scopeEnums: scopeEnums)
		self.guardTypeName = guardTypeName
		self.comment = comment
		self.unreachableTierIsReported = unreachableTierIsReported
		self.omittedParameters = omittedParameters
		self.noTierParameters = noTierParameters
		self.typesDeclaredEscaping = typesDeclaredEscaping
		self.tier = tier
		self.requirement = requirement
		self.seamModuleName = seamModuleName
		self.callerModuleName = callerModuleName
		self.seamPackageName = seamPackageName
		self.callerPackageName = callerPackageName
	}

	/// The parameters of the tier the call passes, each at the access it was received at inside the seam, which a
	/// seam that reaches this one passes on at that access.
	public let parameters: [SeamSignature.Parameter]
	/// Every place the call's builders reach, in the order they reach them: every tier takes every builder.
	public var holes: [SeamSignature.Hole] {
		calledBuilders.holes
	}

	/// Why the call hands `nil` at a case that a type of the module would fill, by the case (`Hole.fillCaseKey`): the error it
	/// would be to fill it (`DependencyTreeGenerator.placesLeftNil(for:of:)`).
	var reasonsLeftNil = [String: String]()

	/// The names of the places at those cases, in the order of the places: one for each case, whose places one fill serves.
	func namesOfPlacesLeftNil() -> [String] {
		guard !reasonsLeftNil.isEmpty else { return [] }
		var casesNamed = Set<String>()
		return holes.compactMap { hole in
			reasonsLeftNil[hole.fillCaseKey] != nil && casesNamed.insert(hole.fillCaseKey).inserted ? "`\(hole.property.label)` of `\(hole.ownerType.asSource)`" : nil
		}
	}

	/// The hole types of the places at those cases.
	var holeTypesLeftNil: Set<SeamSignature.HoleType> {
		reasonsLeftNil.isEmpty ? [] : Set(holes.lazy.filter { reasonsLeftNil[$0.fillCaseKey] != nil }.map(\.holeType))
	}

	/// Whether the calling module leaves no place `nil` where filling it is an error, because a library type it declares or
	/// sees is of a module with a required place beneath a fulfiller’s own level
	/// (`SeamSignature.isOfModuleWithRequiredPlaceBeneathFulfillersLevel`).
	var leavesNoPlaceNil = false
	/// Whether the callers of the tree are asked for what the fills read whose place stays `nil`, too
	/// (`DependencyTreeGenerator.settleLoop(_:context:baseFrozenScopeMap:)`).
	var makesRefusedFills = false

	/// The `SeamSignature.guardTypeName` of the signature the call was generated from.
	public let guardTypeName: String
	/// The comment the call carries saying what to do when it does not compile.
	public let comment: SeamCallComment
	/// The parameters of the seam's signature the called tier does not take, which the call passes `nil` for: a caller
	/// whose tree holds a value for one is reported, since built inline the tree would hand the value on.
	public let omittedParameters: [SeamSignature.Parameter]
	/// The seam's parameters on no tier (`SeamSignature.noTierParameters`), which the call passes `nil` for too.
	public let noTierParameters: [SeamSignature.Parameter]
	/// `SeamSignature.typesDeclaredEscaping` of the seam called.
	public let typesDeclaredEscaping: Set<TypeDescription>
	/// The level of the tier called.
	public let tier: AccessLevel
	/// What the calling module needs of the seam's declarations.
	public let requirement: AccessRequirement
	/// The module that declares the seam, as far as SafeDI knows it.
	public let seamModuleName: String?
	/// The module that makes the call, as far as SafeDI knows it.
	public let callerModuleName: String?
	/// The package of the module that declares the seam, as SafeDI is told it.
	public let seamPackageName: String?
	/// The package of the module that makes the call, as SafeDI is told it.
	public let callerPackageName: String?
	/// Whether the caller's module reaches no tier of the call and the check of every construction is certain to
	/// report the declaration whose widening makes a tier reachable: the seam's type, or a type enclosing it, which
	/// every tier's access is capped at, fails the requirement the caller's module puts on it. A seam whose tree makes
	/// such a call takes the call's parameters as pass-throughs but reports no omission of its own for them: the
	/// report is the type's. `false` where the caller reaches a tier and where the caller runs no check: the omission is
	/// then reported as any other receive's is.
	public let unreachableTierIsReported: Bool

	/// The builders the call passes, built once with the call.
	let calledBuilders: CalledBuilders
}

/// The builders a call passes another module's seam or public mock: the builders, every enum they reach, and every place
/// they reach, in the order they reach them, which the calling module fills or passes up.
struct CalledBuilders: Sendable {
	init(
		holes: [SeamSignature.Hole],
		builders: [SeamSignature.Builder],
		scopeEnums: [SeamSignature.ScopeEnum],
	) {
		self.holes = holes
		self.builders = builders
		self.scopeEnums = scopeEnums
		holeTypes = holes.map(\.holeType)
		var holeBySite = [SeamSignature.Hole.Site: SeamSignature.Hole]()
		for hole in holes where holeBySite[hole.site] == nil {
			holeBySite[hole.site] = hole
		}
		self.holeBySite = holeBySite
		let enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		self.enumsByKey = enumsByKey
		innerScopeReaders = InnerScopeReaders(enumsByKey: enumsByKey, places: holes)
		// Only a place that leaves out a value bound outside a `@Sendable` function is asked about (`handsLabel(_:to:)`).
		labelsHandedToPlaces = holes.contains { $0.uncarriedDeclarationsOfEveryWay.contains(where: \.reason.isBoundOutsideSendableFunction) } ? SeamLabelsHandedToPlaces(from: builders.map(\.enumKey), enumsByKey: enumsByKey) : nil
		carrierValuesBySeam = SeamCarrierValues.bySeam(of: scopeEnums)
		let reach = SiteReach(holes: holes, scopeEnums: scopeEnums)
		self.reach = reach
		// The builders of each hole type, in builder order, so each hole asks only its own type's.
		var builderKeysByHoleType = [SeamSignature.HoleType: [SeamSignature.ScopeEnum.Key]]()
		for builder in builders {
			builderKeysByHoleType[builder.enumKey.holeType, default: []].append(builder.enumKey)
		}
		var builderKeyByReachedPlace = [ReachedPlace: SeamSignature.ScopeEnum.Key]()
		for (index, hole) in holes.enumerated() {
			let place = ReachedPlace(site: hole.site, holeType: hole.holeType)
			if builderKeyByReachedPlace[place] == nil, let key = builderKeysByHoleType[hole.holeType]?.first(where: { reach.reaches(holeAt: index, from: $0) }) {
				builderKeyByReachedPlace[place] = key
			}
		}
		self.builderKeyByReachedPlace = builderKeyByReachedPlace
		// Only a hole type with a plain and a `@Sendable` builder has a case that both lead to.
		var builderKeysByCase = [String: [SeamSignature.ScopeEnum.Key]]()
		for (index, hole) in holes.enumerated() {
			guard let keys = builderKeysByHoleType[hole.holeType], keys.count > 1 else { continue }
			let ways = [hole] + hole.waysFromOtherRoot
			for key in keys where builderKeysByCase[hole.fillCaseKey]?.contains(key) != true && reach.reaches(holeAt: index, from: key) {
				// The library’s plain and `@Sendable` root enums hold the same enums nested by type, so either reaches a place that
				// only the other’s builder leads to: the place says which one does. A place that a deeper library hands up says it of
				// that library’s builders, so its fill keeps the first builder alone.
				if ways.contains(where: { $0.scopeSeamType == key.seamType && SeamSignature.ScopeEnum.rootKey(of: $0).isSendable == key.isSendable }) {
					builderKeysByCase[hole.fillCaseKey, default: []].append(key)
				}
			}
		}
		self.builderKeysByCase = builderKeysByCase
	}

	let holes: [SeamSignature.Hole]
	/// Each hole's type, in hole order, spelled once when the builders are made so that a query for one builder's holes
	/// compares stored values (`holesOfItsHoleTypeReached(by:)`). One per hole, held as long as the builders.
	private let holeTypes: [SeamSignature.HoleType]
	let builders: [SeamSignature.Builder]
	let scopeEnums: [SeamSignature.ScopeEnum]

	/// Each enum by its key.
	let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
	/// What the levels of the inner seams among the enums hold for each place, read alike by every scope that makes the call:
	/// a number per inner enum and two sets of labels for each, held as long as the builders, or nothing where no route lacks a
	/// label another holds.
	let innerScopeReaders: InnerScopeReaders
	/// How each seam's carriers among the enums hand a level's values (`SeamCarrierValues`), by seam; a seam none of whose
	/// levels is cut into runs has no entry.
	let carrierValuesBySeam: [TypeDescription: SeamCarrierValues]

	/// What the levels hand the places, where one of them leaves out a value bound outside a `@Sendable` function.
	private let labelsHandedToPlaces: SeamLabelsHandedToPlaces?

	/// Whether the levels on every way to `hole` hand its place a value of `label`. Asked only of a hole that leaves out a value
	/// bound outside a `@Sendable` function.
	func handsLabel(_ label: String, to hole: SeamSignature.Hole) -> Bool {
		guard let labelsHandedToPlaces, let enumPlace = hole.enumPlace else { return false }
		return labelsHandedToPlaces.labels(ofPlaceFor: hole.sitePath.last, in: enumPlace.levelKey).contains(label)
	}

	/// Of each enum that some level leads to, the values that the levels above it bind themselves on some way: of each label those of
	/// the first two types found to declare it, which tell whether one type alone does. A caller’s own value isn’t among them, nor is
	/// one that a library type on the way only receives, which its caller hands it or leaves `nil`. An enum is read again only where a
	/// further way to it brings one that it had not.
	func fieldsBoundAboveLevels() -> [SeamSignature.ScopeEnum.Key: [SeamSignature.Hole.Field]] {
		var fieldsByKey = [SeamSignature.ScopeEnum.Key: [SeamSignature.Hole.Field]]()
		var declaringTypesByKey = [SeamSignature.ScopeEnum.Key: [String: [TypeDescription]]]()
		var toVisit = scopeEnums.map { (key: $0.key, fields: [SeamSignature.Hole.Field](), isStart: true) }
		var next = 0
		while next < toVisit.count {
			let (key, fieldsAdded, isStart) = toVisit[next]
			next += 1
			for enumCase in enumsByKey[key]?.cases ?? [] {
				let keyBeneath: SeamSignature.ScopeEnum.Key? = switch enumCase.kind {
				case .place: nil
				case let .nested(key, _, _), let .inner(key, _, _), let .fill(_, _, key, _, _): key
				}
				guard let keyBeneath else { continue }
				let fields = GenerationWork.taking(fieldsAdded + (isStart ? (enumCase.values?.fields ?? []).filter { !$0.isSeamParameter && $0.seamParameterOrigin == nil && !$0.isDeferredParameter && !$0.isBoundByPublicMockRoot } : []), by: .listingLabelsOutOfReach)
				let fieldsBeneath = fields.filter { field in
					let declaringTypes = declaringTypesByKey[keyBeneath]?[field.property.label] ?? []
					guard declaringTypes.count < 2, !declaringTypes.contains(field.declaringType) else { return false }
					declaringTypesByKey[keyBeneath, default: [:]][field.property.label] = declaringTypes + [field.declaringType]
					return true
				}
				if !fieldsBeneath.isEmpty {
					fieldsByKey[keyBeneath, default: []] += fieldsBeneath
					toVisit.append((keyBeneath, fieldsBeneath, false))
				}
			}
		}
		return fieldsByKey
	}

	/// How a member of `scopeEnum`, a carrier's, takes `fields`, its case's values, or `nil` where it takes them positionally.
	func carrierUse(ofEnum scopeEnum: SeamSignature.ScopeEnum, fields: [SeamSignature.Hole.Field]) -> SeamCarrierValues.Use? {
		guard !fields.isEmpty, let values = carrierValuesBySeam[scopeEnum.key.seamType] else { return nil }
		return values.use(ofEnum: scopeEnum.type, fields: fields)
	}

	/// The enum key of the first builder of `hole`'s hole type, in builder order, whose enum reaches `hole`'s site, or `nil`
	/// where none does: found once for the call, never once for each fill that asks.
	func keyOfFirstBuilderReaching(_ hole: SeamSignature.Hole) -> SeamSignature.ScopeEnum.Key? {
		builderKeyByReachedPlace[ReachedPlace(site: hole.site, holeType: hole.holeType)]
	}

	/// The enum keys of the builders of `hole`'s hole type that lead to a place of its case, the first of `hole`'s own first
	/// (`keyOfFirstBuilderReaching(_:)`): the plain and the `@Sendable` one, where the called library builds the type that
	/// declares the place both inside and outside a `@Sendable` function.
	func keysOfBuildersReaching(caseOf hole: SeamSignature.Hole) -> [SeamSignature.ScopeEnum.Key] {
		let first = keyOfFirstBuilderReaching(hole).map { [$0] } ?? []
		guard let keys = builderKeysByCase[hole.fillCaseKey] else { return first }
		return first + keys.filter { !first.contains($0) }
	}

	/// The enum keys of the builders that lead to a place of each case (`SeamSignature.Hole.fillCaseKey`), in builder order, of
	/// the hole types with more than one builder: one look at each builder of a place's hole type, of which there are two.
	private let builderKeysByCase: [String: [SeamSignature.ScopeEnum.Key]]

	/// A site a builder of a hole type reaches.
	private struct ReachedPlace: Hashable {
		let site: SeamSignature.Hole.Site
		let holeType: SeamSignature.HoleType
	}

	/// Each site and hole type, the enum key of the first builder of the hole type, in builder order, whose enum reaches it.
	private let builderKeyByReachedPlace: [ReachedPlace: SeamSignature.ScopeEnum.Key]

	/// The holes of `builder`'s hole type whose sites its enum reaches (`SeamSignature.ScopeEnum.sitesReached(from:in:)` over
	/// `enumsByKey`), in hole order: a bit test per hole, never a walk.
	func holesOfItsHoleTypeReached(by builder: SeamSignature.Builder) -> [SeamSignature.Hole] {
		let holeType = builder.enumKey.holeType
		return holes.indices.compactMap { index in
			holeTypes[index] == holeType && reach.reaches(holeAt: index, from: builder.enumKey) ? holes[index] : nil
		}
	}

	/// Whether the enum of `key` reaches a site of `sites`, of those on the routes of the root enum of `rootKey` where one
	/// is given (`isSite(_:onRoutesOf:)`).
	func reaches(anyOf sites: SiteNumbers, from key: SeamSignature.ScopeEnum.Key, onRoutesOf rootKey: SeamSignature.ScopeEnum.Key?) -> Bool {
		reach.reaches(anyOf: sites.bits, from: key, onRoutesOf: rootKey)
	}

	/// Whether every site the enum of `key` reaches is one of `sites`, of those on the routes of the root enum of `rootKey`
	/// where one is given (`isSite(_:onRoutesOf:)`).
	func reachesOnly(_ sites: SiteNumbers, from key: SeamSignature.ScopeEnum.Key, onRoutesOf rootKey: SeamSignature.ScopeEnum.Key?) -> Bool {
		reach.reachesOnly(sites.bits, from: key, onRoutesOf: rootKey)
	}

	/// Whether every site `builder`'s routes reach is one of `sites`: of the sites its enum reaches, a place of the called
	/// seam's own inside a `@Sendable` function only where the builder is the `@Sendable` one, and every other place of its
	/// own only where it is not (`SeamSignature.Hole.EnumPlace.isBuiltBySendableBuilder`). The plain and the `@Sendable` root
	/// enum of a hole type hold the same enums nested by type, so each reaches the other's places through them, which no
	/// value of it leads to. A place the seam passes up from a seam it calls is in that seam's enums, which either root may
	/// hold.
	func routesReachOnly(_ sites: SiteNumbers, by builder: SeamSignature.Builder) -> Bool {
		reachesOnly(sites, from: builder.enumKey, onRoutesOf: builder.enumKey)
	}

	/// Whether every site `builder`'s routes reach, but for those of `sites`, is one the other family's builder of its seam
	/// builds too: a place in a loop with a plain and a `@Sendable` way back.
	func routesReachOnlySitesOfBothFamilies(besides sites: SiteNumbers, by builder: SeamSignature.Builder) -> Bool {
		reach.reachesOnlySitesOfBothFamilies(besides: sites.bits, from: builder.enumKey)
	}

	/// `sites` as numbers of the call's sites, for asking what an enum reaches of them: built once for each set that is
	/// asked about, never once for each enum asked. A site no hole or enum of the call holds has no number, and no enum of
	/// the call reaches it.
	func siteNumbers(of sites: Set<SeamSignature.Hole.Site>) -> SiteNumbers {
		var bits = SiteBits(count: reach.siteCount)
		for site in sites {
			if let number = reach.number(of: site) {
				bits.insert(number)
			}
		}
		return SiteNumbers(bits: bits)
	}

	/// A set of a call's sites, by their numbers (`siteNumbers(of:)`).
	struct SiteNumbers {
		fileprivate let bits: SiteBits
	}

	/// A set of a call's site numbers, one bit per site, so that what an enum reaches costs a bit per site the call has,
	/// and asking whether it reaches any or only sites of a set is a pass over words.
	fileprivate struct SiteBits: Sendable {
		init(count: Int) {
			words = [UInt64](repeating: 0, count: (count + 63) / 64)
		}

		fileprivate private(set) var words: [UInt64]

		mutating func insert(_ number: Int) {
			words[number / 64] |= 1 << UInt64(number % 64)
		}

		/// Adds the numbers of `other`, a set over as many numbers as this one.
		mutating func formUnion(_ other: SiteBits) {
			for (index, word) in other.words.enumerated() {
				words[index] |= word
			}
		}

		/// The numbers of this set that `other`, a set of the same call's sites, doesn't hold.
		func subtracting(_ other: SiteBits) -> SiteBits {
			var difference = self
			for index in words.indices {
				difference.words[index] &= ~other.words[index]
			}
			return difference
		}

		func contains(_ number: Int) -> Bool {
			words[number / 64] & (1 << UInt64(number % 64)) != 0
		}
	}

	/// What each enum of the call reaches, found once for the call, which every construction of a place that makes it
	/// shares, never once for each dispatcher, builder argument or route that asks. Sites are numbered, so that what an enum
	/// reaches is a set of bits rather than a set of sites, whose paths each insertion would hash. It is held for as long as
	/// the call's leaf scope lives, which is the whole run: a number per site, and a bit per site for each enum and for
	/// each seam and family whose builder builds places, so a call with `E` enums, `H` holes, `S` sites and `F` such seams
	/// and families holds `S + H` numbers and `(E + 2F) × S` bits.
	private let reach: SiteReach

	/// The sites a call's enums reach, numbered.
	private struct SiteReach: Sendable {
		init(
			holes: [SeamSignature.Hole],
			scopeEnums: [SeamSignature.ScopeEnum],
		) {
			// Each site once, in the order the holes and then the enums' places name them.
			var numberBySite = [SeamSignature.Hole.Site: Int]()
			var sites = [SeamSignature.Hole.Site]()
			func number(of site: SeamSignature.Hole.Site) -> Int {
				if let number = numberBySite[site] {
					return number
				} else {
					numberBySite[site] = sites.count
					sites.append(site)
					return sites.count - 1
				}
			}
			siteNumberByHoleIndex = holes.map { number(of: $0.site) }
			// Each enum numbered too, the first of each key, as `enumsByKey` keeps it, so the walk below hashes no key.
			var enumNumberByKey = [SeamSignature.ScopeEnum.Key: Int]()
			var firstEnums = [SeamSignature.ScopeEnum]()
			for scopeEnum in scopeEnums where enumNumberByKey[scopeEnum.key] == nil {
				enumNumberByKey[scopeEnum.key] = firstEnums.count
				firstEnums.append(scopeEnum)
			}
			var ownSiteNumbers = [[Int]]()
			var heldEnumNumbers = [[Int]]()
			for scopeEnum in firstEnums {
				var ownNumbers = [Int]()
				var heldNumbers = [Int]()
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case let .place(placeSites):
						ownNumbers += placeSites.map(number(of:))
					case let .nested(innerKey, _, _),
					     let .inner(innerKey, _, _),
					     let .fill(_, _, innerKey, _, _):
						// A key of no enum of the call reaches nothing.
						if let heldNumber = enumNumberByKey[innerKey] {
							heldNumbers.append(heldNumber)
						}
					}
				}
				ownSiteNumbers.append(ownNumbers)
				heldEnumNumbers.append(heldNumbers)
			}
			self.numberBySite = numberBySite
			siteCount = sites.count
			// Each enum's sites, as `SeamSignature.ScopeEnum.sitesReached(from:in:)` finds them. Enums that hold one another in a
			// loop reach the same sites, and a loop is numbered after every loop it holds an enum of, so one pass in that order
			// unites what is already found and walks down from no enum again. A union takes one word for every 64 sites, as each
			// set of bits does.
			let loopByEnum = ScopeGenerator.stronglyConnectedComponents(of: heldEnumNumbers.map(Set.init))
			var enumsByLoop = [[Int]](repeating: [], count: (loopByEnum.max() ?? -1) + 1)
			for (number, loop) in loopByEnum.enumerated() {
				enumsByLoop[loop].append(number)
			}
			var reachedBitsByLoop = [SiteBits]()
			reachedBitsByLoop.reserveCapacity(enumsByLoop.count)
			var steps = 0
			for (loop, enums) in enumsByLoop.enumerated() {
				var reachedBits = SiteBits(count: sites.count)
				for enumNumber in enums {
					steps += 1 + ownSiteNumbers[enumNumber].count + heldEnumNumbers[enumNumber].count
					for siteNumber in ownSiteNumbers[enumNumber] {
						reachedBits.insert(siteNumber)
					}
					for held in heldEnumNumbers[enumNumber] where loopByEnum[held] != loop {
						reachedBits.formUnion(reachedBitsByLoop[loopByEnum[held]])
					}
				}
				reachedBitsByLoop.append(reachedBits)
			}
			var reachedBitsByKey = [SeamSignature.ScopeEnum.Key: SiteBits]()
			for (number, scopeEnum) in firstEnums.enumerated() {
				reachedBitsByKey[scopeEnum.key] = reachedBitsByLoop[loopByEnum[number]]
			}
			GenerationWork.record(steps, by: .findingPlacesOfCalledLevels)
			self.reachedBitsByKey = reachedBitsByKey
			let noSites = SiteBits(count: sites.count)
			self.noSites = noSites
			// The sites a root enum's routes leave out (`CalledBuilders.isSite(_:onRoutesOf:)`): each place of a seam's own that
			// only the other family's builder builds. A loop with a plain and a `@Sendable` way back holds a hole of each family
			// at one site, and each family's routes reach that site. Keyed by the seam and the family that builds the place, so
			// the root key of any builder finds exactly its own, and a seam with no place of a family leaves out nothing.
			var builtBitsBySeamFamily = [SeamFamily: SiteBits]()
			for (index, hole) in holes.enumerated() {
				if let enumPlace = hole.enumPlace {
					builtBitsBySeamFamily[SeamFamily(seamType: hole.scopeSeamType, isBuiltBySendableBuilder: enumPlace.isBuiltBySendableBuilder), default: SiteBits(count: sites.count)].insert(siteNumberByHoleIndex[index])
				}
			}
			var offRoutesBitsBySeamFamily = [SeamFamily: SiteBits](minimumCapacity: builtBitsBySeamFamily.count)
			for (family, builtBits) in builtBitsBySeamFamily {
				offRoutesBitsBySeamFamily[family] = builtBits.subtracting(builtBitsBySeamFamily[family.other] ?? noSites)
			}
			self.offRoutesBitsBySeamFamily = offRoutesBitsBySeamFamily
			self.builtBitsBySeamFamily = builtBitsBySeamFamily
		}

		let siteCount: Int

		func number(of site: SeamSignature.Hole.Site) -> Int? {
			numberBySite[site]
		}

		/// Whether the enum of `key` reaches the site of the call's hole at `index`.
		func reaches(holeAt index: Int, from key: SeamSignature.ScopeEnum.Key) -> Bool {
			reachedBits(from: key).contains(siteNumberByHoleIndex[index])
		}

		/// Whether the enum of `key` reaches a site of `sites`, of those on the routes of `rootKey`'s root enum where given.
		func reaches(anyOf sites: SiteBits, from key: SeamSignature.ScopeEnum.Key, onRoutesOf rootKey: SeamSignature.ScopeEnum.Key?) -> Bool {
			let reachedBits = reachedBits(from: key)
			let offRoutesBits = offRoutesBits(of: rootKey)
			return reachedBits.words.indices.contains { reachedBits.words[$0] & ~offRoutesBits.words[$0] & sites.words[$0] != 0 }
		}

		/// Whether every site the enum of `key` reaches is one of `sites`, of those on the routes of `rootKey`'s root enum
		/// where given.
		func reachesOnly(_ sites: SiteBits, from key: SeamSignature.ScopeEnum.Key, onRoutesOf rootKey: SeamSignature.ScopeEnum.Key?) -> Bool {
			let reachedBits = reachedBits(from: key)
			let offRoutesBits = offRoutesBits(of: rootKey)
			return !reachedBits.words.indices.contains { reachedBits.words[$0] & ~offRoutesBits.words[$0] & ~sites.words[$0] != 0 }
		}

		/// Whether each site the routes of `rootKey`'s root enum reach is one of `sites` or one both families' builders build.
		func reachesOnlySitesOfBothFamilies(besides sites: SiteBits, from rootKey: SeamSignature.ScopeEnum.Key) -> Bool {
			let otherFamily = SeamFamily(seamType: rootKey.seamType, isBuiltBySendableBuilder: !rootKey.isSendable)
			let reachedBits = reachedBits(from: rootKey)
			let builtByOtherFamilyBits = builtBitsBySeamFamily[otherFamily] ?? noSites
			return !reachedBits.words.indices.contains { reachedBits.words[$0] & ~builtByOtherFamilyBits.words[$0] & ~sites.words[$0] != 0 }
		}

		/// Whether a route from the root enum of `rootKey` reaches `site`: a site no hole or enum of the call holds is left out
		/// by none.
		func isSite(_ site: SeamSignature.Hole.Site, onRoutesOf rootKey: SeamSignature.ScopeEnum.Key) -> Bool {
			numberBySite[site].map { !offRoutesBits(of: rootKey).contains($0) } ?? true
		}

		/// The sites the enum of `key` reaches: none for a key of no enum of the call, as
		/// `SeamSignature.ScopeEnum.sitesReached(from:in:)` finds none, so every question about it is answered as about an
		/// enum that reaches nothing.
		private func reachedBits(from key: SeamSignature.ScopeEnum.Key) -> SiteBits {
			reachedBitsByKey[key, default: noSites]
		}

		/// The sites the routes of `rootKey`'s root enum leave out: the places of its seam's own that the other family's
		/// builder builds, none where its seam has no such place, and none where no root key is given.
		private func offRoutesBits(of rootKey: SeamSignature.ScopeEnum.Key?) -> SiteBits {
			guard let rootKey else { return noSites }
			return offRoutesBitsBySeamFamily[SeamFamily(seamType: rootKey.seamType, isBuiltBySendableBuilder: !rootKey.isSendable), default: noSites]
		}

		/// A seam and a family of its builders, plain or `@Sendable`.
		private struct SeamFamily: Hashable {
			let seamType: TypeDescription
			let isBuiltBySendableBuilder: Bool

			/// The seam's other family.
			var other: SeamFamily {
				SeamFamily(seamType: seamType, isBuiltBySendableBuilder: !isBuiltBySendableBuilder)
			}
		}

		private let numberBySite: [SeamSignature.Hole.Site: Int]
		/// The number of each hole's site, by the hole's index in the call's holes.
		private let siteNumberByHoleIndex: [Int]
		private let reachedBitsByKey: [SeamSignature.ScopeEnum.Key: SiteBits]
		/// No site, as many words as any set of the call's sites.
		private let noSites: SiteBits
		/// The sites of a seam's own that each family's builder builds: a site in both stands in a loop with a plain and a
		/// `@Sendable` way back.
		private let builtBitsBySeamFamily: [SeamFamily: SiteBits]
		/// The sites of a seam's own that each family's builder alone builds.
		private let offRoutesBitsBySeamFamily: [SeamFamily: SiteBits]
	}

	/// Each hole by its site, the first of `holes` at a site: found once for the call, never once for each builder whose
	/// routes are asked for, which grew a call's construction with the square of its hole types.
	let holeBySite: [SeamSignature.Hole.Site: SeamSignature.Hole]

	/// Whether a route from the root enum of `rootKey` reaches `site` (see `routesReachOnly(_:by:)`).
	func isSite(_ site: SeamSignature.Hole.Site, onRoutesOf rootKey: SeamSignature.ScopeEnum.Key) -> Bool {
		reach.isSite(site, onRoutesOf: rootKey)
	}
}

/// What a run of `generate` tells the dependency tree generator about the seams among the declarations it reads.
public struct SeamResolution: Sendable {
	/// A seam declared in another module, which that module's run of `generate` generated the initializer of.
	public struct ForeignSeam: Sendable {
		public init(declaringModule: ModuleIdentity, visibleDeclarations: @escaping @Sendable () throws -> VisibleDeclarations, callComment: SeamCallComment, declaringModuleMockCondition: MockCondition? = nil, storedSignatures: StoredSeamSignatures? = nil, storedBodySteps: (@Sendable () throws -> StoredBodySteps)? = nil) {
			self.storedBodySteps = storedBodySteps
			self.declaringModule = declaringModule
			self.visibleDeclarations = visibleDeclarations
			self.callComment = callComment
			self.declaringModuleMockCondition = declaringModuleMockCondition
			self.storedSignatures = storedSignatures
		}

		/// The module that declares the seam, whose name is known: a seam whose module is unknown is built inline.
		public let declaringModule: ModuleIdentity
		/// Resolves the declarations the seam's module can see, as `generate` resolves them, from which the seam's
		/// signature is computed exactly as that module computed it: called only for a module whose seams a tree
		/// reaches and that carries no signatures of them, once per module, since the seams of one module share them.
		public let visibleDeclarations: @Sendable () throws -> VisibleDeclarations
		/// See `SeamCall.comment`.
		public let callComment: SeamCallComment
		/// The mock condition of the seam's module, when this run read that module's files under its own mock condition,
		/// as it does under the SwiftPM plugin's target graph: `visibleDeclarations` then holds the module's mock-only
		/// declarations as this run's condition selects them, which is how the module reads them only when the two
		/// conditions are spelled the same. `nil` when this run read the module's module info, which holds its
		/// declarations as the module read them.
		public let declaringModuleMockCondition: MockCondition?
		/// The signatures of the seams of the seam's module as that module's run computed them, among which the module
		/// info this run read them from carries this seam's; `nil` when it carries none of this seam, and when this run
		/// read the module's files, under the SwiftPM plugin's target graph. Every seam of one module holds the same.
		public let storedSignatures: StoredSeamSignatures?
		/// Reads what the bodies of the library types of the seam's module do, as that module's run stored it; `nil` where this run read
		/// the module's files, and where it read of the module only what another module's view copies, which leaves it out.
		public let storedBodySteps: (@Sendable () throws -> StoredBodySteps)?
	}

	/// Whether a foreign seam carries the signature its module's run stored.
	public var readsStoredSignature: Bool {
		foreignSeams.values.contains { $0.storedSignatures != nil }
			|| foreignPublicMocks.values.contains { $0.storedPlans != nil }
			|| (foreignDeclarationsSeenByModule ?? [:]).values.contains { declarations in
				declarations.seams.values.contains { $0.storedSignatures != nil } || declarations.publicMocks.values.contains { $0.storedPlans != nil }
			}
	}

	/// The declarations a module sees.
	public struct VisibleDeclarations: Sendable {
		public init(instantiables: [TypeDescription: Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], typesOfSeveralDeclarations: Set<TypeDescription> = []) {
			self.instantiables = instantiables
			self.plainTypeDeclarations = plainTypeDeclarations
			self.typesOfSeveralDeclarations = typesOfSeveralDeclarations
		}

		/// The declarations, resolved as `generate` resolves them.
		public let instantiables: [TypeDescription: Instantiable]
		/// The plain type declarations of the modules whose declarations `instantiables` holds, which prove the access
		/// of the types a seam's parameters name as they prove it in the seam's module.
		public let plainTypeDeclarations: [PlainTypeDeclaration]
		/// The types that several declarations fulfill, which `instantiables` lacks: only among modules that no run lists together
		/// (`ModulesNotListed`).
		public let typesOfSeveralDeclarations: Set<TypeDescription>
	}

	/// The declarations of every module beneath the run's own, for a run whose list leaves some of them out: Bazel lists the modules that a
	/// target depends on directly, and hands the run what the others declare without listing them.
	public struct ModulesNotListed: Sendable {
		public init(declarations: @escaping @Sendable () -> VisibleDeclarations, requireEveryDeclaration: @escaping @Sendable () throws -> Void, moduleNamesToList: [String]) {
			self.declarations = declarations
			self.moduleNamesToList = moduleNamesToList
			self.requireEveryDeclaration = requireEveryDeclaration
		}

		/// Resolves what this run would read if its list named every module beneath its own.
		let declarations: @Sendable () -> VisibleDeclarations
		/// Throws where this run read only what other modules can name of a module, so that `generate` runs again and reads the module's whole file.
		let requireEveryDeclaration: @Sendable () throws -> Void
		/// The modules that the list lacks and that declare a type, in order, where a module with a root has to list every module beneath it. Empty
		/// where the run is told of each one's file, as under Bazel, since it reads those that its trees need.
		let moduleNamesToList: [String]
	}

	/// A type another module declares with `generateMock: .public`, whose `mock()` that module's run of `generate`
	/// generated, and which a mock tree of this module calls where it cannot build the type's tree itself.
	public struct ForeignPublicMock: Sendable {
		public init(declaringModule: ModuleIdentity, visibleDeclarations: @escaping @Sendable () throws -> VisibleDeclarations, callComment: SeamCallComment, declaringModuleMockCondition: MockCondition, storedPlans: StoredPublicMockPlans? = nil) {
			self.declaringModule = declaringModule
			self.visibleDeclarations = {
				GenerationWork.record(1, by: .resolvingWhatAPublicMocksModuleSees)
				return try visibleDeclarations()
			}
			self.callComment = callComment
			self.declaringModuleMockCondition = declaringModuleMockCondition
			self.storedPlans = storedPlans
		}

		/// The module that declares the type, whose name is known: a type whose module is unknown is built inline.
		public let declaringModule: ModuleIdentity
		/// Resolves the declarations the declaring module can see, as `generate` resolves them, from which the public
		/// mock's signature is computed exactly as that module computed it: called only for a module whose public mock a
		/// plan needs.
		public let visibleDeclarations: @Sendable () throws -> VisibleDeclarations
		/// See `SeamCall.comment`.
		public let callComment: SeamCallComment
		/// The condition the declaring module generates its mocks under: its configuration's, `DEBUG` without one, read
		/// from its module info or, under the target graph, from the configuration in a file the graph attributes to it.
		public let declaringModuleMockCondition: MockCondition
		/// The plans of the public mocks of the type's module as that module's run computed them, among which the module
		/// info this run read them from carries this type's; `nil` when it carries none of this type, and when this run
		/// read the module's files, under the SwiftPM plugin's target graph. Every public mock of one module holds the
		/// same.
		public let storedPlans: StoredPublicMockPlans?
	}

	public init(currentModule: ModuleIdentity, currentModuleMockCondition: MockCondition = MockCondition("DEBUG"), generatedSeams: Set<TypeDescription>, foreignSeams: [TypeDescription: ForeignSeam], foreignPublicMocks: [TypeDescription: ForeignPublicMock] = [:], foreignDeclarationsSeenByModule: [String: ForeignDeclarations]? = nil, moduleNamesSeenByModule: (@Sendable (_ moduleName: String) -> Set<String>)? = nil, moduleNamesBeneath: @escaping @Sendable (_ moduleName: String) -> Set<String> = { [$0] }, callersComputeFromTargetGraph: Bool = false, callersVisibleInstantiables: [TypeDescription: Instantiable]? = nil, callersVisiblePlainTypeDeclarations: [PlainTypeDeclaration] = [], carriesUnreadTypeComment: Bool = false, generatesPlainDependencyTreeInitializers: Bool = false, modulesNotListed: ModulesNotListed? = nil) {
		self.modulesNotListed = modulesNotListed
		self.carriesUnreadTypeComment = carriesUnreadTypeComment
		self.generatesPlainDependencyTreeInitializers = generatesPlainDependencyTreeInitializers
		self.foreignDeclarationsSeenByModule = foreignDeclarationsSeenByModule
		self.moduleNamesSeenByModule = moduleNamesSeenByModule
		self.moduleNamesBeneath = moduleNamesBeneath
		self.currentModule = currentModule
		self.currentModuleMockCondition = currentModuleMockCondition
		self.generatedSeams = generatedSeams
		self.foreignSeams = foreignSeams
		self.foreignPublicMocks = foreignPublicMocks
		foreignDeclarationsByModuleName = moduleNamesSeenByModule == nil ? [:] : Self.declarationsByModuleName(seams: foreignSeams, publicMocks: foreignPublicMocks)
		self.callersComputeFromTargetGraph = callersComputeFromTargetGraph
		self.callersVisibleInstantiables = callersVisibleInstantiables
		self.callersVisiblePlainTypeDeclarations = callersVisiblePlainTypeDeclarations
	}

	/// No seam is treated as one: every type is built inline, as before seams existed.
	public static let none = SeamResolution(currentModule: ModuleIdentity(moduleName: nil, packageName: nil), generatedSeams: [], foreignSeams: [:])

	/// The module `generate` generates code for, as far as it is known, which decides which tier of a foreign seam's
	/// generated initializer its trees call.
	public let currentModule: ModuleIdentity
	/// The mock condition of the module `generate` generates code for, under which it read every file it parsed.
	public let currentModuleMockCondition: MockCondition
	/// The concrete types of the seams the module's own files declare, whose initializers this run generates.
	public let generatedSeams: Set<TypeDescription>
	/// The seams other modules declare, by concrete type: under a build system that runs `generate` once per module,
	/// those of the modules whose `.safedi` this run was given, never those it reads only in their views, which
	/// `foreignDeclarationsSeenByModule` holds; under the plugin's target graph, those of every module the graph lists. A
	/// seam declared with `generateDependencyTree: true` that is in neither set – one whose module SafeDI does not know:
	/// declared in a directory a `#SafeDIConfiguration` adds, or in a file no target of the plugin's graph lists – has
	/// no set of declarations its signature could be computed from, so every tree builds it inline, as any other type.
	public private(set) var foreignSeams: [TypeDescription: ForeignSeam]
	/// The seams of other modules that this module’s trees build inline though their modules are known (`buildingInline(_:)`).
	private(set) var seamsBuiltInline = Set<TypeDescription>()
	/// The `generateMock: .public` types other modules declare, by concrete type, read from the same modules as
	/// `foreignSeams`. One whose module SafeDI does not know is in neither this map nor the module's own files, and
	/// every mock tree builds it inline, as any other type.
	public let foreignPublicMocks: [TypeDescription: ForeignPublicMock]
	/// Under a build system that runs `generate` once per module, the seams and public mocks each module whose
	/// signatures a nested computation computes sees among the modules it depends on, by that module's name, read from
	/// the views the `.safedi` files carry; `nil` under the plugin's target graph, where `foreignSeams` and
	/// `foreignPublicMocks` hold every module's. A seam or public mock only a view holds is never in the global maps,
	/// which this module's own trees read by type: a type of this module's that shares its name is never taken for it.
	public let foreignDeclarationsSeenByModule: [String: ForeignDeclarations]?
	/// Under the plugin's target graph, the names of the modules whose declarations a module sees, itself included; `nil`
	/// under a build system that runs `generate` once per module, whose views hold what each module sees. The global maps
	/// hold the seams and public mocks of every module the graph lists, by type, so a module's own `internal` type would be
	/// taken for the seam of its name that a module it doesn't depend on declares.
	public let moduleNamesSeenByModule: (@Sendable (_ moduleName: String) -> Set<String>)?
	/// The names of the modules that a module depends on, directly or not, itself included, under every build system: only an error asks,
	/// which names a type to move to another module.
	public let moduleNamesBeneath: @Sendable (_ moduleName: String) -> Set<String>

	/// The declarations of the modules that this run's list leaves out, with those that it names; `nil` where the list names every module.
	public let modulesNotListed: ModulesNotListed?

	/// Where `moduleNamesSeenByModule` is set, the seams and public mocks of the global maps by the module that declares them, so
	/// that listing what one module sees doesn’t read those of every other. A type has one entry in each global map, so no two
	/// modules here hold the same type.
	private let foreignDeclarationsByModuleName: [String: ForeignDeclarations]

	private static func declarationsByModuleName(seams: [TypeDescription: ForeignSeam], publicMocks: [TypeDescription: ForeignPublicMock]) -> [String: ForeignDeclarations] {
		var declarations = [String: ForeignDeclarations]()
		for (type, seam) in seams {
			if let moduleName = seam.declaringModule.moduleName {
				declarations[moduleName, default: ForeignDeclarations(seams: [:], publicMocks: [:])].seams[type] = seam
			}
		}
		for (type, publicMock) in publicMocks {
			if let moduleName = publicMock.declaringModule.moduleName {
				declarations[moduleName, default: ForeignDeclarations(seams: [:], publicMocks: [:])].publicMocks[type] = publicMock
			}
		}
		return declarations
	}

	/// The seams and public mocks a module sees among the modules it depends on, by concrete type.
	public struct ForeignDeclarations: Sendable {
		public init(seams: [TypeDescription: ForeignSeam], publicMocks: [TypeDescription: ForeignPublicMock]) {
			self.seams = seams
			self.publicMocks = publicMocks
		}

		public fileprivate(set) var seams: [TypeDescription: ForeignSeam]
		public fileprivate(set) var publicMocks: [TypeDescription: ForeignPublicMock]
	}

	/// Whether the run of the module named `moduleName` saw `type`, which the module named `declaringModuleName` declares.
	/// `moduleNamesSeen` keeps the names of the modules that each module asked about sees: those of a walk of the target graph,
	/// or, where each module is run by itself, those whose public mocks and seams its view holds.
	func declaration(of type: TypeDescription, inModuleNamed declaringModuleName: String, isSeenByModuleNamed moduleName: String, keeping moduleNamesSeen: inout [String: Set<String>]) -> Bool {
		if moduleName == declaringModuleName || foreignDeclarationsSeenByModule?[moduleName]?.publicMocks[type] != nil {
			return true
		} else if let namesSeen = moduleNamesSeen[moduleName] {
			return namesSeen.contains(declaringModuleName)
		} else {
			let namesSeen = if let foreignDeclarationsSeenByModule {
				Set((foreignDeclarationsSeenByModule[moduleName]?.publicMocks ?? [:]).values.compactMap(\.declaringModule.moduleName) + (foreignDeclarationsSeenByModule[moduleName]?.seams ?? [:]).values.compactMap(\.declaringModule.moduleName))
			} else {
				moduleNamesSeenByModule?(moduleName) ?? []
			}
			moduleNamesSeen[moduleName] = GenerationWork.taking(namesSeen, by: .findingPublicMocksCalled)
			return namesSeen.contains(declaringModuleName)
		}
	}

	/// The seams and public mocks a nested computation of the signatures of `moduleName`'s seams and public mocks reads,
	/// which are those that module's own run read: from the views under a build system that runs `generate` once per
	/// module, and under the target graph from the global maps, of the modules it depends on alone.
	public func foreignDeclarations(seenByModuleNamed moduleName: String) -> ForeignDeclarations {
		if let foreignDeclarationsSeenByModule {
			foreignDeclarationsSeenByModule[moduleName] ?? ForeignDeclarations(seams: [:], publicMocks: [:])
		} else if let moduleNamesSeen = moduleNamesSeenByModule?(moduleName) {
			moduleNamesSeen.reduce(into: ForeignDeclarations(seams: [:], publicMocks: [:])) { seen, moduleName in
				if let declared = foreignDeclarationsByModuleName[moduleName] {
					GenerationWork.record(declared.seams.count + declared.publicMocks.count, by: .listingLibraryTypesAModuleSees)
					seen.seams.merge(declared.seams) { first, _ in first }
					seen.publicMocks.merge(declared.publicMocks) { first, _ in first }
				}
			}
		} else {
			ForeignDeclarations(seams: foreignSeams, publicMocks: foreignPublicMocks)
		}
	}

	/// This resolution as a nested computation of the signatures of `moduleName`'s seams reads it: with the seams and
	/// public mocks that module's own run read in place of this module's.
	public func resolution(seenByModuleNamed moduleName: String) -> SeamResolution {
		let foreignDeclarations = foreignDeclarations(seenByModuleNamed: moduleName)
		return SeamResolution(
			currentModule: currentModule,
			currentModuleMockCondition: currentModuleMockCondition,
			generatedSeams: generatedSeams,
			foreignSeams: foreignDeclarations.seams,
			foreignPublicMocks: foreignDeclarations.publicMocks,
			foreignDeclarationsSeenByModule: foreignDeclarationsSeenByModule,
			moduleNamesSeenByModule: moduleNamesSeenByModule,
			callersComputeFromTargetGraph: callersComputeFromTargetGraph,
			callersVisibleInstantiables: callersVisibleInstantiables,
			callersVisiblePlainTypeDeclarations: callersVisiblePlainTypeDeclarations,
			carriesUnreadTypeComment: carriesUnreadTypeComment,
		)
	}

	/// This resolution once this module’s own trees build each of `seamTypes` inline, as they build a type that is no seam. What
	/// other modules see stays as it is, so the signatures worked out for them do too.
	func buildingInline(_ seamTypes: Set<TypeDescription>) -> SeamResolution {
		var resolution = self
		resolution.foreignSeams = foreignSeams.filter { !seamTypes.contains($0.key) }
		resolution.seamsBuiltInline = seamTypes
		return resolution
	}

	/// This resolution once each declaration, of whichever module, is what `declaration` makes of it. The library types’
	/// signatures are worked out from those, whatever their modules stored.
	func replacingDeclarations(_ declaration: @escaping @Sendable (Instantiable) -> Instantiable) -> SeamResolution {
		func replacing(_ foreignSeams: [TypeDescription: ForeignSeam]) -> [TypeDescription: ForeignSeam] {
			foreignSeams.mapValues { seam in
				ForeignSeam(
					declaringModule: seam.declaringModule,
					visibleDeclarations: {
						let visibleDeclarations = try seam.visibleDeclarations()
						return VisibleDeclarations(instantiables: visibleDeclarations.instantiables.mapValues(declaration), plainTypeDeclarations: visibleDeclarations.plainTypeDeclarations)
					},
					callComment: seam.callComment,
					declaringModuleMockCondition: seam.declaringModuleMockCondition,
				)
			}
		}
		return SeamResolution(
			currentModule: currentModule,
			currentModuleMockCondition: currentModuleMockCondition,
			generatedSeams: generatedSeams,
			foreignSeams: replacing(foreignSeams),
			foreignPublicMocks: foreignPublicMocks,
			foreignDeclarationsSeenByModule: foreignDeclarationsSeenByModule?.mapValues { ForeignDeclarations(seams: replacing($0.seams), publicMocks: $0.publicMocks) },
			moduleNamesSeenByModule: moduleNamesSeenByModule,
			callersComputeFromTargetGraph: callersComputeFromTargetGraph,
			callersVisibleInstantiables: callersVisibleInstantiables?.mapValues(declaration),
			callersVisiblePlainTypeDeclarations: callersVisiblePlainTypeDeclarations,
			carriesUnreadTypeComment: carriesUnreadTypeComment,
			generatesPlainDependencyTreeInitializers: generatesPlainDependencyTreeInitializers,
		)
	}

	/// Whether the modules that call this module's seams compute their signatures from the build system's target
	/// graph, which lists the files of each target: under the SwiftPM plugin, every seam's tree must then reach only
	/// declarations the graph attributes to a module, since a caller cannot see a declaration in a directory this
	/// module's `#SafeDIConfiguration` adds, and its call would name an enum the seam's module did not generate.
	public let callersComputeFromTargetGraph: Bool
	/// The declarations the modules that call this module's seams see, resolved as `generate` resolves them, when
	/// they differ from what this run sees, else `nil`: under the target graph, the files the graph attributes to
	/// this module and the modules it depends on, without the directories this module's `#SafeDIConfiguration` adds.
	/// Under a build system that runs `generate` once per module the callers see exactly what this run reads, every
	/// module info naming its module, so this is `nil` there. A seam this module generates whose signature,
	/// computed over these declarations, differs from the one computed over what this run sees is an error at the
	/// seam: the callers' calls would not match the initializer. `nil` too when this module's name is unknown, since
	/// every caller then builds its seams inline and computes no signature.
	public let callersVisibleInstantiables: [TypeDescription: Instantiable]?
	/// The plain type declarations of the modules whose declarations `callersVisibleInstantiables` holds, each with the
	/// module that declares it: a declaration whose module SafeDI does not know is one the callers cannot see.
	public let callersVisiblePlainTypeDeclarations: [PlainTypeDeclaration]

	/// Whether the code this run generates names, in a comment, the types its `public` declarations name that no
	/// declaration it reads declares, which it counts as `public` (`UnreadTypeComment`): a run that is no build tool
	/// plugin's, under Bazel, Tuist or a custom script, which reads only the modules whose module info it is given, so a
	/// `package` type of a first-party module that does not run SafeDI is one of them. A plugin's run reads every
	/// first-party module, and the types it does not read are another package's or a binary target's, which `package`
	/// access does not reach.
	public let carriesUnreadTypeComment: Bool
	/// Whether each tier of the seams this module generates has a plain initializer for people beside the one generated
	/// code calls: what this module's own `#SafeDIConfiguration` sets as `generatePlainDependencyTreeInitializers`.
	/// Generated calls never call the plain initializer, so no signature, call or guard depends on this, and a nested
	/// resolution, which computes another module's seams, does not carry it. Only the check that rejects a hand-written
	/// initializer callable with a tier's readable labels reads it, in the computation of this module's own seams.
	public let generatesPlainDependencyTreeInitializers: Bool

	/// Whether any seam is treated as one, which is when the dependency tree generator builds a second map of scopes.
	public var isEmpty: Bool {
		generatedSeams.isEmpty && foreignSeams.isEmpty
	}
}

/// The condition a module guards its generated mocks and its mock-only declarations with: its
/// `#SafeDIConfiguration(mockConditionalCompilation:)`, `DEBUG` for a module that declares no configuration.
public struct MockCondition: Hashable, Sendable {
	public init(_ conditionalCompilation: String?) {
		self.conditionalCompilation = conditionalCompilation
	}

	/// The condition, or `nil` for a module whose mocks no condition guards.
	public let conditionalCompilation: String?
}

/// The comment a generated call of another module's seam or public mock carries on the line that names the enum the
/// declaring module generated beside the initializer or mock, saying what to do when that line does not compile.
public enum SeamCallComment: Hashable, Sendable {
	/// No comment: the call is of a seam this module declares, whose code this run generates.
	case noComment
	/// The SwiftPM plugin's: it cannot tell whether a dependency target applies the plugin, so the comment says to add
	/// the plugin to the target that declares the type.
	case plugin
	/// A run that read the declaring module's `.safedi` file, which that module's run of `generate` wrote beside the code
	/// it generated: the line fails to compile only when that code is not compiled into the module, so the comment says
	/// how each integration that writes module info compiles it in.
	case moduleInfo(declaringModuleName: String)

	/// The comment for a call of `type`'s seam or public mock, or `nil` for `noComment`.
	public func text(for type: TypeDescription) -> String? {
		switch self {
		case .noComment:
			nil
		case .plugin:
			"// If this line does not compile, add the SafeDI plugin to the target that declares \(type.asSource)."
		case let .moduleInfo(declaringModuleName):
			"// If this line does not compile, compile the code SafeDI generates for module \(declaringModuleName) into \(declaringModuleName): under Bazel, add \(declaringModuleName)’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."
		}
	}

	/// `text(for:)` after a space, to end the line with, or an empty string for `noComment`.
	func lineEnd(for type: TypeDescription) -> String {
		text(for: type).map { " \($0)" } ?? ""
	}
}

// MARK: - CustomReflectable

/// Reflects each stored value of a field under its own name, as when each was stored in the struct rather than in
/// `Storage`.
extension SeamSignature.Hole.Field: CustomReflectable {
	public var customMirror: Mirror {
		Mirror(self, children: Mirror(reflecting: storage.values).children, displayStyle: .struct)
	}
}

/// Reflects each stored value of a declaration under its own name, as when each was stored in the struct rather than in
/// `Storage`.
extension SeamSignature.Hole.UncarriedDeclaration: CustomReflectable {
	public var customMirror: Mirror {
		Mirror(self, children: Mirror(reflecting: storage.values).children, displayStyle: .struct)
	}
}

/// Reflects each stored value of a declaration under its own name, as when each was stored in the struct rather than in
/// `Storage`.
extension SeamSignature.Hole.CycleReentryDeclaration: CustomReflectable {
	public var customMirror: Mirror {
		Mirror(self, children: Mirror(reflecting: storage.values).children, displayStyle: .struct)
	}
}

/// Reflects each stored value of a field under its own name, as when each was stored in the struct rather than in
/// `Storage`.
extension SeamSignature.Hole.ReenteringPlaceField: CustomReflectable {
	public var customMirror: Mirror {
		Mirror(self, children: Mirror(reflecting: storage.values).children, displayStyle: .struct)
	}
}

/// Reflects each stored field of a hole under its own name, as when each was stored in the struct rather than in `Storage`.
extension SeamSignature.Hole: CustomReflectable {
	public var customMirror: Mirror {
		Mirror(self, children: Mirror(reflecting: storage.fields).children, displayStyle: .struct)
	}
}

extension SeamSignature.ScopeEnum {
	/// The keys of the levels that the enum holds as the own level of the library type it describes, one that fills a place and
	/// is filled itself (`SeamSignature.SitesBefore`): none in a builder's own enum, which describes no type.
	var keysOfFulfillersOwnLevels: [Key] {
		guard let describedType = key.describedType else { return [] }
		return cases.compactMap { enumCase in
			switch enumCase.kind {
			case let .fill(filledKey, _, innerKey, _, _): filledKey.seamType == describedType ? innerKey : nil
			case .place, .nested, .inner: nil
			}
		}
	}
}
