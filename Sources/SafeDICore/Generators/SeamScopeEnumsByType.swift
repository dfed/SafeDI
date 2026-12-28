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

// MARK: - A seam's or a public mock's enums, nested by type

extension DependencyTreeGenerator {
	/// A place, or a call of an inner seam or another module's public mock that passes a place up, in a seam's tree or in a
	/// public mock's outside every fill, with the cases on its path.
	struct ReachedPlace<Node: SeamShapingNode> {
		/// The properties from the seam's root to the place's property, or to the call's: inside a fill, the filled place's
		/// path in the inner seam's tree comes between the call and what the fill builds (`Hole.pathBeforePropertyInItsFill`).
		let sitePath: [Property]
		/// Each property on the path that a case stands for, outermost first, ending with the place's or the call's: every
		/// property but those of the filled places' paths and the properties the fills build, whose cases are the calls'.
		let steps: [ReachedStep]
		/// The call's generator, or `nil` for a place.
		let call: Node?
		/// Whether this is a seam's call inside a fill that re-enters an enclosing call's fill by name, whose last step is its
		/// case for the builder that fill is passed for: the member of that case returns the struct the call passes to the
		/// enclosing call's level function.
		var reentersEnclosingFill = false
		/// For a call that fills a place and has a fill of its own that leads on, the step of the level its type then has: the
		/// case for what the call hands up, or for the builder a reused fill is passed for. It ends the route in each family
		/// whose level has that case; in any other the last of `steps`, the enclosing call's, does.
		var stepOfFulfillersLevel: ReachedStep?
	}

	/// A case on a route, by everything that decides its step (`SeamSignature.Hole.RouteStep`) and nothing of the path it is
	/// on: the hole type, the case's enum (its type and family) and property, whether the case holds a `@Sendable` enum
	/// beneath, the builder a call's case fills, whether the step's property is built in a `@Sendable` function, whether
	/// the route is the `@Sendable` root's, and whether the seam's tree binds the case's payload before the property.
	struct RouteEdge: Hashable {
		let holeType: SeamSignature.HoleType
		let type: TypeDescription
		let isSendableEnum: Bool
		let property: Property
		let isSendableBeneath: Bool
		let filledBuilder: SeamDeclarationGraph.FilledBuilder?
		let buildsInSendableFunction: Bool
		let isSendableRoute: Bool
		let bindsPayload: Bool
	}

	/// A property on the path to a place or a call, which a case of the seam's enums stands for.
	struct ReachedStep {
		/// The type that declares the property: the seam's, or the type the property of the step before builds, or the type
		/// the fill of the step before builds.
		let type: TypeDescription
		let property: Property
		/// How many properties of the path, this one's included, lead to the scope that builds this one: the path the seam's
		/// tree binds the case's payload at, just before building the property.
		let pathLength: Int
		/// Whether the property is built in a `@Sendable` function of its own: a builder function that is `@Sendable`, a place
		/// held in a `Sendable` wrapper, a call made in such a builder function, or, for a call whose fill leads on, a
		/// `@Sendable` fill.
		let buildsInSendableFunction: Bool
		/// For a call whose fill leads on, the builder the fill is passed for: the step's case is the call's case for that
		/// builder, which holds the enum of the type the fill builds.
		let filledBuilder: SeamDeclarationGraph.FilledBuilder?

		/// The step of the same call's case for `filledBuilder`, the fill built in a `@Sendable` function where
		/// `inSendableFunction` says so.
		func filling(_ filledBuilder: SeamDeclarationGraph.FilledBuilder, inSendableFunction: Bool = false) -> Self {
			Self(type: type, property: property, pathLength: pathLength, buildsInSendableFunction: buildsInSendableFunction || inSendableFunction, filledBuilder: filledBuilder)
		}
	}

	/// A seam's enums of one hole type, nested by type, and what its tree reads of them.
	struct ScopeEnumsByType {
		/// The plain root enum, then each enum nested in it, then the `@Sendable` root enum, then each enum nested in it: each
		/// family's nested enums in the order the roots' cases first lead to their described types, breadth first, the plain
		/// root's before the `@Sendable` root's, each enum's cases in its type's declaration order – an order no type's name
		/// decides. The plain root is declared, with no case of its own, where only the `@Sendable` enum's cases lead to plain
		/// enums; a root with no case of its own takes no builder.
		var enums = [SeamSignature.ScopeEnum]()
		/// Where the enums carry each place: its case, and the cases that lead to it.
		var enumPlaceBySite = [SeamSignature.Hole.Site: SeamSignature.Hole.EnumPlace]()
		/// How the seam's tree hands each call's inner enum up.
		var callRoutes = [SeamSignature.CallRoute]()
		/// The member call each step of a site's route makes (`enumPlaceBySite`'s `route`), in the route's order.
		var routeMembersBySite = [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]]()
		/// The member calls a public mock's tree makes, none for a seam's, whose code names no path, each for the last property of its
		/// path: one per case on a route, whether or not it carries values, by whether the route is the `@Sendable` root's,
		/// each with the nodes of the seam's graph bound there, which name it (`memberBindingNames(of:reservedNames:)`).
		var memberBindingKeysByFamily = [Bool: [ValuesBindingKey: Set<BindingNode>]]()
		/// The node of the seam's graph each call's inner scope is bound at, which names it (`innerScopeNames`).
		var innerScopeNodesByKey = [InnerScopeKey: Set<BindingNode>]()

