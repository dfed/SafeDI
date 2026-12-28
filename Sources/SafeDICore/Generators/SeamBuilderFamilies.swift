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

// MARK: - Generated names

/// The `__safeDI_` names one generated Swift scope declares. One allocator serves one scope – a seam's initializer body, a
/// filler's body around one seam call, or a mock's scope that declares the locals its `@Sendable` builder functions read
/// overrides into; a closure nested in it claims from a copy holding the names it can see, as a builder struct
/// conversion's members do – and each name is claimed in a fixed order, so two namers can never hand one name out: a seam's body
/// claims its builders' internal names, then the functions that build its wrapper places, then the payloads it binds; a
/// filler's body claims its fills, then its dispatchers; a mock's scope claims each function's locals in the order the
/// mock's body walk reads the overrides (`ScopeGenerator.SendableOverrideExtractor`).
struct GeneratedNameAllocator: Sendable {
	init(reserving names: Set<String>) {
		taken = names
		consulted = NamesConsultedInTurn([])
	}

	/// An allocator that asks `names` in turn, never copying them, beside what it takes.
	init(reserving names: NamesConsultedInTurn) {
		taken = []
		consulted = names
	}

	/// The same, for the names a mock's tree binds.
	init(reserving names: NamesBoundInMockTree) {
		taken = []
		consulted = NamesConsultedInTurn([])
		boundInMockTree = names
	}

	/// Claims `base`, with `_` appended while it is taken, and returns what it claimed.
	///
	/// The names taken only grow, so every name before the one last claimed for `base` is still taken: the search starts
	/// there, and a root that claims one base many times (a function per place of one label) appends once per claim,
	/// rather than once per name claimed before it.
	mutating func claim(_ base: String) -> String {
		var name = lastClaimedByBase[base] ?? base
		while taken.contains(name) || consulted.contains(name) || boundInMockTree.contains(name) {
			name = "\(name)_".spelledAsJoinedIdentifier
		}
		taken.insert(name)
		lastClaimedByBase[base] = name
		return name
	}

	/// Claims the first free one of the spellings of `base` that `spelling` gives for each number of spellings taken, and
	/// returns it. As in `claim(_:)`, the search starts at the spelling last claimed for `base`.
	mutating func claim(_ base: String, spelling: (Int) -> String) -> String {
		var attempt = lastAttemptByBase[base] ?? 0
		var name = spelling(attempt)
		while taken.contains(name) || consulted.contains(name) || boundInMockTree.contains(name) {
			attempt += 1
			name = spelling(attempt)
		}
		taken.insert(name)
		lastAttemptByBase[base] = attempt
		return name
	}

	/// Takes `names` without claiming them: names a scope declares by rules of their own, which nothing claimed later may share.
	mutating func reserve(_ names: some Sequence<String>) {
		taken.formUnion(names)
	}

	/// The names taken: those reserved as a set, those reserved later, and those claimed; never the names `consulted` holds.
	private(set) var taken: Set<String>
	/// The names reserved without being copied, asked in turn.
	private let consulted: NamesConsultedInTurn
	private var boundInMockTree = NamesBoundInMockTree()
	/// The name each base was last claimed as by `claim(_:)`, where its next claim's search starts.
	private var lastClaimedByBase = [String: String]()
	/// The number of the spelling each base was last claimed as by `claim(_:spelling:)`.
	private var lastAttemptByBase = [String: Int]()
}

// MARK: - Shaping a seam's builders

extension DependencyTreeGenerator {
	/// The builders a seam's generated initializer, or a public mock, takes for `holes`, its places: `holes` itself, in the
	/// order the builders reach the places and carrying the names the builders settle; the builders; the enums they are
	/// handed; and the first builder, in builder order, that reaches each place, which a diagnostic about the place names.
	struct ShapedBuilders: Sendable {
		var holes: [SeamSignature.Hole]
		let builders: [SeamSignature.Builder]
		let scopeEnums: [SeamSignature.ScopeEnum]
		let builderBySite: [SeamSignature.Hole.Site: SeamSignature.Builder]
		/// Each of `holes`, in its order, with the builder `builderBySite` gives its site: the first builder whose enum
		/// reaches the place.
		var holesWithBuilders = [(hole: SeamSignature.Hole, builder: SeamSignature.Builder)]()
		/// How the seam's tree hands each inner seam's enum up from a call whose case is nested by type.
		var callRoutes = [SeamSignature.CallRoute]()
		/// The member call each step of the route of each of the seam's own sites makes, in the route's order
		/// (`SeamSignature.Hole.RouteStep.Member`).
		var routeMembersBySite = [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]]()
		/// The plain and the `@Sendable` label of each hole type the builders are named after, where every tier takes them
		/// under the widest tier's; `nil` where a narrower tier relabels one.
		var labelsEveryTierTakes: Set<String>?
		/// The builders of the initializer that asks for none of what the levels of library types that fill places lead to
		/// (`SeamSignature.Builder.leadsOnlyThroughFulfillersLevels`), or `nil` where no builder is one of those, or where
		/// one builds a value the tree requires and no `@Sendable` builder serves it (`plainKeysServedBySendableBuilder`).
		var buildersBesideFulfillersLevels: [ScopeGenerator.SeamRoot.BuilderBesideFulfillersLevels]?
		/// The plain families whose places the `@Sendable` builder of their hole type builds as well as the plain one: the two
		/// take the same value, or none, so an initializer that takes the `@Sendable` builder alone can hand it on as both.
		var plainKeysServedBySendableBuilder = Set<SeamSignature.ScopeEnum.Key>()
		/// The builders of the initializer that takes no plain builder where a `@Sendable` one serves its places, or `nil` where
		/// no builder is so left out, or a place would be `nil` without one.
		var buildersBesidePlainTwins: [ScopeGenerator.SeamRoot.BuilderBesideFulfillersLevels]?
		/// The places beneath such a level that the seam's widest initializer can't take a builder for, since what builds them
		/// is less visible than it is. The tree gives them `nil`.
		var placesLeftNil = [PlaceLeftNil]()

