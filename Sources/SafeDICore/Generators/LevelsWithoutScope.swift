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

extension ScopeGenerator {
	/// The levels of a seam's builder, built from one builder with no scope, by the code that needs them: every member of
	/// every level calls the one builder, as a seam's plain initializer hands it the builder a person wrote, and a call that
	/// passes up nothing hands a builder that returns `nil` for places only if available that nothing fulfills.
	///
	/// A seam's levels declare only their memberwise initializer: a fallback on every level cost every seam module 3 to 9%
	/// of its compile, though almost nothing calls it. So the code that needs such a level declares, where it needs it, one
	/// local function per level its builder reaches, the levels of another module's seam included, each building its level
	/// memberwise and calling the functions of the levels it holds; a level in a loop of levels calls itself. Being local,
	/// no other code sees the functions, and nothing resolves an overload. A public mock's structs keep their
	/// `init(__safeDI_noScope:)`, which every call of the mock reads, and which `memberArgumentsWithoutScope` spells too.
	///
	/// Holds the enums it was made from, by key, and the forms of their levels, for as long as the code that builds the
	/// levels is generated.
	struct LevelsWithoutScope {
		/// The types that the module whose code is generated knows, by name, and that module's name.
		struct KnownTypes {
			let instantiables: [TypeDescription: Instantiable]
			let moduleName: String?

			/// Whether `declaration` is an actor, or `nil` where the module can't tell. A module doesn't know a type of a module that it
			/// depends on only through another, nor always an internal one, and the type that it knows by that name, its own or a
			/// third module's, says nothing of it. So a type counts only where the library's module declares it, or where the library is this module's own and
			/// names it as this module does.
			func isActor(_ declaration: SeamSignature.ScopeEnum.LevelDeclaration) -> Bool? {
				guard let library = instantiables[declaration.libraryType], library.generatesDependencyTree else { return nil }
				guard let describedType = declaration.describedType else { return library.declarationType == .actorType }
				guard let described = instantiables[describedType], library.moduleName == moduleName || library.moduleName == described.moduleName else { return nil }
				return described.declarationType == .actorType
			}
		}

		/// The levels of `scopeEnums`: every enum a seam's builders reach, its own and those of the seams it calls.
		/// `knownTypes` says which of the types they are of are actors, one that it can't tell of counting as one that may be, and
		/// is `nil` where no level is wrapped for an actor of another module.
		init(scopeEnums: [SeamSignature.ScopeEnum], knownTypes: KnownTypes?) {
			self.knownTypes = knownTypes
			enumsByHoleType = Dictionary(grouping: scopeEnums, by: \.key.holeType)
			enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
			carrierValuesBySeam = SeamCarrierValues.bySeam(of: scopeEnums)
		}

		/// The local functions that build the levels reached from `roots`, each level once, in the order a walk from the roots
		/// first reaches them, indented by `indent`.
		mutating func functionDeclarations(reachedFrom roots: [SeamSignature.ScopeEnum.Key], indent: String) -> [String] {
			functions(reachedFrom: roots, indent: indent).map(\.declaration)
		}