		/// The root enum of the family `isSendable` says, if the seam declares it.
		func rootEnum(isSendable: Bool) -> SeamSignature.ScopeEnum? {
			enums.first { $0.rootTypeName == nil && $0.key.isSendable == isSendable }
		}
	}

	/// What a type with an enum of `scopeEnumsByType` binds, in its order, and the cases each family's enum has.
	private struct DraftCase {
		let property: Property
		let kind: Kind
		/// What the type binds before the property, for a case of the plain family. A case of the `@Sendable` family that leads
		/// into a seam's call carries what that seam is forwarded, and every other one `nil`.
		let fields: [SeamSignature.Hole.Field]?
		/// The labels the type binds from the property on, for a case of the plain family (see
		/// `SeamSignature.ScopeEnum.Values.labelsBoundLater`).
		var labelsBoundLater = Set<String>()
		/// Whether the case is `<label>_Sendable`, holding the `@Sendable` enum of what the property builds or hands up.
		var isSendableBeneath = false

		enum Kind {
			case place
			case nested(TypeDescription, isSendable: Bool)
			case inner(SeamSignature.ScopeEnum.Key)
			/// A call's case for the builder `filledBuilder`, labeled `builderLabel`, which the seam's tree fills with
			/// `fulfiller`: its enum of the family `isSendable` says, after the inner scope where the builder carries it. For a
			/// place the called seam passes up from a seam it calls, `passingUpSeamStem` is the stem of the seam whose tree holds
			/// the place, whose root enum the case carries: a case for each such seam.
			case fill(_ filledBuilder: SeamDeclarationGraph.FilledBuilder, builderLabel: String, passingUpSeamStem: String?, fulfiller: TypeDescription, isSendable: Bool)
		}

		/// The builder of a call's case for a builder it fills, or `nil` for any other case.
		var filledBuilder: SeamDeclarationGraph.FilledBuilder? {
			if case let .fill(filledBuilder, _, _, _, _) = kind {
				filledBuilder
			} else {
				nil
			}
		}
	}

	/// For a call's case for a builder it fills with a fulfiller that is itself a call handing up an enum of the hole type,
	/// that enum's key, by the calling type, the call's property and the filled builder's root key: the case holds it.
	private struct FillOfProperty: Hashable {
		let type: TypeDescription
		let property: Property
		let innerKey: SeamSignature.ScopeEnum.Key
	}

	// Only the enums the roots' cases lead to are declared: breadth first from the plain root, then the `@Sendable` root.
	private struct Described: Hashable {
		let type: TypeDescription
		let isSendable: Bool
	}

	private struct CaseOfProperty: Hashable {
		let described: Described
		let property: Property
		let isSendableBeneath: Bool
		/// For a call's case for a builder it fills, the builder.
		var filledBuilder: SeamDeclarationGraph.FilledBuilder?
	}

	/// Marks each case of a plain level that holds a level an actor keeps (`SeamSignature.ScopeEnum.Case.isLevelSentToActor`).
	///
	/// An actor keeps the level it is built from where a library’s initializer takes the level, or where a builder or a lazy
	/// wrapper that the actor holds, itself or in an instance of its own, reads a further level later. A lazy wrapper in a place
	/// asks its level for what fills the place, so that level is kept too, and with it the level of whatever holds the
	/// wrapper’s owner, unless that level’s member takes a value: the actor’s own function then calls the member before it
	/// builds the actor, and the actor keeps only what the member returned. An actor whose places are all built before it is
	/// keeps no level, only what fills them. A builder in a place keeps the level too and isn’t counted. All of it is what
	/// 2.4.6 refuses or builds.
	///
	/// It reads each case of the levels twice, and each level once more for each case that holds it.
	private static func markLevelsKeptByActors(in enums: inout [SeamSignature.ScopeEnum], instantiables: [TypeDescription: Instantiable]) {
		func isActor(_ type: TypeDescription) -> Bool {
			instantiables[type]?.declarationType == .actorType
		}
		var steps = 0
		// The levels that something keeps, and the levels whose own instance holds one built with it.
		var kept = Set<SeamSignature.ScopeEnum.Key>()
		var holders = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		// The levels among those that hold the instance’s own level as a `let`: one read from a member is new to its holder.
		var holdersOfLet = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		var toVisit = [SeamSignature.ScopeEnum.Key]()
		var keptForPlace = [SeamSignature.ScopeEnum.Key]()
		for scopeEnum in enums where !scopeEnum.key.isSendable {
			for enumCase in scopeEnum.cases {
				steps += 1
				switch enumCase.kind {
				case .place:
					if enumCase.property?.propertyType == .lazilyInstantiated {
						keptForPlace.append(scopeEnum.key)
					}
				case let .nested(enumKey, _, _):
					if enumCase.property?.propertyType.isConstant == true {
						holders[enumKey, default: []].append(scopeEnum.key)
						if enumCase.isLetChildOfCarrier(inSendableEnum: false) {
							holdersOfLet[enumKey, default: []].append(scopeEnum.key)
						}
					} else {
						toVisit.append(scopeEnum.key)
					}
				case .inner, .fill:
					toVisit.append(scopeEnum.key)
				}
			}
		}
		while let key = toVisit.popLast() {
			guard kept.insert(key).inserted else { continue }
			steps += 1
			toVisit += holders[key, default: []]
		}
		while let key = keptForPlace.popLast() {
			guard kept.insert(key).inserted else { continue }
			steps += 1
			keptForPlace += holdersOfLet[key, default: []]
		}
		for index in enums.indices where !enums[index].key.isSendable {
			for position in enums[index].cases.indices {
				steps += 1
				enums[index].cases[position].isLevelSentToActor = switch enums[index].cases[position].kind {
				case .place:
					false
				case let .nested(enumKey, _, _):
					kept.contains(enumKey) && isActor(enumKey.describedType ?? enumKey.seamType)
				case let .inner(enumKey, _, _):
					isActor(enumKey.seamType)
				case let .fill(innerKey, _, _, _, _):
					isActor(innerKey.seamType)
				}
				if case let .fill(_, .some, heldKey, _, _) = enums[index].cases[position].kind {
					enums[index].cases[position].isLevelInPlaceTakenByActor = isActor(heldKey.describedType ?? heldKey.seamType)
				}
			}
		}
		GenerationWork.record(steps, by: .declaringLevelsOfHoleTypes)
	}

	/// The enums of `holeType` that the builders of `seam` are handed, nested by type.
	///
	/// The cases are a fact of the seam's graph of declarations (`SeamDeclarationGraph`), never of its paths. A type has a plain
	/// enum when one of its declarations reaches a place of the hole type in plain code, after the edges that close a cycle on
	/// every build are removed, with a case for each of its properties that holds such a place, in its declaration order. A
	/// type has a `@Sendable` enum when one of its declarations reaches a place built inside a `@Sendable` function: its case
	/// `p` holds the plain enum of the type `p`'s own `@Sendable` builder function builds, or is a place held in a `Sendable`
	/// wrapper; its case `p_Sendable` holds the `@Sendable` enum of the type `p` builds. A call of an inner seam whose enum
	/// reaches a place the call passes up holds a place: its plain enum in the family the call is made in, with what the
	/// seam forwards where its own body makes the call, and its `@Sendable` enum in the `@Sendable` family, with what the
	/// inner seam is forwarded, which only the call has. A public mock's tree hands both the same way. A call one of whose
	/// builders the seam's tree fills with a type whose tree leads to a place has a case per such builder after its own,
	/// `<call>_<builder>`, which holds the scope value the inner seam handed the fill and the enum of the type the fill
	/// builds, nested by type as any type of the tree: a place inside a fill is a place of that type. A place the inner seam
	/// passes up from a seam it calls has a case per such seam, `<call>_<builder>_<Seam>`, holding that seam's scope value;
	/// fills that differ in whether they carry the scope value take a case each. Every other case of the plain family carries
	/// what its type binds before the property, read from a build of the type, every build of a type binding the same values
	/// in the same order; any other case of the `@Sendable` family carries none, since a place is handed only what the
	/// innermost `@Sendable` function that builds it binds, which is why a call's case that leads to a `@Sendable` function
	/// inside the fill carries no inner scope.
	/// - Parameters:
	///   - builderBuiltType: What the hole type's builder returns, the generic argument of each builder struct its levels'
	///     members return.
	///   - reached: The places of the hole type, and the calls that pass one up, in the order the seam's generated code
	///     reaches them.
	///   - bindsReceivesAgain: Whether the tree is a public mock's, whose types' levels hold the receives it binds again
	///     (`receivesBoundAgainOfAnyBuild(inTreeRootedAt:rootFields:namesApartAtRoot:)`).
	///   - reenteredFillsByKey: The fills a call inside a fill of the same call can re-enter
	///     (`emittingFillsByKey(inTreeRootedAt:)`), found once for the tree.
	///   - levels: What every hole type of the tree reads alike, found once for the tree, and each type's level
	///     declarations, kept as the hole types first compute them.
	static func scopeEnumsByType<Node: SeamShapingNode>(
		of seam: Instantiable,
		holeType: SeamSignature.HoleType,
		builderBuiltType: TypeDescription,
		rootTypeNames: (plain: String, sendable: String),
		builderLabels: (plain: String, sendable: String),
		generator: Node,
		reached: [ReachedPlace<Node>],
		parameters: [SeamSignature.Parameter],
		bindsReceivesAgain: Bool,
		reenteredFillsByKey: [String: Node],
		proof: TypeAccessProof,
		instantiables: [TypeDescription: Instantiable],
		reachedEnum: (SeamSignature.ScopeEnum.Key) -> SeamSignature.ScopeEnum?,
		levels: inout LevelsOfEveryHoleType<Node>,
	) -> ScopeEnumsByType {
		let seamType = seam.concreteInstantiable
		let seamTypeAccess = parameterAccess(seam.effectiveTypeAccess)
		// The inner enum of the hole type, of the family `isSendable` says, a call hands up, by the call's generator.
		func innerKey(handedUpBy call: Node, isSendable: Bool) -> SeamSignature.ScopeEnum.Key? {
			let keys = levels.innerKeysHandedUp(by: call).keysByHoleType[holeType]
			return isSendable ? keys?.sendable : keys?.plain
		}
		// What a case of the `@Sendable` family that leads into the seam `call` builds is handed: what that seam is forwarded, which
		// places beneath read and only the call has.
		func fieldsForwarded(toCall call: Node) -> [SeamSignature.Hole.Field]? {
			guard let calledSeam = call.builtInstantiable else { return nil }
			let fields = levels.forwardedFieldsByCalledSeam[calledSeam.concreteInstantiable] ?? Self.forwardedFields(ofCalledSeam: calledSeam, seam: seam, seamTypeAccess: seamTypeAccess, proof: proof)
			levels.forwardedFieldsByCalledSeam[calledSeam.concreteInstantiable] = fields
			return fields.isEmpty ? nil : fields
		}
		// The graph of the hole type's places, which every hole type of the tree reads from one walk
		// (`LevelsOfEveryHoleType.placeHolding(of:inTreeRootedAt:reenteredFillsByKey:)`).
		let placeHolding = levels.placeHolding(of: holeType, inTreeRootedAt: generator, reenteredFillsByKey: reenteredFillsByKey)

		let forwardedLabels = Set(seam.dependencies.filter { $0.source == .forwarded }.map(\.property.label))
		var plainDraftCasesByType = [TypeDescription: [DraftCase]]()
		var sendableDraftCasesByType = [TypeDescription: [DraftCase]]()
		var handedUpKeyByFillOfProperty = [FillOfProperty: (plain: SeamSignature.ScopeEnum.Key?, sendable: SeamSignature.ScopeEnum.Key?)]()
		let typesWithCases = Set(placeHolding.plainCasePropertiesByType.keys)
			.union(placeHolding.sendableOwnCasePropertiesByType.keys)
			.union(placeHolding.sendableBeneathCasePropertiesByType.keys)
			.union(placeHolding.plainFillCasesByType.keys)
			.union(placeHolding.sendableOwnFillCasesByType.keys)
			.union(placeHolding.sendableBeneathFillCasesByType.keys)
		/// Whether the type `fulfiller` builds has a level in the `@Sendable` family for what its own fills lead to.
		func leadsOnThroughOwnLevel(_ fulfiller: Node) -> Bool {
			guard let type = fulfiller.builtInstantiable?.concreteInstantiable, placeHolding.fulfillingCallsByType[type] != nil else { return false }
			return !placeHolding.sendableOwnFillCasesByType[type, default: []].isEmpty || !placeHolding.sendableBeneathFillCasesByType[type, default: []].isEmpty
		}
		/// Drafts the cases of `child`, a call made for `property` by `type` or that is `type`'s own build where it fills a
		/// place, for each builder it fills with a type whose tree leads to a place, in the order in which the called type’s
		/// tree first holds a place of each.
		/// `fields` is what a plain case carries, and `fieldsOfOwnLevel` what `child` is forwarded where the level is its own: a
		/// `@Sendable` case carries it on into a fill built in the function that binds it, which no case above does.
		func draftFillCases(of child: Node, property: Property, type: TypeDescription, fields: () -> [SeamSignature.Hole.Field]?, fieldsOfOwnLevel: [SeamSignature.Hole.Field], plainCases: inout [DraftCase], sendableCases: inout [DraftCase]) {
			let plainFills = placeHolding.plainFillCasesByType[type, default: []]
			let sendableOwnFills = placeHolding.sendableOwnFillCasesByType[type, default: []]
			let sendableBeneathFills = placeHolding.sendableBeneathFillCasesByType[type, default: []]
			var fieldsForwardedByFilledKey = [SeamSignature.ScopeEnum.Key: [SeamSignature.Hole.Field]]()
			guard let calledBuilders = child.calledBuilders else { return }
			// A call inside a fill that passes an enclosing call's fill by name leads to the type that fill builds, as the enclosing
			// call does, so its case carries the same.
			let fills = child.children.filter(\.fillEmitsCode).map { (fill: $0, filledKey: Self.filledRootKey(of: $0, in: child)) }
				+ Self.reenteredFills(by: child, in: reenteredFillsByKey).map { (fill: $0.fill, filledKey: Self.filledRootKey(ofHole: $0.calledHole, in: child)) }
			for (fill, filledKey) in fills {
				guard let filledKey, let fulfiller = fill.children.first, fulfiller.calledBuilders != nil else { continue }
				let handedUpKeys = (plain: innerKey(handedUpBy: fulfiller, isSendable: false), sendable: innerKey(handedUpBy: fulfiller, isSendable: true))
				if handedUpKeys.plain != nil || handedUpKeys.sendable != nil {
					handedUpKeyByFillOfProperty[FillOfProperty(type: type, property: property, innerKey: filledKey)] = handedUpKeys
				}
				// The level of a fulfiller that is filled itself carries what that library is forwarded.
				let fieldsOfFulfiller = handedUpKeys.sendable == nil || leadsOnThroughOwnLevel(fulfiller) ? [] : fieldsForwarded(toCall: fulfiller) ?? []
				// A fill in a `@Sendable` function of its own reads nothing bound outside that function.
				let isInSendableFunctionOfItsOwn = child.buildsInSendableFunction(ofFill: fill) || fulfiller.buildsInSendableFunction
				let labelsOfFulfiller = Set(fieldsOfFulfiller.map(\.property.label))
				// Deliberate gap (item 130 of the 2.4.8 list): where both libraries are forwarded a value, one struct carries both, so
				// the closure that waits for the inner value keeps the outer one, read or not. The app's code for the place runs in a
				// `@Sendable` function, which cannot capture the outer value, so handing it over on its own takes a member that
				// returns a function. The closure is `source(readingMember:of:asFunctionOf:takingStruct:handing:writtenIn:)`'s.
				let fieldsHandedOn = isInSendableFunctionOfItsOwn ? [] : fieldsOfOwnLevel.filter { !labelsOfFulfiller.contains($0.property.label) }
				let carried = fieldsHandedOn + fieldsOfFulfiller
				fieldsForwardedByFilledKey[filledKey] = carried.isEmpty ? nil : carried
			}
			// A builder whose fills differ in whether a place inside them carries the inner scope has a case for each, the one
			// that carries it first: the inner scope is bound in the fill, outside a builder function of the fulfiller's own that
			// is `@Sendable`.
			let positions = levels.positionsOfRootEnumKeys(of: calledBuilders, calledBy: child, instantiables: instantiables)
			let filledKeys = Set(plainFills.union(sendableOwnFills).union(sendableBeneathFills).lazy.filter { $0.property == property }.map(\.filledBuilder.innerKey))
				.compactMap { innerKey in positions[innerKey].map { (innerKey: innerKey, position: $0) } }
				.sorted { $0.position.index < $1.position.index }
			for (innerKey, position) in filledKeys {
				// The case of a place a seam the called seam calls passes up is named after the seam whose tree holds it, never
				// after where that seam's call is among the called seam's properties.
				let passingUpSeamStem = innerKey.seamType == child.builtInstantiable?.concreteInstantiable ? nil : DependencyTreeGenerator.seamStem(of: innerKey.seamType)
				for carriesInnerScope in [true, false] {
					let filledBuilder = SeamDeclarationGraph.FilledBuilder(innerKey: innerKey, carriesInnerScope: carriesInnerScope)
					let fillCase = SeamDeclarationGraph.FillCase(property: property, filledBuilder: filledBuilder)
					guard let fulfiller = placeHolding.fulfillerTypeByTypeAndFillCase[SeamDeclarationGraph.TypeAndFillCase(type: type, fillCase: fillCase)] else { continue }
					if plainFills.contains(fillCase) {
						plainCases.append(DraftCase(property: property, kind: .fill(filledBuilder, builderLabel: position.builderLabel, passingUpSeamStem: passingUpSeamStem, fulfiller: fulfiller, isSendable: false), fields: fields()))
					}
					if sendableOwnFills.contains(fillCase) {
						sendableCases.append(DraftCase(property: property, kind: .fill(filledBuilder, builderLabel: position.builderLabel, passingUpSeamStem: passingUpSeamStem, fulfiller: fulfiller, isSendable: false), fields: nil))
					}
					if sendableBeneathFills.contains(fillCase) {
						sendableCases.append(DraftCase(property: property, kind: .fill(filledBuilder, builderLabel: position.builderLabel, passingUpSeamStem: passingUpSeamStem, fulfiller: fulfiller, isSendable: true), fields: fieldsForwardedByFilledKey[innerKey], isSendableBeneath: true))
					}
				}
			}
		}
		for type in typesWithCases {
			if let calls = placeHolding.fulfillingCallsByType[type] {
				// The level of a library that fills a place and is filled itself: what the call hands up, then what its fills lead to.
				// A family without such a fill has no level for it: the enclosing call's case holds what the call hands up.
				var plainCases = [DraftCase]()
				var sendableCases = [DraftCase]()
				for fulfilling in calls {
					let property = fulfilling.property
					var plainFillCases = [DraftCase]()
					var sendableFillCases = [DraftCase]()
					draftFillCases(of: fulfilling.call, property: property, type: type, fields: { fieldsForwarded(toCall: fulfilling.call) }, fieldsOfOwnLevel: fieldsForwarded(toCall: fulfilling.call) ?? [], plainCases: &plainFillCases, sendableCases: &sendableFillCases)
					if !placeHolding.plainFillCasesByType[type, default: []].isEmpty, let innerKey = innerKey(handedUpBy: fulfilling.call, isSendable: false) {
						plainCases.append(DraftCase(property: property, kind: .inner(innerKey), fields: nil))
					}
					if !placeHolding.sendableOwnFillCasesByType[type, default: []].isEmpty || !placeHolding.sendableBeneathFillCasesByType[type, default: []].isEmpty, let innerKey = innerKey(handedUpBy: fulfilling.call, isSendable: true) {
						sendableCases.append(DraftCase(property: property, kind: .inner(innerKey), fields: fieldsForwarded(toCall: fulfilling.call), isSendableBeneath: true))
					}
					plainCases += plainFillCases
					sendableCases += sendableFillCases
				}
				if !plainCases.isEmpty {
					plainDraftCasesByType[type] = plainCases
				}
				if !sendableCases.isEmpty {
					sendableDraftCasesByType[type] = sendableCases
				}
				continue
			}
			guard let build = placeHolding.firstBuild(of: type), let instantiable = build.builtInstantiable else { continue }
			let plainProperties = placeHolding.plainCasePropertiesByType[type, default: []]
			let sendableOwnProperties = placeHolding.sendableOwnCasePropertiesByType[type, default: []]
			let sendableBeneathProperties = placeHolding.sendableBeneathCasePropertiesByType[type, default: []]
			let plainFills = placeHolding.plainFillCasesByType[type, default: []]
			let sendableOwnFills = placeHolding.sendableOwnFillCasesByType[type, default: []]
			let sendableBeneathFills = placeHolding.sendableBeneathFillCasesByType[type, default: []]
			let declarations = plainProperties.isEmpty && plainFills.isEmpty ? [] : levels.declarations(
				of: build,
				as: type,
				seam: seam,
				parameters: parameters,
				bindsReceivesAgain: bindsReceivesAgain,
				seamTypeAccess: seamTypeAccess,
				proof: proof,
				instantiables: instantiables,
			)
			// What the seam forwards, which every call its own body makes hands on.
			let forwardedFields = type == seamType ? declarations.filter { forwardedLabels.contains($0.property.label) } : []
			let childrenByProperty = levels.childrenByProperty(of: build)
			var plainCases = [DraftCase]()
			var sendableCases = [DraftCase]()
			func builtType(of property: Property) -> TypeDescription? {
				placeHolding.builtTypeByTypeAndProperty[SeamDeclarationGraph.TypeAndProperty(type: type, property: property)]
			}
			// In the type's declaration order, then the children a public mock's root builds that the type does not declare, in the
			// order the mock's tree first receives them (`inOrderTheMockTreeFirstReceives`), which is not always the order the root
			// builds them in: the received dependencies the mock promotes to its root (`promoteMockRootScope`), whose
			// trees' places are the mock's places like any other's. Only the properties with a case of the hole type are visited,
			// so that a type's hole types together visit its properties once, not each hole type every property.
			let caseProperties = levels.caseProperties(of: build, instantiable: instantiable)
			var propertiesWithCases = plainProperties.union(sendableOwnProperties).union(sendableBeneathProperties)
			for fillCase in plainFills.union(sendableOwnFills).union(sendableBeneathFills) {
				propertiesWithCases.insert(fillCase.property)
			}
			let casePositions = propertiesWithCases.flatMap { caseProperties.positionsByProperty[$0] ?? [] }.sorted()
			for property in casePositions.map({ caseProperties.properties[$0] }) {
				guard let (childIndex, child) = childrenByProperty[property] else { continue }
				let isCall = child.holeSite == nil && !child.passedUpHoles.isEmpty
				// Where the type binds the property: a mock's root declares a child it promotes for an optional receive as the
				// non-optional value it builds (`levelDeclarations`), so what it binds before that child is found by that binding.
				let boundProperty = type == seamType && bindsReceivesAgain ? Self.mockRootBinding(ofChild: property, of: instantiable) : property
				func boundPosition() -> Int {
					declarations.firstIndex { $0.property == boundProperty } ?? declarations.count
				}
				if plainProperties.contains(property) {
					let position = boundPosition()
					// A member of the property's loop of builders (`ScopeGenerator.ReceivedBuilderLoops`) is still being built where
					// the loop's payloads are bound, before the loop's first function: the property's own function wraps again what
					// its tree receives of it. It is bound later than the payload, as the declarations after the property are. A loop
					// is built as one unit, so its members are consecutive declarations, and the case's values end at the first: a
					// prefix of the level's one sequence, as every case's are.
					let prefixLength = declarations[..<position].firstIndex { field in
						guard let fieldChild = childrenByProperty[field.property] else { return false }
						return build.areMembersOfOneLoop(childAt: fieldChild.index, childIndex)
					} ?? position
					let fields = Array(declarations[..<prefixLength])
					let labelsBoundLater = Set(declarations[prefixLength...].map(\.property.label) + [property.label])
					if child.holeSite != nil {
						plainCases.append(DraftCase(property: property, kind: .place, fields: fields, labelsBoundLater: labelsBoundLater))
					} else if isCall, let innerKey = innerKey(handedUpBy: child, isSendable: false) {
						// The fill of a place the call passes up reads what the seam forwards, which only the seam's caller has. A value
						// the tree binds before the call is refused where the place is filled (`boundByPassingUpSeam`), and one the seam
						// receives the fill reads from the scope that hands it to the seam. So it is with a public mock, which another
						// public mock can call: whoever fills the place then calls neither.
						plainCases.append(DraftCase(property: property, kind: .inner(innerKey), fields: levels.fieldsHandedOn(toCall: child, among: forwardedFields)))
					} else if !isCall, let builtType = builtType(of: property) {
						plainCases.append(DraftCase(property: property, kind: .nested(builtType, isSendable: false), fields: fields, labelsBoundLater: labelsBoundLater))
					}
				}
				if sendableOwnProperties.contains(property) {
					if child.holeSite != nil {
						sendableCases.append(DraftCase(property: property, kind: .place, fields: nil))
					} else if isCall, let innerKey = innerKey(handedUpBy: child, isSendable: false) {
						sendableCases.append(DraftCase(property: property, kind: .inner(innerKey), fields: nil))
					} else if !isCall, let builtType = builtType(of: property) {
						sendableCases.append(DraftCase(property: property, kind: .nested(builtType, isSendable: false), fields: nil))
					}
				}
				if sendableBeneathProperties.contains(property) {
					if isCall, let innerKey = innerKey(handedUpBy: child, isSendable: true) {
						sendableCases.append(DraftCase(property: property, kind: .inner(innerKey), fields: fieldsForwarded(toCall: child), isSendableBeneath: true))
					} else if !isCall, let builtType = builtType(of: property) {
						sendableCases.append(DraftCase(property: property, kind: .nested(builtType, isSendable: true), fields: nil, isSendableBeneath: true))
					}
				}
				// A call's cases for the builders it fills, after the call's own.
				if !plainFills.isEmpty || !sendableOwnFills.isEmpty || !sendableBeneathFills.isEmpty {
					draftFillCases(of: child, property: property, type: type, fields: { Array(declarations[..<boundPosition()]) }, fieldsOfOwnLevel: [], plainCases: &plainCases, sendableCases: &sendableCases)
				}
			}
			if !plainCases.isEmpty {
				plainDraftCasesByType[type] = plainCases
			}
			if !sendableCases.isEmpty {
				sendableDraftCasesByType[type] = sendableCases
			}
		}
		func draftCases(of type: TypeDescription, isSendable: Bool) -> [DraftCase] {
			(isSendable ? sendableDraftCasesByType : plainDraftCasesByType)[type, default: []]
		}

		var described = [Described]()
		for isSendable in [false, true] where !draftCases(of: seamType, isSendable: isSendable).isEmpty {
			described.append(Described(type: seamType, isSendable: isSendable))
		}
		var describedSet = Set(described)
		var nextDescribedIndex = 0
		while nextDescribedIndex < described.count {
			let current = described[nextDescribedIndex]
			for draftCase in draftCases(of: current.type, isSendable: current.isSendable) {
				let next: Described
				switch draftCase.kind {
				case let .nested(builtType, isSendable),
				     let .fill(_, _, _, builtType, isSendable):
					guard !draftCases(of: builtType, isSendable: isSendable).isEmpty else { continue }
					next = Described(type: builtType, isSendable: isSendable)
				case .place, .inner:
					continue
				}
				if describedSet.insert(next).inserted {
					described.append(next)
				}
			}
			nextDescribedIndex += 1
		}
		guard !described.isEmpty else { return ScopeEnumsByType() }

		// Names. A nested enum is named by its type as the seam's module spells it; every generated type nested in a root takes
		// `_` while a type spelled inside that root, a case, or another generated type has its name.
		var enumTypeNameByDescribed = TableByKey<Described, String>()
		/// The type of each described type's enum as it is declared: a root enum, or an enum nested in its family's root.
		var enumTypeByDescribed = TableByKey<Described, TypeDescription>()
		var caseNamesByDescribed = TableByKey<Described, [String]>()
		var valuesTypeNamesByDescribed = TableByKey<Described, [String]>()
		for isSendable in [false, true] {
			let rootTypeName = isSendable ? rootTypeNames.sendable : rootTypeNames.plain
			let familyDescribed = described.filter { $0.isSendable == isSendable }
			// The cases keep their labels, but for the case of a library that fills two places of one label and of different types:
			// the second place's takes `_`. A `<label>_Sendable` case, and a call's case for a builder it fills,
			// `<label>_<builder>` or `<label>_<builder>_<Seam>`, take `_` while another case of their enum has their name, in case
			// order. From the third case of one name on, a case takes its number too, so that no name grows with the cases.
			for current in familyDescribed {
				let cases = draftCases(of: current.type, isSendable: isSendable)
				var takenCaseNames = Set(cases.filter { !$0.isSendableBeneath && $0.filledBuilder == nil }.map(\.property.label.spelledAsIdentifier))
				/// How many cases so far would have each name: those that keep their labels, and those named after what they lead to.
				/// At most one entry per case, for this enum alone.
				var numberOfCasesByLabel = [String: Int]()
				var numberOfCasesByJoinedName = [String: Int]()
				let caseNames = cases.map { draftCase in
					let label = draftCase.property.label.spelledWithoutBackticks
					var name: String
					let number: Int
					if case let .fill(_, builderLabel, passingUpSeamStem, _, _) = draftCase.kind {
						name = "\(label)_\(builderLabel.spelledWithoutBackticks)\(passingUpSeamStem.map { "_\($0)" } ?? "")\(draftCase.isSendableBeneath ? "_Sendable" : "")".spelledAsIdentifier
						number = numberOfCasesByJoinedName[name, default: 0] + 1
						numberOfCasesByJoinedName[name] = number
					} else if draftCase.isSendableBeneath {
						name = "\(label)_Sendable".spelledAsIdentifier
						number = numberOfCasesByJoinedName[name, default: 0] + 1
						numberOfCasesByJoinedName[name] = number
					} else {
						name = draftCase.property.label.spelledAsIdentifier
						number = numberOfCasesByLabel[name, default: 0] + 1
						numberOfCasesByLabel[name] = number
						guard number > 1 else { return name }
					}
					if number > 2 {
						name = "\(name)_\(number)".spelledAsJoinedIdentifier
					}
					GenerationWork.record(1, by: .namingMembersOfLevels)
					while !takenCaseNames.insert(name).inserted {
						GenerationWork.record(1, by: .namingMembersOfLevels)
						name = "\(name)_".spelledAsJoinedIdentifier
					}
					return name
				}
				caseNamesByDescribed.setValue(caseNames, for: current)
			}
			var spelledTypeNames = Set<String>()
			for current in familyDescribed {
				for (draftCase, caseName) in zip(draftCases(of: current.type, isSendable: isSendable), caseNamesByDescribed[current, default: []]) {
					spelledTypeNames.insert(caseName)
					for field in draftCase.fields ?? [] {
						spelledTypeNames.formUnion(TypeAccessProof.mentionedTypes(in: field.property.typeDescription).compactMap(\.outermostTypeName))
					}
					if case .place = draftCase.kind, let forwardedType = draftCase.property.typeDescription.forwardedTypeOfWrapper {
						spelledTypeNames.formUnion(TypeAccessProof.mentionedTypes(in: forwardedType).compactMap(\.outermostTypeName))
					}
					if case let .inner(innerKey) = draftCase.kind, let innerEnum = reachedEnum(innerKey) {
						spelledTypeNames.formUnion(TypeAccessProof.mentionedTypes(in: innerEnum.type).compactMap(\.outermostTypeName))
					}
					if let innerKey = draftCase.filledBuilder?.innerKey, let innerEnum = reachedEnum(innerKey) {
						spelledTypeNames.formUnion(TypeAccessProof.mentionedTypes(in: innerEnum.type).compactMap(\.outermostTypeName))
					}
				}
			}
			var takenTypeNames = spelledTypeNames.union([rootTypeNames.plain, rootTypeNames.sendable])
			enumTypeNameByDescribed.setValue(rootTypeName, for: Described(type: seamType, isSendable: isSendable))
			for current in familyDescribed where current.type == seamType {
				enumTypeByDescribed.setValue(SeamSignature.ScopeEnum.nestedType(named: rootTypeName, in: nil), for: current)
			}
			let nestedTypes = familyDescribed.filter { $0.type != seamType }
			for (current, name) in zip(nestedTypes, nestedEnumNames(of: nestedTypes.map(\.type), instantiables: instantiables)) {
				var name = name
				while !takenTypeNames.insert(name).inserted {
					name = "\(name)_".spelledAsJoinedIdentifier
				}
				enumTypeNameByDescribed.setValue(name, for: current)
				enumTypeByDescribed.setValue(SeamSignature.ScopeEnum.nestedType(named: name, in: rootTypeName), for: current)
			}
			// A payload struct's name is taken from its case, as is the name of the empty struct a builder struct's member of a
			// case that carries no values takes.
			for current in familyDescribed {
				let valuesTypeNames = zip(draftCases(of: current.type, isSendable: isSendable), caseNamesByDescribed[current, default: []]).map { _, caseName in
					var valuesTypeName = "\(caseName)_Values".spelledAsJoinedIdentifier
					while takenTypeNames.contains(valuesTypeName) {
						valuesTypeName = "\(valuesTypeName)_".spelledAsJoinedIdentifier
					}
					return valuesTypeName
				}
				valuesTypeNamesByDescribed.setValue(valuesTypeNames, for: current)
			}
		}
		func rootTypeName(isSendable: Bool) -> String {
			isSendable ? rootTypeNames.sendable : rootTypeNames.plain
		}
		func key(of current: Described) -> SeamSignature.ScopeEnum.Key {
			SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: current.isSendable, describedType: current.type == seamType ? nil : current.type)
		}

		// The enums: the plain family's, its root declared where a case of either family leads to a plain enum, then the
		// `@Sendable` family's.
		var result = ScopeEnumsByType()
		var casesByProperty = TableByKey<CaseOfProperty, SeamSignature.ScopeEnum.Case>()
		var caseIndexByProperty = TableByKey<CaseOfProperty, (enumIndex: Int, caseIndex: Int)>()
		let plainRoot = Described(type: seamType, isSendable: false)
		let declaresPlainRoot = described.contains { !$0.isSendable }
		var orderedDescribed = described.filter { !$0.isSendable }
		if declaresPlainRoot, !describedSet.contains(plainRoot) {
			orderedDescribed.insert(plainRoot, at: 0)
			enumTypeNameByDescribed.setValue(rootTypeNames.plain, for: plainRoot)
		}
		orderedDescribed += described.filter(\.isSendable)
		for current in orderedDescribed {
			guard let typeName = enumTypeNameByDescribed[current] else { continue }
			var cases = [SeamSignature.ScopeEnum.Case]()
			let caseNames = caseNamesByDescribed[current, default: []]
			let valuesTypeNames = valuesTypeNamesByDescribed[current, default: []]
			for (index, draftCase) in draftCases(of: current.type, isSendable: current.isSendable).enumerated() {
				let memberValuesTypeName = valuesTypeNames[index]
				let values: SeamSignature.ScopeEnum.Values? = if let fields = draftCase.fields {
					SeamSignature.ScopeEnum.Values(typeName: memberValuesTypeName, fields: fields, labelsBoundLater: draftCase.labelsBoundLater)
				} else {
					nil
				}
				let kind: SeamSignature.ScopeEnum.Case.Kind
				switch draftCase.kind {
				case .place:
					// Filled in below, in the order the builders reach the sites.
					kind = .place(sites: [])
				case let .nested(builtType, isSendable):
					let heldDescribed = Described(type: builtType, isSendable: isSendable)
					// The case spells the enum it holds as the enum is declared, the seam's own root enum among them.
					guard let heldEnumType = enumTypeByDescribed[heldDescribed] else { continue }
					kind = .nested(enumKey: key(of: heldDescribed), enumType: heldEnumType, isIndirect: false)
				case let .inner(innerKey):
					guard let innerEnum = reachedEnum(innerKey) else { continue }
					kind = .inner(enumKey: innerKey, enumType: innerEnum.type, isIndirect: false)
				case let .fill(filledBuilder, _, _, fulfiller, isSendable):
					// A fulfiller that is itself a call handing up an enum of the hole type: the case holds that call's enum.
					let handedUpKeys = handedUpKeyByFillOfProperty[FillOfProperty(type: current.type, property: draftCase.property, innerKey: filledBuilder.innerKey)]
					// Where that call's own fills lead on too, its level holds both.
					let hasLevel = fulfiller != seamType && enumTypeByDescribed[Described(type: fulfiller, isSendable: isSendable)] != nil
					if !hasLevel, let handedUpKey = isSendable ? handedUpKeys?.sendable : handedUpKeys?.plain, let handedUpEnum = reachedEnum(handedUpKey), let innerEnum = reachedEnum(filledBuilder.innerKey) {
						kind = .fill(innerKey: filledBuilder.innerKey, innerEnumType: filledBuilder.carriesInnerScope ? innerEnum.type : nil, enumKey: handedUpKey, enumType: handedUpEnum.type, isIndirect: false)
						break
					}
					let heldDescribed = Described(type: fulfiller, isSendable: isSendable)
					guard let heldEnumType = enumTypeByDescribed[heldDescribed], let innerEnum = reachedEnum(filledBuilder.innerKey) else { continue }
					// A case that leads to a `@Sendable` function inside the fill carries no value bound outside it, but for what
					// the seam that the fill builds is forwarded.
					kind = .fill(innerKey: filledBuilder.innerKey, innerEnumType: filledBuilder.carriesInnerScope ? innerEnum.type : nil, enumKey: key(of: heldDescribed), enumType: heldEnumType, isIndirect: false)
				}
				var enumCase = SeamSignature.ScopeEnum.Case(name: caseNames[index], kind: kind, values: values, memberValuesTypeName: memberValuesTypeName)
				enumCase.property = draftCase.property
				let caseOfProperty = CaseOfProperty(described: current, property: draftCase.property, isSendableBeneath: draftCase.isSendableBeneath, filledBuilder: draftCase.filledBuilder)
				casesByProperty.setValue(enumCase, for: caseOfProperty)
				caseIndexByProperty.setValue((result.enums.count, cases.count), for: caseOfProperty)
				cases.append(enumCase)
			}
			result.enums.append(SeamSignature.ScopeEnum(
				key: key(of: current),
				typeName: typeName,
				rootTypeName: current.type == seamType ? nil : rootTypeName(isSendable: current.isSendable),
				builderLabel: current.isSendable ? builderLabels.sendable : builderLabels.plain,
				cases: cases,
				describesActor: (current.type == seamType ? seam : instantiables[current.type])?.declarationType == .actorType,
			))
		}

		if !bindsReceivesAgain {
			markLevelsKeptByActors(in: &result.enums, instantiables: instantiables)
		}

		// Each place and call, by the cases on its path. A path's steps are cases of the `@Sendable` family down to the
		// innermost `@Sendable` function on it, which carry at most what a called seam is forwarded; beneath that function,
		// cases of the plain family, each of whose payload the seam's tree binds before building the step's property, and the
		// place's or the call's own case. A step of a call whose fill leads on is the call's case for the builder filled,
		// which carries, beneath the innermost `@Sendable` function, the scope value the inner seam handed the fill.
		var sitesByCase = TableByKey<CaseOfProperty, [SeamSignature.Hole.Site]>()
		/// The step of `caseOfProperty`'s case, whose payload the seam's tree binds before building the last property of
		/// `bindingPrefix`, or builds where the place or the call is, when `bindingPrefix` is `nil`.
		/// Where the enum declares a builder struct, the step's member is called at the top of the property's own builder
		/// function when the case is a `@Sendable` enum's and `buildsInSendableFunction` (see `RouteStep.Member`).
		func routeStep(of caseOfProperty: CaseOfProperty, bindingPrefix: [Property]?, buildsInSendableFunction: Bool) -> SeamRouteStepAndMember? {
			guard let enumCase = casesByProperty[caseOfProperty] else { return nil }
			var innerScope: SeamSignature.Hole.RouteStep.InnerScope?
			if case let .fill(innerKey, _?, _, fillLevelEnumType, _) = enumCase.kind, let bindingPrefix {
				// A fill is handed the struct of its own level, which the called seam's or public mock's struct the case's member
				// returns builds at the place.
				let carriedType = ReservedName.levelType(ofEnum: fillLevelEnumType, built: builderBuiltType)
				innerScope = .init(callPathLength: bindingPrefix.count, innerKey: innerKey, enumType: carriedType, builderLabel: reachedEnum(innerKey)?.builderLabel ?? "", name: "")
			}
			let leadsIntoFill = caseOfProperty.filledBuilder != nil
			let enumType = enumTypeByDescribed[caseOfProperty.described]
			// What a member returns: the builder struct of the enum the case holds, which a place's case, the last on its
			// route, does not.
			let heldEnumType = SeamSignature.ScopeEnum.heldEnumType(of: enumCase)
			var member: SeamSignature.Hole.RouteStep.Member?
			// Deliberate gap: a loop's level re-entered through a cycle-closing scope calls no member of its own, and re-enters
			// the function built at its first opening with the struct bound there, which carries nothing bound above the
			// reopened level. A read of such a value stays rejected (`declarationBoundOnCycleReentry`); do not lift that
			// rejection before the member exists.
			if bindsReceivesAgain, let bindingPrefix, let enumType, let memberValuesTypeName = enumCase.memberValuesTypeName, let heldEnumType {
				member = .init(
					bindingName: "",
					valuesType: .nested(name: memberValuesTypeName, parentType: enumType, generics: []),
					fields: enumCase.values?.fields ?? [],
					levelType: ReservedName.levelType(ofEnum: heldEnumType, built: builderBuiltType),
					bindingPathLength: bindingPrefix.count,
					isCalledInsideFunction: caseOfProperty.described.isSendable && buildsInSendableFunction,
				)
			}
			guard let values = enumCase.values, let enumType else {
				return SeamRouteStepAndMember(step: SeamSignature.Hole.RouteStep(caseName: enumCase.name, values: nil, innerScope: innerScope, leadsIntoFill: leadsIntoFill), member: member)
			}
			return SeamRouteStepAndMember(
				step: SeamSignature.Hole.RouteStep(
					caseName: enumCase.name,
					values: .init(bindingName: "", type: .nested(name: values.typeName, parentType: enumType, generics: []), fields: values.fields),
					innerScope: innerScope,
					leadsIntoFill: leadsIntoFill,
				),
				member: member,
			)
		}
		/// Records the node of the seam's graph that `step`, the step of `caseOfProperty`'s case on a route, binds its member
		/// and its inner scope at, under the path the route binds them at, `bindingPrefix`, which names them
		/// (`memberBindingNames(of:reservedNames:)`, `innerScopeNames`); `pathLength` is the step's own
		/// (`ReachedStep.pathLength`).
		func recordBindings(of step: SeamSignature.Hole.RouteStep, member: SeamSignature.Hole.RouteStep.Member?, caseOfProperty: CaseOfProperty, pathLength: Int, bindingPrefix: [Property]?, isSendableRoute: Bool) {
			guard let bindingPrefix else { return }
			let node = BindingNode(
				type: caseOfProperty.described.type,
				isSendableEnum: caseOfProperty.described.isSendable,
				property: caseOfProperty.property,
				caseName: step.caseName,
				bindingOffset: bindingPrefix.count - pathLength,
			)
			if let innerScope = step.innerScope {
				result.innerScopeNodesByKey[InnerScopeKey(callPath: bindingPrefix, innerKey: innerScope.innerKey, enumType: innerScope.enumType), default: []].insert(node)
			}
			if member != nil {
				result.memberBindingKeysByFamily[isSendableRoute, default: [:]][ValuesBindingKey(path: bindingPrefix, caseName: step.caseName), default: []].insert(node)
			}
		}
		// The step of each edge, or `nil` where its case is missing, which ends every route through it.
		var stepByEdge = TableByKey<RouteEdge, SeamRouteStepAndMember?>()
		for reached in reached {
			let count = reached.steps.count
			guard count > 0 else { continue }
			// The routes the place or call takes: one per inner family a call hands up, the inner `@Sendable` enum's through
			// `@Sendable` cases all the way.
			var routes = [(innerKey: SeamSignature.ScopeEnum.Key?, isAllSendable: Bool)]()
			if let call = reached.call {
				if let innerKey = innerKey(handedUpBy: call, isSendable: false) {
					routes.append((innerKey, false))
				}
				if let innerKey = innerKey(handedUpBy: call, isSendable: true) {
					routes.append((innerKey, true))
				}
			} else {
				routes.append((nil, false))
			}
			for (innerKey, isAllSendable) in routes {
				// The index of the innermost property built in a `@Sendable` function of its own, every step before which is a
				// `<label>_Sendable` case.
				let innermostSendableIndex = isAllSendable ? count : reached.steps.lastIndex(where: \.buildsInSendableFunction)
				// A call that fills a place ends on the case of its own level, where its type has one in the route's family there.
				var reachedSteps = reached.steps
				if let stepOfLevel = reached.stepOfFulfillersLevel {
					let isSendable = isAllSendable || innermostSendableIndex == count
					let caseOfLevel = CaseOfProperty(
						described: Described(type: stepOfLevel.type, isSendable: isSendable),
						property: stepOfLevel.property,
						isSendableBeneath: isSendable,
						filledBuilder: isSendable ? stepOfLevel.filledBuilder?.withoutInnerScope : stepOfLevel.filledBuilder,
					)
					if casesByProperty[caseOfLevel] != nil {
						reachedSteps.append(stepOfLevel)
					}
				}
				let innermostSendableStep = isAllSendable ? reachedSteps.count : innermostSendableIndex
				var steps = [SeamSignature.Hole.RouteStep]()
				// The member call each of `steps` makes, in its order.
				var members = [SeamSignature.Hole.RouteStep.Member?]()
				for (index, reachedStep) in reachedSteps.enumerated() {
					let type = reachedStep.type
					let property = reachedStep.property
					let caseOfProperty = if let innermostSendableStep, index < innermostSendableStep {
						CaseOfProperty(described: Described(type: type, isSendable: true), property: property, isSendableBeneath: true, filledBuilder: reachedStep.filledBuilder?.withoutInnerScope)
					} else if let innermostSendableStep, index == innermostSendableStep {
						CaseOfProperty(described: Described(type: type, isSendable: true), property: property, isSendableBeneath: false, filledBuilder: reachedStep.filledBuilder)
					} else {
						CaseOfProperty(described: Described(type: type, isSendable: false), property: property, isSendableBeneath: false, filledBuilder: reachedStep.filledBuilder)
					}
					// A call that is itself the fulfiller of a fill ends on the case of the call it fills, whose member is bound as a
					// step's before that call, and is handed the struct of the fill's own level.
					let isFulfillingCall = (reached.call != nil || reached.reentersEnclosingFill) && index == reachedSteps.count - 1 && reachedStep.filledBuilder != nil
					// Where the call is built in a `@Sendable` function, the fill's own included, its member is called at the top of
					// the call's own builder function, inside that function: bound at the calling scope, before the fill, it would be
					// a plain struct a `@Sendable` function captures.
					// Likewise a call's case for a fill whose fulfiller builds its type in a `@Sendable` builder function of its own: the
					// case carries no inner scope, and the plain struct its member returns is called at the top of that function, which a
					// place inside the fill reads it in.
					let isBoundInsideFulfillersFunction = index < reachedSteps.count - 1
						&& caseOfProperty.described.isSendable
						&& !caseOfProperty.isSendableBeneath
						&& reachedStep.filledBuilder?.carriesInnerScope == false
					let bindingPrefix: [Property]? = if isFulfillingCall, caseOfProperty.described.isSendable, reachedStep.buildsInSendableFunction {
						reached.sitePath
					} else if isBoundInsideFulfillersFunction {
						Array(reached.sitePath.prefix(reachedSteps[index + 1].pathLength - 1))
					} else if index < reachedSteps.count - 1 || isFulfillingCall {
						Array(reached.sitePath.prefix(reachedStep.pathLength))
					} else {
						nil
					}
					let buildsInSendableFunction = reachedStep.buildsInSendableFunction || isBoundInsideFulfillersFunction
					// The step is the edge's, whatever path leads to it, but for where its member and inner scope are bound
					// (`SeamRouteStepAndMember.atBindingPathLength(_:)`): each edge's step is computed once, and every route through the
					// edge reads it, bound at the route's own path length.
					let edge = RouteEdge(
						holeType: holeType,
						type: type,
						isSendableEnum: caseOfProperty.described.isSendable,
						property: property,
						isSendableBeneath: caseOfProperty.isSendableBeneath,
						filledBuilder: caseOfProperty.filledBuilder,
						buildsInSendableFunction: buildsInSendableFunction,
						isSendableRoute: innermostSendableStep != nil,
						bindsPayload: bindingPrefix != nil,
					)
					let stepOfEdge: SeamRouteStepAndMember?
					if let storedStep = stepByEdge[edge] {
						stepOfEdge = storedStep
					} else {
						stepOfEdge = routeStep(of: caseOfProperty, bindingPrefix: bindingPrefix, buildsInSendableFunction: buildsInSendableFunction)?.atBindingPathLength(0)
						stepByEdge.setValue(stepOfEdge, for: edge)
					}
					guard let stepOfEdge else { break }
					let boundStep = stepOfEdge.atBindingPathLength(bindingPrefix?.count ?? 0)
					let step = boundStep.step
					let member = boundStep.member
					recordBindings(of: step, member: member, caseOfProperty: caseOfProperty, pathLength: reachedStep.pathLength, bindingPrefix: bindingPrefix, isSendableRoute: innermostSendableStep != nil)
					if index < reachedSteps.count - 1 {
						steps.append(step)
						members.append(member)
						continue
					}
					// A call that re-enters an enclosing call's fill is handed what its case's member returns, the called seam's struct,
					// which the enclosing call's level function takes.
					if isFulfillingCall, reached.reentersEnclosingFill, let filledBuilder = reachedStep.filledBuilder {
						result.callRoutes.append(SeamSignature.CallRoute(
							sitePath: reached.sitePath,
							innerKey: filledBuilder.innerKey,
							rootKey: SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: innermostSendableStep != nil),
							route: steps + [step],
							routeMembers: members + [member],
							caseName: "",
							reentersEnclosingFill: true,
						))
						break
					}
					if isFulfillingCall, let innerKey {
						result.callRoutes.append(SeamSignature.CallRoute(
							sitePath: reached.sitePath,
							innerKey: innerKey,
							rootKey: SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: innermostSendableStep != nil),
							route: steps + [step],
							routeMembers: members + [member],
							caseName: "",
							handsFillLevelStruct: true,
						))
						break
					}
					// Every edge of a path to a place is left in the graph, so each step has its case.
					guard let enumTypeName = enumTypeNameByDescribed[caseOfProperty.described], let enumCase = casesByProperty[caseOfProperty], let enumIndex = caseIndexByProperty[caseOfProperty]?.enumIndex else { break }
					let ownerRootTypeName = type == seamType ? nil : rootTypeName(isSendable: caseOfProperty.described.isSendable)
					if reached.call != nil, let innerKey {
						result.callRoutes.append(SeamSignature.CallRoute(
							sitePath: reached.sitePath,
							innerKey: innerKey,
							rootKey: SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: innermostSendableStep != nil),
							route: steps,
							routeMembers: members,
							caseName: enumCase.name,
							memberValuesType: enumCase.memberValuesTypeName.flatMap { memberValuesTypeName in
								enumTypeByDescribed[caseOfProperty.described].map { .nested(name: memberValuesTypeName, parentType: $0, generics: []) }
							},
						))
					} else {
						let site = SeamSignature.Hole.Site(seamType: seamType, path: reached.sitePath)
						sitesByCase[caseOfProperty, default: []].append(site)
						result.enumPlaceBySite[site] = SeamSignature.Hole.EnumPlace(
							nestedByTypeIn: enumTypeName,
							levelKey: result.enums[enumIndex].key,
							rootEnumTypeName: ownerRootTypeName,
							caseName: enumCase.name,
							valuesTypeName: enumCase.values?.typeName,
							memberValuesTypeName: enumCase.memberValuesTypeName,
							isBuiltBySendableBuilder: innermostSendableStep != nil,
							route: steps,
							values: enumCase.values?.fields ?? [],
						)
						if bindsReceivesAgain {
							result.routeMembersBySite[site] = members
						}
					}
				}
			}
		}
		for (caseOfProperty, sites) in zip(sitesByCase.keys, sitesByCase.values) {
			guard let (enumIndex, caseIndex) = caseIndexByProperty[caseOfProperty] else { continue }
			result.enums[enumIndex].cases[caseIndex].kind = .place(sites: sites)
		}
		return result
	}

	/// The name of each of `types`' enums nested by type: `<Type>_Scope`, the type spelled as the seam's module spells it.
	/// A caller's run computes the seam's tree over the declarations the seam's module sees, which spell its types as that
	/// module does, so a caller that declares a type of the same name names the enum the seam's module declares
	/// (`SafeDIToolSeamScopeByTypeTests`). Two types of one name are both named apart, by their module and then in the order
	/// of their spelling, so a name never depends on the order the types are met in.
	private static func nestedEnumNames(of types: [TypeDescription], instantiables: [TypeDescription: Instantiable]) -> [String] {
		let stems = types.map(\.asIdentifier.spelledWithoutBackticks)
		var names = stems
		var indicesByStem = [String: [Int]]()
		for (index, stem) in stems.enumerated() {
			indicesByStem[stem, default: []].append(index)
		}
		for indices in indicesByStem.values where indices.count > 1 {
			let ordered = indices.sorted { (instantiables[types[$0]]?.moduleName ?? "", types[$0].asSource) < (instantiables[types[$1]]?.moduleName ?? "", types[$1].asSource) }
			var taken = Set<String>()
			for index in ordered {
				var name = instantiables[types[index]]?.moduleName.map { "\($0)_\(stems[index])" } ?? stems[index]
				while !taken.insert(name).inserted {
					name += "_"
				}
				names[index] = name
			}
		}
		return names.map { "\($0)_Scope".spelledAsIdentifier }
	}

	/// A parameter of the builder function a lazy cycle closes on that a level nested by type carries: the property, in the
	/// form the builds that take it bind, and the receive a fill's reader is told declares it.
	struct LevelCycleParameter {
		let property: Property
		/// The type whose receive of the label the function's body meets first (`CycleParameter.Receiver.chain`'s last).
		let receivingType: TypeDescription?
		/// Where that receive is declared.
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// The parameters of the builder function a lazy cycle closes on (`CycleParameter`) that any build of each type in the
	/// tree `root` roots declares, inside every fill whose code is generated too, by type, in the order the builds first
	/// declare them. A level nested by
	/// type carries each (`levelDeclarations`). A build whose function takes it binds the field from the parameter, so a
	/// place built inside such a function is handed the value the function was passed, as inline's place reads it, never the
	/// caller's, which the enum's chain, the first build's, would otherwise lead a fill to. A build whose function does not
	/// take it binds the field as the type's tree reads the label there, from the nearest declaration or the seam's
	/// parameter, so it holds what inline reads: the label itself, or the instance of the `LazilyInstantiated` it names
	/// where that is the seam's deferred parameter or a lazily instantiated declaration
	/// (`SeamHoles.valuesArguments(of:readingInstancesOf:)`). Every build takes a label in one form: a parameter's form
	/// follows from the receivers in the type's own tree, which every build shares. A build in a `@Sendable` function counts
	/// as any other: its function binds its parameters.
	static func cycleParametersOfAnyBuild(inTreeRootedAt root: some SeamShapingNode) -> [TypeDescription: [LevelCycleParameter]] {
		var parametersByType = [TypeDescription: [LevelCycleParameter]]()
		var generatorsToVisit = [root]
		// Scopes that build one type alike share its children, so each is visited once, whatever ways lead to it.
		var generatorsMet = Set<ObjectIdentifier>()
		while let generator = generatorsToVisit.popLast() {
			guard generatorsMet.insert(ObjectIdentifier(generator)).inserted else { continue }
			GenerationWork.record(1, by: .walkingTreeForBuilders)
			for child in generator.children where child.holeSite == nil && !child.closesPropertyCycle {
				// A fill whose code is generated builds a type whose levels are as any other's.
				guard child.fillHole == nil else {
					if child.fillEmitsCode {
						generatorsToVisit.append(child)
					}
					continue
				}
				guard let type = child.builtInstantiable?.concreteInstantiable else { continue }
				generatorsToVisit.append(child)
				guard child.declaresCycleParameters else { continue }
				var parameters = parametersByType[type, default: []]
				for parameter in child.levelCycleParameters where !parameters.contains(where: { $0.property.label == parameter.property.label }) {
					parameters.append(parameter)
				}
				parametersByType[type] = parameters
			}
		}
		return parametersByType
	}

	/// The properties the builder function of any build of each type in the tree `root` roots rebinds as a member of a loop
	/// of builders among its scope's children (`ScopeGenerator.reboundProperties`), inside every fill whose code is generated
	/// too, by type, in the order the builds first rebind them. A level nested by type carries each (`levelDeclarations`), as
	/// `fields(of:)` declares the rebinding on a place's path. A build whose function rebinds it binds the field from that
	/// wrapper, so a place built inside the function is handed the wrapper inline's place reads, never the sibling's own. A
	/// build whose function does not binds the field from the label as Swift sees it there, the nearest declaration, which
	/// the type's tree receives, and so reads inline. Where every receiver in the type's tree receives the label only if
	/// available, the field takes the optional form: a build whose function does not rebind it can bind the label from an
	/// optional declaration, and a wrapper converts to the optional form.
	///
	/// A library type the tree calls has no level here, so each type that fills one of its places carries what its builder
	/// function rebinds, unless the type forwards the label. That adds a field for each such label and fill. The field is
	/// optional where the type is also built beneath no such function, and left out where two calls rebind the label to
	/// different types. It is left out too where some such fill is built in a `@Sendable` function, which cannot capture a
	/// plain builder that is bound outside it: with the field, SafeDI would refuse an app in which nothing beneath the
	/// place reads the builder. A type of another module that reads a label left out is refused where it fills the place.
	static func reboundPropertiesOfAnyBuild(inTreeRootedAt root: some SeamShapingNode) -> [TypeDescription: [Property]] {
		var propertiesByType = [TypeDescription: [Property]]()
		// The types that fill a place, in the order the walk meets them.
		var fillTypes = [(type: TypeDescription, forwardedLabels: Set<String>, reboundByCalls: ReboundByCalls)]()
		var fillTypeIndexByType = [TypeDescription: Int]()
		var typesBuiltOutsideCalls = Set<TypeDescription>()
		var generatorsToVisit = [root]
		// Scopes that build one type alike share its children, so each is visited once, whatever ways lead to it.
		var generatorsMet = Set<ObjectIdentifier>()
		while let generator = generatorsToVisit.popLast() {
			guard generatorsMet.insert(ObjectIdentifier(generator)).inserted else { continue }
			GenerationWork.record(1, by: .walkingTreeForBuilders)
			for child in generator.children where child.holeSite == nil && !child.closesPropertyCycle {
				// A fill whose code is generated builds a type whose levels are as any other's.
				guard child.fillHole == nil else {
					if child.fillEmitsCode {
						generatorsToVisit.append(child)
					}
					continue
				}
				guard let type = child.builtInstantiable?.concreteInstantiable else { continue }
				generatorsToVisit.append(child)
				if generator.fillHole == nil {
					typesBuiltOutsideCalls.insert(type)
				}
				var properties = propertiesByType[type, default: []]
				for property in child.reboundProperties where !properties.contains(where: { $0.label == property.label }) {
					let isReceivedOnlyIfAvailable = child.onlyIfAvailableUnwrappedReceivedProperties.contains(property.asUnwrappedProperty)
					// A public mock can rebind what `mock()` takes, which is optional already: a second optional would let no fill
					// read the field, and its caller's check would not know the property by it.
					properties.append(isReceivedOnlyIfAvailable && !property.typeDescription.isOptional ? property.asOptionalProperty : property)
				}
				if !properties.isEmpty {
					propertiesByType[type] = properties
				}
				for fill in child.children where fill.fillHole != nil && fill.fillEmitsCode {
					for fulfiller in fill.children where fulfiller.fillHole == nil && fulfiller.holeSite == nil {
						guard let fillType = fulfiller.builtInstantiable else { continue }
						let index: Int
						if let known = fillTypeIndexByType[fillType.concreteInstantiable] {
							index = known
						} else {
							index = fillTypes.count
							fillTypeIndexByType[fillType.concreteInstantiable] = index
							GenerationWork.record(fillType.dependencies.count, by: .walkingTreeForBuilders)
							fillTypes.append((type: fillType.concreteInstantiable, forwardedLabels: Set(fillType.dependencies.filter { $0.source == .forwarded }.map(\.property.label)), reboundByCalls: ReboundByCalls()))
						}
						GenerationWork.record(1 + child.reboundProperties.count, by: .walkingTreeForBuilders)
						let forwardedLabels = fillTypes[index].forwardedLabels
						fillTypes[index].reboundByCalls.add(
							child.reboundProperties.filter { !forwardedLabels.contains($0.label) },
							inSendableFunction: child.buildsInSendableFunction(ofFill: fill) || fulfiller.buildsInSendableFunction,
						)
					}
				}
			}
		}
		for (type, _, reboundByCalls) in fillTypes {
			let own = propertiesByType[type, default: []]
			let ownLabels = Set(own.map(\.label))
			let carried = reboundByCalls.properties(isBuiltOutsideCalls: typesBuiltOutsideCalls.contains(type)).filter { !ownLabels.contains($0.label) }
			if !carried.isEmpty {
				propertiesByType[type] = own + carried
			}
		}
		return propertiesByType
	}

	/// What the builder functions of the library calls whose places one type fills rebind above it.
	private struct ReboundByCalls {
		/// Adds what one more call rebinds. `inSendableFunction` says whether the call’s fill is built in a `@Sendable` function.
		mutating func add(_ properties: [Property], inSendableFunction: Bool) {
			calls += 1
			for property in properties {
				let canBeRead = !inSendableFunction || property.propertyType.isSendable
				if let known = reboundByLabel[property.label] {
					reboundByLabel[property.label] = Rebound(property: known.property, calls: known.calls + 1, isCarried: known.isCarried && canBeRead && known.property == property)
				} else {
					labels.append(property.label)
					reboundByLabel[property.label] = Rebound(property: property, calls: 1, isCarried: canBeRead)
				}
			}
		}

		/// The properties that the type’s level carries: optional where some build of the type stands beneath no such property.
		/// None of a label that two calls rebind to different types, as one field holds one of them, or that some fill cannot
		/// capture.
		func properties(isBuiltOutsideCalls: Bool) -> [Property] {
			labels.compactMap { reboundByLabel[$0] }.filter(\.isCarried).map { rebound in
				isBuiltOutsideCalls || rebound.calls < calls ? rebound.property.asOptionalProperty : rebound.property
			}
		}

		private struct Rebound {
			let property: Property
			/// How many calls rebind the label.
			let calls: Int
			/// Whether every call rebinds the label to one type that its fill can read.
			let isCarried: Bool
		}

		private var calls = 0
		private var labels = [String]()
		private var reboundByLabel = [String: Rebound]()
	}

	/// The received properties a public mock binds again (`mockBindsAgain(receiving:beneath:)`) in any build of each type
	/// in the tree `root` roots, outside every fill, by type, in the type's declaration order. A level nested by type carries
	/// each (`levelDeclarations`), as `fields(of:)` declares it on a place's path. A build that binds it again binds the field
	/// from that binding, so a place beneath it is handed the value the type received, as inline's place reads it, never the
	/// farther declaration of the label the binding hides. A build that does not binds the field from the label as Swift
	/// sees it there, the nearest declaration, which provides the form the type receives, and so reads inline.
	///
	/// A receive of a form the root binds only under a name apart (`id_Badge`), with no type on a fill's path that receives
	/// that form, leaves the fill's own receive of it unprovided: the place is passed up, and the caller's builder can capture
	/// the value. `fields(of:)` decides the same way.
	static func receivesBoundAgainOfAnyBuild(inTreeRootedAt root: some SeamShapingNode, rootFields: [Property], namesApartAtRoot: PublicMockRootLevel.NamesApart) -> [TypeDescription: [Property]] {
		// The nearest declaration of each label above each scope, as `fields(of:)` declares them on a place's path: the root's
		// children, then each scope's forwarded properties, its builder function's cycle parameters, the receives the mock
		// binds again and its children.
		func declaring(_ properties: some Sequence<Property>, in nearestDeclarations: inout [String: Property]) {
			for property in properties {
				nearestDeclarations[property.label] = property
			}
		}
		// The root level's fields, the bindings `mock()` holds under their bare labels before its tree, come first. A label only
		// names apart bind there (`PublicMockRootLevel.NamesApart.labels`) has no declaration: each receiver of it binds it again
		// from the binding of its form. Nor does a child declare a label a field holds.
		var rootDeclarations = [String: Property]()
		declaring(rootFields, in: &rootDeclarations)
		let rootFieldLabels = Set(rootFields.map(\.label))
		// A child the mock promotes is declared as the non-optional value the root binds (`mockRootBinding(ofChild:of:)`).
		let rootChildren = root.children.compactMap(\.property).filter { !namesApartAtRoot.labels.contains($0.label) && !rootFieldLabels.contains($0.label) }
		declaring(root.builtInstantiable.map { mockedType in rootChildren.map { mockRootBinding(ofChild: $0, of: mockedType) } } ?? rootChildren, in: &rootDeclarations)
		let tree = BuildsOfTree(beneath: root)
		// What a build binds of one label depends on that label's nearest declaration alone, so each label is followed by
		// itself: with the declarations of all the labels held together, layers of types that each declare a value of their own
		// doubled the builds with every layer. Only a label that some receive can't read from some declaration, or that names
		// apart alone bind, is followed.
		var boundAgain = Set<BoundReceive>()
		for label in tree.labelsWithSeveralForms(besides: rootDeclarations).union(namesApartAtRoot.labels) {
			var buildsToVisit = tree.rootBuilds.map { AnsweredBuild(build: $0, nearestDeclaration: rootDeclarations[label]) }
			var visited = Set<AnsweredBuild>()
			while let answered = buildsToVisit.popLast() {
				guard visited.insert(answered).inserted else { continue }
				GenerationWork.record(1, by: .walkingTreeForBuilders)
				let build = tree.builds[answered.build]
				var nearestDeclaration = build.declaredBeforeReceives[label] ?? answered.nearestDeclaration
				// A wrapper the root binds apart is handed by name, never bound again.
				if let receive = build.receives[label], !namesApartAtRoot.wrappers.contains(receive.property),
				   nearestDeclaration.map({ mockBindsAgain(receiving: receive, beneath: $0) }) ?? namesApartAtRoot.labels.contains(label)
				{
					nearestDeclaration = receive.property
					boundAgain.insert(BoundReceive(type: build.type, property: receive.property))
				}
				nearestDeclaration = build.declaredByChildren[label] ?? nearestDeclaration
				buildsToVisit += build.children.map { AnsweredBuild(build: $0, nearestDeclaration: nearestDeclaration) }
			}
		}
		// Every build of a type has its dependencies, so the type's are kept in their declaration order, whichever build binds
		// each again.
		var propertiesByType = [TypeDescription: [Property]]()
		for build in tree.builds where propertiesByType[build.type] == nil {
			let properties = build.dependencyProperties.filter { boundAgain.contains(BoundReceive(type: build.type, property: $0)) }
			if !properties.isEmpty {
				propertiesByType[build.type] = properties
			}
		}
		return propertiesByType
	}

	/// A receive that some build of a type binds again.
	private struct BoundReceive: Hashable {
		let type: TypeDescription
		let property: Property
	}

	/// A build of a tree (`BuildsOfTree.builds`), beneath one nearest declaration of a label, or beneath none.
	private struct AnsweredBuild: Hashable {
		let build: Int
		let nearestDeclaration: Property?
	}

	/// What each build of a tree outside its fills declares and receives, by label. A tree read from facts shares a node among
	/// the routes that build one subtree, which is one build here.
	private struct BuildsOfTree {
		init<Node: SeamShapingNode>(beneath root: Node) {
			var indexByNode = [ObjectIdentifier: Int]()
			var nodes = [(node: Node, instantiable: Instantiable)]()
			var builds = [Build]()
			func indicesOfBuilds(among children: [Node]) -> [Int] {
				children.compactMap { child in
					guard child.fillHole == nil, child.holeSite == nil, !child.closesPropertyCycle, let instantiable = child.builtInstantiable else { return nil }
					let index = indexByNode[ObjectIdentifier(child), default: nodes.count]
					if index == nodes.count {
						indexByNode[ObjectIdentifier(child)] = index
						nodes.append((child, instantiable))
					}
					return index
				}
			}
			rootBuilds = indicesOfBuilds(among: root.children)
			while builds.count < nodes.count {
				let (node, instantiable) = nodes[builds.count]
				GenerationWork.record(1, by: .walkingTreeForBuilders)
				let children = node.children
				builds.append(Build(of: instantiable, node: node, children: children, childBuilds: indicesOfBuilds(among: children)))
			}
			self.builds = builds
		}

		/// The builds the root's children are.
		let rootBuilds: [Int]
		let builds: [Build]

		/// The labels of which some receive in the tree can't be read from some declaration there or among `rootDeclarations`
		/// (`mockBindsAgain(receiving:beneath:)`): no build binds a receive of any other label again.
		func labelsWithSeveralForms(besides rootDeclarations: [String: Property]) -> Set<String> {
			var declarationsByLabel = rootDeclarations.mapValues { Set([$0]) }
			for build in builds {
				for (label, property) in build.declaredBeforeReceives {
					declarationsByLabel[label, default: []].insert(property)
				}
				for (label, property) in build.declaredByChildren {
					declarationsByLabel[label, default: []].insert(property)
				}
			}
			var receivesByLabel = [String: Set<Receive>]()
			for build in builds {
				for (label, dependency) in build.receives {
					receivesByLabel[label, default: []].insert(Receive(property: dependency.property, source: dependency.source))
				}
			}
			return Set(receivesByLabel.lazy.filter { label, receives in
				let declarations = declarationsByLabel[label, default: []]
				return receives.contains { receive in
					declarations.contains { mockBindsAgain(receiving: Dependency(property: receive.property, source: receive.source), beneath: $0) }
				}
			}.map(\.key))
		}

		/// A receive as `mockBindsAgain(receiving:beneath:)` reads it.
		private struct Receive: Hashable {
			let property: Property
			let source: Dependency.Source
		}

		struct Build {
			init<Node: SeamShapingNode>(of instantiable: Instantiable, node: Node, children: [Node], childBuilds: [Int]) {
				type = instantiable.concreteInstantiable
				let dependencies = instantiable.dependencies
				dependencyProperties = dependencies.map(\.property)
				// A scope that closes no cycle declares every parameter of its builder function a lazy cycle closes on.
				declaredBeforeReceives = Self.lastByLabel(dependencies.filter { $0.source == .forwarded }.map(\.property) + node.levelCycleParameters.map(\.property))
				receives = Dictionary(dependencies.lazy.filter(\.source.isReceived).map { ($0.property.label, $0) }) { $1 }
				declaredByChildren = Self.lastByLabel(children.compactMap(\.property))
				self.children = childBuilds
			}

			let type: TypeDescription
			let dependencyProperties: [Property]
			/// What the build declares before its receives are bound: its forwarded properties, then its builder function's cycle
			/// parameters.
			let declaredBeforeReceives: [String: Property]
			let receives: [String: Dependency]
			let declaredByChildren: [String: Property]
			let children: [Int]

			private static func lastByLabel(_ properties: [Property]) -> [String: Property] {
				Dictionary(properties.map { ($0.label, $0) }) { $1 }
			}
		}
	}

	/// What `scopeEnumsByType` reads alike for every hole type of one tree: the hole type of each place by its owner and
	/// property, and what any build of each type binds again (cycle parameters, rebound properties, receives a mock binds
	/// again), each found by a walk of the whole tree; and each type's level declarations and children by property, which
	/// depend only on the build and the tree. `shapedBuilders` makes one for its tree and hands it to each hole type in turn,
	/// so the walks run once and each level is declared once, not once per hole type: computed per hole type, they grew with
	/// the hole types times the tree, which is the hole types squared for a public mock whose type declares every hole.
	/// It holds no reference type but the generators its memos are keyed by, and is used in one synchronous loop.
	struct LevelsOfEveryHoleType<Node: SeamShapingNode> {
		init(
			generator: Node,
			holes: some Sequence<SeamSignature.Hole>,
			parameters: [SeamSignature.Parameter],
			bindsReceivesAgain: Bool,
			namesApartAtRoot: PublicMockRootLevel.NamesApart,
		) {
			var holeTypeByOwnedProperty = [SeamDeclarationGraph.TypeAndProperty: SeamSignature.HoleType]()
			// Every site of one declaration builds one hole type.
			for hole in holes where hole.innerSeamType == nil {
				holeTypeByOwnedProperty[SeamDeclarationGraph.TypeAndProperty(type: hole.ownerType, property: hole.property)] = hole.holeType
			}
			self.holeTypeByOwnedProperty = holeTypeByOwnedProperty
			cycleParametersOfAnyBuild = DependencyTreeGenerator.cycleParametersOfAnyBuild(inTreeRootedAt: generator)
			reboundPropertiesOfAnyBuild = DependencyTreeGenerator.reboundPropertiesOfAnyBuild(inTreeRootedAt: generator)
			receivesBoundAgainOfAnyBuild = bindsReceivesAgain
				? DependencyTreeGenerator.receivesBoundAgainOfAnyBuild(inTreeRootedAt: generator, rootFields: parameters.map(\.property), namesApartAtRoot: namesApartAtRoot)
				: [:]
			// A mock's root declares no child of a label its root level's fields hold, or one that only names apart bind.
			// Deliberate gap: a public mock has no level for a call that fills a place, whose own fills' places it leaves out
			// (`placesAndCalls(in:reenteredFillsByKey:fulfillersHaveLevels:)`).
			fulfillersHaveLevels = !bindsReceivesAgain
			labelsNoRootChildDeclares = bindsReceivesAgain ? namesApartAtRoot.labels.union(parameters.map(\.property.label)) : []
		}

		/// What each library type the tree calls is forwarded, which every hole type's cases for its calls carry, kept from the
		/// first that asks: worked out for each hole type, it would grow with the values times the hole types.
		fileprivate var forwardedFieldsByCalledSeam = [TypeDescription: [SeamSignature.Hole.Field]]()

		/// The path at which each library type the tree calls first holds a place of each hole type, kept from the first call that
		/// asks.
		private var firstPathsByCalledSeam = [TypeDescription: [SeamSignature.HoleType: [Int]]]()

		/// A root enum’s place in the order in which the type a call builds first holds a place of each, and the label of the builder
		/// that is handed it.
		typealias RootEnumPosition = (index: Int, builderLabel: String)

		/// What `positionsOfRootEnumKeys(of:calledBy:instantiables:)` found for each call. It is kept for each tree, never for the
		/// module, because which builders a call passes is the tree’s, and it grows with those builders alone.
		private var rootEnumPositionsByCall = [ObjectIdentifier: [SeamSignature.ScopeEnum.Key: RootEnumPosition]]()

		/// The paths to the places of the libraries that the tree calls.
		private var placePaths = LibraryPlacePaths()

		/// The positions of the root enums of `calledBuilders`, which `call` passes (`rootEnumKeys(of:)`), by the path to the place
		/// at which the called type’s tree first holds each one’s hole type. The builders are listed by label, which spells the hole
		/// type, so what follows the order of the cases (the name of a function that several reach) would change with how the
		/// library’s types are named. Puts the builders of a call in order once, and reads each place of a called type once,
		/// however many calls and hole types ask.
		fileprivate mutating func positionsOfRootEnumKeys(of calledBuilders: CalledBuilders, calledBy call: Node, instantiables: [TypeDescription: Instantiable]) -> [SeamSignature.ScopeEnum.Key: RootEnumPosition] {
			if let positions = rootEnumPositionsByCall[ObjectIdentifier(call)] {
				return positions
			} else {
				let keys = DependencyTreeGenerator.rootEnumKeys(of: calledBuilders)
				GenerationWork.record(keys.count, by: .declaringLevelsOfHoleTypes)
				let firstPaths = keys.count > 1 ? firstPaths(of: calledBuilders, calledBy: call, instantiables: instantiables) : [:]
				let ordered = keys.enumerated().sorted { first, second in
					let (firstPath, secondPath) = (firstPaths[first.element.key.holeType] ?? [], firstPaths[second.element.key.holeType] ?? [])
					return firstPath == secondPath ? first.offset < second.offset : firstPath.lexicographicallyPrecedes(secondPath)
				}
				let positions = Dictionary(ordered.enumerated().map { ($0.element.element.key, (index: $0.offset, builderLabel: $0.element.element.builderLabel)) }, uniquingKeysWith: { first, _ in first })
				rootEnumPositionsByCall[ObjectIdentifier(call)] = positions
				return positions
			}
		}

		/// The path at which the type that `call` builds first holds a place of each hole type.
		private mutating func firstPaths(of calledBuilders: CalledBuilders, calledBy call: Node, instantiables: [TypeDescription: Instantiable]) -> [SeamSignature.HoleType: [Int]] {
			guard let calledSeam = call.builtInstantiable?.concreteInstantiable else { return [:] }
			if let known = firstPathsByCalledSeam[calledSeam] {
				return known
			} else {
				var found = [SeamSignature.HoleType: [Int]]()
				for hole in calledBuilders.holes {
					let path = placePaths.pathAsDeclared(to: hole, instantiables: instantiables)
					GenerationWork.record(path.count, by: .declaringLevelsOfHoleTypes)
					if found[hole.holeType].map({ path.lexicographicallyPrecedes($0) }) ?? true {
						found[hole.holeType] = path
					}
				}
				firstPathsByCalledSeam[calledSeam] = found
				return found
			}
		}

		/// What the root hands on to each library type it calls (`fieldsHandedOn(toCall:among:)`), kept from the first hole type
		/// that asks, for the same reason.
		private var fieldsHandedOnByCalledSeam = [TypeDescription: [SeamSignature.Hole.Field]]()

		/// The values among `forwardedFields`, what the root is forwarded, that the case for the library type `call` builds
		/// takes, or `nil` where it takes none. What the called library is forwarded too, as one that builds itself again is, each
		/// place beneath reads from that library, so a builder that hands it on would keep a value nothing reads.
		///
		/// Where the root is forwarded more than `SeamCarrierValues.maximumPositionalValues` values, a call that is forwarded only
		/// some of them again takes all: the struct that holds them is one for the level, and calls that leave out different values
		/// would each spell a struct of nearly all of them.
		fileprivate mutating func fieldsHandedOn(toCall call: Node, among forwardedFields: [SeamSignature.Hole.Field]) -> [SeamSignature.Hole.Field]? {
			guard !forwardedFields.isEmpty, let calledSeam = call.builtInstantiable else { return nil }
			let fields: [SeamSignature.Hole.Field]
			if let known = fieldsHandedOnByCalledSeam[calledSeam.concreteInstantiable] {
				fields = known
			} else {
				let forwardedAgain = Set(calledSeam.dependencies.filter { $0.source == .forwarded }.map(\.property))
				let left = forwardedFields.filter { !forwardedAgain.contains($0.property) }
				GenerationWork.record(calledSeam.dependencies.count + forwardedFields.count, by: .declaringLevelsOfHoleTypes)
				fields = left.isEmpty || forwardedFields.count <= SeamCarrierValues.maximumPositionalValues ? left : forwardedFields
				fieldsHandedOnByCalledSeam[calledSeam.concreteInstantiable] = fields
			}
			return fields.isEmpty ? nil : fields
		}

		/// The graph of `holeType`'s places in the tree `generator` roots, read from the graph of every hole type's places,
		/// which one walk of the tree reads the first time a hole type asks (`SeamDeclarationGraph.PlacesOfEveryHoleType`).
		/// A place of a hole type is a site of it, or a call that hands up an inner enum of it. A fill is left out with what it
		/// builds. A call is no carrier in the start order (`SeamDeclarationGraph`).
		/// A call's fill is entered where it is the fill whose code is generated and builds a place or a call that passes one
		/// up (`reenteredFillsByKey`): an edge from the call's declaration to the type the fill builds.
		mutating func placeHolding(of holeType: SeamSignature.HoleType, inTreeRootedAt generator: Node, reenteredFillsByKey: [String: Node]) -> SeamDeclarationGraph.PlaceHolding<Node> {
			if let placesOfEveryHoleType {
				return placesOfEveryHoleType.placeHolding(of: holeType)
			}
			// The graph reads only a child with a property (`SeamDeclarationGraph.PlacesOfEveryHoleType`), which a fill has none of.
			let placesOfEveryHoleType = SeamDeclarationGraph.PlacesOfEveryHoleType(treeRootedAt: generator, fulfillersHaveLevels: fulfillersHaveLevels, childPlaces: { parent, child in
				// A site whose owner and property hold no hole type falls through: a declaration that holds no place and builds no
				// type, so the graph adds no edge for it.
				if let site = child.holeSite,
				   let owner = parent.builtInstantiable?.concreteInstantiable,
				   let holeType = holeTypeByOwnedProperty[SeamDeclarationGraph.TypeAndProperty(type: owner, property: site.property)]
				{
					return .site(holeType: holeType, kind: site.property.propertyType.isSendable ? .sendablePlace : .plainPlace)
				}
				var places = [(holeType: SeamSignature.HoleType, kind: SeamDeclarationGraph.PlaceKind)]()
				if !child.passedUpHoles.isEmpty {
					let handedUp = innerKeysHandedUp(by: child)
					for holeType in handedUp.holeTypes {
						if handedUp.keysByHoleType[holeType]?.plain != nil {
							places.append((holeType, child.buildsInSendableFunction ? .sendablePlace : .plainPlace))
						}
						if handedUp.keysByHoleType[holeType]?.sendable != nil {
							places.append((holeType, .sendableBeneathPlace))
						}
					}
				}
				return .declaration(inSendableFunction: child.buildsInSendableFunction, places: places)
			}, fillEdges: { call, fillsPlace in
				// The function a call that fills a place is made in counts on the enclosing call's edge.
				let callBuildsInSendableFunction = !fillsPlace && call.buildsInSendableFunction
				var fillEdges = [(edge: SeamDeclarationGraph.FillEdge, fulfiller: Node)]()
				for fill in call.children {
					guard fill.fillEmitsCode,
					      DependencyTreeGenerator.leadsToPlace(fill, reenteringFills: reenteredFillsByKey),
					      let fulfiller = fill.children.first,
					      let innerKey = DependencyTreeGenerator.filledRootKey(of: fill, in: call)
					else { continue }
					let inSendableFunction = callBuildsInSendableFunction || call.buildsInSendableFunction(ofFill: fill) || fulfiller.buildsInSendableFunction
					fillEdges.append((SeamDeclarationGraph.FillEdge(innerKey: innerKey, inSendableFunction: inSendableFunction, fulfillerBuildsInSendableFunction: fulfiller.buildsInSendableFunction), fulfiller))
				}
				// A call inside a fill that passes an enclosing call's fill by name re-enters it: an edge to the type that fill builds,
				// whose case on the calling type returns the called seam's or public mock's struct over that type's level, which the
				// enclosing call's level functions take.
				for reused in DependencyTreeGenerator.reenteredFills(by: call, in: reenteredFillsByKey) {
					guard let fulfiller = reused.fill.children.first else { continue }
					let innerKey = DependencyTreeGenerator.filledRootKey(ofHole: reused.calledHole, in: call)
					let inSendableFunction = callBuildsInSendableFunction || fulfiller.buildsInSendableFunction
					var edge = SeamDeclarationGraph.FillEdge(innerKey: innerKey, inSendableFunction: inSendableFunction, fulfillerBuildsInSendableFunction: fulfiller.buildsInSendableFunction)
					edge.reusesEnclosingFill = true
					fillEdges.append((edge, fulfiller))
				}
				return fillEdges
			})
			self.placesOfEveryHoleType = placesOfEveryHoleType
			return placesOfEveryHoleType.placeHolding(of: holeType)
		}

		/// The inner enums a call hands up of each hole type: of each family, the enum of its first builder of the hole type
		/// and family whose enum reaches a place the call passes up, and the hole types in the order of the builders. Found once
		/// per call, not once per hole type.
		mutating func innerKeysHandedUp(by call: Node) -> InnerKeysHandedUp {
			let key = ObjectIdentifier(call)
			if let handedUp = innerKeysHandedUpByCall[key] {
				return handedUp
			}
			var handedUp = InnerKeysHandedUp()
			if let calledBuilders = call.calledBuilders {
				let passedUpSites = Set(call.passedUpHoles.map(\.site))
				let calledEnumsByKey = calledBuilders.enumsByKey
				for builder in calledBuilders.builders {
					let innerKey = builder.enumKey
					let keys = handedUp.keysByHoleType[innerKey.holeType]
					guard (innerKey.isSendable ? keys?.sendable : keys?.plain) == nil,
					      !SeamSignature.ScopeEnum.sitesReached(from: innerKey, in: calledEnumsByKey).isDisjoint(with: passedUpSites)
					else { continue }
					if keys == nil {
						handedUp.holeTypes.append(innerKey.holeType)
					}
					handedUp.keysByHoleType[innerKey.holeType, default: (nil, nil)].plain = innerKey.isSendable ? keys?.plain : innerKey
					handedUp.keysByHoleType[innerKey.holeType, default: (nil, nil)].sendable = innerKey.isSendable ? innerKey : keys?.sendable
				}
			}
			innerKeysHandedUpByCall[key] = handedUp
			return handedUp
		}

		/// The inner enums a call hands up (`innerKeysHandedUp(by:)`).
		struct InnerKeysHandedUp {
			/// The plain and the `@Sendable` inner enum the call hands up of each hole type it hands one up of.
			var keysByHoleType = [SeamSignature.HoleType: (plain: SeamSignature.ScopeEnum.Key?, sendable: SeamSignature.ScopeEnum.Key?)]()
			/// The hole types of `keysByHoleType`, in the order of the call's builders.
			var holeTypes = [SeamSignature.HoleType]()
		}

		/// `build`'s case properties in the order `scopeEnumsByType` drafts a type's cases in – the type's declaration order,
		/// then the children a public mock's root builds that the type does not declare, in the order it builds them – with the
		/// positions of each property in that order, computed once per build.
		mutating func caseProperties(of build: Node, instantiable: Instantiable) -> CaseProperties {
			let key = ObjectIdentifier(build)
			if let caseProperties = casePropertiesByBuild[key] {
				return caseProperties
			}
			var properties = instantiable.dependencies.map(\.property)
			let declaredProperties = Set(properties)
			for child in build.children {
				guard let property = child.property, !declaredProperties.contains(property) else { continue }
				properties.append(property)
			}
			var positionsByProperty = [Property: [Int]]()
			for (position, property) in properties.enumerated() {
				positionsByProperty[property, default: []].append(position)
			}
			let caseProperties = CaseProperties(properties: properties, positionsByProperty: positionsByProperty)
			casePropertiesByBuild[key] = caseProperties
			return caseProperties
		}

		/// A build's case properties (`caseProperties(of:instantiable:)`).
		struct CaseProperties {
			let properties: [Property]
			let positionsByProperty: [Property: [Int]]
		}

		/// The hole type of each place, by its owner and property.
		private let holeTypeByOwnedProperty: [SeamDeclarationGraph.TypeAndProperty: SeamSignature.HoleType]
		/// Whether a call that fills a place and is filled itself has a level, as in a seam's enums.
		private let fulfillersHaveLevels: Bool
		private var placesOfEveryHoleType: SeamDeclarationGraph.PlacesOfEveryHoleType<Node>?
		private var innerKeysHandedUpByCall = [ObjectIdentifier: InnerKeysHandedUp]()
		private var casePropertiesByBuild = [ObjectIdentifier: CaseProperties]()

		/// What `type` binds before each of its properties (`levelDeclarations`), read from `build`, the first build any hole
		/// type reads: the level's one sequence, computed once per type, of which every case of every hole type takes a prefix
		/// (`SeamCarrierValues` cuts a carrier level's runs from it). Every build of a type that closes no cycle binds the same
		/// declarations in the same order, since the order is the type's.
		mutating func declarations(
			of build: Node,
			as type: TypeDescription,
			seam: Instantiable,
			parameters: [SeamSignature.Parameter],
			bindsReceivesAgain: Bool,
			seamTypeAccess: AccessLevel,
			proof: TypeAccessProof,
			instantiables: [TypeDescription: Instantiable],
		) -> [SeamSignature.Hole.Field] {
			if let declarations = declarationsByType[type] {
				return declarations
			}
			let isSeamRoot = type == seam.concreteInstantiable
			let declarations = DependencyTreeGenerator.levelDeclarations(
				of: build,
				isSeamRoot: isSeamRoot,
				bindsReceivesAgain: bindsReceivesAgain,
				labelsNamedApart: isSeamRoot ? labelsNoRootChildDeclares : [],
				cycleParameters: cycleParametersOfAnyBuild[type, default: []],
				reboundProperties: reboundPropertiesOfAnyBuild[type, default: []],
				receivesBoundAgain: receivesBoundAgainOfAnyBuild[type, default: []],
				seam: seam,
				parameters: parameters,
				seamTypeAccess: seamTypeAccess,
				proof: proof,
				instantiables: instantiables,
			)
			declarationsByType[type] = declarations
			return declarations
		}

		/// `build`'s children by their properties, the first of each with its index, which tells it apart from a sibling that
		/// holds the same generator, computed once per build.
		mutating func childrenByProperty(of build: Node) -> [Property: (index: Int, generator: Node)] {
			let key = ObjectIdentifier(build)
			if let children = childrenByPropertyByBuild[key] {
				return children
			}
			let children = Dictionary(build.children.enumerated().compactMap { index, child in child.property.map { ($0, (index: index, generator: child)) } }, uniquingKeysWith: { first, _ in first })
			childrenByPropertyByBuild[key] = children
			return children
		}

		private let cycleParametersOfAnyBuild: [TypeDescription: [LevelCycleParameter]]
		private let reboundPropertiesOfAnyBuild: [TypeDescription: [Property]]
		private let receivesBoundAgainOfAnyBuild: [TypeDescription: [Property]]
		private let labelsNoRootChildDeclares: Set<String>
		private var declarationsByType = [TypeDescription: [SeamSignature.Hole.Field]]()
		private var childrenByPropertyByBuild = [ObjectIdentifier: [Property: (index: Int, generator: Node)]]()
	}

	/// What the scope `build` builds declares, in the order it binds the declarations, each as a field of a payload struct:
	/// for the seam's root, its parameters, then its children but those of `labelsNamedApart`, which a mock's root does not
	/// declare as children: the labels its root level's fields hold and those it binds only under names apart
	/// (`PublicMockRootLevel`); for any other type, its `@Forwarded` properties, then the
	/// `cycleParameters` of its builder function that any build of the type declares, which hide every other declaration
	/// of their labels, then the `reboundProperties` and `receivesBoundAgain` of any build of the type, then its children. A
	/// case's payload holds those its type binds before the case's property. A mock's root (`bindsReceivesAgain`) declares a
	/// child it promotes as the non-optional value it binds (`mockRootBinding(ofChild:of:)`).
	private static func levelDeclarations(
		of build: some SeamShapingNode,
		isSeamRoot: Bool,
		bindsReceivesAgain: Bool,
		labelsNamedApart: Set<String>,
		cycleParameters: [LevelCycleParameter],
		reboundProperties: [Property],
		receivesBoundAgain: [Property],
		seam: Instantiable,
		parameters: [SeamSignature.Parameter],
		seamTypeAccess: AccessLevel,
		proof: TypeAccessProof,
		instantiables: [TypeDescription: Instantiable],
	) -> [SeamSignature.Hole.Field] {
		guard let instantiable = build.builtInstantiable else { return [] }
		var fields = [SeamSignature.Hole.Field]()
		// What the mocked type builds or is forwarded is its own declaration. A mock's root binds everything else for the types of
		// its tree that receive it.
		let labelsNotReceivedBySeam = isSeamRoot && bindsReceivesAgain ? Set(seam.dependencies.filter { !$0.source.isReceived }.map(\.property.label)) : nil
		func isBoundByPublicMockRoot(_ property: Property) -> Bool {
			labelsNotReceivedBySeam.map { !$0.contains(property.label) } ?? false
		}
		func field(of property: Property) -> SeamSignature.Hole.Field {
			let access = proof.access(ofParameterTyped: property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, instantiable.moduleName]))
			return SeamSignature.Hole.Field(
				property: property,
				access: min(access.level, seamTypeAccess),
				accessCause: access.cause,
				declaringType: instantiable.concreteInstantiable,
				declarationLocation: instantiable.dependencies.first { $0.property == property }?.declarationLocation,
				isBoundByPublicMockRoot: isBoundByPublicMockRoot(property),
			)
		}
		if isSeamRoot {
			for parameter in parameters {
				// A pass-through is declared, as far as a fill's reader is told, by the first type in the tree that receives it.
				let firstReceiver = parameter.receivers.first
				let declaringType = firstReceiver?.declaringType ?? seam.concreteInstantiable
				let declarationLocation = firstReceiver?.declarationLocation ?? seam.dependencies.first { $0.property == parameter.property }?.declarationLocation ?? seam.declarationLocation
				fields.append(SeamSignature.Hole.Field(
					property: parameter.property,
					access: parameter.tierAccess,
					accessCause: parameter.accessCause,
					declaringType: declaringType,
					declarationLocation: declarationLocation,
					isReceivedOnlyIfAvailable: parameter.isOnlyIfAvailable,
					deferral: parameter.deferral,
					isBoundByPublicMockRoot: isBoundByPublicMockRoot(parameter.property),
					// The memo a route hands a fill of a place inside a fill of this seam's place is this parameter's
					// (`DependencyTreeGenerator.findingsOfFill`), as `fields(of:)` records it. A public mock's root level binds a receive
					// again where its nearest declaration does not provide its form, so its parameters say nothing about the forms a
					// fill may receive (the deliberate gap of contract rule 7 in `seam-and-mock-contract.md`).
					seamParameterOrigin: bindsReceivesAgain ? nil : SeamSignature.Hole.Field.SeamParameterOrigin(of: parameter, of: seam, declaringType: declaringType, declarationLocation: declarationLocation),
				))
			}
		} else {
			for dependency in instantiable.dependencies where dependency.source == .forwarded {
				fields.append(field(of: dependency.property))
			}
			// A parameter is declared, as far as a fill's reader is told, by the first type in the function's body that
			// receives it, as `fields(of:)` declares it.
			for parameter in cycleParameters {
				guard let receivingType = parameter.receivingType else { continue }
				let access = proof.access(ofParameterTyped: parameter.property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, instantiables[receivingType]?.moduleName]))
				fields.removeAll { $0.property.label == parameter.property.label }
				fields.append(SeamSignature.Hole.Field(
					property: parameter.property,
					access: min(access.level, seamTypeAccess),
					accessCause: access.cause,
					declaringType: receivingType,
					declarationLocation: parameter.declarationLocation,
				))
			}
			for property in reboundProperties {
				fields.removeAll { $0.property.label == property.label }
				fields.append(field(of: property))
			}
			for property in receivesBoundAgain {
				fields.removeAll { $0.property.label == property.label }
				fields.append(field(of: property))
			}
		}
		for child in build.shapingChildren(propertiesGeneratedLater: []) {
			guard let childProperty = child.node.property, !labelsNamedApart.contains(childProperty.label) else { continue }
			// A mock's root binds what it promotes as the non-optional value it builds.
			let property = isSeamRoot && bindsReceivesAgain ? mockRootBinding(ofChild: childProperty, of: instantiable) : childProperty
			// A declaration hides an earlier one of its label: the seam's own alias that keeps a deferred parameter's label.
			fields.removeAll { $0.property.label == property.label }
			fields.append(field(of: property))
		}
		return fields
	}

	/// What the seam that `call` builds is forwarded, each as a field of a payload struct, in the order the seam declares it.
	private static func forwardedFields(ofCalledSeam calledSeam: Instantiable, seam: Instantiable, seamTypeAccess: AccessLevel, proof: TypeAccessProof) -> [SeamSignature.Hole.Field] {
		let forwarded = calledSeam.dependencies.filter { $0.source == .forwarded }
		GenerationWork.record(forwarded.count, by: .declaringLevelsOfHoleTypes)
		return forwarded.map { forwardedField($0, ofCalledSeam: calledSeam, seam: seam, seamTypeAccess: seamTypeAccess, proof: proof) }
	}

	/// `dependency`, which `calledSeam` is forwarded, as a field of a payload struct of `seam`.
	static func forwardedField(_ dependency: Dependency, ofCalledSeam calledSeam: Instantiable, seam: Instantiable, seamTypeAccess: AccessLevel, proof: TypeAccessProof) -> SeamSignature.Hole.Field {
		let access = proof.access(ofParameterTyped: dependency.property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, calledSeam.moduleName]))
		return SeamSignature.Hole.Field(
			property: dependency.property,
			access: min(access.level, seamTypeAccess),
			accessCause: access.cause,
			declaringType: calledSeam.concreteInstantiable,
			declarationLocation: dependency.declarationLocation,
		)
	}

	/// A payload the seam's tree binds: the path of the property it binds it just before building, and the case whose payload
	/// it is, of that property's type: the property's own, or a call's for a builder it fills, of which a call can have
	/// several.
	struct ValuesBindingKey: Hashable {
		let path: [Property]
		let caseName: String
	}

	/// What names a payload binding: the node of the seam's graph it is bound at, whatever path leads there. The case of
	/// `property` in the enum of `type` (the `@Sendable` enum's where `isSendableEnum`), named `caseName`, bound
	/// `bindingOffset` properties beneath the property's own scope (a member called at the top of a builder function the
	/// step's property leads into).
	struct BindingNode: Hashable {
		let type: TypeDescription
		let isSendableEnum: Bool
		let property: Property
		let caseName: String
		let bindingOffset: Int

		/// A spelling that orders nodes, which no two nodes share.
		var sortKey: String {
			"\(type.asSource) \(isSendableEnum) \(property.asSource) \(caseName) \(bindingOffset)"
		}
	}

	/// The names the seam's tree binds the struct each member call of a builder struct on the routes to its places returns
	/// under, by the builder's label, before the case's property, the last of its key's path in `nodesByStem`, is built: one
	/// per node of the seam's graph and label, `__safeDI_<label>_<case>`, with `_` appended while a name in `reservedNames`,
	/// or another node's that some path binds in the same scope, above it or beneath it, has it. A name is a function of its
	/// node, never of the path to it: every path binds a node under one name, apart from every name any path binds beside
	/// it, above it or beneath it. A node recurs on one path only across a fill that builds its type again (a cycle-closing
	/// scope re-enters the function built at the level's first opening and binds nothing of its own); the fill's functions
	/// read the structs they are handed, so its binding hides the outer one only where the inner one is read, as a value the
	/// fill's tree binds again under its label does. The nodes are named shortest path first, then in the order of their
	/// spelling, so no name depends on the order the routes are met in. A key bound at several nodes (one binding serves them
	/// all) is named by the node that sorts first.
	static func memberBindingNames(
		of nodesByStem: [String: [ValuesBindingKey: Set<BindingNode>]],
		reservedNames: Set<String>,
	) -> [String: [ValuesBindingKey: String]] {
		struct Binding: Hashable {
			let stem: String
			let node: BindingNode
		}
		var bindingByKeyByStem = [String: [ValuesBindingKey: Binding]]()
		var pathsByBinding = [Binding: [[Property]]]()
		for (stem, nodesByKey) in nodesByStem {
			for (key, nodes) in nodesByKey where !key.path.isEmpty {
				guard let node = nodes.min(by: { $0.sortKey < $1.sortKey }) else { continue }
				let binding = Binding(stem: stem, node: node)
				bindingByKeyByStem[stem, default: [:]][key] = binding
				pathsByBinding[binding, default: []].append(key.path)
			}
		}
		// Each binding is spelled once, not once for every pair compared.
		let keyedBindings = pathsByBinding.map { binding, paths in
			(binding: binding, shortestPath: paths.map(\.count).min() ?? 0, sortKey: binding.node.sortKey + " " + binding.stem)
		}
		let orderedBindings = keyedBindings.sorted { first, second in
			first.shortestPath != second.shortestPath ? first.shortestPath < second.shortestPath : first.sortKey < second.sortKey
		}.map(\.binding)
		// The names bound at each path, before its last property is built; in each scope; and anywhere beneath each path.
		var namesByPath = [[Property]: Set<String>]()
		var namesByScope = [[Property]: Set<String>]()
		var namesBeneathPath = [[Property]: Set<String>]()
		var nameByBinding = [Binding: String]()
		for binding in orderedBindings {
			let paths = pathsByBinding[binding, default: []]
			// The names are released before this binding's is inserted, which would copy the sets they share otherwise.
			let name: String = {
				// Each name is asked of each set in turn, never of their union: a union made for every binding holds every
				// payload's name, so naming the payloads grew with the square of the seam's places.
				var sets = [reservedNames]
				for path in paths {
					sets.append(namesByScope[Array(path.dropLast()), default: []])
					sets += (1..<path.count).compactMap { namesByPath[Array(path.prefix($0))] }
					sets += namesBeneathPath[path].map { [$0] } ?? []
				}
				let taken = GenerationWork.taking(NamesConsultedInTurn(sets), by: .namingValuesBindings)
				var name = ScopeGenerator.functionName(toBuildPropertyNamed: "\(binding.stem)_\(binding.node.caseName)")
				while taken.contains(name) {
					name = "\(name)_".spelledAsJoinedIdentifier
				}
				return name
			}()
			nameByBinding[binding] = name
			for path in paths {
				namesByPath[path, default: []].insert(name)
				namesByScope[Array(path.dropLast()), default: []].insert(name)
				for length in 1..<path.count {
					namesBeneathPath[Array(path.prefix(length)), default: []].insert(name)
				}
			}
		}
		var namesByStem = [String: [ValuesBindingKey: String]]()
		for (stem, bindingByKey) in bindingByKeyByStem {
			for (key, binding) in bindingByKey {
				namesByStem[stem, default: [:]][key] = nameByBinding[binding]
			}
		}
		return namesByStem
	}

	/// The fills in the tree `root` roots whose code is generated and whose tree leads to a place, by key
	/// (`ScopeGenerator.fillKey`): those a call inside a fill of the same call can pass by name and so re-enter. A fill leads
	/// to a place where its tree builds one or a call that passes one up, or holds a call that re-enters such a fill, found as
	/// a fixed point, so a chain of re-entries leads there too.
	static func emittingFillsByKey<Node: SeamShapingNode>(inTreeRootedAt root: Node) -> [String: Node] {
		var candidatesByKey = [String: Node]()
		// The scopes that pass a fill by name, by its key, and the scopes a scope that holds such a call stands in: the answer
		// spreads from the calls to the fills around them, where asking each fill's tree again walked it once per round.
		var scopesPassingByKey = [String: [ObjectIdentifier]]()
		var scopesAround = [ObjectIdentifier: [ObjectIdentifier]]()
		var generatorsToVisit = [root]
		// Scopes that build one type alike share its children, so each is visited once, whatever ways lead to it.
		var generatorsMet = Set<ObjectIdentifier>()
		while let generator = generatorsToVisit.popLast() {
			guard generatorsMet.insert(ObjectIdentifier(generator)).inserted else { continue }
			GenerationWork.record(1, by: .walkingTreeForBuilders)
			guard generator.containsBuildSite || generator.passesUpBuilder || generator.holdsCallReenteringEnclosingFill else { continue }
			if let key = generator.fillKey, generator.fillEmitsCode {
				candidatesByKey[key] = generator
			}
			for fill in generator.enclosingFillsPassed {
				scopesPassingByKey[fill.key, default: []].append(ObjectIdentifier(generator))
			}
			let children = generator.children
			for child in children where child.holdsCallReenteringEnclosingFill {
				scopesAround[ObjectIdentifier(child), default: []].append(ObjectIdentifier(generator))
			}
			generatorsToVisit += children
		}
		var fillsByKey = candidatesByKey.filter { $0.value.containsBuildSite || $0.value.passesUpBuilder }
		guard fillsByKey.count < candidatesByKey.count, !scopesPassingByKey.isEmpty else { return fillsByKey }
		var keysByFill = [ObjectIdentifier: [String]]()
		for (key, fill) in candidatesByKey where fillsByKey[key] == nil {
			keysByFill[ObjectIdentifier(fill), default: []].append(key)
		}
		var scopesLeadingOn = fillsByKey.keys.flatMap { scopesPassingByKey[$0] ?? [] }
		var scopesMet = Set<ObjectIdentifier>()
		while let scope = scopesLeadingOn.popLast() {
			GenerationWork.record(1, by: .walkingTreeForBuilders)
			guard scopesMet.insert(scope).inserted else { continue }
			scopesLeadingOn += scopesAround[scope] ?? []
			for key in keysByFill[scope] ?? [] {
				fillsByKey[key] = candidatesByKey[key]
				scopesLeadingOn += scopesPassingByKey[key] ?? []
			}
		}
		return fillsByKey
	}

	/// The fills of `fillsByKey` that `call`, a call inside a fill of an enclosing call, passes by name and so re-enters, in the
	/// order the call takes its builders, each with the hole of the called seam it is passed for. Where the enclosing call
	/// calls another seam, that is not the hole the fill itself fills.
	static func reenteredFills<Node: SeamShapingNode>(by call: Node, in fillsByKey: [String: Node]) -> [(fill: Node, calledHole: SeamSignature.Hole)] {
		call.enclosingFillsPassed.compactMap { passed in fillsByKey[passed.key].map { ($0, passed.calledHole) } }
	}

	/// Whether the tree of `fill`, a fill whose code is generated, leads to a place: it builds a place or a call that passes
	/// one up, or is among `fillsByKey` (`emittingFillsByKey(inTreeRootedAt:)`).
	static func leadsToPlace<Node: SeamShapingNode>(_ fill: Node, reenteringFills fillsByKey: [String: Node]) -> Bool {
		fill.containsBuildSite || fill.passesUpBuilder || fill.fillKey.map { fillsByKey[$0] != nil } == true
	}

	/// The key of the called seam's or public mock's root enum whose builder reaches the place `fill` fills, its own or one it
	/// passes up from a seam it calls, so one case stands for every place of the call's builder, and the struct it returns
	/// walks every level of every seam on the place's route; the key of the root enum of the seam whose tree holds the place
	/// where no builder of the call reaches it. A value the passing-up seam binds before its call is no level of it, as no
	/// generated fill reads one (`boundByPassingUpSeam`).
	static func filledRootKey<Node: SeamShapingNode>(of fill: Node, in call: Node) -> SeamSignature.ScopeEnum.Key? {
		fill.fillHole.map { filledRootKey(ofHole: $0, in: call) }
	}

	/// `filledRootKey(of:in:)` of what `call` passes for the place `hole` of the called seam.
	static func filledRootKey(ofHole hole: SeamSignature.Hole, in call: some SeamShapingNode) -> SeamSignature.ScopeEnum.Key {
		guard let calledBuilders = call.calledBuilders else { return SeamSignature.ScopeEnum.rootKey(of: hole) }
		return calledBuilders.keyOfFirstBuilderReaching(hole) ?? SeamSignature.ScopeEnum.rootKey(of: hole)
	}

	/// The keys of the root enums of `calledBuilders`, each once, with the label of the called seam's builder that is handed
	/// it or the enum that holds it: each builder's, then each the enums it reaches hold through an inner seam's call, breadth
	/// first, in case order.
	fileprivate static func rootEnumKeys(of calledBuilders: CalledBuilders) -> [(key: SeamSignature.ScopeEnum.Key, builderLabel: String)] {
		let enumsByKey = calledBuilders.enumsByKey
		var keys = [(key: SeamSignature.ScopeEnum.Key, builderLabel: String)]()
		var seen = Set<SeamSignature.ScopeEnum.Key>()
		var queue = calledBuilders.builders.map { (key: $0.enumKey, builderLabel: $0.label) }
		var nextIndex = 0
		while nextIndex < queue.count {
			let (key, builderLabel) = queue[nextIndex]
			nextIndex += 1
			guard seen.insert(key).inserted else { continue }
			if key.describedType == nil {
				keys.append((key, builderLabel))
			}
			queue += (enumsByKey[key]?.cases.compactMap(SeamSignature.ScopeEnum.heldKey(of:)) ?? []).map { (key: $0, builderLabel: builderLabel) }
		}
		return keys
	}
}