		/// Whether parameters labeled `labels`, of any access, would leave every name of these builders as it is: none equals
		/// a label a builder starts from, so no tier that takes them relabels a builder.
		func keepNames(besideParametersLabeled labels: [String]) -> Bool {
			labelsEveryTierTakes?.isDisjoint(with: labels) ?? false
		}
	}

	/// What the scope types a seam or a public mock declares for its builders are named by, and how its builders spell them.
	struct ScopeTypeNames {
		/// The prefix of a plain enum's name, which the stem follows.
		let plain: String
		/// The prefix of a `@Sendable` enum's name, which the stem follows.
		let sendable: String
		/// Whether a builder spells its own scope types qualified by the type that declares them: a public mock's builder
		/// is spelled once for its own signature and for each module that calls it, as an internal mock's parameter.
		let areQualified: Bool

		/// A seam's: `SafeDIScope_` and `SafeDISendableScope_`, spelled inside its extension. `ReservedName` spells the prefixes,
		/// which a type a person names is rejected for beginning with.
		static let seam = ScopeTypeNames(plain: ReservedName.seamScopeTypeNamePrefix, sendable: ReservedName.sendableSeamScopeTypeNamePrefix, areQualified: false)
		/// A public mock's: `SafeDIMockScope_` and `SafeDISendableMockScope_`, apart from the seam's a mocked seam declares beside
		/// them.
		/// A seam's whose levels are carriers (`ReservedName.seamCarrier(ofEnum:)`): `SafeDICarrierScope_` and
		/// `SafeDISendableCarrierScope_`, names no generated code spells.
		static let seamCarriers = ScopeTypeNames(plain: ReservedName.seamCarrierScopeTypeNamePrefix, sendable: ReservedName.sendableSeamCarrierScopeTypeNamePrefix, areQualified: false)
		/// Whether these are a seam's names, never a public mock's.
		var isSeams: Bool {
			plain == ReservedName.seamScopeTypeNamePrefix
		}

		static let publicMock = ScopeTypeNames(plain: ReservedName.publicMockScopeTypeNamePrefix, sendable: ReservedName.sendablePublicMockScopeTypeNamePrefix, areQualified: true)
	}

	/// Marks the cases of the first `firstCount` of `scopeEnums`, a library type's own, that fill a place SafeDI 2.4.6 never asked for
	/// (`SeamSignature.ScopeEnum.Case.fillsPlaceNeverAskedForBefore`), where the place's enum is none of `handedToCallers`. The
	/// enums such cases name are read once each, with those they lead to.
	private static func markFillsOfPlacesNeverAskedForBefore(in scopeEnums: inout [SeamSignature.ScopeEnum], firstCount: Int, handedToCallers: Set<SeamSignature.ScopeEnum.Key>, reachedEnum: (SeamSignature.ScopeEnum.Key) -> SeamSignature.ScopeEnum?) {
		var fills = [(enumIndex: Int, caseIndex: Int, filledKey: SeamSignature.ScopeEnum.Key)]()
		for enumIndex in 0..<firstCount {
			for (caseIndex, enumCase) in scopeEnums[enumIndex].cases.enumerated() {
				if case let .fill(filledKey, _, _, _, _) = enumCase.kind, !handedToCallers.contains(filledKey) {
					fills.append((enumIndex, caseIndex, filledKey))
				}
			}
		}
		guard !fills.isEmpty else { return }
		var enumsByKey = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]()
		var keysToVisit = fills.map(\.filledKey)
		while let key = keysToVisit.popLast() {
			guard enumsByKey[key] == nil, let scopeEnum = reachedEnum(key) else { continue }
			enumsByKey[key] = scopeEnum
			for enumCase in scopeEnum.cases {
				if let heldKey = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
					keysToVisit.append(heldKey)
				}
				if case let .fill(filledKey, _, _, _, _) = enumCase.kind {
					keysToVisit.append(filledKey)
				}
			}
		}
		let keysLeadingToPlaces = SeamSignature.keysLeadingToPlacesBesideFulfillersLevels(in: enumsByKey)
		for (enumIndex, caseIndex, filledKey) in fills where !keysLeadingToPlaces.contains(filledKey) {
			scopeEnums[enumIndex].cases[caseIndex].fillsPlaceNeverAskedForBefore = true
		}
	}

	/// Shapes `holes`, every place of `seam`'s tree `generator` the seam's initializer must take a builder for, into builders.
	///
	/// A place the seam builds in plain code is a case of its hole type's plain enum, and a place it builds inside a
	/// `@Sendable` function – a builder function that is `@Sendable`, or a `Sendable` wrapper the place is held in – a case of
	/// its `@Sendable` enum, which the `@Sendable` builder is handed. A call of an inner seam, or of another module's public
	/// mock, that passes up a place its enum reaches is a case holding that enum: of the plain enum when the call is in plain
	/// code and the inner enum plain, and of the `@Sendable` enum otherwise. An enum exists only if it has a case. A seam's
	/// caller fills or passes up per instantiated type, so every place one of its enums reaches is filled or none is; a public
	/// mock's caller decides per place.
	///
	/// A builder's label depends only on what it builds: its hole type's stem (`stems(of:)`), which also names the enums,
	/// one per hole type and family whatever tier takes them. Each tier appends `_` to a label that equals a parameter
	/// it takes, its own or a wider tier's, so a parameter only a narrower tier takes never relabels a wider tier's builder.
	/// - Parameters:
	///   - otherParameters: The labels of a public mock's parameters, each with the access of the narrowest tier that takes
	///     it, which its builders follow and are named apart from as a seam's builders are from its parameters.
	///   - bindsReceivesAgain: Whether the tree is a public mock's, whose levels hold the receives it binds again (see
	///     `mockBindsAgain(receiving:beneath:)`).
	///   - namesApartAtRoot: For a public mock, what its root binds only under names apart, which no level declares.
	///   - namesMemberBindings: Whether what reads the builders binds the struct each member call returns.
	///   - holeTypesLeftNil: The hole types of the places that `generator` leaves out (`PlaceLeftNil.holeTypeNamedBefore`), which
	///     the builders are named apart from all the same, as in SafeDI 2.4.6.
	static func shapedBuilders<Node: SeamShapingNode>(
		of seam: Instantiable,
		generator: Node,
		holes flatHoles: [SeamSignature.Hole],
		parameters: [SeamSignature.Parameter],
		otherParameters: [(label: String, access: AccessLevel)] = [],
		treeFunctionNames: Set<String>,
		proof: TypeAccessProof,
		instantiables: [TypeDescription: Instantiable],
		declaredTypeNames: DeclaredTypeNames,
		ownScopeEnums: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum],
		scopeTypeNames: ScopeTypeNames = .seam,
		bindsReceivesAgain: Bool = false,
		namesApartAtRoot: PublicMockRootLevel.NamesApart = .init(),
		namesMemberBindings: Bool = true,
		factsView _: SeamFactsView? = nil,
		holeTypesLeftNil: Set<SeamSignature.HoleType> = [],
	) -> ShapedBuilders {
		guard !flatHoles.isEmpty else { return ShapedBuilders(holes: [], builders: [], scopeEnums: [], builderBySite: [:]) }
		let seamType = seam.concreteInstantiable
		let seamTypeAccess = parameterAccess(seam.effectiveTypeAccess)
		var holesBySite = Dictionary(flatHoles.map { ($0.site, $0) }, uniquingKeysWith: { first, _ in first })
		// Each site's key is spelled once: spelled inside a comparison, a path was spelled again for every pair compared.
		let sortKeyBySite = holesBySite.mapValues(\.site.sortKey)

		var holeTypesInReachOrder = [SeamSignature.HoleType]()
		var seenHoleTypes = Set<SeamSignature.HoleType>()
		func reach(_ holeType: SeamSignature.HoleType) {
			if seenHoleTypes.insert(holeType).inserted {
				holeTypesInReachOrder.append(holeType)
			}
		}
		var innerAccessByEnum = [SeamSignature.ScopeEnum.Key: [(level: AccessLevel, cause: TypeAccessProof.Cause?, seam: TypeDescription)]]()
		// An enum the builders reach: from the signature of the seam that declares it, where this module computes that seam,
		// else from the call of another module's seam, whose signature carries every enum it reaches as that module settled
		// them. A copy a seam of this module carries can be from an earlier pass.
		var calledSeamsEnums = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]()
		func reachedEnum(_ key: SeamSignature.ScopeEnum.Key) -> SeamSignature.ScopeEnum? {
			ownScopeEnums[key] ?? calledSeamsEnums[key]
		}
		// A call reaches its enums through its fills too, where it passes no place up: a public mock, which computes no
		// called mock's signature, reads them from each call whose tree leads to a place, or holds a call that re-enters an
		// enclosing call's fill or level function, whose case on the type that makes it holds the re-entering call's enum.
		var generatorsToVisit = [generator]
		var generatorsMet: Set = [ObjectIdentifier(generator)]
		while let visited = generatorsToVisit.popLast() {
			GenerationWork.record(1, by: .walkingTreeForBuilders)
			for child in visited.children where child.containsBuildSite || child.passesUpBuilder || child.holdsCallReenteringEnclosingFill {
				for scopeEnum in child.calledBuilders?.scopeEnums ?? [] where calledSeamsEnums[scopeEnum.key] == nil {
					calledSeamsEnums[scopeEnum.key] = scopeEnum
				}
				// Scopes that build one type alike share its children, so each is visited once, whatever ways lead to it.
				if generatorsMet.insert(ObjectIdentifier(child)).inserted {
					generatorsToVisit.append(child)
				}
			}
		}
		// The places and calls of a seam's or a public mock's tree, by hole type, whose enums are nested by type
		// (`scopeEnumsByType`), a place inside a fill included.
		var reachedByHoleType = [SeamSignature.HoleType: [ReachedPlace<Node>]]()
		var reenteringCalls = [ReachedPlace<Node>]()
		// The root enums that what lies beneath no level of a library type that fills a place gives a case: those of the
		// builders the seam would ask for without such levels.
		var keysBesideFulfillersLevels = Set<SeamSignature.ScopeEnum.Key>()
		// The hole types SafeDI 2.4.6 named that initializer's builders apart from: those of its places and of the places its calls
		// handed up, also beneath such a level.
		var holeTypesNamedBesideFulfillersLevels = holeTypesLeftNil
		var placesLeftNil = [PlaceLeftNil]()
		// What leads to a place without such a level, listed only where a place is left `nil`: a hole of the seam's own, or a
		// call and the sites of its builders.
		var holesAskedForOtherwise = [SeamSignature.Hole]()
		var callSitesAskedForOtherwise = [(call: Node, sites: Set<SeamSignature.Hole.Site>)]()
		// The fills a call inside a fill of the same call can re-enter, found once for the tree.
		let reenteredFillsByKey = emittingFillsByKey(inTreeRootedAt: generator)
		let placesAndCallsOfTree = placesAndCalls(
			in: generator,
			reenteredFillsByKey: reenteredFillsByKey,
			fulfillersHaveLevels: !bindsReceivesAgain,
			sites: SitePaths(holesBySite.keys.filter { $0.seamType == seamType }.map(\.path)),
		)
		// A place that several ways lead to holds one hole, whose site is the path of one of them. The walk can come to the
		// place's type on another, so the hole is found by the property that declares the place too.
		let holeByPlace = Dictionary(
			flatHoles.lazy.filter { $0.innerSeamType == nil }.map { (PlaceDeclaration(ownerType: $0.ownerType, property: $0.property), $0) },
			uniquingKeysWith: { first, _ in first },
		)
		// The hole types a fill leads to on a way that is no hole's site.
		var holeTypesFillsAlsoLeadTo = Set<SeamSignature.HoleType>()
		for reached in placesAndCallsOfTree {
			switch reached {
			case let .reenteringCall(sitePath, steps, stepOfFulfillersLevel):
				reenteringCalls.append(ReachedPlace(sitePath: sitePath, steps: steps, call: nil, reentersEnclosingFill: true, stepOfFulfillersLevel: stepOfFulfillersLevel))
			case let .place(place, sitePath, steps, isBeneathFulfillersLevel):
				let holeOfSite = holesBySite[SeamSignature.Hole.Site(seamType: seamType, path: sitePath)]
				guard let hole = holeOfSite ?? holeByPlace[place] else { continue }
				if isBeneathFulfillersLevel {
					if hole.tierAccess < seamTypeAccess, hole.builtType.isOptional {
						placesLeftNil.append(PlaceLeftNil(ownerType: hole.ownerType, property: hole.property, site: nil, holeTypeNamedBefore: hole.holeType, accessCause: hole.accessCause))
					}
				} else {
					holesAskedForOtherwise.append(hole)
					keysBesideFulfillersLevels.insert(SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: hole.holeType, isSendable: steps.contains(where: \.buildsInSendableFunction)))
				}
				reach(hole.holeType)
				holeTypesNamedBesideFulfillersLevels.insert(hole.holeType)
				if holeOfSite != nil {
					reachedByHoleType[hole.holeType, default: []].append(ReachedPlace(sitePath: sitePath, steps: steps, call: nil))
				} else if steps.contains(where: { $0.filledBuilder != nil }) {
					holeTypesFillsAlsoLeadTo.insert(hole.holeType)
				}
			case let .call(sitePath, call, steps, isInSendableFunction, stepOfFulfillersLevel, isBeneathFulfillersLevel):
				guard let calledBuilders = call.calledBuilders else { continue }
				for scopeEnum in calledBuilders.scopeEnums where calledSeamsEnums[scopeEnum.key] == nil {
					calledSeamsEnums[scopeEnum.key] = scopeEnum
				}
				// The call hands up an enum that reaches a place it passes up.
				let passedUpSites = Set(call.passedUpHoles.map(\.site))
				let calledEnumsByKey = calledBuilders.enumsByKey
				// Each hole type the call hands up is reached once, whichever of its families the call hands up.
				var reachedHoleTypes = Set<SeamSignature.HoleType>()
				var sitesAskedForOtherwise = Set<SeamSignature.Hole.Site>()
				// Why the place at each site is left `nil`, by the first builder that leads to it.
				var reasonsLeftNil = [SeamSignature.Hole.Site: (holeTypeNamedBefore: SeamSignature.HoleType?, accessCause: TypeAccessProof.Cause?)]()
				for builder in calledBuilders.builders {
					let innerKey = builder.enumKey
					let reachedSites = SeamSignature.ScopeEnum.sitesReached(from: innerKey, in: calledEnumsByKey)
					guard !reachedSites.isDisjoint(with: passedUpSites),
					      reachedEnum(innerKey) != nil
					else { continue }
					reach(innerKey.holeType)
					if !builder.leadsOnlyThroughFulfillersLevels {
						holeTypesNamedBesideFulfillersLevels.insert(innerKey.holeType)
					}
					let key = SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: innerKey.holeType, isSendable: innerKey.isSendable || isInSendableFunction)
					if reachedHoleTypes.insert(innerKey.holeType).inserted {
						reachedByHoleType[innerKey.holeType, default: []].append(ReachedPlace(sitePath: sitePath, steps: steps, call: call, stepOfFulfillersLevel: stepOfFulfillersLevel))
					}
					// The enum is as visible as the inner seam whose enum it holds, and the builder that takes that enum.
					let innerSeamAccess = proof.access(ofParameterTyped: innerKey.seamType, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, instantiables[innerKey.seamType]?.moduleName]))
					let access = min(innerSeamAccess.level, builder.tierAccess)
					innerAccessByEnum[key, default: []].append((access, builder.accessCause ?? innerSeamAccess.cause, innerKey.seamType))
					if !isBeneathFulfillersLevel, !builder.leadsOnlyThroughFulfillersLevels {
						keysBesideFulfillersLevels.insert(key)
						sitesAskedForOtherwise.formUnion(reachedSites)
					} else if access < seamTypeAccess, innerKey.holeType.builtType.isOptional {
						for site in reachedSites where reasonsLeftNil[site] == nil {
							reasonsLeftNil[site] = (builder.leadsOnlyThroughFulfillersLevels ? nil : innerKey.holeType, builder.accessCause ?? innerSeamAccess.cause)
						}
					}
				}
				if !sitesAskedForOtherwise.isEmpty {
					callSitesAskedForOtherwise.append((call, sitesAskedForOtherwise))
				}
				if !reasonsLeftNil.isEmpty, let calledType = call.builtInstantiable?.concreteInstantiable {
					for hole in call.passedUpHoles {
						GenerationWork.record(1, by: .listingPlacesLeftNil)
						guard let reason = reasonsLeftNil[hole.site] else { continue }
						placesLeftNil.append(PlaceLeftNil(ownerType: calledType, property: hole.property, site: hole.site, holeTypeNamedBefore: reason.holeTypeNamedBefore, accessCause: reason.accessCause))
					}
				}
			}
		}

		// A call that re-enters an enclosing call's fill has a route in each hole type whose enums have its case.
		for holeType in reachedByHoleType.keys {
			reachedByHoleType[holeType, default: []] += reenteringCalls
		}

		// The stem of each hole type, from what it builds alone, named apart only from another hole type's.
		func sortedByType(_ holeTypes: [SeamSignature.HoleType]) -> [SeamSignature.HoleType] {
			holeTypes.sorted { ($0.instantiatedType.asSource, $0.builtType.asSource) < ($1.instantiatedType.asSource, $1.builtType.asSource) }
		}
		let holeTypes = sortedByType(holeTypesInReachOrder)
		let namedHoleTypes = holeTypesLeftNil.isSubset(of: seenHoleTypes) ? holeTypes : sortedByType(Array(seenHoleTypes.union(holeTypesLeftNil)))
		// Each tier's labels, widest first: the widest tier's also order the builders and name what is derived from a label.
		let tierNames = Self.tierNames(
			of: namedHoleTypes,
			parameters: parameters.map { (label: $0.property.label, access: $0.tierAccess) } + otherParameters,
			widestTier: seamTypeAccess,
		)
		let stemByHoleType = tierNames.stemByHoleType
		// Each tier's two labels of each hole type, spelled once: spelled at each use, a label was spelled again for every
		// comparison of the sort below and for every place, case and route that names it.
		var labelsByTier = [AccessLevel: [SeamSignature.HoleType: (plain: String, sendable: String)]]()
		func label(of holeType: SeamSignature.HoleType, isSendable: Bool, in names: TierNames) -> String {
			let labels: (plain: String, sendable: String)
			if let spelledLabels = labelsByTier[names.tier]?[holeType] {
				labels = spelledLabels
			} else {
				let stem = stemByHoleType[holeType, default: ""]
				labels = (plain: names.label(ofStem: stem, isSendable: false), sendable: names.label(ofStem: stem, isSendable: true))
				labelsByTier[names.tier, default: [:]][holeType] = labels
			}
			return isSendable ? labels.sendable : labels.plain
		}
		func label(of holeType: SeamSignature.HoleType, isSendable: Bool) -> String {
			label(of: holeType, isSendable: isSendable, in: tierNames.tiers[0])
		}
		/// The labels the narrower tiers take a builder under where they differ from the widest tier's.
		func narrowerTierLabels(of holeType: SeamSignature.HoleType, isSendable: Bool) -> [AccessLevel: String] {
			var labels = [AccessLevel: String]()
			let widestLabel = label(of: holeType, isSendable: isSendable)
			for names in tierNames.tiers.dropFirst() where label(of: holeType, isSendable: isSendable, in: names) != widestLabel {
				labels[names.tier] = label(of: holeType, isSendable: isSendable, in: names)
			}
			return labels
		}

		var labelsEveryTierTakes: Set<String>? = []
		for holeType in holeTypes {
			for isSendable in [false, true] {
				if narrowerTierLabels(of: holeType, isSendable: isSendable).isEmpty {
					labelsEveryTierTakes?.insert(label(of: holeType, isSendable: isSendable))
				} else {
					labelsEveryTierTakes = nil
				}
			}
		}

		// The names the initializer's body declares for its builders, in a fixed order. Every other name of the tree is
		// claimed first: a builder function of a property the tree builds, and a deferred parameter's closure.
		let namesDeclaredBeforeTheBuilders = treeFunctionNames.union(parameters.filter(\.isDeferred).map(\.internalName))
		// The allocator copies them, once for the seam's builders.
		var names = GeneratedNameAllocator(reserving: GenerationWork.taking(namesDeclaredBeforeTheBuilders, by: .namingSeamBuilders))
		// The own enums and their names, in builder order: per hole type in label order, then plain, `@Sendable`.
		let orderedHoleTypes = holeTypes.sorted { label(of: $0, isSendable: false) < label(of: $1, isSendable: false) }
		var ownEnums = [SeamSignature.ScopeEnum]()
		var callRoutes = [SeamSignature.CallRoute]()
		var routeMembersBySite = [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]]()
		var memberBindingNodesByLabel = [String: [ValuesBindingKey: Set<BindingNode>]]()
		var innerScopeNodesByKey = [InnerScopeKey: Set<BindingNode>]()
		var builders = [SeamSignature.Builder]()
		var formByFamily = [SeamSignature.ScopeEnum.Key: (form: BuilderForm, firstPlace: SeamSignature.Hole?)]()
		// The places of each family, which hold every place of the library type once, beside `builders`.
		var sitesByFamily = [SeamSignature.ScopeEnum.Key: Set<SeamSignature.Hole.Site>]()
		var internalNameByFamily = [SeamSignature.ScopeEnum.Key: String]()
		var levels = LevelsOfEveryHoleType(
			generator: generator,
			holes: flatHoles,
			parameters: parameters,
			bindsReceivesAgain: bindsReceivesAgain,
			namesApartAtRoot: namesApartAtRoot,
		)
		// Each hole type's built type, found in one pass over the places: found per hole type, every place was read once per type.
		let builtTypeByHoleType = flatHoles.builtTypeByHoleType
		for holeType in orderedHoleTypes {
			let stem = stemByHoleType[holeType, default: ""]
			// A hole type whose routes lead through a fill keeps its builder structs until carriers for places inside fills exist.
			let leadsThroughFill = holeTypesFillsAlsoLeadTo.contains(holeType) || reachedByHoleType[holeType, default: []].contains { $0.steps.contains { $0.filledBuilder != nil } }
			let typeNames = scopeTypeNames.isSeams && !leadsThroughFill && reenteringCalls.isEmpty ? ScopeTypeNames.seamCarriers : scopeTypeNames
			let rootTypeNames = (plain: "\(typeNames.plain)\(stem)".spelledAsIdentifier, sendable: "\(typeNames.sendable)\(stem)".spelledAsIdentifier)
			let builtType = builtTypeByHoleType[holeType, default: holeType.builtType]
			// The enums, nested by type.
			var byType = ScopeEnumsByType()
			if let reached = reachedByHoleType[holeType] {
				byType = scopeEnumsByType(
					of: seam,
					holeType: holeType,
					builderBuiltType: builtType,
					rootTypeNames: rootTypeNames,
					builderLabels: (plain: label(of: holeType, isSendable: false), sendable: label(of: holeType, isSendable: true)),
					generator: generator,
					reached: reached,
					parameters: parameters,
					bindsReceivesAgain: bindsReceivesAgain,
					reenteredFillsByKey: reenteredFillsByKey,
					proof: proof,
					instantiables: instantiables,
					reachedEnum: reachedEnum,
					levels: &levels,
				)
				// Every hole type of a seam and of a public mock takes a builder struct, whatever places it reaches: the seam's tree
				// calls a member per level, bound under names of their own, and binds no payload. Only a public mock's body reads the
				// member calls of its routes; a seam's is written from its type's bodies (`TypeBodies`). A seam's own internal mock takes
				// builders of its own (`ScopeGenerator.seamMockBuilders`), whatever this gives the seam's builder.
				for isSendable in [false, true] {
					memberBindingNodesByLabel[label(of: holeType, isSendable: isSendable), default: [:]].merge(byType.memberBindingKeysByFamily[isSendable, default: [:]]) { $0.union($1) }
				}
				callRoutes += byType.callRoutes
				// A site is one hole type's, so no two types name it; as its enum place below, a site's members are the last given.
				for (site, members) in byType.routeMembersBySite {
					routeMembersBySite[site] = members
				}
				innerScopeNodesByKey.merge(byType.innerScopeNodesByKey) { $0.union($1) }
				for (site, enumPlace) in byType.enumPlaceBySite {
					holesBySite[site]?.setEnumPlace(enumPlace)
				}
			}
			let isActor = seam.declarationType == .actorType
			for isSendable in [false, true] {
				let key = SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: isSendable)
				let typeName = isSendable ? rootTypeNames.sendable : rootTypeNames.plain
				let nestedEnums = byType.enums.filter { $0.key.isSendable == isSendable && $0.rootTypeName != nil }
				let cases = byType.rootEnum(isSendable: isSendable)?.cases ?? []
				// A root with no case of its own takes no builder, and is declared only where the `@Sendable` enum holds an enum
				// nested in it.
				guard !cases.isEmpty || !nestedEnums.isEmpty else { continue }
				ownEnums.append(SeamSignature.ScopeEnum(key: key, typeName: typeName, builderLabel: label(of: holeType, isSendable: isSendable), cases: cases, describesActor: isActor))
				ownEnums += nestedEnums
				guard !cases.isEmpty else { continue }
				let builderLabel = label(of: holeType, isSendable: isSendable)
				let internalName = names.claim(ScopeGenerator.functionName(toBuildPropertyNamed: builderLabel))
				internalNameByFamily[key] = internalName
				// The builder is as visible as the narrowest place it builds, and each inner seam it carries an enum of, capped
				// at the seam.
				// The enums the builder reaches: its root, then the enums nested by type its cases lead to, in their order.
				var narrowest: (level: AccessLevel, cause: TypeAccessProof.Cause?, seam: TypeDescription?) = (seamTypeAccess, nil, nil)
				let rootEnum = SeamSignature.ScopeEnum(key: key, typeName: typeName, builderLabel: builderLabel, cases: cases, describesActor: isActor)
				let nestedByTypeEnums = byType.enums.filter { $0.rootTypeName != nil }
				let reachedKeys = Self.enumKeysReached(from: key, in: Dictionary(([rootEnum] + nestedByTypeEnums).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first }))
				// The places the builder reaches, each by its own access: each place is a case of its own.
				for reachedEnum in [rootEnum] + nestedByTypeEnums where reachedKeys.contains(reachedEnum.key) {
					for enumCase in reachedEnum.cases {
						let sites: [SeamSignature.Hole.Site] = switch enumCase.kind {
						case let .place(sites):
							sites
						case .nested, .inner, .fill:
							[]
						}
						for site in sites {
							guard let hole = holesBySite[site] else { continue }
							let access = SeamSignature.Places.BuilderAccess(level: hole.tierAccess, cause: hole.accessCause)
							if access.level < narrowest.level {
								narrowest = (access.level, access.cause, nil)
							}
						}
					}
				}
				for reachedKey in [key] + nestedByTypeEnums.map(\.key) where reachedKeys.contains(reachedKey) {
					for inner in innerAccessByEnum[reachedKey, default: []] where min(inner.level, seamTypeAccess) < narrowest.level {
						narrowest = (min(inner.level, seamTypeAccess), inner.cause, inner.seam)
					}
				}
				let enumType: TypeDescription = scopeTypeNames.areQualified ? .nested(name: typeName, parentType: seamType, generics: []) : .simple(name: typeName, generics: [])
				// The type of the builder a person writes is the one every place the builder reaches takes, its own and those it
				// hands up from the seams it calls, as the struct's no-scope initializer is handed it.
				var enumsReachedByKey = calledSeamsEnums
				for reachedEnum in [rootEnum] + nestedByTypeEnums {
					enumsReachedByKey[reachedEnum.key] = reachedEnum
				}
				let placesOfReadableType = SeamSignature.ScopeEnum.sitesReached(from: key, in: enumsReachedByKey)
					.compactMap { site in sortKeyBySite[site].map { (site: site, sortKey: $0) } }
					.sorted { $0.sortKey < $1.sortKey }
					.compactMap { holesBySite[$0.site] }
				let parameterType = ReservedName.levelType(ofEnum: enumType, built: builtType)
				let form = Self.builderForm(ofPlaces: placesOfReadableType)
				formByFamily[key] = (form, placesOfReadableType.first)
				sitesByFamily[key] = Set(placesOfReadableType.map(\.site))
				builders.append(SeamSignature.Builder(
					enumKey: key,
					label: builderLabel,
					internalName: internalName,
					parameterType: parameterType,
					readableParameterType: Self.readableBuilderType(of: form, returning: builtType, isSendable: isSendable),
					takesBuilderStruct: true,
					tierAccess: narrowest.level,
					accessCause: narrowest.cause,
					narrowingInnerSeam: narrowest.seam,
					narrowerTierLabels: narrowerTierLabels(of: holeType, isSendable: isSendable),
					leadsOnlyThroughFulfillersLevels: !bindsReceivesAgain && !keysBesideFulfillersLevels.contains(key),
				))
			}
		}
		// Every place carries the names of the builder of its family, a fill's among them: a place in a `@Sendable` enum is
		// built by the `@Sendable` builder, which its fill is handed to, so the fill is `@Sendable`.
		let sitesInOrder = sortKeyBySite.map { (site: $0.key, sortKey: $0.value) }.sorted { $0.sortKey < $1.sortKey }.map(\.site)
		var builderNamesByFamily = [SeamSignature.ScopeEnum.Key: SeamSignature.Hole.BuilderNames]()
		for site in sitesInOrder {
			guard let hole = holesBySite[site], hole.innerSeamType == nil else { continue }
			let isSendable = hole.enumPlace?.isBuiltBySendableBuilder ?? false
			let key = SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: hole.holeType, isSendable: isSendable)
			let builder: SeamSignature.Hole.BuilderNames
			if let namesOfFamily = builderNamesByFamily[key] {
				builder = namesOfFamily
			} else {
				let builderLabel = label(of: hole.holeType, isSendable: isSendable)
				builder = SeamSignature.Hole.BuilderNames(
					label: builderLabel,
					narrowerTierLabels: narrowerTierLabels(of: hole.holeType, isSendable: isSendable),
					internalName: internalNameByFamily[key] ?? ScopeGenerator.functionName(toBuildPropertyNamed: builderLabel),
					isSendable: isSendable,
				)
				builderNamesByFamily[key] = builder
			}
			holesBySite[site]?.setBuilder(builder)
		}
		// The functions that build the wrapper places come after the builders. Two places in separate scopes of the tree may
		// share a function name, since neither function is in scope where the other is declared; none may equal a builder,
		// which is in scope throughout the body.
		let namesOfBuilders = names.taken.subtracting(namesDeclaredBeforeTheBuilders)
		for site in sitesInOrder {
			guard let hole = holesBySite[site], hole.innerSeamType == nil, !hole.property.propertyType.isConstant else { continue }
			var name = ScopeGenerator.functionName(toBuildPropertyNamed: hole.property.label)
			while namesOfBuilders.contains(name) {
				name = "\(name)_".spelledAsJoinedIdentifier
			}
			holesBySite[site]?.wrapperFunctionName = name
		}
		// The names the seam's tree binds the structs its member calls return under, after every other name it binds for its
		// builders, and apart from the functions that build the wrapper places.
		let reservedForBindings = names.taken.union(holesBySite.values.compactMap(\.wrapperFunctionName))
		// The names the fills of a call whose fill leads to a place take the scope value the inner seam handed them under, one
		// per call and builder filled, whatever hole type it leads to, apart from every name above; for a seam's builder struct,
		// one per type of the struct of the fill's own level, each after the label of the builder whose route leads there.
		var innerScopes = [(innerScope: SeamSignature.Hole.RouteStep.InnerScope, callPath: [Property], rootBuilderLabel: String)]()
		for hole in holesBySite.values {
			guard let enumPlace = hole.enumPlace else { continue }
			let rootBuilderLabel = label(of: hole.holeType, isSendable: enumPlace.isBuiltBySendableBuilder)
			innerScopes += enumPlace.route.compactMap(\.innerScope).map { ($0, $0.callPath(onRouteTo: hole.sitePath), rootBuilderLabel) }
		}
		for callRoute in callRoutes {
			let rootBuilderLabel = label(of: callRoute.rootKey.holeType, isSendable: callRoute.rootKey.isSendable)
			innerScopes += callRoute.route.compactMap(\.innerScope).map { ($0, $0.callPath(onRouteTo: callRoute.sitePath), rootBuilderLabel) }
		}
		// One per node of the seam's graph and case: `__safeDI_<builder>_<case>`, after the label of the builder whose root enum
		// the route starts at.
		let memberBindingNamesByLabel = namesMemberBindings ? memberBindingNames(of: memberBindingNodesByLabel, reservedNames: reservedForBindings) : [:]
		let innerScopeNames = Self.innerScopeNames(of: innerScopes, nodesByKey: innerScopeNodesByKey, reservedNames: reservedForBindings)
		func namedRoute(_ route: [SeamSignature.Hole.RouteStep], to sitePath: [Property]) -> [SeamSignature.Hole.RouteStep] {
			route.map { step in
				step.named(
					nil,
					innerScopeName: step.innerScope.flatMap { innerScopeNames[InnerScopeKey(callPath: $0.callPath(onRouteTo: sitePath), innerKey: $0.innerKey, enumType: $0.enumType)] },
				)
			}
		}
		// Each step's member call bound under its name, and no member call for a step whose call has no name.
		func namedMembers(_ members: [SeamSignature.Hole.RouteStep.Member?], of route: [SeamSignature.Hole.RouteStep], to sitePath: [Property], ofHoleType holeType: SeamSignature.HoleType, isSendable: Bool) -> [SeamSignature.Hole.RouteStep.Member?] {
			let memberNameByKey = memberBindingNamesByLabel[label(of: holeType, isSendable: isSendable), default: [:]]
			return zip(members, route).map { member, step in
				member.flatMap { member in
					memberNameByKey[ValuesBindingKey(path: member.bindingPath(onRouteTo: sitePath), caseName: step.caseName)].map { member.named($0) }
				}
			}
		}
		for site in holesBySite.keys {
			guard let hole = holesBySite[site], hole.innerSeamType == nil, let enumPlace = hole.enumPlace else { continue }
			routeMembersBySite[site] = namedMembers(routeMembersBySite[site] ?? [], of: enumPlace.route, to: hole.sitePath, ofHoleType: hole.holeType, isSendable: enumPlace.isBuiltBySendableBuilder)
			// Only an inner scope on the route is named here, and few routes have one.
			guard enumPlace.route.contains(where: { $0.innerScope != nil }) else { continue }
			holesBySite[site]?.enumPlace = SeamSignature.Hole.EnumPlace(
				nestedByTypeIn: enumPlace.enumTypeName,
				levelKey: enumPlace.levelKey,
				rootEnumTypeName: enumPlace.rootEnumTypeName,
				caseName: enumPlace.caseName,
				valuesTypeName: enumPlace.valuesTypeName,
				memberValuesTypeName: enumPlace.memberValuesTypeName,
				isBuiltBySendableBuilder: enumPlace.isBuiltBySendableBuilder,
				route: namedRoute(enumPlace.route, to: hole.sitePath),
				values: enumPlace.values,
			)
		}
		callRoutes = callRoutes.map { callRoute in
			SeamSignature.CallRoute(
				sitePath: callRoute.sitePath,
				innerKey: callRoute.innerKey,
				rootKey: callRoute.rootKey,
				route: namedRoute(callRoute.route, to: callRoute.sitePath),
				routeMembers: namedMembers(callRoute.routeMembers, of: callRoute.route, to: callRoute.sitePath, ofHoleType: callRoute.rootKey.holeType, isSendable: callRoute.rootKey.isSendable),
				caseName: callRoute.caseName,
				memberValuesType: callRoute.memberValuesType,
				handsFillLevelStruct: callRoute.handsFillLevelStruct,
				reentersEnclosingFill: callRoute.reentersEnclosingFill,
			)
		}

		// This seam's enums first, then every enum their cases reach, each once, breadth first: only those, so a place that
		// a seam this one calls fills, which no builder of this one reaches, changes nothing a caller of this one passes. A
		// call's case for a builder it fills reaches the inner seam's enum whose value it carries, which a caller's reader of
		// the inner seam's levels walks.
		// Which of this seam's carrier levels take their values positionally is decided here, by the seam's own module, and
		// recorded on its enums, which every caller reads. A carrier's members are `public`, so the seam's type caps them.
		let positionalLevels = SeamCarrierValues.positionalLevels(of: ownEnums, memberAccess: seamTypeAccess)
		for index in ownEnums.indices {
			guard let level = SeamCarrierValues.level(ofEnum: ownEnums[index].type), positionalLevels.contains(level) else { continue }
			ownEnums[index].takesValuesPositionally = true
		}
		var seenKeys = Set(ownEnums.map(\.key))
		// A public mock's enums are generated by its module alone, and computed again by each module that calls the mock, so
		// each marks the cases of its own cycles of enums `indirect` here, as a module's seams are once they settle.
		var scopeEnums = scopeTypeNames.areQualified ? Self.markingIndirectCases(of: ownEnums, componentByKey: Self.componentByKey(of: ownEnums)) : ownEnums
		var nextEnumIndex = 0
		while nextEnumIndex < scopeEnums.count {
			for enumCase in scopeEnums[nextEnumIndex].cases {
				for innerKey in [SeamSignature.ScopeEnum.heldKey(of: enumCase), SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)].compactMap(\.self) {
					guard seenKeys.insert(innerKey).inserted, let innerEnum = reachedEnum(innerKey) else { continue }
					scopeEnums.append(innerEnum)
				}
			}
			nextEnumIndex += 1
		}
		markFillsOfPlacesNeverAskedForBefore(in: &scopeEnums, firstCount: ownEnums.count, handedToCallers: seenKeys, reachedEnum: reachedEnum)
		// The places in the order the builders reach them, with an explicit stack: cases can recurse.
		var orderedHoles = [SeamSignature.Hole]()
		var seenSites = Set<SeamSignature.Hole.Site>()
		let enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		var visitedEnums = Set<SeamSignature.ScopeEnum.Key>()
		var builderBySite = [SeamSignature.Hole.Site: SeamSignature.Builder]()
		var holesWithBuilders = [(hole: SeamSignature.Hole, builder: SeamSignature.Builder)]()
		for builder in builders {
			var keysToVisit = [builder.enumKey]
			while let key = keysToVisit.popLast() {
				guard visitedEnums.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
				var innerKeys = [SeamSignature.ScopeEnum.Key]()
				for enumCase in scopeEnum.cases {
					var sites = [SeamSignature.Hole.Site]()
					switch enumCase.kind {
					case let .place(placeSites):
						sites = placeSites
					case let .nested(innerKey, _, _),
					     let .inner(innerKey, _, _),
					     let .fill(_, _, innerKey, _, _):
						innerKeys.append(innerKey)
					}
					for site in sites where seenSites.insert(site).inserted {
						if let hole = holesBySite[site] {
							orderedHoles.append(hole)
							builderBySite[site] = builder
							holesWithBuilders.append((hole, builder))
						}
					}
				}
				keysToVisit.append(contentsOf: innerKeys.reversed())
			}
		}
		var shapedBuilders = ShapedBuilders(holes: orderedHoles, builders: builders, scopeEnums: scopeEnums, builderBySite: builderBySite, holesWithBuilders: holesWithBuilders, callRoutes: callRoutes, routeMembersBySite: routeMembersBySite, labelsEveryTierTakes: labelsEveryTierTakes)
		// A place that something else leads to as well is asked for there, and reported where the initializer can't take it.
		if !placesLeftNil.isEmpty {
			var placesListed = Set(holesAskedForOtherwise.map { SeamFactsNode.LeftOutPlace(ownerType: $0.ownerType, property: $0.property, site: nil) })
			for (call, sites) in callSitesAskedForOtherwise {
				for hole in call.passedUpHoles {
					GenerationWork.record(1, by: .listingPlacesLeftNil)
					guard sites.contains(hole.site) else { continue }
					placesListed.insert(SeamFactsNode.LeftOutPlace(ownerType: call.builtInstantiable?.concreteInstantiable, property: hole.property, site: hole.site))
				}
			}
			shapedBuilders.placesLeftNil = placesLeftNil.filter { placesListed.insert($0.leftOutPlace).inserted }
		}
		let buildersThroughLevels = builders.filter(\.leadsOnlyThroughFulfillersLevels)
		let keysAskedForBefore = Set(builders.lazy.filter { !$0.leadsOnlyThroughFulfillersLevels }.map(\.enumKey))
		// The one place that decides where a `@Sendable` builder can stand for the plain one of its hole type.
		let plainKeysServedBySendableBuilder = Set(builders.lazy.map(\.enumKey).filter { key in
			guard !key.isSendable, let plain = formByFamily[key], let sendable = formByFamily[key.ofSendableFamily] else { return false }
			guard plain.form.takesValue, sendable.form.takesValue, let plainPlace = plain.firstPlace, let sendablePlace = sendable.firstPlace else {
				return plain.form.takesValue == sendable.form.takesValue
			}
			return ForwardedValueComparison(
				ofPlaces: [plainPlace, sendablePlace],
				holeType: key.holeType,
				instantiables: instantiables,
				declaredTypeNames: declaredTypeNames,
			).forwardsSameValue(plainPlace, as: sendablePlace)
		})
		shapedBuilders.plainKeysServedBySendableBuilder = plainKeysServedBySendableBuilder
		func isServedWithoutPlainBuilder(_ builder: SeamSignature.Builder) -> Bool {
			plainKeysServedBySendableBuilder.contains(builder.enumKey) && keysAskedForBefore.contains(builder.enumKey.ofSendableFamily)
		}
		// Without one of the others, the initializer hands on the `@Sendable` builder of its hole type as the plain one, which
		// code that isn't `@Sendable` can call too, or gives `nil`. A place that is required has to be given something.
		if !buildersThroughLevels.isEmpty, buildersThroughLevels.allSatisfy({ builder in
			builder.enumKey.holeType.builtType.isOptional || isServedWithoutPlainBuilder(builder)
		}) {
			// Their labels are those of a tree that names no other hole type, which may have renamed them (`stems(of:)`).
			let stems = stems(of: namedHoleTypes.filter(holeTypesNamedBesideFulfillersLevels.contains))
			shapedBuilders.buildersBesideFulfillersLevels = builders.filter { !$0.leadsOnlyThroughFulfillersLevels }.map { builder in
				let stem = stems[builder.enumKey.holeType, default: ""]
				return ScopeGenerator.SeamRoot.BuilderBesideFulfillersLevels(
					key: builder.enumKey,
					labelByTier: Dictionary(tierNames.tiers.map { ($0.tier, $0.label(ofStem: stem, isSendable: builder.enumKey.isSendable)) }, uniquingKeysWith: { first, _ in first }),
				)
			}
		}
		// SafeDI 2.4.6 asked for the `@Sendable` builder alone where a loop comes back to a plain function through a library that
		// the tree fills. Code people wrote gives no plain builder there.
		if !reenteringCalls.isEmpty, buildersThroughLevels.allSatisfy(isServedWithoutPlainBuilder) {
			let buildersAskedForBefore = shapedBuilders.buildersBesideFulfillersLevels ?? builders.map { builder in
				ScopeGenerator.SeamRoot.BuilderBesideFulfillersLevels(
					key: builder.enumKey,
					labelByTier: Dictionary(tierNames.tiers.map { ($0.tier, builder.label(inTierAt: $0.tier)) }, uniquingKeysWith: { first, _ in first }),
				)
			}
			// A place that the `@Sendable` builder doesn't lead to had its plain builder there too.
			let buildersBesidePlainTwins = buildersAskedForBefore.filter { builder in
				!plainKeysServedBySendableBuilder.contains(builder.key)
					|| !sitesByFamily[builder.key, default: []].isSubset(of: sitesByFamily[builder.key.ofSendableFamily, default: []])
			}
			if buildersBesidePlainTwins.count < buildersAskedForBefore.count {
				shapedBuilders.buildersBesidePlainTwins = buildersBesidePlainTwins
			}
		}
		return shapedBuilders
	}

	/// A place beneath the level of a library type that fills another place, whose builder the seam's widest initializer
	/// can't take (`ShapedBuilders.placesLeftNil`).
	struct PlaceLeftNil {
		/// The type that declares the place, or the library type whose call hands it up.
		let ownerType: TypeDescription
		let property: Property
		/// The place in the tree of the library type that hands it up, or `nil` for a place of a type that is built in line.
		let site: SeamSignature.Hole.Site?
		/// Its hole type, or `nil` where SafeDI 2.4.6 didn't name the seam's builders apart from it, since the called library
		/// type itself asks for it only now.
		let holeTypeNamedBefore: SeamSignature.HoleType?
		let accessCause: TypeAccessProof.Cause?

		/// The place as the seam's nodes leave it out.
		var leftOutPlace: SeamFactsNode.LeftOutPlace {
			SeamFactsNode.LeftOutPlace(ownerType: ownerType, property: property, site: site)
		}
	}

	/// A call whose fill leads to a place, the builder filled, and the type of the scope value it hands: what one inner scope's
	/// name is per. A public mock hands one inner scope per call and builder, and a seam's builder struct the struct of the
	/// fill's own level per hole type and family whose places the fill holds.
	struct InnerScopeKey: Hashable {
		let callPath: [Property]
		let innerKey: SeamSignature.ScopeEnum.Key
		let enumType: TypeDescription
	}

	/// One call path of a seam's inner scopes: the names of the scope values bound at it, and of those anywhere beneath it.
	private struct CallPathLevel {
		var childIndexByProperty = [Property: Int]()
		var names = Set<String>()
		var namesBeneath = Set<String>()
	}

	/// The names the fills of each call and builder in `innerScopes` take the scope value the inner seam handed them under:
	/// `__safeDI_<call>_<builder>`, followed, where the call hands the fills of one builder more than one, by `_` and the label
	/// of the builder whose route leads to each, with `_` appended while a name in `reservedNames`, or one of a call that some
	/// path reaches on the way to this one, at it or beneath it, has it. A name is a function of the call's node of the seam's
	/// graph (`nodesByKey`), never of the path to it, as `memberBindingNames(of:reservedNames:)` names payloads: every path to
	/// a call names its inner scope alike. Calls are named shortest path first, then in the order of their spelling, so no
	/// name depends on the order the routes are met in.
	private static func innerScopeNames(
		of innerScopes: [(innerScope: SeamSignature.Hole.RouteStep.InnerScope, callPath: [Property], rootBuilderLabel: String)],
		nodesByKey: [InnerScopeKey: Set<BindingNode>],
		reservedNames: Set<String>,
	) -> [InnerScopeKey: String] {
		/// A call's node, the label of its property and the builder filled, and the type of the scope value it hands.
		struct InnerScopeNode: Hashable {
			let node: BindingNode
			let callLabel: String
			let innerKey: SeamSignature.ScopeEnum.Key
			let enumType: TypeDescription

			var call: Call {
				Call(node: node, callLabel: callLabel, innerKey: innerKey)
			}
		}
		struct Call: Hashable {
			let node: BindingNode
			let callLabel: String
			let innerKey: SeamSignature.ScopeEnum.Key
		}
		var nodeByKey = [InnerScopeKey: InnerScopeNode]()
		var builderLabelByNode = [InnerScopeNode: String]()
		var rootBuilderLabelByNode = [InnerScopeNode: String]()
		var callPathsByNode = [InnerScopeNode: Set<[Property]>]()
		var enumTypesByCall = [Call: Set<TypeDescription>]()
		for (innerScope, callPath, rootBuilderLabel) in innerScopes {
			let key = InnerScopeKey(callPath: callPath, innerKey: innerScope.innerKey, enumType: innerScope.enumType)
			guard let callProperty = callPath.last, let node = nodesByKey[key]?.min(by: { $0.sortKey < $1.sortKey }) else { continue }
			let innerScopeNode = InnerScopeNode(node: node, callLabel: callProperty.label.spelledWithoutBackticks, innerKey: innerScope.innerKey, enumType: innerScope.enumType)
			nodeByKey[key] = innerScopeNode
			builderLabelByNode[innerScopeNode] = innerScope.builderLabel
			// The label that sorts first, so no name depends on the order the routes are met in.
			rootBuilderLabelByNode[innerScopeNode] = min(rootBuilderLabelByNode[innerScopeNode] ?? rootBuilderLabel, rootBuilderLabel)
			callPathsByNode[innerScopeNode, default: []].insert(callPath)
			enumTypesByCall[innerScopeNode.call, default: []].insert(innerScope.enumType)
		}
		// Each node is spelled once, not once for every pair compared.
		let keyedNodes = callPathsByNode.map { node, callPaths in
			(node: node, shortestCallPath: callPaths.map(\.count).min() ?? 0, sortKey: node.node.sortKey + " " + node.callLabel + " " + node.innerKey.spelling + " " + node.enumType.asSource)
		}
		let orderedNodes = keyedNodes.sorted { first, second in
			first.shortestCallPath != second.shortestCallPath ? first.shortestCallPath < second.shortestCallPath : first.sortKey < second.sortKey
		}.map(\.node)
		// A tree of the call paths' properties, whose first level is the path without a call. Each path is followed one property
		// at a time: looking each prefix up as a list of its own hashed a chain of fills once per pair of its calls, so naming
		// grew with the cube of the chain's length.
		var levels = [CallPathLevel()]
		func levelIndices(of callPath: [Property]) -> [Int] {
			var index = 0
			return GenerationWork.taking(callPath, by: .findingCallPathLevels).map { property in
				if let childIndex = levels[index].childIndexByProperty[property] {
					index = childIndex
				} else {
					levels[index].childIndexByProperty[property] = levels.count
					index = levels.count
					levels.append(CallPathLevel())
				}
				return index
			}
		}
		var nameByNode = [InnerScopeNode: String]()
		for node in orderedNodes {
			let levelIndicesByCallPath = callPathsByNode[node, default: []].map { levelIndices(of: $0) }
			// The names are released before this node's is inserted, which would copy the sets they share otherwise.
			let name: String = {
				// Each name is asked of each set in turn, never of their union: a union made for every key holds every
				// payload's name, so naming the inner scopes grew with the square of the seam's places.
				var sets = [reservedNames]
				for levelIndices in levelIndicesByCallPath {
					sets += levelIndices.map { levels[$0].names }.filter { !$0.isEmpty }
					sets += levelIndices.suffix(1).map { levels[$0].namesBeneath }.filter { !$0.isEmpty }
				}
				let taken = GenerationWork.taking(NamesConsultedInTurn(sets), by: .namingInnerScopes)
				let isOneOfSeveral = (enumTypesByCall[node.call]?.count ?? 0) > 1
				let rootBuilderSuffix = isOneOfSeveral ? "_\(rootBuilderLabelByNode[node, default: ""].spelledWithoutBackticks)" : ""
				var name = ScopeGenerator.functionName(toBuildPropertyNamed: "\(node.callLabel)_\(builderLabelByNode[node, default: ""])\(rootBuilderSuffix)".spelledAsIdentifier)
				while taken.contains(name) {
					name = "\(name)_".spelledAsJoinedIdentifier
				}
				return name
			}()
			nameByNode[node] = name
			for levelIndices in levelIndicesByCallPath {
				for levelIndex in levelIndices.suffix(1) {
					levels[levelIndex].names.insert(name)
				}
				for levelIndex in levelIndices.dropLast() {
					levels[levelIndex].namesBeneath.insert(name)
				}
			}
		}
		return nodeByKey.compactMapValues { nameByNode[$0] }
	}

	/// The keys of the enums the enum of `key` reaches among `enumsByKey`, itself included.
	private static func enumKeysReached(from key: SeamSignature.ScopeEnum.Key, in enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]) -> Set<SeamSignature.ScopeEnum.Key> {
		var visited = Set<SeamSignature.ScopeEnum.Key>()
		var keysToVisit = [key]
		while let visitedKey = keysToVisit.popLast() {
			guard visited.insert(visitedKey).inserted else { continue }
			for enumCase in enumsByKey[visitedKey]?.cases ?? [] {
				if let heldKey = SeamSignature.ScopeEnum.heldKey(of: enumCase), enumsByKey[heldKey] != nil {
					keysToVisit.append(heldKey)
				}
			}
		}
		return visited
	}

	// MARK: The type of a builder a person writes

	/// What the builder a person writes for some places of one hole type, in one family, takes: its type follows from what
	/// the places forward, and nothing else (`builderForm(ofPlaces:)`).
	enum BuilderForm: Sendable {
		/// Nothing: every place is a plain or lazy one, or an instantiator that forwards nothing (`ErasedInstantiator<(), T>`),
		/// or `T.ForwardedProperties` beside such a place. The builder is `() -> B` whether or not a plain place is among the
		/// places, so a place that joins or leaves never flips it to a wrapper's `Builder` that takes `()`.
		case value
		/// Every place is an instantiator that forwards a value, whose type, `wrapperType`, is spelled alike: the builder is
		/// that wrapper's `Builder`, or its `Sendable` twin's in the `@Sendable` family.
		case wrapper(TypeDescription)
		/// Every place is an instantiator that forwards `forwarded`, through wrappers or spellings that differ: the builder is
		/// the erased wrapper's `Builder` over it.
		case erased(forwarded: TypeDescription)

		/// The value the builder takes, or `nil` for a builder that takes none.
		var forwardedValue: TypeDescription? {
			switch self {
			case .value:
				nil
			case let .wrapper(wrapperType):
				wrapperType.forwardedTypeOfWrapper?.strippingEscaping
			case let .erased(forwarded):
				forwarded
			}
		}

		/// Whether the builder takes a value.
		var takesValue: Bool {
			forwardedValue != nil
		}
	}

	/// The form of the builder a person writes for `places`, places of one hole type reached by one family's builder or
	/// level, whose forwarded values agree (`placesForwardingOtherValues(among:comparison:)` reports those that do not). A
	/// builder of places that forward nothing takes nothing, as a plain place's does. The value the erased form takes is the
	/// most explicit of the places' spellings of it (`TypeDescription.mostExplicitSpelling(among:)`): chosen by the
	/// spellings' shapes, never by where the places are, their names or the order of levels, so renaming a file or a type
	/// never respells it. Reads nothing but the places, so a mock's builder can take the same type over its own places
	/// (`builderForm(ofPlaceProperties:)`).
	static func builderForm(ofPlaces places: [SeamSignature.Hole]) -> BuilderForm {
		builderForm(ofPlaceProperties: places.map(\.property))
	}

	/// The form of the builder a person writes for places whose properties are `properties`, as `builderForm(ofPlaces:)`.
	static func builderForm(ofPlaceProperties properties: [Property]) -> BuilderForm {
		guard !properties.isEmpty, properties.allSatisfy(\.propertyType.isAnyInstantiator) else { return .value }
		// A place that forwards nothing makes the builder take nothing: the places forward the same value, so each other place
		// forwards nothing too, or `T.ForwardedProperties`, which beside it is nothing.
		let forwardedTypes = properties.compactMap { $0.typeDescription.forwardedTypeOfWrapper?.strippingEscaping }
		guard forwardedTypes.count == properties.count, let firstForwardedType = forwardedTypes.first else { return .value }
		let wrapperTypes = properties.map(\.typeDescription.unwrapped.strippingEscaping)
		if Set(wrapperTypes.map(\.asSource)).count == 1 {
			return .wrapper(wrapperTypes[0])
		}
		return .erased(forwarded: firstForwardedType.mostExplicitSpelling(among: forwardedTypes.dropFirst()))
	}

	/// The type of the builder a person writes in `form`, returning `builtType`, in the `@Sendable` family where `isSendable`,
	/// as a parameter of the readable initializer spells it.
	static func readableBuilderType(of form: BuilderForm, returning builtType: TypeDescription, isSendable: Bool) -> TypeDescription {
		switch form {
		case .value:
			let functionType = TypeDescription.closure(arguments: [], isAsync: false, doesThrow: false, returnType: builtType)
			// safedi-source-rule: allow parameterWithoutEscapingNames — the type is a closure SafeDI makes, and no name.
			return (isSendable ? functionType.asSendableFunction : functionType).asFunctionParameter
		case let .wrapper(wrapperType):
			return wrapperType.wrapperBuilderParameterType(isSendable: isSendable)
		case let .erased(forwarded):
			return .attributed(erasedBuilderType(forwarding: forwarded, returning: builtType, isSendable: isSendable), specifiers: [], attributes: ["escaping"])
		}
	}

	/// `ErasedInstantiator<forwarded, builtType>.Builder`, or `SendableErasedInstantiator`'s where `isSendable`: how a builder
	/// struct spells a builder that takes a forwarded value, since the constrained wrappers cannot be spelled over its
	/// generic parameter.
	static func erasedBuilderType(forwarding forwarded: TypeDescription, returning builtType: TypeDescription, isSendable: Bool) -> TypeDescription {
		.nested(
			name: Dependency.wrapperBuilderTypeName,
			parentType: .simple(name: isSendable ? Dependency.sendableErasedInstantiatorType : Dependency.erasedInstantiatorType, generics: [forwarded, builtType]),
			generics: [],
		)
	}

	/// How two places of one builder are compared for the value they forward: a type the projection
	/// `TypeDescription.withoutSpellingDifferences(qualifiedByModulesNamed:orDeclaringModulesNamed:declaredTypeNames:)` shows
	/// two spellings of are one value, and nothing is the same value as the `ForwardedProperties` of the type that fills
	/// the builder, which a type that conforms to `Instantiable` by hand may declare as anything.
	struct ForwardedValueComparison {
		/// The type a declaration must fulfill to fill the builder.
		let fillingType: TypeDescription
		/// The modules that declare each place's owner, by owner.
		let moduleNameByOwner: [TypeDescription: String]
		let declaredTypeNames: DeclaredTypeNames

		/// Compares places among `places`, which hold values of `holeType`.
		init(ofPlaces places: [SeamSignature.Hole], holeType: SeamSignature.HoleType, instantiables: [TypeDescription: Instantiable], declaredTypeNames: DeclaredTypeNames) {
			fillingType = holeType.instantiatedType
			moduleNameByOwner = Dictionary(places.compactMap { place in instantiables[place.ownerType]?.moduleName.map { (place.ownerType, $0) } }, uniquingKeysWith: { first, _ in first })
			self.declaredTypeNames = declaredTypeNames
		}

		/// Whether `place` and `otherPlace` forward the same value.
		func forwardsSameValue(_ place: SeamSignature.Hole, as otherPlace: SeamSignature.Hole) -> Bool {
			switch (place.forwardedType, otherPlace.forwardedType) {
			case (nil, nil):
				true
			case let (forwardedType?, nil), let (nil, forwardedType?):
				isForwardedPropertiesOfFillingType(forwardedType, seenFrom: [place, otherPlace])
			case let (forwardedType?, otherForwardedType?):
				projected(forwardedType.strippingEscaping, seenFrom: [place, otherPlace]) == projected(otherForwardedType.strippingEscaping, seenFrom: [place, otherPlace])
			}
		}

		/// Whether `forwardedType` is `T.ForwardedProperties`, `T` the type that fills the builder.
		private func isForwardedPropertiesOfFillingType(_ forwardedType: TypeDescription, seenFrom places: [SeamSignature.Hole]) -> Bool {
			guard case let .nested(name, parentType, generics) = forwardedType, name == Dependency.forwardedPropertiesType, generics.isEmpty else { return false }
			return projected(parentType, seenFrom: places).spelledCanonically == projected(fillingType, seenFrom: places).spelledCanonically
		}

		/// `type` without the spelling differences that the modules of `places`' owners, and the modules a spelling of the
		/// places may be qualified by, show; a name two modules declare is never seen through.
		private func projected(_ type: TypeDescription, seenFrom places: [SeamSignature.Hole]) -> TypeDescription {
			let ownerModuleNames = places.compactMap { moduleNameByOwner[$0.ownerType] }
			return type.withoutSpellingDifferences(
				qualifiedByModulesNamed: ["Swift"],
				orDeclaringModulesNamed: ownerModuleNames + places.flatMap(\.declaringModuleNames),
				declaredTypeNames: declaredTypeNames,
			)
		}
	}

	/// The places among `places`, of one builder, that forward another value than the first place by location, each with
	/// that first place: the reference follows declaration order by design, never names or the order places are visited in.
	static func placesForwardingOtherValues(among places: [SeamSignature.Hole], comparison: ForwardedValueComparison) -> [(place: SeamSignature.Hole, reference: SeamSignature.Hole)] {
		let orderedPlaces = places.sortedByForwardingLocation
		return orderedPlaces.first.map { reference in
			orderedPlaces.dropFirst().filter { !comparison.forwardsSameValue($0, as: reference) }.map { (place: $0, reference: reference) }
		} ?? []
	}

	/// What one tier names its builders by.
	struct TierNames {
		let tier: AccessLevel
		/// The labels of the parameters the tier takes: its own and every wider tier's.
		let parameterLabels: Set<String>

		/// The label the tier takes the builder of a hole type of `stem` under, in its family: the stem's label, with `_`
		/// appended while a parameter the tier takes has it.
		func label(ofStem stem: String, isSendable: Bool) -> String {
			var label = isSendable ? DependencyTreeGenerator.sendableBuilderLabel(ofStem: stem) : DependencyTreeGenerator.plainBuilderLabel(ofStem: stem)
			while parameterLabels.contains(label) {
				label = "\(label)_".spelledAsJoinedIdentifier
			}
			return label
		}
	}

	/// The stems of a seam's or a public mock's hole types, and the names of each of its tiers.
	struct BuilderNames {
		let stemByHoleType: [SeamSignature.HoleType: String]
		/// Each tier's names, widest first.
		let tiers: [TierNames]
	}

	/// The stems of `holeTypes`, and the names of each tier that `parameters`, each with the access of the narrowest tier
	/// that takes it, give their builders, widest first: `widestTier`, then each narrower access among `parameters`, each
	/// tier's labels computed from the labels it takes alone, so they never depend on the order the parameters are
	/// declared in.
	private static func tierNames(
		of holeTypes: [SeamSignature.HoleType],
		parameters: [(label: String, access: AccessLevel)],
		widestTier: AccessLevel,
	) -> BuilderNames {
		let tiers = [widestTier] + Set(parameters.map(\.access)).filter { $0 < widestTier }.sorted(by: >)
		return BuilderNames(
			stemByHoleType: stems(of: holeTypes),
			tiers: tiers.map { tier in
				TierNames(tier: tier, parameterLabels: Set(parameters.filter { $0.access >= tier }.map(\.label)))
			},
		)
	}

	/// The stem each of `holeTypes` is named by, from what it builds alone: its instantiated type as an identifier where
	/// the type it returns is the same, else the instantiated type's followed by `_` and the returned type's. Only a stem
	/// that equals another's, or whose plain label equals another's plain or `@Sendable` label, is named apart, by its types; no rung names an owner, a
	/// path or a parameter, so adding a place of a hole type already built never renames one, and adding a hole type renames
	/// another only when their stems or labels coincide.
	static func stems(of holeTypes: [SeamSignature.HoleType]) -> [SeamSignature.HoleType: String] {
		func stem(of type: TypeDescription) -> String {
			type.simplified.asIdentifier.spelledWithoutBackticks
		}
		// A builder of a place instantiated only if available returns an optional: its stem is its type's followed by
		// `Optional` in every seam, so a required builder of the same type added later renames neither.
		var stems = holeTypes.map { holeType in
			let stemOfType = holeType.instantiatedType == holeType.builtType.unwrapped
				? stem(of: holeType.instantiatedType)
				: "\(stem(of: holeType.instantiatedType))_\(stem(of: holeType.builtType.unwrapped))"
			return holeType.builtType.isOptional ? stemOfType + "Optional" : stemOfType
		}
		// A stem collides where another stem equals it, or gives its plain label as its own plain or `@Sendable` label: a
		// stem's plain label equal to another's `@Sendable` label names apart only the stem whose plain label it is
		// (`ServiceSendable` beside `Service`), so a hole type's own labels never follow another type's name. Equal stems give
		// equal plain labels, so counting the stems that give each label in each family finds every collision with one pass
		// over the stems: comparing every pair of stems, and lowering both stems' capitals for each pair, grew with the
		// square of the hole types. An optional builder's stem that collides is named apart first, so a required builder
		// keeps its name beside it.
		var labelCounts = BuilderLabelCounts(stems: stems)
		for namesApartOptionalStems in [true, false] {
			let colliding = holeTypes.indices.filter {
				(!namesApartOptionalStems || holeTypes[$0].builtType.isOptional) && labelCounts.collides(stems[$0])
			}
			guard !colliding.isEmpty else { continue }
			let collidingIndices = Set(colliding)
			let renamed = ScopeGenerator.identifierSafeNames(
				for: colliding.map { (label: stems[$0], suffixTypes: [holeTypes[$0].instantiatedType, holeTypes[$0].builtType]) },
				reservedNames: NamesBoundInMockTree(holeTypes.indices.filter { !collidingIndices.contains($0) }.map { stems[$0] }),
				countingWorkAs: .namingEntriesApart,
			)
			for (index, name) in zip(colliding, renamed) {
				labelCounts.replace(stems[index], with: name.spelledWithoutBackticks)
				stems[index] = name.spelledWithoutBackticks
			}
			// Two stems may still give one label: each that does takes a trailing underscore until none does.
			for index in namesApartOptionalStems ? colliding : Array(stems.indices) {
				while labelCounts.collides(stems[index]) {
					labelCounts.replace(stems[index], with: stems[index] + "_")
					stems[index] += "_"
				}
			}
		}
		return Dictionary(zip(holeTypes, stems), uniquingKeysWith: { first, _ in first })
	}

	/// How many of a set of stems give each builder label, in each family (`stems(of:)`).
	private struct BuilderLabelCounts {
		init(stems: [String]) {
			for stem in stems {
				add(stem)
			}
		}

		/// Whether another stem than one `stem` stands for gives `stem`'s plain label, as its plain or its `@Sendable` label. A
		/// stem's own two labels differ, so its own `@Sendable` label is never counted against it.
		func collides(_ stem: String) -> Bool {
			let plainLabel = plainBuilderLabel(ofStem: stem)
			return plainCountByLabel[plainLabel, default: 0] > 1 || sendableCountByLabel[plainLabel, default: 0] > 0
		}

		/// Counts `newStem` in the place of one `oldStem`.
		mutating func replace(_ oldStem: String, with newStem: String) {
			plainCountByLabel[plainBuilderLabel(ofStem: oldStem), default: 0] -= 1
			sendableCountByLabel[sendableBuilderLabel(ofStem: oldStem), default: 0] -= 1
			add(newStem)
		}

		private var plainCountByLabel = [String: Int]()
		private var sendableCountByLabel = [String: Int]()

		private mutating func add(_ stem: String) {
			plainCountByLabel[plainBuilderLabel(ofStem: stem), default: 0] += 1
			sendableCountByLabel[sendableBuilderLabel(ofStem: stem), default: 0] += 1
		}
	}

	/// The stem with its leading capitals lowered, keeping the last when a lowercase letter follows it, then `Builder`.
	static func plainBuilderLabel(ofStem stem: String) -> String {
		"\(loweredLeadingCapitals(of: stem))Builder".spelledAsIdentifier
	}

	static func sendableBuilderLabel(ofStem stem: String) -> String {
		"\(loweredLeadingCapitals(of: stem))SendableBuilder".spelledAsIdentifier
	}

	private static func loweredLeadingCapitals(of stem: String) -> String {
		// An ASCII stem, as nearly every identifier is, is read by its bytes: each is one `Character`, upper or lowercase
		// exactly where it is a Latin letter of that case, and lowered by its letter alone, so the result is the one the
		// reading by `Character` gives, without decoding a grapheme per letter.
		if stem.utf8.allSatisfy({ $0 < 0x80 }) {
			var bytes = Array(stem.utf8)
			let lowerCount = countOfLeadingCapitalsToLower(in: bytes, isUppercase: { $0 >= 0x41 && $0 <= 0x5A }, isLowercase: { $0 >= 0x61 && $0 <= 0x7A })
			for index in 0..<lowerCount {
				bytes[index] += 0x20
			}
			return lowerCount > 0 ? String(decoding: bytes, as: UTF8.self) : stem
		} else {
			let characters = Array(stem)
			let lowerCount = countOfLeadingCapitalsToLower(in: characters, isUppercase: \.isUppercase, isLowercase: \.isLowercase)
			return lowerCount > 0 ? String(characters[..<lowerCount]).lowercased() + String(characters[lowerCount...]) : stem
		}
	}

	/// How many of `elements`' leading capitals `loweredLeadingCapitals(of:)` lowers: every one, but the last when a
	/// lowercase letter follows it and it is not the first.
	private static func countOfLeadingCapitalsToLower<Element>(in elements: [Element], isUppercase: (Element) -> Bool, isLowercase: (Element) -> Bool) -> Int {
		var capitalCount = 0
		while capitalCount < elements.count, isUppercase(elements[capitalCount]) {
			capitalCount += 1
		}
		guard capitalCount > 0 else { return 0 }
		return capitalCount < elements.count && isLowercase(elements[capitalCount]) ? max(capitalCount - 1, 1) : capitalCount
	}

	/// The identifier a seam is named by inside a fill's or a dispatcher's name.
	static func seamStem(of seamType: TypeDescription) -> String {
		seamType.spelledCanonically.simplified.asIdentifier.spelledWithoutBackticks
	}

	// MARK: Private

	/// A place by the property that declares it, whatever ways lead to its type.
	private struct PlaceDeclaration: Hashable {
		let ownerType: TypeDescription
		let property: Property
	}

	private enum PlaceOrCall<Node: SeamShapingNode> {
		/// A place, with the cases on its path (see `ReachedPlace.steps`).
		/// `isBeneathFulfillersLevel` is whether a level of a library type that fills a place leads to it, as for a call.
		case place(PlaceDeclaration, sitePath: [Property], steps: [ReachedStep], isBeneathFulfillersLevel: Bool)
		/// A call that passes a builder up, with the cases on its path, and whether any `@Sendable` function, a fill's
		/// included, encloses it. For a call that fills a place, `stepOfFulfillersLevel` is `ReachedPlace`'s.
		case call(sitePath: [Property], generator: Node, steps: [ReachedStep], isInSendableFunction: Bool, stepOfFulfillersLevel: ReachedStep?, isBeneathFulfillersLevel: Bool)
		/// A seam's call inside a fill that re-enters an enclosing call's fill by name, with the cases on its path,
		/// the last its case for the builder the reused fill is passed for.
		case reenteringCall(sitePath: [Property], steps: [ReachedStep], stepOfFulfillersLevel: ReachedStep?)
	}

	/// A scope `placesAndCalls(in:reenteredFillsByKey:)` walks, and how far its walk of the scope's children has come.
	private struct PlacesAndCallsFrame<Node: SeamShapingNode> {
		let generator: Node
		let orderedChildren: [SeamShapingChild<Node>]
		var nextPosition: Int
		let path: [Property]
		/// The cases on the path to this scope's children (see `ReachedPlace.steps`).
		let steps: [ReachedStep]
		/// Whether a `@Sendable` function, a fill's included, encloses this scope's children.
		let isInSendableFunction: Bool
		/// Whether a fill encloses this scope's children.
		let isInsideFill: Bool
		/// The type that declares this scope's children, or `nil` for a call and a fill, whose children no case stands for.
		let type: TypeDescription?
		/// For a call that fills a place, the case of its own level for what it hands up (`ReachedPlace.stepOfFulfillersLevel`).
		var stepOfFulfillersLevel: ReachedStep?
		/// Whether the scope is, or is beneath, a fill of a call that fills a place itself.
		let isBeneathFulfillersLevel: Bool
		/// Where the path to this scope stands among the paths to the places that hold a hole, or `nil` off every one of them.
		let siteNode: Int?
	}

	/// What a scope's calls are told by, whichever way leads to the scope.
	private struct SettingOfScope: Hashable {
		let scope: ObjectIdentifier
		let isInSendableFunction: Bool
		/// Whether the scope stands inside a fill, whose hole type then takes builder structs.
		let isInsideFill: Bool
		/// Whether a level of a library type that fills a place leads to the scope.
		let isBeneathFulfillersLevel: Bool
	}

	/// The paths to a seam's or a public mock's places that hold a hole, joined where they start alike, so that a walk follows them a property at
	/// a time.
	private struct SitePaths {
		init(_ paths: [[Property]]) {
			for path in paths {
				var node = root
				for property in path {
					if let next = nextByProperty[node][property] {
						node = next
					} else {
						nextByProperty[node][property] = nextByProperty.count
						node = nextByProperty.count
						nextByProperty.append([:])
					}
				}
			}
		}

		let root = 0

		/// The node that `path` leads to from `node`, or `nil` where no place's path goes on that way.
		func node(along path: [Property], from node: Int?) -> Int? {
			path.reduce(node) { node, property in node.flatMap { nextByProperty[$0][property] } }
		}

		/// For each node, the node each property leads on to.
		private var nextByProperty: [[Property: Int]] = [[:]]
	}

	/// Every place and every call that passes a builder up in the tree `generator` roots, in the order the generated code
	/// reaches them: a seam call's fills are declared before the call. A fill's `@Sendable` function counts as one on the
	/// call's step, whose case for the builder filled leads to what the fill builds, which carries the called seam's root
	/// enum (`filledRootKey(of:in:)`).
	/// - Parameter reenteredFillsByKey: The fills a call inside a fill can re-enter (`emittingFillsByKey(inTreeRootedAt:)`):
	///   a call that re-enters one takes the called seam's struct from a member of its own case.
	/// - Parameter fulfillersHaveLevels: Whether a call that fills a place has a level of its own that its fills' places are on
	///   (`SeamDeclarationGraph.FulfillingCall`), as in a seam. In a public mock's tree they stay on the enclosing call's step.
	/// - Parameter sites: The paths of the places that hold a hole. The walk enters a scope again only on the way to one of
	///   them, or where the scope is met in another setting (`SettingOfScope`): the ways to a scope that many scopes build
	///   double with each layer above it, and a call is the same on each of them.
	private static func placesAndCalls<Node: SeamShapingNode>(in generator: Node, reenteredFillsByKey: [String: Node], fulfillersHaveLevels: Bool, sites: SitePaths) -> [PlaceOrCall<Node>] {
		/// Whether the walk enters `child`: its tree leads to a place, or to a call that re-enters a fill whose tree does.
		func leadsOn(_ child: Node) -> Bool {
			child.containsBuildSite || child.passesUpBuilder || (child.holdsCallReenteringEnclosingFill && !reenteredFillsByKey.isEmpty)
		}
		var settingsEntered = Set<SettingOfScope>()
		/// Whether the walk goes on to the scope of `generator`, asked before anything is made of the scope: many scopes can lead
		/// to one that many others are built in.
		func enters(_ generator: Node, isInSendableFunction: Bool, isInsideFill: Bool, isBeneathFulfillersLevel: Bool, siteNode: Int?) -> Bool {
			GenerationWork.record(1, by: .walkingTreeForBuilders)
			let isMetFirst = settingsEntered.insert(SettingOfScope(
				scope: ObjectIdentifier(generator),
				isInSendableFunction: isInSendableFunction,
				isInsideFill: isInsideFill,
				isBeneathFulfillersLevel: isBeneathFulfillersLevel,
			)).inserted
			return isMetFirst || siteNode != nil
		}
		var reached = [PlaceOrCall<Node>]()
		var frames = [PlacesAndCallsFrame(
			generator: generator,
			orderedChildren: generator.shapingChildren(propertiesGeneratedLater: []),
			nextPosition: 0,
			path: [],
			steps: [],
			isInSendableFunction: false,
			isInsideFill: false,
			type: generator.builtInstantiable?.concreteInstantiable,
			isBeneathFulfillersLevel: false,
			siteNode: sites.root,
		)]
		while let frame = frames.last {
			guard frame.nextPosition < frame.orderedChildren.count else {
				frames.removeLast()
				if !frame.generator.passedUpHoles.isEmpty {
					reached.append(.call(sitePath: frame.path, generator: frame.generator, steps: frame.steps, isInSendableFunction: frame.isInSendableFunction, stepOfFulfillersLevel: frame.stepOfFulfillersLevel, isBeneathFulfillersLevel: frame.isBeneathFulfillersLevel))
				}
				if let callStep = frame.steps.last {
					for reused in reenteredFills(by: frame.generator, in: reenteredFillsByKey) {
						let innerKey = filledRootKey(ofHole: reused.calledHole, in: frame.generator)
						let fulfillerBuildsInSendableFunction = reused.fill.children.first?.buildsInSendableFunction ?? false
						let filledBuilder = SeamDeclarationGraph.FilledBuilder(innerKey: innerKey, carriesInnerScope: !fulfillerBuildsInSendableFunction)
						reached.append(.reenteringCall(
							sitePath: frame.path,
							steps: frame.steps.dropLast() + [callStep.filling(filledBuilder)],
							stepOfFulfillersLevel: frame.stepOfFulfillersLevel?.filling(filledBuilder),
						))
					}
				}
				continue
			}
			frames[frames.count - 1].nextPosition += 1
			let child = frame.orderedChildren[frame.nextPosition]
			if let holeSite = child.node.holeSite {
				guard let type = frame.type else { continue }
				let isSendableWrapper = holeSite.property.propertyType.isSendable
				let sitePath = frame.path + [holeSite.property]
				reached.append(.place(
					PlaceDeclaration(ownerType: type, property: holeSite.property),
					sitePath: sitePath,
					steps: frame.steps + [ReachedStep(type: type, property: holeSite.property, pathLength: sitePath.count, buildsInSendableFunction: isSendableWrapper, filledBuilder: nil)],
					isBeneathFulfillersLevel: frame.isBeneathFulfillersLevel,
				))
			} else if leadsOn(child.node), child.node.fillEmitsCode {
				if child.node.fillHole != nil {
					// A fill of the call this frame is: the call's step becomes its case for the builder filled, on which the fill's
					// `@Sendable` function counts. The filled place's path in the inner seam's tree has no case of this seam's.
					guard let callStep = frame.steps.last, let innerKey = filledRootKey(of: child.node, in: frame.generator) else { continue }
					// A place inside a fill that builds its type in a `@Sendable` builder function of the type's own carries no inner
					// scope, a value bound outside that function.
					let fulfillerBuildsInSendableFunction = child.node.children.first?.buildsInSendableFunction ?? false
					let fillIsSendable = frame.generator.buildsInSendableFunction(ofFill: child.node)
					let pathOfFill = child.node.fillHole?.pathBeforePropertyInItsFill ?? []
					let siteNode = sites.node(along: pathOfFill, from: frame.siteNode)
					let isInSendableFunction = frame.isInSendableFunction || fillIsSendable
					let isBeneathFulfillersLevel = frame.isBeneathFulfillersLevel || frame.stepOfFulfillersLevel != nil
					guard enters(child.node, isInSendableFunction: isInSendableFunction, isInsideFill: true, isBeneathFulfillersLevel: isBeneathFulfillersLevel, siteNode: siteNode) else { continue }
					// A call that fills a place keeps the enclosing call's step, which leads to its own level.
					let stepsAbove = frame.stepOfFulfillersLevel == nil ? frame.steps.dropLast() : frame.steps[...]
					let stepOfCall = frame.stepOfFulfillersLevel ?? callStep
					frames.append(PlacesAndCallsFrame(
						generator: child.node,
						orderedChildren: child.node.shapingChildren(propertiesGeneratedLater: child.propertiesGeneratedLater),
						nextPosition: 0,
						path: frame.path + pathOfFill,
						steps: stepsAbove + [stepOfCall.filling(
							SeamDeclarationGraph.FilledBuilder(innerKey: innerKey, carriesInnerScope: !fulfillerBuildsInSendableFunction),
							inSendableFunction: fillIsSendable,
						)],
						isInSendableFunction: isInSendableFunction,
						isInsideFill: true,
						type: nil,
						isBeneathFulfillersLevel: isBeneathFulfillersLevel,
						siteNode: siteNode,
					))
				} else if frame.generator.fillHole != nil {
					// What a fill builds: the type the call's case for the builder filled holds the enum of. Its builder function, a
					// `Sendable` wrapper's, counts on the call's step too.
					let pathOfFulfiller = child.node.property.map { [$0] } ?? []
					let siteNode = sites.node(along: pathOfFulfiller, from: frame.siteNode)
					let isInSendableFunction = frame.isInSendableFunction || child.node.buildsInSendableFunction
					guard enters(child.node, isInSendableFunction: isInSendableFunction, isInsideFill: frame.isInsideFill, isBeneathFulfillersLevel: frame.isBeneathFulfillersLevel, siteNode: siteNode) else { continue }
					var steps = frame.steps
					if child.node.buildsInSendableFunction, let callStep = steps.popLast() {
						steps.append(ReachedStep(type: callStep.type, property: callStep.property, pathLength: callStep.pathLength, buildsInSendableFunction: true, filledBuilder: callStep.filledBuilder))
					}
					let path = frame.path + pathOfFulfiller
					let type = child.node.builtInstantiable?.concreteInstantiable
					var stepOfFulfillersLevel: ReachedStep?
					if fulfillersHaveLevels, child.node.calledBuilders != nil, let type, type != frames[0].type, let property = child.node.property {
						stepOfFulfillersLevel = ReachedStep(type: type, property: property, pathLength: path.count, buildsInSendableFunction: false, filledBuilder: nil)
					}
					frames.append(PlacesAndCallsFrame(
						generator: child.node,
						orderedChildren: child.node.shapingChildren(propertiesGeneratedLater: child.propertiesGeneratedLater),
						nextPosition: 0,
						path: path,
						steps: steps,
						isInSendableFunction: isInSendableFunction,
						isInsideFill: frame.isInsideFill,
						type: type,
						stepOfFulfillersLevel: stepOfFulfillersLevel,
						isBeneathFulfillersLevel: frame.isBeneathFulfillersLevel,
						siteNode: siteNode,
					))
				} else if let type = frame.type, let property = child.node.property {
					let siteNode = sites.node(along: [property], from: frame.siteNode)
					let isInSendableFunction = frame.isInSendableFunction || child.node.buildsInSendableFunction
					guard enters(child.node, isInSendableFunction: isInSendableFunction, isInsideFill: frame.isInsideFill, isBeneathFulfillersLevel: frame.isBeneathFulfillersLevel, siteNode: siteNode) else { continue }
					let path = frame.path + [property]
					frames.append(PlacesAndCallsFrame(
						generator: child.node,
						orderedChildren: child.node.shapingChildren(propertiesGeneratedLater: child.propertiesGeneratedLater),
						nextPosition: 0,
						path: path,
						steps: frame.steps + [ReachedStep(type: type, property: property, pathLength: path.count, buildsInSendableFunction: child.node.buildsInSendableFunction, filledBuilder: nil)],
						isInSendableFunction: isInSendableFunction,
						isInsideFill: frame.isInsideFill,
						// A call's children are its fills, which no case of its own stands for.
						type: child.node.calledBuilders == nil ? child.node.builtInstantiable?.concreteInstantiable : nil,
						isBeneathFulfillersLevel: frame.isBeneathFulfillersLevel,
						siteNode: siteNode,
					))
				}
			}
		}
		return reached
	}

	/// Marks each case of `seamRoots`' enums that holds an enum of its own strongly connected component `indirect`. Every
	/// enum of a cycle is generated by one module, whose seams are the ones computed here, and membership is a set property,
	/// so no name order reaches the output.
	static func markingIndirectCases(in seamRoots: [ScopeGenerator.SeamRoot?]) -> [ScopeGenerator.SeamRoot?] {
		var ownEnums = [SeamSignature.ScopeEnum]()
		for seamRoot in seamRoots.compactMap(\.self) {
			ownEnums += seamRoot.signature.scopeEnums.filter { $0.key.seamType == seamRoot.signature.seamType }
		}
		let componentByKey = componentByKey(of: ownEnums)
		// The library types whose own levels each loop holds. A type's own level is the one that describes no type beneath it.
		var libraryTypesByComponent = [Int: Set<TypeDescription>]()
		for ownEnum in ownEnums where ownEnum.key.describedType == nil {
			guard let component = componentByKey[ownEnum.key] else { continue }
			libraryTypesByComponent[component, default: []].insert(ownEnum.key.seamType)
		}
		GenerationWork.record(ownEnums.count, by: .declaringLevelsOfHoleTypes)
		return seamRoots.map { seamRoot in
			guard let seamRoot else { return nil }
			// A seam none of whose enums is in a cycle keeps its signature, whose call shape assigning the enums computes again.
			guard seamRoot.signature.scopeEnums.contains(where: { componentByKey[$0.key] != nil }) else { return seamRoot }
			// The enums are marked in a copy, assigned once, since each assignment computes the signature's call shape again.
			var signature = seamRoot.signature
			signature.scopeEnums = unmarkingLevelsSentInLoops(
				of: markingIndirectCases(of: seamRoot.signature.scopeEnums, componentByKey: componentByKey),
				libraryTypesOfLoop: { componentByKey[$0].flatMap { libraryTypesByComponent[$0] } ?? [] },
			)
			return seamRoot.with(signature: signature)
		}
	}

	/// The strongly connected component of each of `ownEnums` that is on a cycle of them, by key: an index shared by the
	/// enums of one component. An enum on no cycle has no entry, so no case is marked for it and its signature is kept
	/// (`markingIndirectCases(in:)`). The components are found in the order of the keys' spellings.
	static func componentByKey(of ownEnums: [SeamSignature.ScopeEnum]) -> [SeamSignature.ScopeEnum.Key: Int] {
		var heldKeys = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		for scopeEnum in ownEnums {
			heldKeys[scopeEnum.key] = scopeEnum.cases.compactMap(SeamSignature.ScopeEnum.heldKey(of:))
		}
		// Every enum of a cycle holds another enum of it, so the enums that hold none of `ownEnums` are left out.
		var edges = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		for (key, held) in heldKeys {
			let ownHeld = held.filter { heldKeys[$0] != nil }
			if !ownHeld.isEmpty {
				edges[key] = ownHeld
			}
		}
		let nodes = edges.keys.map { (key: $0, spelling: $0.spelling) }.sorted { $0.spelling < $1.spelling }.map(\.key)
		var componentByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for (index, component) in stronglyConnectedComponents(of: nodes, edges: { edges[$0, default: []].filter { edges[$0] != nil } }).enumerated() {
			for key in component where component.count > 1 || edges[key]?.contains(key) == true {
				componentByKey[key] = index
			}
		}
		return componentByKey
	}

	/// `scopeEnums`, with each case that holds an enum of its own enum's component in `componentByKey` marked `indirect`.
	static func markingIndirectCases(of scopeEnums: [SeamSignature.ScopeEnum], componentByKey: [SeamSignature.ScopeEnum.Key: Int]) -> [SeamSignature.ScopeEnum] {
		var scopeEnums = scopeEnums
		for enumIndex in scopeEnums.indices {
			guard let component = componentByKey[scopeEnums[enumIndex].key] else { continue }
			for caseIndex in scopeEnums[enumIndex].cases.indices {
				if case let .nested(innerKey, enumType, _) = scopeEnums[enumIndex].cases[caseIndex].kind, componentByKey[innerKey] == component {
					scopeEnums[enumIndex].cases[caseIndex].kind = .nested(enumKey: innerKey, enumType: enumType, isIndirect: true)
				} else if case let .inner(innerKey, enumType, _) = scopeEnums[enumIndex].cases[caseIndex].kind, componentByKey[innerKey] == component {
					scopeEnums[enumIndex].cases[caseIndex].kind = .inner(enumKey: innerKey, enumType: enumType, isIndirect: true)
				} else if case let .fill(innerKey, innerEnumType, heldKey, heldEnumType, _) = scopeEnums[enumIndex].cases[caseIndex].kind, componentByKey[heldKey] == component {
					scopeEnums[enumIndex].cases[caseIndex].kind = .fill(innerKey: innerKey, innerEnumType: innerEnumType, enumKey: heldKey, enumType: heldEnumType, isIndirect: true)
				}
			}
		}
		return scopeEnums
	}

	/// `scopeEnums`, whose loops are marked (`markingIndirectCases(of:componentByKey:)`), with no level marked as sent to an
	/// actor (`SeamSignature.ScopeEnum.Case.isLevelSentToActor`) where the loop leads from the actor back through a library
	/// type that builds it.
	///
	/// SafeDI 2.4.6 handed such a level as a closure’s result, and Swift 6.2.3 lets an actor take that whatever it holds. With
	/// `sending`, Swift refuses the app whose own object the actor would share, and also every app whose root is on the main
	/// actor (“task or actor isolated value cannot be sent”), which 2.4.6 builds and which may be safe. So for now an unsafe
	/// app with such a loop builds, as with 2.4.6, which refused some of them in one order of the actor’s properties and built
	/// them in the other (item 141 of the list for 2.4.8).
	///
	/// A level stays marked where an actor that isn’t a library type builds a library type too, held in a builder, lazily or
	/// as an instance: the level then holds that type’s level as well. That goes for the actor’s levels of every hole type, also
	/// of one that the other library type leaves no place of: an object in the actor’s own place may share a value too. Swift
	/// refused 2.4.6’s code for such a library, so no app relies on it. It took the code where the actor holds the library
	/// type only in a `Sendable` builder, whose level is `Sendable`: there the actor’s own places lose the mark.
	///
	/// It reads each case twice, whatever the loop holds.
	private static func unmarkingLevelsSentInLoops(of scopeEnums: [SeamSignature.ScopeEnum], libraryTypesOfLoop: (SeamSignature.ScopeEnum.Key) -> Set<TypeDescription>) -> [SeamSignature.ScopeEnum] {
		var scopeEnums = scopeEnums
		GenerationWork.record(2 * scopeEnums.reduce(0) { $0 + $1.cases.count }, by: .declaringLevelsOfHoleTypes)
		var keysOfLevelsHoldingLibraryTypes = Set<SeamSignature.ScopeEnum.Key>()
		var declarationsHoldingLibraryTypes = Set<SeamSignature.ScopeEnum.LevelDeclaration>()
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				guard case .inner = enumCase.kind else { continue }
				keysOfLevelsHoldingLibraryTypes.insert(scopeEnum.key)
				if !scopeEnum.key.isSendable, scopeEnum.key.describedType != nil {
					declarationsHoldingLibraryTypes.insert(scopeEnum.key.declaration)
				}
			}
		}
		for enumIndex in scopeEnums.indices {
			for caseIndex in scopeEnums[enumIndex].cases.indices where scopeEnums[enumIndex].cases[caseIndex].isLevelSentToActor {
				let (actorsLevel, holdsLibraryType): (SeamSignature.ScopeEnum.Key, Bool)
				switch scopeEnums[enumIndex].cases[caseIndex].kind {
				case let .nested(enumKey, _, isIndirect):
					guard isIndirect else { continue }
					(actorsLevel, holdsLibraryType) = (enumKey, keysOfLevelsHoldingLibraryTypes.contains(enumKey) || declarationsHoldingLibraryTypes.contains(enumKey.declaration))
				case let .inner(enumKey, _, isIndirect):
					guard isIndirect else { continue }
					(actorsLevel, holdsLibraryType) = (enumKey, false)
				case .place, .fill:
					continue
				}
				let actorType = actorsLevel.describedType ?? actorsLevel.seamType
				if !holdsLibraryType, libraryTypesOfLoop(actorsLevel).contains(where: { $0 != actorType }) {
					scopeEnums[enumIndex].cases[caseIndex].isLevelSentToActor = false
					scopeEnums[enumIndex].cases[caseIndex].isLevelOfLoopTakenByActor = true
				}
			}
		}
		return scopeEnums
	}
}