		/// The name and declaration of each local function `functionDeclarations(reachedFrom:indent:)` declares, in its order.
		mutating func functions(reachedFrom roots: [SeamSignature.ScopeEnum.Key], indent: String) -> [(name: String, declaration: String)] {
			var declarations = [(name: String, declaration: String)]()
			var visitedKeys = Set<SeamSignature.ScopeEnum.Key>()
			var keysToVisit = Array(roots.reversed())
			while let key = keysToVisit.popLast() {
				guard visitedKeys.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
				declarations.append((name: Self.functionName(ofLevel: key, in: enumsByKey), declaration: functionDeclaration(of: scopeEnum, indent: indent)))
				var heldKeys = [SeamSignature.ScopeEnum.Key]()
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case .place:
						break
					case let .fill(innerKey, _?, heldKey, _, _):
						heldKeys += [innerKey, heldKey]
					case let .nested(heldKey, _, _),
					     let .inner(heldKey, _, _),
					     let .fill(_, _, heldKey, _, _):
						heldKeys.append(heldKey)
					}
				}
				keysToVisit += heldKeys.reversed()
			}
			return declarations
		}

		/// What a seam call that fills no place `key`'s builder reaches hands that builder, where its places are built only if
		/// available: the levels built from a builder that returns `nil`, by functions a closure it calls declares, with the
		/// names of those functions. The call is written one level into its builder function's body, so the closure's lines
		/// are indented one level more. The tree's call (`Scope`'s `builderCallArguments(fillNames:)`) and node records'
		/// (`FilledCallRecords`) both spell it here. It is told of no actor: a library’s and a root’s code comes from type
		/// bodies (`TypeBodies.source(ofLevel:around:holding:in:)`), which know them.
		static func passingNil(toLevelOf key: SeamSignature.ScopeEnum.Key, scopeEnums: [SeamSignature.ScopeEnum]) -> (value: String, functionNames: [String]) {
			let closureIndent = ScopeGenerator.standardIndent
			let bodyIndent = closureIndent + ScopeGenerator.standardIndent
			var levelsWithoutScope = LevelsWithoutScope(scopeEnums: scopeEnums, knownTypes: nil)
			let functions = levelsWithoutScope.functions(reachedFrom: [key], indent: bodyIndent)
			let value = """
			{
			\(functions.map(\.declaration).joined(separator: "\n"))
			\(bodyIndent)return \(levelsWithoutScope.call(ofLevel: key, handing: ReservedName.nilBuilderSource))
			\(closureIndent)}()
			"""
			return (value, functions.map(\.name))
		}

		/// The call of the function that builds the level of `key` from `builder`.
		func call(ofLevel key: SeamSignature.ScopeEnum.Key, handing builder: String) -> String {
			Self.call(ofLevel: key, in: enumsByKey, handing: builder)
		}

		/// Finds the forms of the builders of every level of `key`’s hole type, where no level of it has asked for them. A copy of
		/// these levels made afterwards holds them.
		mutating func readForms(ofLevel key: SeamSignature.ScopeEnum.Key) {
			guard levelForms[key.holeType] == nil else { return }
			var forms = LevelBuilderForms(enumsOfHoleType: enumsByHoleType[key.holeType] ?? [])
			forms.readLevels(asking: key)
			levelForms[key.holeType] = forms
		}

		/// The builder that the function of the level `key` takes, which returns `value` whatever a place of the level forwards.
		mutating func builder(ofLevel key: SeamSignature.ScopeEnum.Key, returning value: String) -> String {
			"{ \(takesValue(builderOfLevel: key) ? "_ in " : "")\(value) }"
		}

		/// Whether the builder that the level of `key` is built from takes a value, found once for each level.
		private mutating func takesValue(builderOfLevel key: SeamSignature.ScopeEnum.Key) -> Bool {
			readForms(ofLevel: key)
			return levelForms[key.holeType]?.form(ofLevel: key).forwardedValue != nil
		}

		/// The local function that builds `scopeEnum`'s level memberwise from one builder. It is `@Sendable` and
		/// `nonisolated`, since a member of a `@Sendable` level calls the function of the level it holds, and a level is
		/// `nonisolated`.
		private mutating func functionDeclaration(of scopeEnum: SeamSignature.ScopeEnum, indent: String) -> String {
			let builtTypeName = ReservedName.builderStructGenericParameterName
			let builderParameter = ReservedName.noScopeParameterName
			let holeType = scopeEnum.key.holeType
			readForms(ofLevel: scopeEnum.key)
			var forms = levelForms[holeType] ?? LevelBuilderForms(enumsOfHoleType: [])
			let builderType = Self.builderType(ofLevel: scopeEnum.key, levelForms: &forms)
			levelForms[holeType] = forms
			// Asked for the levels whose functions are written alone: a root knows many levels and builds few of them.
			var calledRootsTakingValue = Set<SeamSignature.ScopeEnum.Key>()
			for enumCase in scopeEnum.cases {
				if case let .fill(innerKey, _?, _, _, _) = enumCase.kind, takesValue(builderOfLevel: innerKey) {
					calledRootsTakingValue.insert(innerKey)
				}
			}
			forms = levelForms[holeType] ?? forms
			let levelType = ReservedName.levelType(ofEnum: scopeEnum.type, built: .simple(name: builtTypeName, generics: []))
			let enumsByKey = enumsByKey
			let arguments = Self.memberArgumentsWithoutScope(
				of: scopeEnum,
				levelForms: &forms,
				calledRootsTakingValue: calledRootsTakingValue,
				carrierValues: carrierValuesBySeam[scopeEnum.key.seamType] ?? SeamCarrierValues(),
				maySendLevel: { maySendLevel($0, of: scopeEnum) },
				builder: builderParameter,
				building: { key, builder in Self.call(ofLevel: key, in: enumsByKey, handing: builder) },
				buildingCalledRoot: { innerKey, takesValue, fillLevel in Self.call(ofLevel: innerKey, in: enumsByKey, handing: "{ \(takesValue ? "_ in " : "")\(fillLevel) }") },
			)
			return """
			\(indent)@Sendable nonisolated func \(Self.functionName(ofLevel: scopeEnum.key, in: enumsByKey))<\(builtTypeName)>(_ \(builderParameter): @escaping \(builderType.asSource)) -> \(levelType.asSource) {
			\(indent)\(standardIndent).init(\(arguments.joined(separator: ", ")))
			\(indent)}
			"""
		}

		private static func call(ofLevel key: SeamSignature.ScopeEnum.Key, in enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum], handing builder: String) -> String {
			"\(functionName(ofLevel: key, in: enumsByKey))(\(builder))"
		}

		private static func functionName(ofLevel key: SeamSignature.ScopeEnum.Key, in enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]) -> String {
			ReservedName.levelWithoutScopeFunctionName(ofEnum: enumsByKey[key]?.typeForGeneratedNames ?? key.seamType)
		}

		var knownTypes: KnownTypes?
		private let enumsByHoleType: [SeamSignature.HoleType: [SeamSignature.ScopeEnum]]
		private let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
		private let carrierValuesBySeam: [TypeDescription: SeamCarrierValues]
		private var levelForms = [SeamSignature.HoleType: LevelBuilderForms]()

		/// The type of the builder a level of `key` is built from: the one a person writes for the places at and beneath the
		/// level, in the level's own family (`DependencyTreeGenerator.builderForm(ofPlaces:)`), over `Built`, or in the
		/// `@Sendable` family where the level hands it to a level that takes a `@Sendable` one
		/// (`LevelBuilderForms.takesSendableBuilder(atLevel:)`).
		static func builderType(ofLevel key: SeamSignature.ScopeEnum.Key, levelForms: inout LevelBuilderForms) -> TypeDescription {
			let builtType = TypeDescription.simple(name: ReservedName.builderStructGenericParameterName, generics: [])
			let takesSendableBuilder = levelForms.takesSendableBuilder(atLevel: key)
			if let forwarded = levelForms.form(ofLevel: key).forwardedValue {
				return DependencyTreeGenerator.erasedBuilderType(forwarding: forwarded, returning: builtType, isSendable: takesSendableBuilder)
			} else if takesSendableBuilder {
				return TypeDescription.closure(arguments: [], isAsync: false, doesThrow: false, returnType: builtType).asSendableFunction
			} else {
				return TypeDescription.closure(arguments: [], isAsync: false, doesThrow: false, returnType: builtType)
			}
		}

		/// The type a member of `enumCase`'s level returns, over `built`: what the place builds – for a place held in an
		/// instantiator, the erased wrapper's `Builder` over what the place forwards, `()` for nothing, since the constrained
		/// wrappers cannot be spelled over `Built` – or the level of the enum the case holds, which for a call's case for a
		/// builder it fills is the called seam's level over the level of what the fill builds.
		static func memberReturnType(of enumCase: SeamSignature.ScopeEnum.Case, inSendableEnum isSendable: Bool, built builtType: TypeDescription) -> TypeDescription {
			switch enumCase.kind {
			case let .place(sites):
				if let place = sites.first?.path.last, place.propertyType.isAnyInstantiator {
					let forwarded = place.typeDescription.forwardedTypeOfWrapper?.strippingEscaping ?? .void(.tuple)
					return DependencyTreeGenerator.erasedBuilderType(forwarding: forwarded, returning: builtType, isSendable: isSendable)
				} else {
					return builtType
				}
			case let .fill(_, innerEnumType?, _, enumType, _):
				return ReservedName.levelType(ofEnum: innerEnumType, built: ReservedName.levelType(ofEnum: enumType, built: builtType))
			case let .nested(_, enumType, _),
			     let .inner(_, enumType, _),
			     let .fill(_, _, _, enumType, _):
				return ReservedName.levelType(ofEnum: enumType, built: builtType)
			}
		}

		/// The arguments of the memberwise initializer of `scopeEnum`'s level that make every member call `builder`: a place's
		/// member calls it, or hands it to the instantiator, adapted to take what the place forwards where the level's builder
		/// takes nothing; a member that holds a level hands that level, `building` it from the builder adapted so, or, for a
		/// call's case for a builder it fills, the called seam's root built by `buildingCalledRoot` from a builder that builds
		/// the fill's level (taking the value the called root's builder is handed where it takes one). A member that is a
		/// closure ignores what it is handed.
		/// - Parameter maySendLevel: Whether the member of a case may return its level as `sending`, as a library’s does where an
		///   actor keeps the level, and a public mock’s never does.
		static func memberArgumentsWithoutScope(
			of scopeEnum: SeamSignature.ScopeEnum,
			levelForms: inout LevelBuilderForms,
			calledRootsTakingValue: Set<SeamSignature.ScopeEnum.Key>,
			carrierValues: SeamCarrierValues,
			maySendLevel: (SeamSignature.ScopeEnum.Case) -> Bool,
			builder builderParameter: String,
			building: (SeamSignature.ScopeEnum.Key, String) -> String,
			buildingCalledRoot: (SeamSignature.ScopeEnum.Key, Bool, String) -> String,
		) -> [String] {
			let isSendable = scopeEnum.key.isSendable
			let isCarrier = ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil
			let levelForwardsValue = levelForms.form(ofLevel: scopeEnum.key).forwardedValue != nil
			/// The builder, adapted to a member or a level beneath that takes a value where this level's takes nothing.
			func builder(adaptedToForwarding forwards: Bool) -> String {
				!levelForwardsValue && forwards ? "{ _ in \(builderParameter)() }" : builderParameter
			}
			var arguments = [String]()
			for enumCase in scopeEnum.cases {
				let value: String
				switch enumCase.kind {
				case let .place(sites):
					if let place = sites.first?.path.last, place.propertyType.isAnyInstantiator {
						value = builder(adaptedToForwarding: true)
					} else {
						value = "\(builderParameter)()"
					}
				case let .fill(innerKey, _?, enumKey, _, _):
					let fillLevel = building(enumKey, builder(adaptedToForwarding: levelForms.form(ofLevel: enumKey).forwardedValue != nil))
					value = buildingCalledRoot(innerKey, calledRootsTakingValue.contains(innerKey), fillLevel)
				case let .nested(enumKey, _, _),
				     let .inner(enumKey, _, _),
				     let .fill(_, _, enumKey, _, _):
					value = building(enumKey, builder(adaptedToForwarding: levelForms.form(ofLevel: enumKey).forwardedValue != nil))
				}
				let ignoredArguments: String
				if isCarrier {
					if enumCase.isLetChildOfCarrier(inSendableEnum: isSendable) {
						arguments.append("\(enumCase.name.spelledAsArgumentLabel): \(value)")
						continue
					}
					let fields = enumCase.values?.fields ?? []
					let use = carrierValues.use(ofEnum: scopeEnum.type, fields: fields)
					let parameterCount = (use?.run == nil ? 0 : 1) + (use?.extras ?? fields.indices).count
					ignoredArguments = parameterCount == 0 ? "" : "\(Array(repeating: "_", count: parameterCount).joined(separator: ", ")) in "
				} else {
					ignoredArguments = "_ in "
				}
				guard maySendLevel(enumCase) else {
					arguments.append("\(enumCase.name.spelledAsArgumentLabel): { \(ignoredArguments)\(value) }")
					continue
				}
				// The member returns the level as `sending`, and the level holds the builder a person wrote, which isn’t
				// `Sendable`: Swift 6.2.3 refuses to give that away (“task or actor isolated value cannot be sent”). This relies on
				// Swift 6.2 to 6.4 taking what a plain closure returns for new: a Swift that looks into the closure refuses the
				// library. So Swift doesn’t check what that builder shares with the actor, as with SafeDI 2.4.6: only a
				// `@Sendable` or `sending` parameter would have it checked, which code that calls the initializer today may not
				// meet (item 141 of the list for 2.4.8).
				let level = ReservedName.levelSentToActorName
				arguments.append("\(enumCase.name.spelledAsArgumentLabel): { \(ignoredArguments)let \(level) = { \(value) }; return \(level)() }")
			}
			return arguments
		}

		/// Whether the member of `enumCase` may return its level as `sending`. A module doesn’t know which members of another
		/// module’s levels do (`SeamSignature.ScopeEnum.Case.isLevelSentToActor`), so each one that returns the level of an actor
		/// counts, but for those of a `Sendable` level, whose builder is `Sendable` too. Nor can a module always tell whether the
		/// type is an actor (`KnownTypes.isActor(_:)`), and where it can't, the level counts as an actor’s: Swift 6.2.3 refuses the
		/// module where it is one and isn’t wrapped (“task or actor isolated value cannot be sent”).
		private func maySendLevel(_ enumCase: SeamSignature.ScopeEnum.Case, of scopeEnum: SeamSignature.ScopeEnum) -> Bool {
			let declarationOfLevel: SeamSignature.ScopeEnum.LevelDeclaration? = switch enumCase.kind {
			case .place: nil
			case let .nested(levelKey, _, _): levelKey.declaration
			case let .inner(calledKey, _, _), let .fill(calledKey, _, _, _, _): SeamSignature.ScopeEnum.LevelDeclaration(libraryType: calledKey.seamType, describedType: nil)
			}
			guard !enumCase.isLevelSentToActor else { return true }
			guard !scopeEnum.key.isSendable, let declarationOfLevel, let knownTypes else { return false }
			return knownTypes.isActor(declarationOfLevel) ?? true
		}

		/// The called seams' root enums, among `reachedEnums`, whose level takes a builder that takes a value, of those a case of
		/// `fillingEnums` for a builder it fills holds: every place such a root reaches is held in an instantiator that forwards
		/// a value (`DependencyTreeGenerator.builderForm(ofPlaces:)`), whose property ends the place's site path. Found once,
		/// never once for each case.
		static func calledRootsTakingValue(amongEnumsOf reachedEnums: [SeamSignature.ScopeEnum], filledBy fillingEnums: [SeamSignature.ScopeEnum]) -> Set<SeamSignature.ScopeEnum.Key> {
			var innerKeys = Set<SeamSignature.ScopeEnum.Key>()
			for enumCase in fillingEnums.flatMap(\.cases) {
				if case let .fill(innerKey, _?, _, _, _) = enumCase.kind {
					innerKeys.insert(innerKey)
				}
			}
			var calledRootsTakingValue = Set<SeamSignature.ScopeEnum.Key>()
			var calledEnumsByHoleType = [SeamSignature.HoleType: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]]()
			for innerKey in innerKeys {
				if calledEnumsByHoleType[innerKey.holeType] == nil {
					calledEnumsByHoleType[innerKey.holeType] = Dictionary(reachedEnums.filter { $0.key.holeType == innerKey.holeType }.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
				}
				let places = SeamSignature.ScopeEnum.sitesReached(from: innerKey, in: calledEnumsByHoleType[innerKey.holeType] ?? [:]).compactMap(\.path.last)
				if DependencyTreeGenerator.builderForm(ofPlaceProperties: places).forwardedValue != nil {
					calledRootsTakingValue.insert(innerKey)
				}
			}
			return calledRootsTakingValue
		}
	}
}