extension SeamSignature.ScopeEnum {
	/// The key of the root enum of the seam whose tree holds `hole`, of the family whose builder builds it.
	static func rootKey(of hole: SeamSignature.Hole) -> Key {
		Key(seamType: hole.scopeSeamType, holeType: hole.holeType, isSendable: hole.enumPlace?.isBuiltBySendableBuilder ?? false)
	}
}

extension SeamSignature.ScopeEnum {
	/// The type of an enum named `name`, nested in the root enum `rootTypeName`, as the seam's extension spells it.
	static func nestedType(named name: String, in rootTypeName: String?) -> TypeDescription {
		if let rootTypeName {
			.nested(name: name, parentType: .simple(name: rootTypeName, generics: []), generics: [])
		} else {
			.simple(name: name, generics: [])
		}
	}
}

/// A step of a route with the member call it makes, which only a public mock's own tree reads and no module info file stores
/// (`SeamSignature.Hole.RouteStep.Member`).
public struct SeamRouteStepAndMember: Sendable {
	public let step: SeamSignature.Hole.RouteStep
	public let member: SeamSignature.Hole.RouteStep.Member?

	/// This step and its member call bound at the property `length` properties from the seam's root lead to: the only part
	/// of either the path it is on decides.
	func atBindingPathLength(_ length: Int) -> Self {
		Self(step: step.atBindingPathLength(length), member: member?.atBindingPathLength(length))
	}
}