extension Sequence<SeamSignature.Hole> {
	/// The type a builder of each hole type of these places returns, as these places spell it: the most explicit of their
	/// spellings (`TypeDescription.mostExplicitSpelling(among:)`), which reads the spellings alone, so neither the places'
	/// labels, the types that declare them nor the order they are declared in decide it, and every site that spells it – the
	/// builder, the struct of a fill's own level, a caller's dispatchers and conversions – spells it alike. Found in one pass,
	/// since a scan of every place per hole type grows with their product; a hole type no place is of is absent, and a caller
	/// spells `holeType.builtType` for it.
	var builtTypeByHoleType: [SeamSignature.HoleType: TypeDescription] {
		var builtTypeByHoleType = [SeamSignature.HoleType: TypeDescription]()
		for hole in self {
			let holeType = hole.holeType
			builtTypeByHoleType[holeType] = builtTypeByHoleType[holeType].map { $0.mostExplicitSpelling(among: [hole.builtType]) } ?? hole.builtType
		}
		return builtTypeByHoleType
	}
}

extension SeamSignature.Hole.Site {
	/// A spelling that orders sites.
	var sortKey: String {
		"\(seamType.asSource) \(path.map(\.asSource).joined(separator: " "))"
	}
}

extension SeamSignature.Hole {
	/// Where a message about the value the place forwards is reported: at its declaration, or, for a place an inner seam
	/// passes up, at the property of this seam's tree through which the tree reaches that inner seam, since a build never
	/// reports in a file another module owns.
	var forwardingLocation: Dependency.DeclarationLocation? {
		passedUpRoute.first?.declarationLocation ?? declarationLocation
	}
}

extension [SeamSignature.Hole] {
	/// The places by `forwardingLocation`, places at one location in their order here, which keeps an inner seam's order.
	var sortedByForwardingLocation: [SeamSignature.Hole] {
		enumerated().sorted { first, second in
			let (firstLocation, secondLocation) = (first.element.forwardingLocation, second.element.forwardingLocation)
			return firstLocation == secondLocation ? first.offset < second.offset : Dependency.DeclarationLocation.precedesInSourceOrder(firstLocation, secondLocation)
		}.map(\.element)
	}
}
