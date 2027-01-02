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

// MARK: - Builder parameters

/// How a seam's generated initializer takes a builder for each place its tree builds a type no production
/// `@Instantiable` declaration the seam's module can see fulfills – a hole – and how the module that calls the seam
/// fills it. Kept apart from the rest of the seam computation, which a seam without holes runs exactly as before.
extension DependencyTreeGenerator {
	/// What the builder of a place a call passes up is labeled, and named apart by where the label collides: the label the
	/// seam that declares the place gives it.
	static func builderLabelCandidate(of passedUp: PassedUpHole) -> BuilderLabelCandidate {
		BuilderLabelCandidate(
			label: passedUp.declaringSeamLabel,
			suffixTypes: [
				passedUp.hole.ownerType,
				passedUp.hole.property.typeDescription.simplified,
				passedUp.hole.property.typeDescription,
				.simple(name: SeamSignature.Hole.pathLabels(of: passedUp.hole.sitePath), generics: []),
			],
		)
	}

	/// The access of the builder a seam takes for a place a call presents, `inner`, and what proves it: the builder's type names
	/// the inner seam's scope struct, as visible as that seam's type, and the property's type, which this seam's declarations
	/// prove again, its owner's module among those admitted. A fact of the place, the same for every call that presents it, so
	/// the case of each such call and the seam's hole of the place take one access.
	static func accessOfBuilder(passingUp inner: SeamSignature.Hole, of seam: Instantiable, seamTypeAccess: AccessLevel, proof: TypeAccessProof, instantiables: [TypeDescription: Instantiable]) -> SeamSignature.Places.BuilderAccess {
		let builderAccess = proof.access(
			ofParameterTyped: .closure(arguments: [inner.scopeSeamType], isAsync: false, doesThrow: false, returnType: inner.property.typeDescription),
			mentionedFrom: .declaration(seam),
			admittedModules: Set([seam.moduleName, instantiables[inner.ownerType]?.moduleName]),
		)
		return SeamSignature.Places.BuilderAccess(level: min(builderAccess.level, seamTypeAccess), cause: builderAccess.cause)
	}

	/// The way from a seam to the place of `passedUp`, and the types on it: to the call, and on as the called seam reaches the
	/// place. Round a loop, the called seam's way can lead through the same call of this seam, as an earlier reading of this seam
	/// found it. The way of `holeReadBefore`, the seam's hole of the place as it was read last, is kept then. Each reading of the
	/// loop would otherwise make the way longer, so a library's file would tell how often SafeDI read the loop. A way that is
	/// kept changes no other one, so a change goes round the loop once at most.
	private static func way(to passedUp: PassedUpHole, holeReadBefore: SeamSignature.Hole?) -> (route: [SeamSignature.Hole.DeclaredProperty], typesToOwner: [SeamSignature.Hole.PathType]) {
		if let holeReadBefore, holeReadBefore.passedUpRoute.starts(with: passedUp.route) {
			(holeReadBefore.passedUpRoute, holeReadBefore.typesToOwner)
		} else {
			(passedUp.route + passedUp.hole.passedUpRoute, passedUp.typesToCall + passedUp.hole.typesToOwner)
		}
	}

	/// The seam's hole of a place a call of its tree passes up, `passedUp`, labeled `builderLabel`: the called seam's hole,
	/// reached along the route to the call, which keeps every declaration of every call that presents the place.
	/// - Parameter holeReadBefore: The seam's hole of the place as the seam was read last, where the called seam's way to the
	///   place leads through this call.
	static func passedUpHole(_ passedUp: PassedUpHole, holeReadBefore: SeamSignature.Hole?, builderLabel: String, internalName: String, access: SeamSignature.Places.BuilderAccess) -> SeamSignature.Hole {
		let inner = passedUp.hole
		let way = way(to: passedUp, holeReadBefore: holeReadBefore)
		var passedUpHole = SeamSignature.Hole(
			ownerType: inner.ownerType,
			// The module that fills the place spells its type, as it does where a seam in another module than the owner holds it.
			declaringModuleNames: [],
			property: inner.property,
			instantiatedType: inner.instantiatedType,
			declarationLocation: inner.declarationLocation,
			erasedToConcreteExistential: inner.erasedToConcreteExistential,
			sitePath: inner.sitePath,
			declaredSitePath: inner.declaredSitePath,
			fillPropertyStack: inner.fillPropertyStack,
			fillConcreteTypeStack: inner.fillConcreteTypeStack,
			builderLabel: builderLabel,
			internalName: internalName,
			scopeSeamType: inner.scopeSeamType,
			scopeSeamModule: inner.scopeSeamModule,
			typesToOwner: way.typesToOwner,
			scopeTypeName: inner.scopeTypeName,
			fields: inner.fields,
			tierAccess: access.level,
			accessCause: access.cause,
			uncarriedDeclarations: inner.uncarriedDeclarations,
			cycleReentryDeclarations: inner.cycleReentryDeclarations,
			innerSeamType: passedUp.innerSeamType,
			passedUpRoute: way.route,
			isSendable: inner.isSendable,
			enumPlace: inner.enumPlace,
		)
		// The copy keeps every declaration of every call that presents the place.
		passedUpHole.reenteringCallDeclarations = inner.reenteringCallDeclarations
		passedUpHole.reenteringPlaceFields = inner.reenteringPlaceFields
		passedUpHole.declarationsHiddenByFields = inner.declarationsHiddenByFields
		passedUpHole.factsOfOtherWays = inner.factsOfOtherWays
		if inner.hidesWayWithoutValue {
			passedUpHole.hidesWayWithoutValue = true
		}
		return passedUpHole
	}

	/// The type that fulfills `hole` in `instantiables`, the declarations a module calling the seam sees, or `nil`
	/// when none does (`productionInstantiable(fulfilling:in:)`).
	///
	/// A class, a struct or an actor never fills a place of its own name that the seam spells `any Badge`: a type written
	/// after `any` is a protocol, so the seam’s `Badge` is another module’s. The rule reads the two names and not which
	/// types they mean, so it can't tell a place spelled `Badge` from the module’s own type.
	static func fulfillingInstantiable(of hole: SeamSignature.Hole, in instantiables: [TypeDescription: Instantiable]) -> Instantiable? {
		guard let instantiable = productionInstantiable(fulfilling: hole.instantiatedType, in: instantiables),
		      !onlySharesName(instantiable, ofProtocolAt: hole)
		else { return nil }
		return instantiable
	}

	/// Whether `instantiable` has the name of the protocol that the seam spells `any Badge` at `hole`, and so doesn't fill it
	/// (`fulfillingInstantiable(of:in:)`).
	private static func onlySharesName(_ instantiable: Instantiable, ofProtocolAt hole: SeamSignature.Hole) -> Bool {
		guard case .any = hole.property.typeDescription.asInstantiatedTypeSpelledAsDeclared.unwrapped else { return false }
		return hole.property.typeDescription.asInstantiatedType == hole.instantiatedType
			&& instantiable.concreteInstantiable == hole.instantiatedType
	}

	/// Whether `dependency`, an `@Instantiated` one, is a hole in a seam's tree when no production declaration fulfills
	/// its type: any type a nominal type could be. A function type, a tuple, an array, a dictionary, a metatype, or
	/// `Void` is not, since only hand-written code could build one: it stays `noInstantiableFound`.
	static func canBeHole(_ dependency: Dependency) -> Bool {
		switch dependency.asInstantiatedType {
		case .simple, .nested, .any, .composition, .hidden:
			true
		case .void, .optional, .implicitlyUnwrappedOptional, .some, .metatype, .attributed, .array, .dictionary, .tuple, .closure, .unknown, .variadic:
			false
		}
	}

	/// The holes of `seam`'s own sites and of the places its calls pass up, read from the seam's facts alone
	/// (`SeamSiteWalk.ownSites`, `SeamSiteWalk.callsPassingUpPlaces`): the holes `holes(of:generator:…)` makes of the
	/// tree's walk, which the facts give site by site and call by call, named as the tree's are.
	/// What the calls present adds to the holes of the places they pass up and of the own sites they present back
	/// (`presentations(of:…)`), as in the tree's walk. A public mock's own sites are read here too, for a plan another
	/// module computes, with its root level in place of `parameters`
	/// (`publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:planParameters:)`), for a tree that holds no call,
	/// no fill and no cycle.
	/// - Parameters:
	///   - builderFunctionNames: The builder functions the seam's tree declares, a hole site's included, read from its facts
	///     (`SeamTreeReads.builderFunctionNames(includingHoleSites:)`), which a builder's internal name is named apart from.
	///   - siteWalk: The seam's walk, not yet stepped (`SeamSiteWalk(view:foldedBuildsInLine:)`), which the caller shapes the
	///     seam's builders from too (`SeamFactsNode.root(of:walk:)`), so that the seam makes its tables once.
	///   - passesPlacesUp: Whether a call of the seam's tree passes a place up, so that the facts walk the calls for those places.
	///   - holesReadBefore: The seam's holes as the seam was read last, none at first.
	///   - fulfillersHaveLevels: Whether a call that fills a place and is filled itself has a level of its own, as in a seam's
	///     enums and not in a public mock's.
	///   - refusal: Why `seam`, or the public mock of it, is not laid out where its facts don't give its places.
	///   - holesOnceShaped: Shapes the seam's builders from the holes as their first ways alone tell of them, which is all that the
	///     shapes read, and returns those holes where the places are read again. What the other ways tell is left out then: joining
	///     the ways of a loop's places can take as long as walking them. It returns `nil` where the ways are to be joined.
	/// - Throws: `DependencyTreeGeneratorError.notLaidOut`, with the `refusal`: the facts hold no contents for a site,
	///   no declaration of its owner, no dependency of its owner that instantiates its property, or no route to a call; or the
	///   fold of a fill around a site closes a cycle, or the fill's hole is not found.
	static func ownHolesFromFacts(
		of seam: Instantiable,
		assembledPlaces: SeamAssembledPlaces,
		factsView: SeamFactsView,
		siteWalk: inout SeamSiteWalk,
		parameters: [SeamSignature.Parameter],
		builderFunctionNames: Set<String>,
		passesPlacesUp: Bool,
		holesReadBefore: [SeamSignature.Hole],
		fulfillersHaveLevels: Bool,
		proof: TypeAccessProof,
		instantiables: [TypeDescription: Instantiable],
		refusal: (SeamOwnRootTreeReason) -> TreeFallback,
		holesOnceShaped: (inout SeamSiteWalk, () -> [SeamSignature.Hole]) -> [SeamSignature.Hole]?,
	) throws -> [SeamSignature.Hole] {
		let seamModule = ModuleIdentity(moduleName: seam.moduleName, packageName: seam.packageName)
		var hidden = HiddenInsideFills(world: factsView.world, fillKeySets: siteWalk.fillKeySets, fulfillersHaveLevels: fulfillersHaveLevels, fillingModule: seamModule)
		let placedSites = SeamSiteWalk.ownSites(of: assembledPlaces, view: factsView, walk: &siteWalk, hidden: &hidden, seamType: seam.concreteInstantiable, seamModule: seamModule)
		var ownSites = [OwnSite]()
		// Beside each of `ownSites`, what each route the walk went down to its place holds, the first route's first.
		var waysBySite = [[WayToSite]]()
		// The index in `ownSites` of each placed site.
		var ownSiteByPlacedSite = [Int]()
		// What the types that hold a site cannot read inside the fills around it, by the owner visit of the site: the places of one
		// owner stand inside the same fills.
		var unreadableByOwnerVisit = [Int: UnreadableInsideFills]()
		for placedSite in placedSites {
			guard let contents = placedSite.contents, let property = placedSite.path.last else { throw DependencyTreeGeneratorError.notLaidOut(refusal(.ownSitesNotReadFromFacts), root: seam) }
			let insideFills: UnreadableInsideFills
			if let unreadableBefore = unreadableByOwnerVisit[placedSite.ownerVisit] {
				insideFills = unreadableBefore
			} else {
				guard let unreadable = hidden.unreadable(insideFills: placedSite.fillsAround, on: &siteWalk) else { throw DependencyTreeGeneratorError.notLaidOut(refusal(.ownSitesNotReadFromFacts), root: seam) }
				insideFills = unreadable
				unreadableByOwnerVisit[placedSite.ownerVisit] = insideFills
			}
			let way = WayToSite(contents: contents, fillsAround: placedSite.fillsAround, insideFills: insideFills, labelsToldAnew: placedSite.labelsToldAnew, isInsideOtherFills: placedSite.labelsLeftOut == nil)
			if let firstSite = placedSite.firstSite {
				let ownSite = ownSiteByPlacedSite[firstSite]
				ownSiteByPlacedSite.append(ownSite)
				waysBySite[ownSite].append(way)
				guard placedSite.namesPlace else { continue }
			}
			// The owner is the type the last scope on the site's path builds, or the seam where the seam declares the hole itself.
			let owner: Instantiable
			if let ownerType = contents.typesToOwner.last?.type {
				guard let ownerDeclaration = instantiables[ownerType], ownerDeclaration.concreteInstantiable == ownerType else { throw DependencyTreeGeneratorError.notLaidOut(refusal(.ownSitesNotReadFromFacts), root: seam) }
				owner = ownerDeclaration
			} else {
				owner = seam
			}
			let dependency = owner.dependencies.first { $0.property == property }
			// A hole is an `@Instantiated` property of its owner, so it is erased where that declaration says so.
			let erasedToConcreteExistential = owner.dependencies.contains { candidate in
				guard candidate.property == property, case .instantiated(_, true) = candidate.source else { return false }
				return true
			}
			let ownSite = OwnSite(
				owner: owner,
				dependency: dependency,
				property: property,
				erasedToConcreteExistential: erasedToConcreteExistential,
				sitePath: placedSite.path,
				declaredSitePath: contents.declaredPathToOwner + [SeamSignature.Hole.DeclaredProperty(property: property, declaringType: owner.concreteInstantiable, declarationLocation: dependency?.declarationLocation)],
				fillPropertyStack: contents.stack.map(\.property),
				fillConcreteTypeStack: contents.stack.map(\.concreteType),
			)
			if let firstSite = placedSite.firstSite {
				ownSites[ownSiteByPlacedSite[firstSite]] = ownSite
			} else {
				ownSiteByPlacedSite.append(ownSites.count)
				ownSites.append(ownSite)
				waysBySite.append([way])
			}
		}
		GenerationWork.record(hidden.workOfUnreadable, by: .presentingPassedUpPlaces)
		GenerationWork.record(hidden.workOfStates, by: .makingStatesInsideFills)
		var reenterings = hidden.reenterings
		var workInOrder = 0
		defer { GenerationWork.record(workInOrder, by: .orderingHiddenValuesOfOwnPlaces) }
		// The calls that pass places up, in the order the tree's walk meets them, and what they present: the places passed up,
		// and what they add to the own sites they present back.
		let calls: [CallPassingUpPlaces]
		if passesPlacesUp {
			guard let callsFromFacts = SeamSiteWalk.callsPassingUpPlaces(of: assembledPlaces, view: factsView, walk: siteWalk, seamType: seam.concreteInstantiable, instantiables: instantiables, fulfillersHaveLevels: fulfillersHaveLevels) else { throw DependencyTreeGeneratorError.notLaidOut(refusal(.passedUpPlacesNotReadFromFacts), root: seam) }
			calls = callsFromFacts
		} else {
			calls = []
		}
		let seamTypeAccess = parameterAccess(seam.effectiveTypeAccess)
		let presented = presentations(of: calls, seamType: seam.concreteInstantiable, seamModule: seamModule, ownSitePaths: ownSites.map(\.sitePath), reenterings: &reenterings) { handedOn in
			Self.forwardedField(handedOn.dependency, ofCalledSeam: handedOn.library, seam: seam, seamTypeAccess: seamTypeAccess, proof: proof)
		}
		let (passedUpNamingCandidates, namingCandidateByPassedUpHole) = Self.namingCandidates(amongPassedUpHoles: presented.passedUpHoles.map(\.hole))
		let candidates = ownSites.map(\.builderLabelCandidate) + passedUpNamingCandidates.map { passedUpIndex in
			Self.builderLabelCandidate(of: presented.passedUpHoles[passedUpIndex])
		}
		let builderLabels = Self.builderLabels(of: candidates, parameterLabels: Set(parameters.map(\.property.label)))
		var builderInternalNames = BuilderInternalNames(builderLabels: builderLabels, builderFunctionNames: builderFunctionNames, parameters: parameters)
		var scopeTypeNames = OwnSiteScopeTypeNames(of: ownSites)
		/// The types that declare a place of each kind that is built only if available, gathered once.
		lazy var ownersByOptionalHoleType = {
			var owners = [SeamSignature.HoleType: Set<TypeDescription>]()
			for site in ownSites {
				let holeType = SeamSignature.Hole.holeType(of: site.property, declaredBy: site.dependency)
				guard holeType.builtType.isOptional else { continue }
				owners[holeType, default: []].insert(site.owner.concreteInstantiable)
			}
			return owners
		}()
		/// The list of those of the calls' declarations inside the fills around a way to `site` whose label some loop binds while a step
		/// of it hands on a level that no round opened. Only a place built only if available can be left `nil` in such a level.
		func callDeclarationsOfLevelsNoRoundOpened(inside fills: UnreadableInsideFills, at site: OwnSite) -> Int {
			let holeType = SeamSignature.Hole.holeType(of: site.property, declaredBy: site.dependency)
			guard holeType.builtType.isOptional, fills.reenteringCallDeclarations != fills.reenteringCallDeclarationsNotHandedOn, let labels = siteWalk.reentryMemo.labelsOfLevelsNoRoundOpened(leadingTo: holeType, of: site.owner.concreteInstantiable, amongOwners: ownersByOptionalHoleType[holeType, default: []], root: factsView.world.declaration(of: factsView.rootVariant), in: factsView.world) else { return ReenteringTables.emptyList }
			return reenterings.callDeclarations.list(fills.reenteringCallDeclarations, holdingOnly: labels, work: &workInOrder)
		}
		/// A place of a library type, whichever call its builder is passed to.
		struct PlaceOfLibrary: Hashable {
			init(_ place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace) {
				seamType = place.seamType
				ownerType = place.ownerType
				property = place.property
			}

			init(_ hole: SeamSignature.Hole) {
				seamType = hole.scopeSeamType
				ownerType = hole.ownerType
				property = hole.property
			}

			let seamType: TypeDescription
			let ownerType: TypeDescription
			let property: Property
		}
		/// The labels that the ways to the places of one property carry, by the type that declares them.
		struct LabelsCarried {
			var byType = [TypeDescription: Set<String>]()
			/// Those of the ways through each place that a call inside a fill passes on the fill of.
			var byTypeThroughPlace = [PlaceOfLibrary: [TypeDescription: Set<String>]]()
		}
		/// The sites with a place of one property of one type, which one fill serves. The order of the properties decides whether two
		/// ways lead to one of them or to two.
		let sitesByPlace = Dictionary(grouping: ownSites.indices) { OwnedProperty(owner: ownSites[$0].owner.concreteInstantiable, property: ownSites[$0].property) }
		var labelsCarriedByPlace = TableByKey<OwnedProperty, LabelsCarried>()
		/// What the ways to the places that share a fill with `place` carry, gathered once.
		///
		/// The work grows with the fills around those ways, with what they carry, and with what their lists hold.
		func labelsCarried(toPlacesOf place: OwnedProperty) -> LabelsCarried {
			if let known = labelsCarriedByPlace[place] {
				return known
			} else {
				let sites = sitesByPlace[place, default: []]
				let ways = sites.flatMap { waysBySite[$0] }
				var labelsCarried = LabelsCarried()
				for list in Set(ways.map(\.insideFills.reenteringCallDeclarationsPassedByFills)) {
					for declaration in reenterings.callDeclarations.declarations(in: list, work: &workInOrder) {
						labelsCarried.byTypeThroughPlace[PlaceOfLibrary(declaration.reenteredPlace)] = [:]
					}
				}
				for way in ways {
					workInOrder += way.fillsAround.count + way.contents.fields.count
					for field in way.contents.fields {
						labelsCarried.byType[field.declaringType, default: []].insert(field.property.label)
					}
					for place in way.fillsAround.compactMap(\.hole).map(PlaceOfLibrary.init) {
						guard var labelsThroughPlace = labelsCarried.byTypeThroughPlace.removeValue(forKey: place) else { continue }
						workInOrder += way.contents.fields.count
						for field in way.contents.fields {
							labelsThroughPlace[field.declaringType, default: []].insert(field.property.label)
						}
						labelsCarried.byTypeThroughPlace[place] = labelsThroughPlace
					}
				}
				for site in sites {
					// A way inside other fills than the first carries what the first does of each label it tells nothing of.
					var labelsToldOnEveryWay = [PlaceOfLibrary: Set<String>]()
					for way in waysBySite[site] where way.isInsideOtherFills {
						guard let labelsTold = way.labelsToldAnew else { continue }
						workInOrder += way.fillsAround.count
						for place in way.fillsAround.compactMap(\.hole).map(PlaceOfLibrary.init) where labelsCarried.byTypeThroughPlace[place] != nil {
							labelsToldOnEveryWay[place] = labelsToldOnEveryWay[place]?.intersection(labelsTold) ?? labelsTold
						}
					}
					for (place, labelsTold) in labelsToldOnEveryWay {
						workInOrder += waysBySite[site][0].contents.fields.count
						for field in waysBySite[site][0].contents.fields where !labelsTold.contains(field.property.label) {
							labelsCarried.byTypeThroughPlace[place, default: [:]][field.declaringType, default: []].insert(field.property.label)
						}
					}
				}
				labelsCarriedByPlace.setValue(labelsCarried, for: place)
				return labelsCarried
			}
		}
		/// By each list of what a fill passes on inside the fills around `ways`, which lead to `site`, the list of what no round hands
		/// the place. The fill makes the call that opens the library type again, and passes on the level that it was handed. Where
		/// another way to a place of the property leads through that call too, the fill opens a level there in every round, which holds
		/// what the way carries: the declaration itself, or the value of its label that the calling type is handed. Such a way leads
		/// through the place that the call is passed the fill of. One through another place of the same library doesn’t, though it can
		/// carry the same.
		///
		/// Where the library type that is opened again is itself opened by a fill, any way that carries the value counts. Its level is
		/// one of its own there, which the call of each round opens anew. Where this tree opens the type, its places stand in the
		/// tree’s own level, which is made once.
		func callDeclarationsPassedByFills(leadingTo site: OwnSite, along ways: [WayToSite]) -> [Int: Int] {
			// By each list, the library types that a fill opens on a way with it: those of the places after the first.
			var typesOpenedByFills = [Int: Set<TypeDescription>]()
			for way in ways where way.insideFills.reenteringCallDeclarationsPassedByFills != ReenteringTables.emptyList {
				workInOrder += way.fillsAround.count
				typesOpenedByFills[way.insideFills.reenteringCallDeclarationsPassedByFills, default: []].formUnion(way.fillsAround.compactMap(\.hole).dropFirst().map(\.scopeSeamType))
			}
			guard !site.property.propertyType.isSendable, !typesOpenedByFills.isEmpty else { return [:] }
			let labelsCarried = labelsCarried(toPlacesOf: OwnedProperty(owner: site.owner.concreteInstantiable, property: site.property))
			return typesOpenedByFills.sorted { $0.key < $1.key }.reduce(into: [Int: Int]()) { passedByList, opened in
				passedByList[opened.key] = reenterings.callDeclarations.list(opened.key, leavingOut: { declaration in
					let labelsByType = opened.value.contains(declaration.calledSeam) ? labelsCarried.byType : labelsCarried.byTypeThroughPlace[PlaceOfLibrary(declaration.reenteredPlace), default: [:]]
					return [declaration.declaringType, declaration.callingType].contains { labelsByType[$0]?.contains(declaration.property.label) == true }
				}, work: &workInOrder)
			}
		}
		// What only a caller of the seam hands it, if it has one, counts as bound above every place, so no way is told to lack it.
		let labelsHandedOnlyIfAvailable = Set(parameters.lazy.filter(\.isOnlyIfAvailable).map(\.property.label))
		var labelsSomeWayLacksByFilledHole = [ObjectIdentifier: Set<String>]()
		/// Whether some way to a place filled on `ways` lacks a value that the seam takes only if available, and `hole`, the place
		/// they lead to, doesn’t say so.
		func hidesWayWithoutValue(_ hole: SeamSignature.Hole, reachedAlong ways: [WayToSite]) -> Bool {
			guard !labelsHandedOnlyIfAvailable.isEmpty else { return false }
			var labels = Set<String>()
			for fillAround in GenerationWork.taking(ways.flatMap(\.fillsAround), by: .comparingFormsOfSeamWays) {
				guard let filledHole = fillAround.hole else { continue }
				let labelsSomeWayLacks = labelsSomeWayLacksByFilledHole[filledHole.identity] ?? filledHole.labelsTold.ofFieldsSomeWayLacks.intersection(labelsHandedOnlyIfAvailable)
				labelsSomeWayLacksByFilledHole[filledHole.identity] = labelsSomeWayLacks
				labels.formUnion(labelsSomeWayLacks.subtracting(fillAround.declaredLabels))
			}
			return !labels.isEmpty && hole.labelsTold.hidesWay(without: labels)
		}
		let namesOfOwnSites = zip(ownSites, builderLabels).map { ownSite, builderLabel in
			(internalName: builderInternalNames.internalName(ofBuilderLabeled: builderLabel), scopeTypeName: scopeTypeNames.name(of: ownSite))
		}
		var passedUpHoles = [SeamSignature.Hole]()
		// Made only round a loop, where the way of a seam's call to a place leads through that call.
		lazy var holesReadBeforeBySite = Dictionary(holesReadBefore.map { ($0.site, $0) }, uniquingKeysWith: { first, _ in first })
		for (offset, passedUp) in presented.passedUpHoles.enumerated() {
			let routeOfCalledSeam = passedUp.hole.passedUpRoute
			let comesRound = routeOfCalledSeam.indices.contains { routeOfCalledSeam[$0...].starts(with: passedUp.route) }
			let builderLabel = builderLabels[ownSites.count + namingCandidateByPassedUpHole[offset]]
			passedUpHoles.append(Self.passedUpHole(
				passedUp,
				holeReadBefore: comesRound ? holesReadBeforeBySite[passedUp.hole.site] : nil,
				builderLabel: builderLabel,
				internalName: builderInternalNames.internalName(ofBuilderLabeled: builderLabel),
				access: Self.accessOfBuilder(passingUp: passedUp.hole, of: seam, seamTypeAccess: seamTypeAccess, proof: proof, instantiables: instantiables),
			))
		}
		// What the fills pass on, told by every way to a place, also where the first way’s hole is made alone.
		let listsPassedByFillsBySite = zip(ownSites, waysBySite).map { callDeclarationsPassedByFills(leadingTo: $0, along: $1) }
		/// The hole of the own site at `index` as `way` leads to it, with the labels it tells of.
		func hole(at index: Int, along way: WayToSite) -> (hole: SeamSignature.Hole, labelsTold: Set<String>?) {
			let ownSite = ownSites[index]
			let (internalName, scopeTypeName) = namesOfOwnSites[index]
			let additions = presented.ownSiteAdditions[ownSite.sitePath, default: SiteAdditions()]
			return (hole: ownSiteHole(
				of: seam,
				at: ownSite,
				builderLabel: builderLabels[index],
				internalName: internalName,
				scopeTypeName: scopeTypeName,
				way: way,
				additions: additions,
				// A call inside the fills hands the place what its own round makes, as every type of the loop hands on its own
				// level, but for the values that can't be handed on. Where a level can't be handed on, the site's own
				// reentries list what the way round makes anew (`SeamLoopsThroughFills`). A level that no round opened leaves the
				// place `nil`, so what a round would hand it there can't be handed on either. A `Sendable` builder of the place
				// takes no level, so nothing that the calls make reaches it.
				reenteringCallDeclarations: reenterings.callDeclarations.inSourceOrder(
					additions.reenteringCallDeclarations
						.adding(ownSite.property.propertyType.isSendable ? way.insideFills.reenteringCallDeclarations : way.insideFills.reenteringCallDeclarationsNotHandedOn)
						.adding(callDeclarationsOfLevelsNoRoundOpened(inside: way.insideFills, at: ownSite))
						.adding(listsPassedByFillsBySite[index][way.insideFills.reenteringCallDeclarationsPassedByFills] ?? ReenteringTables.emptyList),
					work: &workInOrder,
				),
				reenteringPlaceFields: reenterings.placeFields.inSourceOrder(additions.reenteringPlaceFields.adding(ownSite.property.propertyType.isSendable ? way.insideFills.reenteringPlaceFields : way.insideFills.reenteringPlaceFieldsNotHandedOn), work: &workInOrder),
				seamTypeAccess: seamTypeAccess,
				proof: proof,
			), labelsTold: way.labelsToldAnew)
		}
		/// The seam's holes, by the labels of their builders.
		func inOrder(_ holesOfOwnSites: [SeamSignature.Hole]) -> [SeamSignature.Hole] {
			let holes = holesOfOwnSites + passedUpHoles
			let order = holes.indices.sorted { holes[$0].builderLabel < holes[$1].builderLabel }
			return order.map { holes[$0] }
		}
		let holesOfFirstWays = waysBySite.enumerated().map { index, ways in ways.prefix(1).map { hole(at: index, along: $0) } }
		if let holes = holesOnceShaped(&siteWalk, { inOrder(holesOfFirstWays.flatMap { $0.map(\.hole) }) }) {
			return holes
		}
		var holesOfOwnSites = [SeamSignature.Hole]()
		for (index, ways) in waysBySite.enumerated() {
			if var joined = SeamSignature.Hole.joining(telling: holesOfFirstWays[index] + ways.dropFirst().map { hole(at: index, along: $0) }) {
				if hidesWayWithoutValue(joined, reachedAlong: ways) {
					joined.hidesWayWithoutValue = true
				}
				holesOfOwnSites.append(joined)
			}
		}
		return inOrder(holesOfOwnSites)
	}

	/// What an own site's hole is made of besides what its path binds: its owner and the property it builds, and the paths
	/// to it, which the tree's walk of the site (`BuildSite`) and the seam's facts (`ownHolesFromFacts`) each give.
	struct OwnSite {
		let owner: Instantiable
		/// The owner's dependency of `property`.
		let dependency: Dependency?
		let property: Property
		let erasedToConcreteExistential: Bool
		let sitePath: [Property]
		let declaredSitePath: [SeamSignature.Hole.DeclaredProperty]
		let fillPropertyStack: [Property]
		let fillConcreteTypeStack: [TypeDescription]

		/// The labels of the properties from the root to the owner's property, joined with `_`.
		var pathLabels: String {
			SeamSignature.Hole.pathLabels(of: sitePath)
		}

		/// What the site's builder is labeled, and named apart by where the label collides.
		var builderLabelCandidate: BuilderLabelCandidate {
			BuilderLabelCandidate(
				label: "\(property.label)Builder".spelledAsJoinedIdentifier,
				suffixTypes: [
					owner.concreteInstantiable,
					property.typeDescription.simplified,
					property.typeDescription,
					.simple(name: pathLabels, generics: []),
				],
			)
		}
	}

	/// What an own site's hole holds on one of the routes to its place: what the route binds, and what the calls inside the
	/// fills on the route hide from the place.
	private struct WayToSite {
		let contents: SeamSiteWalk.HoleContents
		let fillsAround: [SeamSiteWalk.FillAroundSite]
		let insideFills: UnreadableInsideFills
		/// The labels the route tells of, or `nil` for every label (`SeamSiteWalk.PlacedSite.labelsToldAnew`).
		let labelsToldAnew: Set<String>?
		/// Whether the route enters other fills than the first (`SeamSiteWalk.PlacedSite.labelsLeftOut`).
		let isInsideOtherFills: Bool
	}

	/// The label a builder starts from, and the types it is named apart by where it collides.
	struct BuilderLabelCandidate {
		let label: String
		let suffixTypes: [TypeDescription]
	}

	/// The labels of the builders `candidates` start from: a builder is labeled `<label>Builder`, and builders whose labels
	/// collide with one another or with one of `parameterLabels` are named apart by their candidates' suffix types (the
	/// owner, the declared type simplified, the declared type, and the site path), a parameter keeping its label.
	static func builderLabels(of candidates: [BuilderLabelCandidate], parameterLabels: Set<String>) -> [String] {
		var candidateIndicesByLabel = [String: [Int]]()
		for (index, candidate) in candidates.enumerated() {
			candidateIndicesByLabel[candidate.label, default: []].append(index)
		}
		var builderLabels = candidates.map(\.label)
		let collidingIndices = candidates.indices.filter { index in
			parameterLabels.contains(candidates[index].label) || candidateIndicesByLabel[candidates[index].label, default: []].count > 1
		}
		let collidingIndexSet = Set(collidingIndices)
		let keptLabels = Set(candidates.indices.filter { !collidingIndexSet.contains($0) }.map { candidates[$0].label })
		let collidingNames = ScopeGenerator.identifierSafeNames(
			for: collidingIndices.map { (label: candidates[$0].label, suffixTypes: candidates[$0].suffixTypes) },
			reservedNames: NamesBoundInMockTree(parameterLabels.union(keptLabels)),
			countingWorkAs: .namingEntriesApart,
		)
		for (index, name) in zip(collidingIndices, collidingNames) {
			builderLabels[index] = name
		}
		return builderLabels
	}

	/// The names a seam's initializer binds its builders under. A builder's name inside the initializer is renamed while a
	/// property of the tree would have a builder function of that name, which would shadow it. Nor may it equal a deferred
	/// parameter's name, which the parameters take first, or a name another builder binds. Holds the names of the builders
	/// named so far for as long as the seam's builders are named.
	struct BuilderInternalNames {
		private let builderFunctionNames: Set<String>
		private let unrenamedBuilderNames: Set<String>
		private var namesBoundByEarlierBuilders = Set<String>()
		private var lastNameByUnrenamedName = [String: String]()

		init(builderLabels: [String], builderFunctionNames: Set<String>, parameters: [SeamSignature.Parameter]) {
			self.builderFunctionNames = builderFunctionNames.union(parameters.filter(\.isDeferred).map(\.internalName))
			unrenamedBuilderNames = Set(builderLabels.map(ScopeGenerator.functionName(toBuildPropertyNamed:)))
		}

		/// The name the builder labeled `builderLabel` is bound under, apart from every name bound before it.
		mutating func internalName(ofBuilderLabeled builderLabel: String) -> String {
			let unrenamedName = ScopeGenerator.functionName(toBuildPropertyNamed: builderLabel)
			// The names are released before this builder's is inserted, which would copy the set they share otherwise.
			let name: String = {
				// Each name is asked of each set, never of their union: a union made for every builder holds every builder's
				// name, so naming the builders grew with the square of the seam's places.
				let reservedNames = GenerationWork.taking(
					NamesConsultedInTurn([builderFunctionNames, namesBoundByEarlierBuilders, unrenamedBuilderNames], exceptFromTheLast: unrenamedName),
					by: .namingSeamBuilders,
				)
				// The reserved names only grow, so every name before the one last bound for the same label is still reserved: a
				// place on many ways has a builder of one label for each, which would try the names of all before it.
				var name = lastNameByUnrenamedName[unrenamedName] ?? unrenamedName
				while reservedNames.contains(name) {
					name = "\(name)_".spelledAsJoinedIdentifier
				}
				return name
			}()
			namesBoundByEarlierBuilders.insert(name)
			lastNameByUnrenamedName[unrenamedName] = name
			return name
		}
	}

	/// The names of own sites' scope structs: each named after its owner and its property, with the site path appended for a
	/// property its owner's type is built with at several sites, and an underscore appended while it equals an earlier one.
	struct OwnSiteScopeTypeNames {
		private var siteCountByProperty = TableByKey<OwnedProperty, Int>()
		private var names = Set<String>()

		init(of sites: [OwnSite]) {
			for site in sites {
				siteCountByProperty[OwnedProperty(owner: site.owner.concreteInstantiable, property: site.property), default: 0] += 1
			}
		}

		/// The name of `site`'s scope struct, apart from every name before it.
		mutating func name(of site: OwnSite) -> String {
			var name = "\(ReservedName.seamScopeTypeNamePrefix)\(site.owner.concreteInstantiable.asIdentifier)_\(site.property.label)".spelledAsJoinedIdentifier
			if siteCountByProperty[OwnedProperty(owner: site.owner.concreteInstantiable, property: site.property), default: 0] > 1 {
				name = "\(name)_\(site.pathLabels)".spelledAsJoinedIdentifier
			}
			while !names.insert(name).inserted {
				name = "\(name)_".spelledAsJoinedIdentifier
			}
			return name
		}
	}

	/// The hole of `seam`'s own site `site` as `way` leads to it, as the calls that present it present it (`additions`).
	private static func ownSiteHole(
		of seam: Instantiable,
		at site: OwnSite,
		builderLabel: String,
		internalName: String,
		scopeTypeName: String,
		way: WayToSite,
		additions: SiteAdditions,
		reenteringCallDeclarations: [SeamSignature.Hole.ReenteringCallDeclaration],
		reenteringPlaceFields: [SeamSignature.Hole.ReenteringPlaceField],
		seamTypeAccess: AccessLevel,
		proof: TypeAccessProof,
	) -> SeamSignature.Hole {
		let contents = way.contents
		// The struct is declared in this seam's extension, at its type's access, which caps the tier anyway; the hole's
		// owner receives the property, so its module's declarations prove the property's type too.
		let builderAccess = proof.access(ofParameterTyped: site.property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, site.owner.moduleName]))
		let siteHole = SeamSignature.Hole(
			ownerType: site.owner.concreteInstantiable,
			// A seam in another module than the hole's owner respells the owner's types in its builder, where a bare name
			// may mean a type of its own module that a `.safedi` does not record.
			declaringModuleNames: seam.moduleName == site.owner.moduleName ? [seam.moduleName].compactMap(\.self) : [],
			property: site.property,
			instantiatedType: site.dependency?.asInstantiatedType ?? site.property.typeDescription.asInstantiatedType,
			declarationLocation: site.dependency?.declarationLocation,
			erasedToConcreteExistential: site.erasedToConcreteExistential,
			sitePath: site.sitePath,
			declaredSitePath: site.declaredSitePath,
			fillPropertyStack: site.fillPropertyStack,
			fillConcreteTypeStack: site.fillConcreteTypeStack,
			builderLabel: builderLabel,
			internalName: internalName,
			scopeSeamType: seam.concreteInstantiable,
			scopeSeamModule: ModuleIdentity(moduleName: seam.moduleName, packageName: seam.packageName),
			// Those of this way: the types that take a value as a parameter can stand on it alone.
			typesToOwner: contents.typesToOwner,
			scopeTypeName: scopeTypeName,
			fields: contents.fields,
			// No tier is wider than the seam's type.
			tierAccess: min(builderAccess.level, seamTypeAccess),
			accessCause: builderAccess.cause,
			uncarriedDeclarations: contents.uncarriedDeclarations,
			cycleReentryDeclarations: contents.cycleReentryDeclarations,
		)
		var valuesFoundOnPaths = 0
		var hole = additions.presenting(siteHole, work: &valuesFoundOnPaths)
		GenerationWork.record(valuesFoundOnPaths, by: .presentingPassedUpPlaces)
		let hiddenDeclarations = contents.calledCopyDeclarations + way.insideFills.declarationsOutsideReenteringPlaces + way.insideFills.declarationsOutsideSendableFunction(of: site, holding: contents)
		if !hiddenDeclarations.isEmpty {
			let properties = PropertiesByLabel(hole.uncarriedDeclarations.lazy.map(\.property))
			hole = hole.addingUncarriedDeclarations(hiddenDeclarations.filter { !properties.contains($0.property) }, isSendable: hole.isSendable)
		}
		// Each field set copies all of the hole’s, and nearly every place has none of these, as a new hole has none.
		if !reenteringCallDeclarations.isEmpty {
			hole.reenteringCallDeclarations = reenteringCallDeclarations
			if !contents.labelsLostByLevelsMadeAnew.isEmpty {
				// The error for a call whose `Sendable` builder loses the value names the type to declare in the library, so the loop
				// that the call closes needs none. For a plain builder it advises to hand the value on, which this loop loses again.
				let labels = contents.labelsLostByLevelsMadeAnew.intersection(reenteringCallDeclarations.lazy
					.filter { $0.reenteredPlace.isBuiltBySendableBuilder || $0.reenteredPlace.property.propertyType.isSendable }
					.map(\.property.label))
				hole.cycleReentryDeclarations.removeAll { labels.contains($0.property.label) }
			}
		}
		if !reenteringPlaceFields.isEmpty {
			hole.reenteringPlaceFields = reenteringPlaceFields
		}
		if !contents.declarationsHiddenByFields.isEmpty {
			hole.declarationsHiddenByFields = contents.declarationsHiddenByFields
		}
		return hole
	}

	// MARK: Private

	/// A property its owner declares, by which a scope struct is named.
	private struct OwnedProperty: Hashable {
		let owner: TypeDescription
		let property: Property
	}

	/// The `@Sendable` function a scope built as `property`, of the type `builtType`, opens where a cycle that closes on it
	/// from inside a `@Sendable` function makes its builder function `@Sendable`: a level of a seam's own tree, or a call that
	/// presents the places of the seam it builds. A `SendableLazilyInstantiated` property is never asked: the edge that
	/// builds it opens its wrapper's function (`TypeFactsGraph.opens(_:)`), which `SeamPlacesLevelAssembly` reads first.
	static func sendableFunction(openedBy property: Property, building builtType: TypeDescription) -> SeamSignature.Hole.UncarriedDeclaration.SendableFunction {
		if ScopeGenerator.isBuilder(property) {
			.instantiator(builtType: builtType)
		} else {
			.other
		}
	}

	/// The passed-up holes that name this seam's builders for the places it passes up, as indices into `passedUpHoles`, and,
	/// by each passed-up hole, the index among those candidates of the one whose name its builder takes.
	///
	/// One candidate per case of the called seam, the first hole of each case (`ScopeGenerator.fillCaseKey(of:)`), so a
	/// label is named apart only from builders of other cases, whatever number of places the called seam hands, and a run
	/// that is handed one place per case names as one handed every place (lead's ruling, 2026-11-27: a label per case; no
	/// label a person writes moves, only the text of errors that name a builder). 2.4.1 names apart one candidate per place:
	/// that body returns every index for both lists. A swap is an edit of this function alone.
	private static func namingCandidates(amongPassedUpHoles passedUpHoles: [SeamSignature.Hole]) -> (candidates: [Int], candidateByHole: [Int]) {
		var candidates = [Int]()
		var candidateByCaseKey = [String: Int]()
		var candidateByHole = [Int]()
		for (index, hole) in passedUpHoles.enumerated() {
			// A hole with no enum place is a case of its own, as `caseJudgement` keys it: a case key holds spaces.
			let caseKey = hole.enumPlace != nil ? ScopeGenerator.fillCaseKey(of: hole) : "#\(index)"
			if let candidate = candidateByCaseKey[caseKey] {
				candidateByHole.append(candidate)
			} else {
				candidateByCaseKey[caseKey] = candidates.count
				candidateByHole.append(candidates.count)
				candidates.append(index)
			}
		}
		return (candidates, candidateByHole)
	}

	/// What `presentations(of:…)` gives.
	typealias Presentations = (passedUpHoles: [PassedUpHole], ownSiteAdditions: [[Property]: SiteAdditions])

	/// A place a call of a seam's tree passes up, as `holesPassedUp` presents it: the called seam, the types and the
	/// properties from the passing-up seam's root to the call that presents it first, the hole as the calls that present it
	/// present it, and the label of the builder the declaring seam takes for it.
	typealias PassedUpHole = (innerSeamType: TypeDescription, typesToCall: [SeamSignature.Hole.PathType], route: [SeamSignature.Hole.DeclaredProperty], hole: SeamSignature.Hole, declaringSeamLabel: String)

	/// A call in a seam's tree that passes places up, as a walk of the tree or of the seam's facts meets it: everything
	/// `presentations(of:…)` reads of the call and of the path to it.
	struct CallPassingUpPlaces {
		/// The seam, or the other module's public mock, the call builds.
		let innerSeamType: TypeDescription
		let isPublicMockCall: Bool
		/// The places the call passes up (`Scope.HoleArgument.passUp`), in the order the call takes its builders.
		let passedUpHoles: [SeamSignature.Hole]
		let calledBuilders: CalledBuilders?
		/// The types from the seam's root to the call, the call's own included.
		let typesToCall: [SeamSignature.Hole.PathType]
		/// The properties the code declares from the seam's root to the call.
		let route: [SeamSignature.Hole.DeclaredProperty]
		/// What the scopes on the path to the call bind for the scopes beneath them, each with reason `.other`: their
		/// children, aliases, forwarded properties but the seam root's, cycle parameters and fills' bound fields. By level of
		/// the path, since the calls beneath one level share its list.
		let pathDeclarations: [LevelOnPath]
		/// Whether what each level of the path declares is handed on by the library type whose place the path fills there.
		let areLevelsHandedOn: [Bool]
		/// Whether a fill takes what its place carries at each level of the path, though its function is `@Sendable`, and hands it on.
		let areFieldsOfPlacesHandedOn: [Bool]
		/// What the call hands the type it builds as arguments of its own, each with reason `.other`.
		let forwardedToCall: [SeamSignature.Hole.UncarriedDeclaration]
		/// Whether the call is beneath a place that the module leaves `nil`, so that nothing makes it.
		let isBeneathPlaceLeftNil: Bool
		/// Whether the call is made in a `@Sendable` function, its own builder function and a fill's included.
		let isInSendableFunction: Bool
		/// The fills of seam calls around the call, outermost first, each with what the scopes from its root down to the
		/// call declare.
		let fillContexts: [FillContext]
		/// The scopes on the path to the call that a cycle in their trees closes on, outermost first.
		let closedOnScopes: [ClosedOnScope]
		/// What the libraries that fill a place on the path to the call are forwarded and the levels on the way to it carry,
		/// innermost first, one per label.
		let handedOn: [HandedOn]

		/// What one level of the path to a call declares. One that leads on to a further type on the path hands what its type binds
		/// before that type to that one’s level, in the code of the app that fills the place.
		struct LevelOnPath {
			let declarations: [SeamSignature.Hole.UncarriedDeclaration]
			/// What each of `declarations` is.
			let kinds: [DeclarationOnPath]
			/// The number of the list among those that the paths to many calls share, `nil` for one of a single call.
			let number: Int?
			/// The level itself, `nil` for a call of a public mock.
			var level: SeamSignature.Places.Level?
			/// Which of the tree's levels this is, `nil` for a call of a public mock.
			var levelIndex: Int?

			/// Where in `declarations` each value that the level's scope makes stands, by its position among the scope's children. A
			/// builder isn't one.
			private let indicesOfValues: [Int: Int]

			init(declarations: [SeamSignature.Hole.UncarriedDeclaration], kinds: [DeclarationOnPath] = [], number: Int? = nil) {
				self.declarations = declarations
				self.kinds = kinds
				self.number = number
				var indicesOfValues = [Int: Int]()
				for (index, kind) in kinds.enumerated() {
					if let child = kind.child, !child.isBuilder {
						indicesOfValues[child.position] = index
					}
				}
				self.indicesOfValues = indicesOfValues
			}

			/// Where in `declarations` the value stands whose own tree the way on from the level leads through, if it does. Nothing in
			/// that tree can be handed the value, which isn't made yet, and it hides those of its label further out.
			var indexOfValueBeingMade: Int? {
				level?.nextPosition.flatMap { indicesOfValues[$0] }
			}

			func handsOnDeclaration(at index: Int) -> Bool {
				guard let level else { return false }
				guard let child = kinds[index].child, let next = level.nextPosition else { return true }
				return child.placement(before: next, of: level) == .bound
			}
		}

		struct DeclarationOnPath {
			/// When the level’s scope binds it, or `nil` where it always does.
			let child: SeamSignature.Places.ChildFacts?
			/// Whether a library type whose place the path fills receives it, so that its value comes from further out.
			let isReceivedByLibraryType: Bool
			/// Whether the place that the path fills there carries it on every way to it.
			let isCarriedByPlace: Bool
		}

		/// What the place that a call leads to is told of one level of the path (`NearestDeclarationsOnPath`).
		struct NearestDeclarations {
			var declarations = [NearestDeclaration]()
			/// The number of the list among those that the paths to many calls share, `nil` for one of a single call.
			var number: Int?
			/// Whether some of `declarations` are of levels further in.
			var hasDeclarationsOfOtherLevels = false
		}

		struct NearestDeclaration {
			let declaration: SeamSignature.Hole.UncarriedDeclaration
			/// The level of the path that declares it, and where in that level's list.
			let level: Int
			let index: Int
			/// Where it stands in the lists that many paths share, `nil` for a declaration of a list that one path has.
			let source: Source?
			/// Whether it is bound before some of its scope's children and not before others.
			let isChild: Bool

			struct Source: Hashable {
				let list: Int
				let index: Int
			}
		}

		/// A dependency that a library on the path to the call is forwarded.
		struct HandedOn {
			let dependency: Dependency
			let library: Instantiable
		}

		/// A scope on the path to the call whose builder function a cycle-closing scope in its tree calls.
		struct ClosedOnScope {
			/// The declarations between its function and the calls that close on it
			/// (`declarationsBetween(closedOnScope:closedOnDeclaration:)`).
			let declarationsBetween: [SeamCycleReentryBetween]
			/// The concrete type the scope builds.
			let builtType: TypeDescription
			/// The type that declares the scope's property.
			let declaringType: TypeDescription
			/// The index in `pathDeclarations` of the first level inside the scope's function.
			let firstLevelInside: Int
			/// Where the calls that close on it are beneath what fills another library type's place, the place that the
			/// level leads to which the loop hands on.
			let handedThroughFill: SeamLevelsOfSteps.Place?
			/// Where the loop leaves places that the call passes up `nil`, these places.
			let leavingNil: SeamAssembledPlaces.PlacesLeftNil?
		}
	}

	/// What the levels on the path to a call declare, by level, outermost first, each property once. A library type’s receive makes
	/// no value, so it stands only where no type further out declares the property. Beneath two types that each make a value
	/// of one name and type, one module reads the nearer type’s, so the call tells of that one, where the outer one stood.
	///
	/// The tree's walk goes from call to call, whose paths mostly begin alike: one call beneath a type leaves it by another child than
	/// the next one does, but the type declares the same. So the lists that the path to a call begins with, as the path before it did,
	/// are kept, and only those that follow are read. Which of them the way on from each level hands on is asked for only where it can
	/// tell a place something new (`SiteAdditions`).
	fileprivate struct NearestDeclarationsOnPath {
		private(set) var levels = [CallPassingUpPlaces.NearestDeclarations]()

		/// Leaves in `levels` what the path to `call` declares, and returns the declarations that it read.
		mutating func move(to call: CallPassingUpPlaces) -> Int {
			let path = call.pathDeclarations
			var kept = 0
			while kept < min(path.count, levelsRead.count), let number = path[kept].number, number == levelsRead[kept].levelOnPath.number, (path[kept].level == nil) == (levelsRead[kept].levelOnPath.level == nil) {
				kept += 1
			}
			while levelsRead.count > kept {
				removeLast()
			}
			var work = 0
			for level in path.indices {
				let wayOn = path[level].levelIndex.map { WayOn(level: $0, isLevelHandedOn: call.areLevelsHandedOn[level], areFieldsOfPlaceHandedOn: call.areFieldsOfPlacesHandedOn[level], isLast: level == path.count - 1) }
				if level < kept {
					levelsRead[level].levelOnPath = path[level]
				} else {
					work += path[level].declarations.count
					append(path[level])
				}
				levelsRead[level].isLevelHandedOn = call.areLevelsHandedOn[level]
				levelsRead[level].areFieldsOfPlaceHandedOn = call.areFieldsOfPlacesHandedOn[level]
				levelsRead[level].isLast = level == path.count - 1
				if wayOn == nil || wayOn != levelsRead[level].wayOn {
					levelsRead[level].wayOn = wayOn
					levelsRead[level].numberOfWayOn = wayOn.map { wayOn in
						let number = numbersOfWaysOn[wayOn] ?? numbersOfWaysOn.keys.count
						numbersOfWaysOn.setValue(number, for: wayOn)
						return number
					}
				}
			}
			for level in levels.indices where !levelsRead[level].isNumbered {
				levelsRead[level].isNumbered = true
				levels[level].hasDeclarationsOfOtherLevels = levelsRead[level].countOfOtherLevels > 0
				let list: List?
				if levelsRead[level].countOfOtherLevels == 0, levelsRead[level].properties.count == levelsRead[level].levelOnPath.declarations.count {
					list = levelsRead[level].levelOnPath.number.map { .whole($0) }
				} else {
					work += levels[level].declarations.count
					let sources = levels[level].declarations.compactMap(\.source)
					list = sources.count == levels[level].declarations.count ? .of(sources) : nil
				}
				levels[level].number = list.map { list in
					let number = numbersOfLists[list] ?? numbersOfLists.keys.count
					numbersOfLists.setValue(number, for: list)
					return number
				}
			}
			positionsOfValuesBeingMade.removeAll(keepingCapacity: true)
			for (level, levelOnPath) in path.enumerated() {
				if let index = levelOnPath.indexOfValueBeingMade, let position = positionByProperty[levelOnPath.declarations[index].property] {
					let nearest = levels[position.level].declarations[position.index]
					if nearest.level == level, nearest.index == index {
						positionsOfValuesBeingMade[position.level, default: []].insert(position.index)
					}
				}
			}
			return work
		}

		/// Where in `levels` the declarations at `level` stand in whose value's own tree the path leads on
		/// (`LevelOnPath.indexOfValueBeingMade`). The lists that paths share don't tell of it, since the ways on from a level that
		/// binds many values would each bring a list of its own.
		func valuesBeingMade(at level: Int) -> Set<Int> {
			positionsOfValuesBeingMade[level] ?? []
		}

		/// Whether the library type whose place the path fills there hands on `nearest`, or its own level does.
		func isHandedOn(_ nearest: CallPassingUpPlaces.NearestDeclaration) -> Bool {
			let read = levelsRead[nearest.level]
			return read.isLevelHandedOn
				|| (read.areFieldsOfPlaceHandedOn && read.levelOnPath.kinds[nearest.index].isCarriedByPlace)
				|| (!read.isLast && read.levelOnPath.handsOnDeclaration(at: nearest.index))
		}

		/// Whether the way on from `level` hands on nothing that the level declares.
		func handsOnNothing(from level: Int) -> Bool {
			!levelsRead[level].isLevelHandedOn && (levelsRead[level].isLast || levelsRead[level].levelOnPath.level == nil)
		}

		/// What tells the way on from `level` from every other one, `nil` where the declarations that stand at the level leave others too.
		func numberOfWayOn(from level: Int) -> Int? {
			levels[level].hasDeclarationsOfOtherLevels ? nil : levelsRead[level].numberOfWayOn
		}

		// MARK: Private

		private struct WayOn: Hashable {
			let level: Int
			let isLevelHandedOn: Bool
			let areFieldsOfPlaceHandedOn: Bool
			let isLast: Bool
		}

		/// What tells a list of a level from the others.
		private enum List: Hashable {
			/// All that the level declares, by the number of the list that paths share, which needs no reading of it.
			case whole(Int)
			case of([CallPassingUpPlaces.NearestDeclaration.Source])
		}

		/// A level of the path that `levels` holds, with what it changed there.
		private struct LevelRead {
			var levelOnPath: CallPassingUpPlaces.LevelOnPath
			var isLevelHandedOn = false
			var areFieldsOfPlaceHandedOn = false
			var isLast = false
			var wayOn: WayOn?
			var numberOfWayOn: Int?
			/// The properties that no level further out declares.
			var properties = [Property]()
			/// What stood further out where this level's declaration is the nearer one, in the order that this level took the places.
			var replaced = [(level: Int, index: Int, declaration: CallPassingUpPlaces.NearestDeclaration)]()
			/// How many of the declarations that stand at the level are of levels further in.
			var countOfOtherLevels = 0
			var isNumbered = false
		}

		private var levelsRead = [LevelRead]()
		private var positionsOfValuesBeingMade = [Int: Set<Int>]()
		private var positionByProperty = [Property: (level: Int, index: Int)]()
		/// The number of each list that some path has told of.
		private var numbersOfLists = TableByKey<List, Int>()
		private var numbersOfWaysOn = TableByKey<WayOn, Int>()

		private mutating func append(_ levelOnPath: CallPassingUpPlaces.LevelOnPath) {
			let level = levels.count
			levels.append(CallPassingUpPlaces.NearestDeclarations())
			var read = LevelRead(levelOnPath: levelOnPath)
			for (index, declaration) in levelOnPath.declarations.enumerated() {
				let nearest = CallPassingUpPlaces.NearestDeclaration(
					declaration: declaration,
					level: level,
					index: index,
					source: levelOnPath.number.map { .init(list: $0, index: index) },
					isChild: levelOnPath.level != nil && levelOnPath.kinds[index].child != nil,
				)
				if let outer = positionByProperty[declaration.property] {
					if levelOnPath.level == nil || !levelOnPath.kinds[index].isReceivedByLibraryType {
						let replaced = levels[outer.level].declarations[outer.index]
						read.replaced.append((outer.level, outer.index, replaced))
						levels[outer.level].declarations[outer.index] = nearest
						if outer.level < level {
							if replaced.level == outer.level {
								levelsRead[outer.level].countOfOtherLevels += 1
							}
							levelsRead[outer.level].isNumbered = false
						}
					}
				} else {
					positionByProperty[declaration.property] = (level, levels[level].declarations.count)
					read.properties.append(declaration.property)
					levels[level].declarations.append(nearest)
				}
			}
			levelsRead.append(read)
		}

		private mutating func removeLast() {
			let read = levelsRead.removeLast()
			for (level, index, declaration) in read.replaced.reversed() where level < levelsRead.count {
				if declaration.level == level, levels[level].declarations[index].level != level {
					levelsRead[level].countOfOtherLevels -= 1
				}
				levels[level].declarations[index] = declaration
				levelsRead[level].isNumbered = false
			}
			for property in read.properties {
				positionByProperty[property] = nil
			}
			levels.removeLast()
		}
	}

	/// What `calls`, the calls of a seam's tree that pass places up in the order the tree's walk meets them, present: each
	/// place passed up once, by the first call that presents it; what the calls that present each of the seam's own sites
	/// add to its builder.
	fileprivate static func presentations(
		of calls: [CallPassingUpPlaces],
		seamType: TypeDescription,
		seamModule: ModuleIdentity,
		ownSitePaths: [[Property]],
		reenterings: inout ReenteringTables,
		field: (CallPassingUpPlaces.HandedOn) -> SeamSignature.Hole.Field,
	) -> Presentations {
		var passedUpHoles = [PassedUpHole]()
		let ownSites = Set(ownSitePaths.map { SeamSignature.Hole.Site(seamType: seamType, path: $0) })
		var takenSites = ownSites
		// Of each site, what the calls add on each of the ways its hole stands for (`SeamSignature.Hole.waysToldAnew`): a declaration
		// one way leaves uncarried is none of another way that holds its label.
		var additionsBySite = [SeamSignature.Hole.Site: [SiteAdditions]]()
		// Many calls build one seam, and hand up its places alike, so what each place holds is worked out once.
		var presentedPlaces = [ObjectIdentifier: PresentedPlace]()
		/// What is hidden from a fill, by its position, and the hole the fill fills.
		struct HiddenFromFillOfHole: Hashable {
			let hidden: Int
			let hole: ObjectIdentifier
		}
		var hiddenFromFills = TableByKey<HiddenFromFillOfHole, HiddenFromFill>()
		var nearestDeclarations = NearestDeclarationsOnPath()
		var work = 0
		for call in calls {
			let fieldsHandedOn = call.handedOn.map(field)
			// The visible build fills each place the call passes up inside the same fills, so what a fill of a place cannot read
			// there is gathered once for the call; each place leaves out the labels of its own fields.
			// It tells of all of that, also where a call hands it on.
			let unreadableInsideFills = UnreadableInsideFills(call.fillContexts.map { context in
				let key = context.hiddenPosition.map { HiddenFromFillOfHole(hidden: $0, hole: context.fillHole.identity) }
				if let key, let hidden = hiddenFromFills[key] {
					return (context.declaredLabels, context.labelsHandedByPlaces, true, hidden)
				} else {
					let hidden = HiddenFromFill(context.hidden, ofFillOf: context.fillHole, labelsCarried: context.labelsCarried, fillingModule: seamModule)
					if let key {
						hiddenFromFills.setValue(hidden, for: key)
					}
					return (context.declaredLabels, context.labelsHandedByPlaces, true, hidden)
				}
			}, areAroundOwnPlaces: false, reenterings: &reenterings)
			work += unreadableInsideFills.readCount
			if !call.isBeneathPlaceLeftNil {
				work += nearestDeclarations.move(to: call)
			}
			// The last level that declares each label on the path tells for every scope whether its function binds the label.
			var lastLevelByLabel = [String: Int]()
			if !call.closedOnScopes.isEmpty {
				for (level, levelOnPath) in call.pathDeclarations.enumerated() {
					for declaration in levelOnPath.declarations {
						lastLevelByLabel[declaration.property.label] = level
					}
				}
			}
			for hole in call.passedUpHoles {
				if takenSites.insert(hole.site).inserted {
					// The seam that declares the place labels it: its own root enum's builder for the place's hole type and family,
					// which the called seam's signature carries, since a builder of the called seam reaches the place from it. That
					// label follows only from the declaring seam's hole types and parameters, so no passed-up label feeds another.
					let declaringSeamLabel = call.calledBuilders?.enumsByKey[SeamSignature.ScopeEnum.rootKey(of: hole)]?.builderLabel ?? hole.builderLabel
					passedUpHoles.append((call.innerSeamType, call.typesToCall, call.route, hole, declaringSeamLabel))
				}
				let presentedBefore = presentedPlaces[hole.identity]
				let presentedPlace = presentedBefore ?? PresentedPlace(hole, reenterings: &reenterings)
				presentedPlaces[hole.identity] = presentedPlace
				let ways = presentedPlace.ways
				var additions = additionsBySite.removeValue(forKey: hole.site) ?? []
				additions += Array(repeating: SiteAdditions(), count: max(0, ways.count - additions.count))
				for (wayIndex, presentedWay) in ways.enumerated() {
					let way = presentedWay.hole
					// What the calls add to a site of the seam's own holds on every way to it.
					let index = ownSites.contains(hole.site) ? 0 : wayIndex
					work += 1
					// What the place itself holds is the same whichever call presents it.
					if presentedBefore == nil {
						work += way.reenteringCallDeclarations.count + way.reenteringPlaceFields.count
						additions[index].add(reenteringCallDeclarations: presentedWay.reenteringCallDeclarations, reenteringPlaceFields: presentedWay.reenteringPlaceFields)
					}
					// The visible build's fill of the place binds the place's fields.
					let insideFills = unreadableInsideFills.leavingOut(labels: presentedWay.fieldLabels, reenterings: &reenterings, work: &work)
					// A place with a field of a label that its library type is forwarded hands the field to its own fill alone, as it does
					// one that the type receives. A type that passes the place up is the last to tell the two apart, for what the fill
					// opens further in. A place without the field is handed the value by the call’s level.
					let forwardedToPlace = call.isBeneathPlaceLeftNil ? [] : call.forwardedToCall.filter { presentedWay.fieldLabels.contains($0.property.label) }
					let leftBySendableFunctions = call.isBeneathPlaceLeftNil ? [] : insideFills.declarationsLeft(byPlaceBuiltBySendableFunction: hole.isSendable)
					work += leftBySendableFunctions.count + call.forwardedToCall.count + insideFills.calledCopyDeclarations.count + insideFills.carriedByReenteringCalls.count + fieldsHandedOn.count
					// The call captures the builder when it is made in a `@Sendable` builder function, and takes it `@Sendable`
					// when the presented copy is.
					additions[index].add(
						boundOnPathToCall: call.isBeneathPlaceLeftNil ? nil : nearestDeclarations,
						handedByCall: call.isBeneathPlaceLeftNil ? [] : forwardedToPlace + insideFills.carriedByReenteringCalls + leftBySendableFunctions,
						withReason: .boundByPassingUpSeam(seam: seamType, module: seamModule, place: presentedPlace.place),
						uncarriedDeclarations: way.uncarriedDeclarations,
						calledCopyDeclarations: insideFills.calledCopyDeclarations + insideFills.declarationsOutsideReenteringPlaces,
						isSendable: call.isInSendableFunction || hole.isSendable,
						fieldsHandedOn: fieldsHandedOn.isEmpty ? [] : {
							let uncarriedLabels = Set(way.uncarriedDeclarations.map(\.property.label))
							return fieldsHandedOn.filter { field in
								!presentedWay.fieldLabels.contains(field.property.label) && !uncarriedLabels.contains(field.property.label)
							}
						}(),
						work: &work,
					)
					additions[index].add(reenteringCallDeclarations: insideFills.reenteringCallDeclarations, reenteringPlaceFields: call.isInSendableFunction || hole.isSendable ? insideFills.reenteringPlaceFields : insideFills.reenteringPlaceFieldsNotHandedOn)
					// The place keeps the hole of the first call that presents it, so what a cycle of a later call's seam hands it anew
					// joins that hole here: the one builder of the place is handed the same values whichever call makes it.
					additions[index].add(cycleReentryDeclarations: way.cycleReentryDeclarations)
					// The call is made in the builder function of each scope above it that a cycle closes on, so the seam it
					// builds, and the place inside, are built again beneath what the scopes between declare, as a place of this
					// seam's own is (`fields(of:)`). A label the path binds inside the function is bound again at each level, and
					// one the called seam's tree binds for the place is the same at every level inline too.
					let place = SeamLevelsOfSteps.Place(holeType: hole.holeType, handing: call.isInSendableFunction || hole.isSendable ? .sendableLevel : .plainLevel)
					for closedOnScope in call.closedOnScopes where closedOnScope.handedThroughFill == nil || closedOnScope.handedThroughFill == place {
						work += closedOnScope.declarationsBetween.count
						additions[index].add(cycleReentryDeclarations: closedOnScope.declarationsBetween.compactMap { between in
							guard between.property.label != hole.property.label,
							      lastLevelByLabel[between.property.label, default: -1] < closedOnScope.firstLevelInside,
							      !presentedWay.fieldLabels.contains(between.property.label)
							else { return nil }
							return SeamSignature.Hole.CycleReentryDeclaration(
								property: between.property,
								declaringType: between.declaringType,
								declarationLocation: between.declarationLocation,
								parameterTakingType: between.parameterTakingType,
								closedOnProperty: between.closedOnProperty,
								closedOnBuiltType: closedOnScope.builtType,
								closedOnDeclaringType: closedOnScope.declaringType,
								reenteringType: between.reenteringType,
								calledSeamType: hole.scopeSeamType,
								placeIsInFurtherSendableFunction: closedOnScope.handedThroughFill != nil,
							)
						})
						if let leavingNil = closedOnScope.leavingNil, leavingNil.places.contains(SeamLevelsOfSteps.DeclaredPlace(hole)) {
							additions[index].add(cycleReentryDeclarations: [.leavingNil(
								hole.property,
								of: hole.ownerType,
								declaredAt: hole.declarationLocation,
								closedOnProperty: leavingNil.closedOnProperty,
								closedOnBuiltType: closedOnScope.builtType,
								closedOnDeclaringType: closedOnScope.declaringType,
								reenteringType: leavingNil.reenteringType,
							)])
						}
					}
				}
				additionsBySite[hole.site] = additions
			}
		}
		GenerationWork.record(additionsBySite.values.reduce(0) { $0 + $1.reduce(0) { $0 + $1.keptCount } }, by: .keepingHiddenValuesOfPlaces)
		var ownSiteAdditions = [[Property]: SiteAdditions]()
		for path in ownSitePaths {
			ownSiteAdditions[path] = additionsBySite[SeamSignature.Hole.Site(seamType: seamType, path: path)]?.first
		}
		defer { GenerationWork.record(work, by: .presentingPassedUpPlaces) }
		return (
			passedUpHoles.map { innerSeamType, typesToCall, route, hole, declaringSeamLabel in
				let holeOfEachWay = zip(presentedPlaces[hole.identity]?.ways ?? [], additionsBySite[hole.site] ?? []).map { presentedWay, additions in
					let way = presentedWay.hole
					var passedUpHole = additions.presenting(way, work: &work)
					passedUpHole.reenteringCallDeclarations = reenterings.callDeclarations.inSourceOrder(additions.reenteringCallDeclarations, work: &work)
					passedUpHole.reenteringPlaceFields = reenterings.placeFields.inSourceOrder(additions.reenteringPlaceFields, work: &work)
					// The first of each label: the called seam's own cycles, then this seam's around its calls.
					if !additions.cycleReentryDeclarations.isEmpty {
						let labelsOfCalledSeam = Set(way.cycleReentryDeclarations.map(\.property.label))
						passedUpHole.cycleReentryDeclarations += additions.cycleReentryDeclarations.filter { !labelsOfCalledSeam.contains($0.property.label) }
					}
					return (hole: passedUpHole, labelsTold: presentedWay.labelsTold)
				}
				return (innerSeamType, typesToCall, route, SeamSignature.Hole.joining(telling: holeOfEachWay) ?? hole, declaringSeamLabel)
			},
			ownSiteAdditions,
		)
	}

	/// What the types inside the fills of a seam’s calls cannot read there: what the calls inside those fills hide from them, as the
	/// tree's walk finds (`fillContexts(of:hiddenByCall:)`), each worked out once for all the ways told of the same. The copies of a
	/// place that those calls take are in the place’s contents (`SeamSiteWalk.HoleContents`).
	struct HiddenInsideFills {
		/// - Parameters:
		///   - fillKeySets: The sets of fills’ keys that the seam’s walk asks with.
		///   - fulfillersHaveLevels: As in `ownHolesFromFacts`.
		///   - fillingModule: The seam's module.
		init(world: TypeFactsGraph, fillKeySets: FillKeySets, fulfillersHaveLevels: Bool, fillingModule: ModuleIdentity) {
			self.world = world
			self.fulfillersHaveLevels = fulfillersHaveLevels
			self.fillingModule = fillingModule
			reentryStates = TypeFactsGraph.ReentryFoldStates(fillKeySets: fillKeySets)
		}

		/// The sets of fills’ keys that the walk’s sites and the folds of calls name.
		var fillKeySets: FillKeySets {
			get { reentryStates.fillKeySets }
			_modify { yield &reentryStates.fillKeySets }
		}

		/// What making the states of the folds cost.
		var workOfStates: Int {
			reentryStates.work
		}

		/// How many declarations were gathered for `unreadable(insideFills:on:)`.
		private(set) var workOfUnreadable = 0

		/// What a place inside `fillsAround` cannot read, or `nil` where the facts don’t say what some fill hides: its tree closes a
		/// cycle, or its hole isn’t found.
		mutating func unreadable(insideFills fillsAround: [SeamSiteWalk.FillAroundSite], on siteWalk: inout SeamSiteWalk) -> UnreadableInsideFills? {
			var numbers = [Int]()
			numbers.reserveCapacity(fillsAround.count)
			for fillAround in fillsAround {
				guard let number = number(ofWhatIsHiddenInside: fillAround, on: &siteWalk) else { return nil }
				numbers.append(number)
			}
			// Most ways stand inside one fill.
			if numbers.count == 1 {
				return unreadableByNumber[numbers[0]]
			} else if let known = unreadableByNumbers[numbers] {
				return known
			} else {
				let unreadable = UnreadableInsideFills(joining: numbers.map { unreadableByNumber[$0] }, reenterings: &reenterings, work: &workOfUnreadable)
				unreadableByNumbers[numbers] = unreadable
				return unreadable
			}
		}

		/// What the fills around a place hide from it, by label.
		struct Contents {
			/// By label, the number of what is hidden of it.
			let numberByLabel: [String: Int]
		}

		/// What the fills around a place hide from it, compared with what the fills on the first way there do.
		struct Compared {
			let contents: Contents
			let labelsHiddenUnlikeFirst: Set<String>
			/// The labels of what is hidden without a number.
			let labelsNotCompared: Set<String>
		}

		/// What a place cannot read inside `fillsAround`, compared with what it cannot inside `others`, or `nil` where the facts don’t
		/// say.
		mutating func hidden(insideFills fillsAround: [SeamSiteWalk.FillAroundSite], comparedWithInside others: [SeamSiteWalk.FillAroundSite], on siteWalk: inout SeamSiteWalk) -> Compared? {
			guard let unreadable = unreadable(insideFills: fillsAround, on: &siteWalk), let unreadableInsideOthers = self.unreadable(insideFills: others, on: &siteWalk) else { return nil }
			let number = numberOfContents(of: unreadable)
			let numberInsideOthers = numberOfContents(of: unreadableInsideOthers)
			let contents = contentsByNumber[number]
			let pair = NumberPair(number, numberInsideOthers)
			let labelsHiddenUnlikeFirst: Set<String>
			if let known = labelsHiddenUnlike[pair] {
				labelsHiddenUnlikeFirst = known
			} else {
				let contentsInsideOthers = contentsByNumber[numberInsideOthers]
				workOfUnreadable += contents.numberByLabel.count + contentsInsideOthers.numberByLabel.count
				labelsHiddenUnlikeFirst = Set(contents.numberByLabel.keys).union(contentsInsideOthers.numberByLabel.keys).filter { contents.numberByLabel[$0] != contentsInsideOthers.numberByLabel[$0] }
				labelsHiddenUnlike[pair] = labelsHiddenUnlikeFirst
			}
			return Compared(contents: contents, labelsHiddenUnlikeFirst: labelsHiddenUnlikeFirst, labelsNotCompared: unreadable.labelsInNoList.union(unreadableInsideOthers.labelsInNoList))
		}

		/// The number, in `contentsByNumber`, of what the lists of `unreadable` hold, by label.
		private mutating func numberOfContents(of unreadable: UnreadableInsideFills) -> Int {
			let lists = unreadable.lists
			if let known = numberByLists[lists] {
				return known
			} else {
				var numbersByLabel = [String: [[Int]]]()
				for (position, list) in lists.enumerated() {
					let numbersOfList = position < UnreadableInsideFills.countOfCallDeclarationLists
						? reenterings.callDeclarations.numbersByLabel(in: list, work: &workOfUnreadable)
						: reenterings.placeFields.numbersByLabel(in: list, work: &workOfUnreadable)
					for (label, numbers) in numbersOfList {
						numbersByLabel[label, default: Array(repeating: [], count: lists.count)][position] = numbers
					}
				}
				// Only equal contents have equal numbers, whichever is numbered first.
				let numberByLabel = numbersByLabel.mapValues { numbers in
					let number = numberByContents[numbers] ?? numberByContents.count
					numberByContents[numbers] = number
					return number
				}
				let number = contentsByNumber.count
				contentsByNumber.append(Contents(numberByLabel: numberByLabel))
				numberByLists[lists] = number
				return number
			}
		}

		/// A fill around a site with the labels declared beneath it, as far as either changes what is hidden.
		private struct FillAround: Hashable {
			init(_ fillAround: SeamSiteWalk.FillAroundSite, filling hole: SeamSignature.Hole) {
				call = NumberPair(fillAround.call, fillAround.enclosingKeys)
				self.hole = hole.identity
				declaredLabels = fillAround.numberOfDeclaredLabels
				isLeftThroughSendableFunction = fillAround.isLeftThroughSendableFunction
			}

			/// The call and the fills that enclose it, as in `SeamSiteWalk.hidingsByCall`.
			let call: NumberPair
			let hole: ObjectIdentifier
			let declaredLabels: Int
			let isLeftThroughSendableFunction: Bool
		}

		/// A fill of a call, by the key of the place it fills.
		private struct FillOfCall: Hashable {
			let call: NumberPair
			let key: String
		}

		/// The same with those of the labels declared beneath the fill that it hides, which are all that a site is told by them.
		private struct FillAndLabels: Hashable {
			let fill: FillOfCall
			let declaredLabels: Set<String>
			let isLeftThroughSendableFunction: Bool
		}

		/// The number, in `unreadableByNumber`, of what a place cannot read inside `fillAround` alone.
		private mutating func number(ofWhatIsHiddenInside fillAround: SeamSiteWalk.FillAroundSite, on siteWalk: inout SeamSiteWalk) -> Int? {
			// Each fill fills a hole of its call's.
			guard let fillHole = fillAround.hole else { return nil }
			let around = FillAround(fillAround, filling: fillHole)
			if let known = numberByFillAround[around] {
				return known
			}
			let fold: TypeFactsGraph.ReentryHidingsFold
			if let known = siteWalk.hidingsByCall[around.call] {
				fold = known
			} else {
				var work = 0
				let folded = world.fillReentryHidings(ofFillsOf: fillAround.call, enclosingKeys: fillAround.enclosingKeys, countsParametersOfEveryPlace: fulfillersHaveLevels, states: &reentryStates, work: &work)
				fold = switch folded {
				case .hidings:
					folded
				case .closesCycle:
					fulfillersHaveLevels ? folded : .hidings(world.hidingsWhereEachCallMakesItsFills(ofFillsOf: fillAround.call, enclosingKeys: fillAround.enclosingKeys, in: reentryStates.fillKeySets))
				}
				siteWalk.hidingsByCall[around.call] = fold
			}
			// The fold answers a library's fill whose tree closes a cycle too, where the parameters of every place of a function
			// count.
			guard case let .hidings(hidings) = fold else { return nil }
			let fill = FillOfCall(call: around.call, key: ScopeGenerator.fillKey(of: fillHole))
			let hiddenFromFill: HiddenFromFill
			if let known = hiddenByFill[fill] {
				hiddenFromFill = known
			} else {
				hiddenFromFill = HiddenFromFill(hidings[fill.key] ?? FillReentryHidings(), ofFillOf: fillHole, labelsCarried: labelsCarriedByFills.labels(ofFillsBuildingTheSameAs: fillAround.fill, filling: fillHole, on: siteWalk), fillingModule: fillingModule)
				hiddenByFill.setValue(hiddenFromFill, for: fill)
			}
			let fillAndLabels = FillAndLabels(fill: fill, declaredLabels: hiddenFromFill.labels.intersection(fillAround.declaredLabels), isLeftThroughSendableFunction: fillAround.isLeftThroughSendableFunction)
			let number: Int
			if let known = numberByFillAndLabels[fillAndLabels] {
				number = known
			} else {
				let unreadable = UnreadableInsideFills([(fillAndLabels.declaredLabels, [:], fillAndLabels.isLeftThroughSendableFunction, hiddenFromFill)], areAroundOwnPlaces: true, reenterings: &reenterings)
				workOfUnreadable += unreadable.readCount
				number = unreadableByNumber.count
				unreadableByNumber.append(unreadable)
				numberByFillAndLabels.setValue(number, for: fillAndLabels)
			}
			numberByFillAround.setValue(number, for: around)
			return number
		}

		private let world: TypeFactsGraph
		private let fulfillersHaveLevels: Bool
		private let fillingModule: ModuleIdentity
		private var reentryStates: TypeFactsGraph.ReentryFoldStates
		private var hiddenByFill = TableByKey<FillOfCall, HiddenFromFill>()
		private var labelsCarriedByFills = SeamSiteWalk.LabelsCarriedByFills()
		private var numberByFillAround = TableByKey<FillAround, Int>()
		private var numberByFillAndLabels = TableByKey<FillAndLabels, Int>()
		private var unreadableByNumber = [UnreadableInsideFills]()
		/// What a place inside several fills cannot read, by the numbers of what each hides, outermost first.
		private var unreadableByNumbers = [[Int]: UnreadableInsideFills]()
		private var contentsByNumber = [Contents]()
		private var numberByLists = [[Int]: Int]()
		private var numberByContents = [[[Int]]: Int]()
		/// By two numbers of contents, the labels that they hide unlike each other.
		private var labelsHiddenUnlike = [NumberPair: Set<String>]()
		/// What the calls inside the fills pass on, by the numbers that `UnreadableInsideFills` holds.
		fileprivate private(set) var reenterings = ReenteringTables()
	}

	/// The declarations a fill of a place inside the fills `contexts` stand for cannot read, which `fillingModule`, the
	/// module of the seam whose calls the fills are, fills, of each label a read of which in a fill's tree the visible build
	/// rejects at its last two checks: a label the fill's hole holds no field, cycle re-entry or uncarried declaration of
	/// (`HiddenFromFill`), and that no scope from the fill's root down to the place declares. A place a seam called inside the
	/// fill passes up leaves out the labels of its own fields too (`leavingOut(labels:)`).
	struct UnreadableInsideFills {
		/// - Parameters:
		///   - fills: The fills around the place, outermost first, each with the labels the scopes from its root down to the place
		///     declare, which of these only places hand on, whether a `@Sendable` function leads out of it, and with what is hidden
		///     from it.
		///   - areAroundOwnPlaces: Whether they stand around places of the library type’s own tree, which alone read
		///     `handedToFillsAlone`. A call that passes places up gathers none of it, since it would for every way to it.
		fileprivate init(_ fills: [(declaredLabels: Set<String>, labelsHandedByPlaces: [String: HandedByPlaces], isLeftThroughSendableFunction: Bool, hidden: HiddenFromFill)], areAroundOwnPlaces: Bool, reenterings: inout ReenteringTables) {
			func unhidden<Declaration>(_ declarations: KeyPath<HiddenFromFill, [HiddenFromFill.OfLabel<Declaration>]>, reenterings: inout ReenteringTables) -> [Declaration] {
				var unhidden = [Declaration]()
				for (declaredLabels, _, _, hidden) in fills {
					for ofLabel in hidden[keyPath: declarations] where !declaredLabels.contains(ofLabel.label) {
						unhidden += ofLabel.declarations(numberedIn: &reenterings)
					}
				}
				return unhidden
			}
			let callDeclarations = unhidden(\.reenteringCallDeclarations, reenterings: &reenterings)
			var callDeclarationsNotHandedOn = [Int]()
			for (declaredLabels, _, isLeftThroughSendableFunction, hidden) in fills {
				for ofLabel in isLeftThroughSendableFunction ? hidden.reenteringCallDeclarations : hidden.reenteringCallDeclarationsNotHandedOn where !declaredLabels.contains(ofLabel.label) {
					callDeclarationsNotHandedOn += ofLabel.declarations(numberedIn: &reenterings)
				}
			}
			reenteringCallDeclarationsPassedByFills = reenterings.callDeclarations.list(of: unhidden(\.reenteringCallDeclarationsPassedByFills, reenterings: &reenterings))
			let placeFields = unhidden(\.reenteringPlaceFields, reenterings: &reenterings)
			var placeFieldsNotHandedOn = [Int]()
			for (declaredLabels, _, isLeftThroughSendableFunction, hidden) in fills {
				for ofLabel in isLeftThroughSendableFunction ? hidden.reenteringPlaceFields : hidden.reenteringPlaceFieldsNotHandedOn where !declaredLabels.contains(ofLabel.label) {
					placeFieldsNotHandedOn += ofLabel.declarations(numberedIn: &reenterings)
				}
			}
			reenteringCallDeclarations = reenterings.callDeclarations.list(of: callDeclarations)
			reenteringPlaceFields = reenterings.placeFields.list(of: placeFields)
			reenteringPlaceFieldsNotHandedOn = reenterings.placeFields.list(of: placeFieldsNotHandedOn)
			reenteringCallDeclarationsNotHandedOn = reenterings.callDeclarations.list(of: callDeclarationsNotHandedOn)
			calledCopyDeclarations = unhidden(\.calledCopyDeclarations, reenterings: &reenterings)
			carriedByReenteringCalls = unhidden(\.carriedByReenteringCalls, reenterings: &reenterings)
			declarationsOutsideReenteringPlaces = unhidden(\.declarationsOutsideReenteringPlaces, reenterings: &reenterings)
			var handedToFillsAlone = [(isLeftThroughSendableFunction: Bool, declaration: DeclarationOnPathToReenteringCall.Declaration)]()
			for (declaredLabels, _, isLeftThroughSendableFunction, hidden) in fills where areAroundOwnPlaces {
				for ofLabel in hidden.handedToFillAlone where !declaredLabels.contains(ofLabel.label) {
					handedToFillsAlone += ofLabel.declarations(numberedIn: &reenterings).map { (isLeftThroughSendableFunction, $0) }
				}
			}
			self.handedToFillsAlone = handedToFillsAlone
			var handedByPlacesAlone = [(isLeftThroughSendableFunction: Bool, declaration: SeamSignature.Hole.UncarriedDeclaration)]()
			for (_, labelsHandedByPlaces, _, hidden) in fills where !labelsHandedByPlaces.isEmpty {
				for ofLabel in hidden.carriedByReenteringCalls + hidden.declarationsOnPaths {
					if let handed = labelsHandedByPlaces[ofLabel.label] {
						// What only the receiving types tell of is the same value in every round.
						handedByPlacesAlone += ofLabel.declarations(numberedIn: &reenterings).filter { !handed.receivingTypes.contains($0.declaringType) }.map { (handed.isLeftThroughSendableFunction, $0) }
					}
				}
			}
			self.handedByPlacesAlone = handedByPlacesAlone
			readCount = handedByPlacesAlone.count + callDeclarations.count + declarationsOutsideReenteringPlaces.count + placeFields.count + calledCopyDeclarations.count + carriedByReenteringCalls.count + handedToFillsAlone.count
		}

		/// What a place inside several fills cannot read, `parts` what each of them alone hides, outermost first.
		fileprivate init(joining parts: [UnreadableInsideFills], reenterings: inout ReenteringTables, work: inout Int) {
			reenteringCallDeclarations = reenterings.callDeclarations.union(of: parts.map(\.reenteringCallDeclarations), work: &work)
			reenteringPlaceFields = reenterings.placeFields.union(of: parts.map(\.reenteringPlaceFields), work: &work)
			reenteringPlaceFieldsNotHandedOn = reenterings.placeFields.union(of: parts.map(\.reenteringPlaceFieldsNotHandedOn), work: &work)
			reenteringCallDeclarationsNotHandedOn = reenterings.callDeclarations.union(of: parts.map(\.reenteringCallDeclarationsNotHandedOn), work: &work)
			reenteringCallDeclarationsPassedByFills = reenterings.callDeclarations.union(of: parts.map(\.reenteringCallDeclarationsPassedByFills), work: &work)
			calledCopyDeclarations = parts.flatMap(\.calledCopyDeclarations)
			carriedByReenteringCalls = parts.flatMap(\.carriedByReenteringCalls)
			declarationsOutsideReenteringPlaces = parts.flatMap(\.declarationsOutsideReenteringPlaces)
			handedToFillsAlone = parts.flatMap(\.handedToFillsAlone)
			handedByPlacesAlone = parts.flatMap(\.handedByPlacesAlone)
			readCount = calledCopyDeclarations.count + carriedByReenteringCalls.count + declarationsOutsideReenteringPlaces.count + handedToFillsAlone.count
			work += readCount
		}

		/// How many of `lists` stand in the table of what calls pass on, the others in that of the fields of places.
		fileprivate static let countOfCallDeclarationLists = 3

		/// The lists of `ReenteringTables` that this holds, those of what calls pass on first.
		fileprivate var lists: [Int] {
			[reenteringCallDeclarations, reenteringCallDeclarationsNotHandedOn, reenteringCallDeclarationsPassedByFills, reenteringPlaceFields, reenteringPlaceFieldsNotHandedOn]
		}

		/// The labels of the declarations that are in no list.
		fileprivate var labelsInNoList: Set<String> {
			var labels = Set(calledCopyDeclarations.map(\.property.label))
			labels.formUnion(carriedByReenteringCalls.lazy.map(\.property.label))
			labels.formUnion(declarationsOutsideReenteringPlaces.lazy.map(\.property.label))
			labels.formUnion(handedToFillsAlone.lazy.map(\.declaration.property.label))
			labels.formUnion(handedByPlacesAlone.lazy.map(\.declaration.property.label))
			return labels
		}

		/// The lists of `ReenteringTables` that hold what calls that build a filled seam again pass on.
		fileprivate private(set) var reenteringCallDeclarations: Int
		fileprivate private(set) var reenteringPlaceFields: Int
		/// The list of those of `reenteringPlaceFields` that don’t reach a place whose builder isn’t `Sendable`: a `@Sendable`
		/// function stands between the filled place and this one, or around the filled place itself.
		fileprivate private(set) var reenteringPlaceFieldsNotHandedOn: Int
		/// The list of those of `reenteringCallDeclarations` that don’t reach the place: the call can’t hand them on
		/// (`DeclarationOnPathToReenteringCall.isHandedOn`), or a `@Sendable` function stands between the filled place and the
		/// owner of this one.
		fileprivate let reenteringCallDeclarationsNotHandedOn: Int
		/// The list of those of `reenteringCallDeclarations` that a fill of another library type’s place passes on
		/// (`HiddenFromFill.reenteringCallDeclarationsPassedByFills`).
		fileprivate let reenteringCallDeclarationsPassedByFills: Int
		fileprivate private(set) var calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
		/// What the calls that build a filled seam again hand its fill themselves (`HiddenFromFill.carriedByReenteringCalls`).
		fileprivate private(set) var carriedByReenteringCalls: [SeamSignature.Hole.UncarriedDeclaration]
		/// What the places whose fills make those calls leave outside a `@Sendable` function
		/// (`FillReentryHidings.declarationsOutsideReenteringPlaces`).
		fileprivate private(set) var declarationsOutsideReenteringPlaces: [SeamSignature.Hole.UncarriedDeclaration]
		/// What the way round makes and hands the fills around the place, whose `@Sendable` functions get none of it, each with
		/// whether one stands between the filled place and the owner of this one. Empty for a place that a call passes up.
		private let handedToFillsAlone: [(isLeftThroughSendableFunction: Bool, declaration: DeclarationOnPathToReenteringCall.Declaration)]
		/// What the ways round make that a library type receives and hands its own place in every round, each with whether a
		/// `@Sendable` function stands between that place and the call that passes this one up.
		private var handedByPlacesAlone: [(isLeftThroughSendableFunction: Bool, declaration: SeamSignature.Hole.UncarriedDeclaration)]
		/// How many declarations of the fills this was gathered from: several fills can hold one.
		fileprivate let readCount: Int

		/// What a round of a loop hands a library type’s place, and a `@Sendable` function on the way to the place that a call passes
		/// up leaves out: its own, where `isBuiltBySendableFunction`, or one before the call. That function binds none of it.
		fileprivate func declarationsLeft(byPlaceBuiltBySendableFunction isBuiltBySendableFunction: Bool) -> [SeamSignature.Hole.UncarriedDeclaration] {
			handedByPlacesAlone.filter { isBuiltBySendableFunction || $0.isLeftThroughSendableFunction }.map(\.declaration)
		}

		/// What a round of a loop hands the fills around `site`, a place of the library type’s own tree that a `@Sendable` function
		/// builds, whose way holds `contents`: that function binds none of it, so what fills the place is never handed it.
		fileprivate func declarationsOutsideSendableFunction(of site: OwnSite, holding contents: SeamSiteWalk.HoleContents) -> [SeamSignature.Hole.UncarriedDeclaration] {
			let isSendable = site.property.propertyType.isSendable
			let declarations = handedToFillsAlone.filter { isSendable || $0.isLeftThroughSendableFunction }.map(\.declaration)
			guard !declarations.isEmpty else { return [] }
			// The function that the way there names, or the place’s own.
			let reason = contents.uncarriedDeclarations.lazy.compactMap { declaration -> SeamSignature.Hole.UncarriedDeclaration.Reason? in
				if case let .boundOutsideSendableFunction(property, function, _, _, _) = declaration.reason {
					.boundOutsideSendableFunction(functionProperty: property, function: function, isForwarded: false, cycleParameter: nil, alias: nil)
				} else {
					nil
				}
			}.first ?? .boundOutsideSendableFunction(functionProperty: site.property, function: .other, isForwarded: false, cycleParameter: nil, alias: nil)
			return declarations.map { $0.uncarried(for: reason) }
		}

		/// This without what has one of `labels`, those of the fields of the place, which the visible build's fill of the place
		/// binds.
		fileprivate func leavingOut(labels: PresentedPlace.LabelsOfFields, reenterings: inout ReenteringTables, work: inout Int) -> UnreadableInsideFills {
			var kept = self
			kept.reenteringCallDeclarations = reenterings.callDeclarations.list(reenteringCallDeclarations, leavingOut: labels, work: &work)
			kept.reenteringPlaceFields = reenterings.placeFields.list(reenteringPlaceFields, leavingOut: labels, work: &work)
			kept.reenteringPlaceFieldsNotHandedOn = reenterings.placeFields.list(reenteringPlaceFieldsNotHandedOn, leavingOut: labels, work: &work)
			kept.calledCopyDeclarations.removeAll { labels.contains($0.property.label) }
			kept.declarationsOutsideReenteringPlaces.removeAll { labels.contains($0.property.label) }
			kept.carriedByReenteringCalls.removeAll { labels.contains($0.property.label) }
			kept.handedByPlacesAlone.removeAll { labels.contains($0.declaration.property.label) }
			return kept
		}
	}

	/// What the calls inside the fills of a seam call hide from one of those fills, but for the labels the fill's hole holds,
	/// by label in sorted order. No place inside the fill changes it, so every call inside the fill reads it once made.
	/// It holds:
	/// - `calledCopyDeclarations`: what the copies of the fill's hole that the seams called inside the fills of its seam call
	///   take leave uncarried (`declarationBoundAfterSite`), which the place joins to its own uncarried declarations;
	/// - `reenteringCallDeclarations`: where no copy leaves the label uncarried, the declarations on the paths to the calls
	///   inside those fills that pass it on (`declarationBoundOnPathToReenteringCall`). Inline, the type built again reads
	///   such a declaration on the route through the call; a fill, one function, reads the outer call's value. So a field of
	///   the label bound above the seam call does not lift it: a deliberate loss of a shape inline builds correctly, until a
	///   fill is handed each route's value, in both builds. They include what the library of the place that the fill fills
	///   hides from that fill, which a place that the fill opens can’t be handed either;
	/// - `reenteringPlaceFields`: where neither of those holds the label, the fields of it that the places whose fills make
	///   such calls carry (`fieldOfReenteringPlace`): inline, the type built again sits beneath such a place and reads its
	///   field. A field bound above the seam call does not lift it either, for the same reason, until the same change. They
	///   include those that the library of the place that the fill fills hides from that fill, where a `@Sendable` function
	///   stands on the way.
	/// - `carriedByReenteringCalls`: what such a call makes, or a type from it to the place is called with, and hands the fill where another library type’s place is filled alike.
	///   The fill gets the value of each round. A place that the fill passes up doesn’t: its builder is handed what leads to
	///   the first round alone, so a caller’s fill of the place would read `nil`, or an older value, in the later ones.
	fileprivate struct HiddenFromFill {
		/// - Parameters:
		///   - hidden: What the calls inside the fills of the seam call hide from the fill.
		///   - hole: The hole it fills.
		///   - labelsCarried: The labels that the call’s places filled alike carry (`SeamSiteWalk.LabelsCarriedByFills`). One that a way
		///     lacks is read as if no way had it, unless each call inside the fills hands its own round’s value on. A place built inside
		///     a `@Sendable` function also has to carry it on its own way, the first declared: on a way that lacks it, a value that a
		///     library type makes further out stays outside that function, and `hole` doesn’t say so. So such an app can be refused in
		///     one order of the properties and built in the other. Where a call takes the value along on every way, the label is left
		///     out again afterwards (`SeamValuesTakenIntoFills.leaveOutLabelsTakenAlong(ofPlaces:)`), in both orders.
		///   - fillingModule: The module of the seam whose call the fill is of.
		init(_ hidden: FillReentryHidings, ofFillOf hole: SeamSignature.Hole, labelsCarried: SeamSiteWalk.LabelsCarriedByFills.Labels, fillingModule: ModuleIdentity) {
			// A label that only some of the ways to the place tell of is hidden on the others.
			let labelsTold = hole.labelsTold
			let labelsOfFields = Set(hole.fields.map(\.property.label))
			var labelsReadElsewhere = labelsCarried.onEveryWay.intersection(labelsTold.onEveryWay).union(labelsCarried.onSomeWay.lazy.filter { label in
				(!hole.isSendable || labelsOfFields.contains(label)) && hidden.isHandedOnByEveryCall(label)
			})
			labelsReadElsewhere.formUnion(hole.declarationsReboundByCycles.map(\.property.label))
			labelsReadElsewhere.formUnion(hole.uncarriedDeclarations.map(\.property.label))
			calledCopyDeclarations = Self.byLabel(hidden.calledCopyDeclarations, besides: labelsReadElsewhere) { declaration, _ in declaration }
			carriedByReenteringCalls = Self.byLabel(hidden.fieldsOfReenteringCalls, besides: []) { field, _ in
				// The place itself hands the fill such a value in every round.
				hole.fields.contains { $0.property == field.property && $0.declaringType == field.declaringType } ? nil : field
			} + Self.byLabel(hidden.declarationsOnPathsToOtherPlaces, besides: Set(hidden.fieldsOfReenteringCalls.keys)) { declaration, _ in declaration }
			declarationsOnPaths = Self.byLabel(hidden.pathDeclarations, besides: []) { declaration, _ in
				declaration.isReceived ? nil : declaration.declaration.uncarried(for: .other)
			}
			// The fill is handed the value of each round, but no `@Sendable` function that it opens is.
			let labelsLeftOut = labelsReadElsewhere
			handedToFillAlone = Self.byLabel(hidden.pathDeclarations.filter { labelsLeftOut.contains($0.key) && labelsOfFields.contains($0.key) }, besides: []) { declaration, _ in
				declaration.isReceived ? nil : declaration.declaration
			}
			labelsReadElsewhere.formUnion(hidden.calledCopyDeclarations.keys)
			// What the library that the hole is of hides from its fill, the whole tree of the fill can’t read.
			let declarationsHiddenByLibrary = hole.reenteringCallDeclarations + hole.factsOfOtherWays.flatMap(\.reenteringCallDeclarations)
			let callDeclarationsOfHole = Self.byLabel(Dictionary(grouping: declarationsHiddenByLibrary, by: \.property.label), besides: []) {
				$1.callDeclarations.number(of: $0)
			}
			reenteringCallDeclarations = Self.byLabel(hidden.pathDeclarations, besides: labelsReadElsewhere) {
				$1.callDeclarations.number(of: $0.reenteringCallDeclaration(reentering: hole, fillingModule: fillingModule))
			} + callDeclarationsOfHole
			reenteringCallDeclarationsNotHandedOn = Self.byLabel(hidden.pathDeclarations, besides: labelsReadElsewhere) {
				$0.isHandedOn ? nil : $1.callDeclarations.number(of: $0.reenteringCallDeclaration(reentering: hole, fillingModule: fillingModule))
			} + callDeclarationsOfHole
			reenteringCallDeclarationsPassedByFills = Self.byLabel(hidden.pathDeclarations, besides: labelsReadElsewhere) {
				$0.isHandedOn && !$0.isReceived && $0.call.isMadeByFill ? $1.callDeclarations.number(of: $0.reenteringCallDeclaration(reentering: hole, fillingModule: fillingModule)) : nil
			}
			// The visible build reports a declaration on the path to the call before a field of a place whose fill makes it.
			labelsReadElsewhere.formUnion(hidden.pathDeclarations.keys)
			declarationsOutsideReenteringPlaces = Self.byLabel(hidden.declarationsOutsideReenteringPlaces, besides: labelsReadElsewhere) { declaration, _ in declaration }
			labelsReadElsewhere.formUnion(hidden.declarationsOutsideReenteringPlaces.keys)
			// What the library that the hole is of hides from its fill, a place that the fill opens can’t read either, where a
			// `@Sendable` function stands between them: around the hole, on the way to the place, or in the place’s own builder.
			// Elsewhere the module’s own functions hand it the value of its round.
			let opensInSendableFunction = hole.property.propertyType.isSendable || hole.uncarriedDeclarationsOfEveryWay.contains { declaration in
				if case .boundOutsideSendableFunction = declaration.reason {
					true
				} else {
					false
				}
			}
			let placeFieldsHiddenByLibrary = hole.reenteringPlaceFields + hole.factsOfOtherWays.flatMap(\.reenteringPlaceFields)
			let place = SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(hole)
			// Where a way holds no field of the label, a fill entered again reads the one of the round around it, which the function
			// for the fill holds: its closures capture it, unless a `@Sendable` function opens the library type again.
			let labelsOfFieldsRead = labelsReadElsewhere.union(labelsTold.onSomeWay.subtracting(hidden.labelsOfFieldsBehindSendableFunctions))
			let placeFieldsOfFills = Self.byLabel(hidden.fieldsOfReenteringPlaces, besides: labelsOfFieldsRead) {
				$1.placeFields.number(of: SeamSignature.Hole.ReenteringPlaceField(carried: $0, reenteredPlace: place, reenteredSeamModule: hole.scopeSeamModule, fillingModule: fillingModule))
			}
			let placeFieldsOfLibrary = Dictionary(grouping: placeFieldsHiddenByLibrary, by: \.carried.field.property.label)
			reenteringPlaceFields = placeFieldsOfFills + Self.byLabel(placeFieldsOfLibrary, besides: []) {
				$1.placeFields.number(of: $0)
			}
			reenteringPlaceFieldsNotHandedOn = placeFieldsOfFills + Self.byLabel(placeFieldsOfLibrary, besides: []) {
				opensInSendableFunction || $0.carried.isBehindSendableFunction ? $1.placeFields.number(of: $0) : nil
			}
			labels = Set(calledCopyDeclarations.map(\.label) + reenteringCallDeclarations.map(\.label) + reenteringPlaceFields.map(\.label) + declarationsOutsideReenteringPlaces.map(\.label) + handedToFillAlone.map(\.label))
			GenerationWork.record(calledCopyDeclarations.count + declarationsOutsideReenteringPlaces.count + reenteringCallDeclarations.count + reenteringPlaceFields.count + declarationsHiddenByLibrary.count + placeFieldsHiddenByLibrary.count, by: .gatheringHiddenValuesOfFills)
		}

		let calledCopyDeclarations: [OfLabel<SeamSignature.Hole.UncarriedDeclaration>]
		let carriedByReenteringCalls: [OfLabel<SeamSignature.Hole.UncarriedDeclaration>]
		let declarationsOutsideReenteringPlaces: [OfLabel<SeamSignature.Hole.UncarriedDeclaration>]
		/// By their numbers in `ReenteringTables`, since many fills of one seam's tree are hidden the same declarations.
		let reenteringCallDeclarations: [OfLabel<Int>]
		let reenteringCallDeclarationsNotHandedOn: [OfLabel<Int>]
		/// Those that the call could hand on if it opened a level of its own (`DeclarationOnPathToReenteringCall.Call.isMadeByFill`).
		let reenteringCallDeclarationsPassedByFills: [OfLabel<Int>]
		let reenteringPlaceFields: [OfLabel<Int>]
		/// Those that a place with a plain builder can’t read either, though no `@Sendable` function stands between.
		let reenteringPlaceFieldsNotHandedOn: [OfLabel<Int>]
		/// What the ways round to the fill make and hand it, which no `@Sendable` function that the fill opens gets.
		let handedToFillAlone: [OfLabel<DeclarationOnPathToReenteringCall.Declaration>]
		/// What the ways round to the fill make.
		let declarationsOnPaths: [OfLabel<SeamSignature.Hole.UncarriedDeclaration>]

		/// The labels of all these.
		let labels: Set<String>

		/// The declarations of one label, made when a place first reads them. Of a chain of types that each open the library
		/// again, each label has one for every call beneath it, and a place reads none of a label that a scope around it
		/// declares: made for every label, they held most of the run's memory.
		final class OfLabel<Declaration> {
			fileprivate init(label: String, makingDeclarations: @escaping (inout ReenteringTables) -> [Declaration]) {
				self.label = label
				self.makingDeclarations = makingDeclarations
			}

			let label: String

			/// The declarations, those that calls pass on by their numbers in `reenterings`, the tables of the one seam whose
			/// places read them.
			fileprivate func declarations(numberedIn reenterings: inout ReenteringTables) -> [Declaration] {
				if let madeDeclarations {
					return madeDeclarations
				} else {
					let declarations = makingDeclarations(&reenterings)
					madeDeclarations = declarations
					return declarations
				}
			}

			private var madeDeclarations: [Declaration]?
			private let makingDeclarations: (inout ReenteringTables) -> [Declaration]
		}

		private static func byLabel<Hidden, Declaration>(_ hidden: [String: [Hidden]], besides labelsReadElsewhere: Set<String>, declaration: @escaping (Hidden, inout ReenteringTables) -> Declaration?) -> [OfLabel<Declaration>] {
			hidden.filter { !labelsReadElsewhere.contains($0.key) }
				.sorted { $0.key < $1.key }
				.map { label, hidden in OfLabel(label: label) { reenterings in
					GenerationWork.record(hidden.count, by: .makingDeclarationsHiddenFromFills)
					var declarations = [Declaration]()
					for hidden in hidden {
						if let made = declaration(hidden, &reenterings) {
							declarations.append(made)
						}
					}
					return declarations
				} }
		}
	}

	/// A place a call passes up, as every call of its seam that is handed it presents it.
	fileprivate struct PresentedPlace {
		init(_ hole: SeamSignature.Hole, reenterings: inout ReenteringTables) {
			place = SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(hole)
			var ways = [Way]()
			var labelsOfFirstWay = Set<String>()
			for (hole, labelsTold) in hole.waysToldAnew {
				let labelsOfFields = Set(hole.fields.map(\.property.label))
				GenerationWork.record(hole.fields.count + (labelsTold?.count ?? 0), by: .listingLabelsOfPresentedWays)
				let fieldLabels: LabelsOfFields
				if let labelsTold {
					fieldLabels = LabelsOfFields(labels: labelsOfFields, labelsTold: labelsTold, labelsOfFirstWay: labelsOfFirstWay)
				} else {
					labelsOfFirstWay = labelsOfFields
					fieldLabels = LabelsOfFields(labels: labelsOfFields, labelsTold: [], labelsOfFirstWay: [])
				}
				ways.append(Way(hole, labelsTold: labelsTold, fieldLabels: fieldLabels, reenterings: &reenterings))
			}
			self.ways = ways
		}

		let place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace
		let ways: [Way]

		/// The hole of one of the ways the place's hole stands for, with the labels it tells of
		/// (`SeamSignature.Hole.waysToldAnew`), and the labels of every field the place carries on it.
		struct Way {
			init(_ hole: SeamSignature.Hole, labelsTold: Set<String>?, fieldLabels: LabelsOfFields, reenterings: inout ReenteringTables) {
				self.hole = hole
				self.labelsTold = labelsTold
				self.fieldLabels = fieldLabels
				reenteringCallDeclarations = reenterings.callDeclarations.list(of: hole.reenteringCallDeclarations.map { reenterings.callDeclarations.number(of: $0) })
				reenteringPlaceFields = reenterings.placeFields.list(of: hole.reenteringPlaceFields.map { reenterings.placeFields.number(of: $0) })
			}

			let hole: SeamSignature.Hole
			let labelsTold: Set<String>?
			let fieldLabels: LabelsOfFields
			/// The lists of `ReenteringTables` that hold what the hole's file lists.
			let reenteringCallDeclarations: Int
			let reenteringPlaceFields: Int
		}

		/// The labels of every field that the place carries on one way: those of the fields that the way tells of, and, of each
		/// label it tells nothing of, what the first way holds. The first way’s labels are held once for all ways: a set of its own
		/// for each way grew with the ways times the labels.
		struct LabelsOfFields {
			let labels: Set<String>
			let labelsTold: Set<String>
			let labelsOfFirstWay: Set<String>

			func contains(_ label: String) -> Bool {
				labels.contains(label) || (labelsOfFirstWay.contains(label) && !labelsTold.contains(label))
			}

			/// Whether one of `others` is among them.
			func containsAny(of others: Set<String>) -> Bool {
				!labels.isDisjoint(with: others) || (others.count < labelsOfFirstWay.count ? others : labelsOfFirstWay).contains { others.contains($0) && contains($0) }
			}
		}
	}

	/// What calls that build a filled seam again pass on, of both kinds, for the places of one seam. It lives as long as those
	/// places are worked out.
	fileprivate struct ReenteringTables {
		/// The number of the list that holds nothing, in both tables.
		static let emptyList = 0

		var callDeclarations = ReenteringTable<SeamSignature.Hole.ReenteringCallDeclaration>()
		var placeFields = ReenteringTable<SeamSignature.Hole.ReenteringPlaceField>()
	}

	/// Each declaration that calls that build a filled seam again pass on, once, by a number, and each list of them once, by a
	/// number too. In a loop of library types with fills, a thousand calls are told nearly the same hundred declarations: a
	/// list for each call, which the places they pass up merged again, grew with the calls times the declarations in memory,
	/// and with the places times that in time. So a list holds numbers in rising order, calls told the same share a list, and
	/// what a place is told is the union of numbers.
	fileprivate struct ReenteringTable<Declaration: ReenteringDeclaration> {
		/// The number of `declaration`, that of the one before it of the same identity.
		mutating func number(of declaration: Declaration) -> Int {
			let identity = declaration.identity
			if let number = numberByIdentity[identity] {
				return number
			} else {
				numberByIdentity[identity] = declarations.count
				declarations.append((declaration, identity))
				return declarations.count - 1
			}
		}

		/// The list of `numbers`, which may name a declaration more than once and in any order.
		mutating func list(of numbers: [Int]) -> Int {
			guard !numbers.isEmpty else { return ReenteringTables.emptyList }
			var numbersInOrder = [Int]()
			for number in numbers.sorted() where number != numbersInOrder.last {
				numbersInOrder.append(number)
			}
			if let list = listByNumbers[numbersInOrder] {
				return list
			} else {
				listByNumbers[numbersInOrder] = lists.count
				lists.append((numbersInOrder, Set(numbersInOrder.map { declarations[$0].declaration.label })))
				return lists.count - 1
			}
		}

		/// The numbers of what `list` holds, by label, in rising order.
		func numbersByLabel(in list: Int, work: inout Int) -> [String: [Int]] {
			work += lists[list].numbers.count
			return Dictionary(grouping: lists[list].numbers) { declarations[$0].declaration.label }
		}

		/// `list` without what has one of `labels`: `list` itself where it holds none of them.
		mutating func list(_ list: Int, leavingOut labels: PresentedPlace.LabelsOfFields, work: inout Int) -> Int {
			let (numbers, labelsOfList) = lists[list]
			guard labels.containsAny(of: labelsOfList) else { return list }
			work += numbers.count
			return self.list(of: numbers.filter { !labels.contains(declarations[$0].declaration.label) })
		}

		/// What `list` holds.
		func declarations(in list: Int, work: inout Int) -> [Declaration] {
			work += lists[list].numbers.count
			return lists[list].numbers.map { declarations[$0].declaration }
		}

		/// `list` without what `isLeftOut` names.
		mutating func list(_ list: Int, leavingOut isLeftOut: (Declaration) -> Bool, work: inout Int) -> Int {
			let numbers = lists[list].numbers
			work += numbers.count
			return self.list(of: numbers.filter { !isLeftOut(declarations[$0].declaration) })
		}

		/// The number of the list of what the list `list` holds of `labels`, made once for all places told of the same.
		mutating func list(_ list: Int, holdingOnly labels: SeamCycleReentryMemo.LabelSet, work: inout Int) -> Int {
			if let known = listByLabelSetByList[list]?[labels.number] {
				return known
			} else {
				let numbers = lists[list].numbers
				work += numbers.count
				let listOfLabels = self.list(of: numbers.filter { labels.labels.contains(declarations[$0].declaration.label) })
				listByLabelSetByList[list, default: [:]][labels.number] = listOfLabels
				return listOfLabels
			}
		}

		/// The number of the list of what `lists` hold together, made once for all places told of the same.
		mutating func union(of lists: [Int], work: inout Int) -> Int {
			let listsInOrder = Set(lists).subtracting([ReenteringTables.emptyList]).sorted()
			guard listsInOrder.count > 1 else { return listsInOrder.first ?? ReenteringTables.emptyList }
			if let known = unionByLists[listsInOrder] {
				return known
			} else {
				let numbers = listsInOrder.flatMap { self.lists[$0].numbers }
				work += numbers.count
				let union = list(of: numbers)
				unionByLists[listsInOrder] = union
				return union
			}
		}

		/// What `lists` hold, each once, in the order of where each is declared, then of what tells two apart, so no walk's
		/// order decides it. No message reads this order, since each re-sorts what it names by name; it keeps the stored list
		/// deterministic. Made once for all the places told of the same.
		mutating func inSourceOrder(_ lists: ReenteringLists, work: inout Int) -> [Declaration] {
			guard !lists.lists.isEmpty else { return [] }
			let union: Int
			if let known = unionByLists[lists.lists] {
				union = known
			} else {
				let numbers = lists.lists.flatMap { self.lists[$0].numbers }
				work += numbers.count
				union = list(of: numbers)
				unionByLists[lists.lists] = union
			}
			if let declarationsInOrder = declarationsInOrderByList[union] {
				return declarationsInOrder
			} else {
				let declarationsInOrder = self.lists[union].numbers.map { declarations[$0] }.sorted { first, second in
					if first.declaration.declaredAt != second.declaration.declaredAt {
						Dependency.DeclarationLocation.precedesInSourceOrder(first.declaration.declaredAt, second.declaration.declaredAt)
					} else {
						first.identity.lexicographicallyPrecedes(second.identity)
					}
				}.map(\.declaration)
				declarationsInOrderByList[union] = declarationsInOrder
				return declarationsInOrder
			}
		}

		private var declarations = [(declaration: Declaration, identity: [String])]()
		private var numberByIdentity = [[String]: Int]()
		private var lists: [(numbers: [Int], labels: Set<String>)] = [([], [])]
		private var listByNumbers = [[Int]: Int]()
		/// Of lists told of together, by their numbers, the list of what they hold.
		private var unionByLists = [[Int]: Int]()
		private var declarationsInOrderByList = [Int: [Declaration]]()
		/// The answers of `list(_:holdingOnly:work:)`, by the numbers of the list and of the labels.
		private var listByLabelSetByList = [Int: [Int: Int]]()
	}

	/// The lists of what the calls that present one site pass on, each once, by their numbers in `ReenteringTable`.
	fileprivate struct ReenteringLists {
		mutating func insert(_ list: Int) {
			guard list != ReenteringTables.emptyList, listsAdded.insert(list).inserted else { return }
			lists.append(list)
		}

		/// These and `list`.
		func adding(_ list: Int) -> ReenteringLists {
			var lists = self
			lists.insert(list)
			return lists
		}

		private(set) var lists = [Int]()
		private var listsAdded = Set<Int>()
	}

	/// What the calls a seam's tree makes that present one site add to the builder the seam takes for it.
	struct SiteAdditions {
		/// The declarations a fill of the site cannot read, one of each label, in the order the calls present them: the first that
		/// nothing on the way hands on (`SeamSignature.Hole.UncarriedDeclaration.isHandedOn`), or the first.
		private var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
		/// The index in `declarations` of the declaration of each label.
		private var indexByLabel = [String: Int]()
		/// The declarations a fill of the site cannot read of a label that `declarations` holds as another type, the first of each
		/// type that nothing on the way hands on, or the first, in the order the calls present them. A type that receives the label only if available is told by the types whether
		/// one of them would give it a value (`SeamSignature.Hole.bindsNothing(forOnlyIfAvailableReadOf:among:besides:)`).
		private var declarationsOfOtherTypes = [SeamSignature.Hole.UncarriedDeclaration]()
		/// The index in `declarationsOfOtherTypes` of the declaration of each property.
		private var indexOfOtherTypeByProperty = [Property: Int]()
		/// Whether each of `declarations` is bound on the path to a call that presents the site, or by a fill around it.
		private var isBoundOnPathToCall = [Bool]()
		/// The re-entering call declarations of every call that presents the site, each once: every one of a label, which the
		/// message names, beside `declarations`, which keeps the first.
		fileprivate private(set) var reenteringCallDeclarations = ReenteringLists()
		/// The re-entering place fields of every call that presents the site, each once.
		fileprivate private(set) var reenteringPlaceFields = ReenteringLists()
		/// Whether a call that presents the site is made in a `@Sendable` function, a fill's included, or takes the builder
		/// `@Sendable`.
		private(set) var isSendable = false
		/// What the scopes on the paths to the calls that present the site declare, or the fills around such a call bind, the
		/// first of each label that `declarations` holds another declaration of.
		private var otherDeclarationsBoundOnPathsToCalls = [String: SeamSignature.Hole.UncarriedDeclaration]()
		/// What the levels on the way to every call that presents the site carry besides the site's own fields, `nil` before
		/// the first call is added.
		private var fieldsHandedOn: [SeamSignature.Hole.Field]?

		/// How many declarations the site keeps, and lists it shares with the other places of a call.
		var keptCount: Int {
			declarations.count + declarationsOfOtherTypes.count + otherDeclarationsBoundOnPathsToCalls.count + reenteringCallDeclarations.lists.count + reenteringPlaceFields.lists.count
		}

		/// Adds what a call that presents the site leaves uncarried, from a call that needs the builder `@Sendable` when
		/// `isSendable`: those of `path`, which are bound on it, and `handedByCall`, both for `reason`, then
		/// `uncarriedDeclarations`, then `calledCopyDeclarations`, each where its label is not yet added. A declaration is given its
		/// reason only where it is kept, since the paths of many calls bind the same labels. Of a list that the path of an earlier call
		/// led through too, only what that one handed on can say more. `work` counts each level and each declaration read of one.
		fileprivate mutating func add(boundOnPathToCall path: NearestDeclarationsOnPath?, handedByCall: [SeamSignature.Hole.UncarriedDeclaration], withReason reason: SeamSignature.Hole.UncarriedDeclaration.Reason, uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration], calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration], isSendable: Bool, fieldsHandedOn newFieldsHandedOn: [SeamSignature.Hole.Field], work: inout Int) {
			work += handedByCall.count
			if let path {
				work += path.levels.count
				add(path, withReason: reason, work: &work)
			}
			for declaration in handedByCall {
				add(declaration, withReason: reason, isBoundOnPathToCall: true)
			}
			for declaration in uncarriedDeclarations {
				add(declaration, isBoundOnPathToCall: false, isHandedOn: declaration.isHandedOn)
			}
			for declaration in calledCopyDeclarations {
				add(declaration, isBoundOnPathToCall: true)
			}
			self.isSendable = self.isSendable || isSendable
			if let fieldsHandedOnBefore = fieldsHandedOn, !fieldsHandedOnBefore.isEmpty {
				let newProperties = Set(newFieldsHandedOn.map(\.property))
				fieldsHandedOn = fieldsHandedOnBefore.filter { newProperties.contains($0.property) }
			} else {
				fieldsHandedOn = fieldsHandedOn ?? newFieldsHandedOn
			}
		}

		private mutating func add(_ path: NearestDeclarationsOnPath, withReason reason: SeamSignature.Hole.UncarriedDeclaration.Reason, work: inout Int) {
			for (position, level) in path.levels.enumerated() {
				let wayOn = path.numberOfWayOn(from: position)
				let handedOnBefore = level.number.flatMap { handedOnByList[$0] }
				// Most calls lead through the list by the way on that an earlier one took.
				guard handedOnBefore == nil || wayOn == nil || handedOnBefore?.wayOn != wayOn else { continue }
				var stillHandedOn = HandedOnOfList(wayOn: wayOn)
				let valuesBeingMade = path.valuesBeingMade(at: position)
				let notToldBefore = handedOnBefore?.notTold ?? []
				var indices: [Int]
				if let handedOnBefore {
					// What isn't a child is handed on by every way on from its level, but by one that hands on nothing.
					if handedOnBefore.others.isEmpty {
						indices = handedOnBefore.children
					} else if level.hasDeclarationsOfOtherLevels || path.handsOnNothing(from: position) {
						indices = (handedOnBefore.children + handedOnBefore.others).sorted()
					} else {
						indices = handedOnBefore.children
						stillHandedOn.others = handedOnBefore.others
					}
					let others = valuesBeingMade.union(notToldBefore).subtracting(indices)
					if !others.isEmpty {
						indices = (indices + others).sorted()
					}
					// With nothing left that every call handed on, this one can't say more.
					guard !indices.isEmpty else { continue }
				} else {
					indices = Array(level.declarations.indices)
				}
				work += indices.count
				for index in indices {
					let nearest = level.declarations[index]
					let isHandedOn = path.isHandedOn(nearest)
					let isToldBefore = handedOnBefore != nil && !notToldBefore.contains(index)
					if valuesBeingMade.contains(index) {
						add(nearest.declaration.beingMade, withReason: reason, isBoundOnPathToCall: true, isHandedOn: isHandedOn)
						// The way says nothing of the value itself, which is as the ways before it left it.
						if !isToldBefore {
							stillHandedOn.notTold.insert(index)
						} else if handedOnBefore?.children.contains(index) == true {
							stillHandedOn.children.append(index)
						}
						continue
					}
					if isHandedOn {
						if nearest.isChild {
							stillHandedOn.children.append(index)
						} else {
							stillHandedOn.others.append(index)
						}
					}
					if !isToldBefore || !isHandedOn {
						add(nearest.declaration, withReason: reason, isBoundOnPathToCall: true, isHandedOn: isHandedOn)
					}
				}
				if let number = level.number {
					handedOnByList[number] = stillHandedOn
				}
			}
		}

		/// Of a list of a level that the paths to many calls share, the declarations that every one of them so far handed on.
		private struct HandedOnOfList {
			/// The way on from the level that was read last.
			let wayOn: Int?
			var children = [Int]()
			var others = [Int]()
			/// Those that no call told of so far, since each led through the value's own tree.
			var notTold = Set<Int>()
		}

		/// By the number of each list added (`CallPassingUpPlaces.NearestDeclarations`).
		private var handedOnByList = [Int: HandedOnOfList]()

		private mutating func add(_ newDeclaration: SeamSignature.Hole.UncarriedDeclaration, withReason reason: SeamSignature.Hole.UncarriedDeclaration.Reason? = nil, isBoundOnPathToCall: Bool, isHandedOn: Bool = false) {
			func declaration() -> SeamSignature.Hole.UncarriedDeclaration {
				if let reason {
					newDeclaration.with(reason: reason)
				} else {
					newDeclaration
				}
			}
			let property = newDeclaration.property
			let label = property.label
			if let index = indexByLabel[label] {
				if !isHandedOn, declarations[index].isHandedOn {
					// A fill can still be handed the declaration kept so far, so this one says more. One bound on the path to a call
					// is still what a mock that the call builds is passed (`presenting`).
					let declarationKeptSoFar = declarations[index]
					if self.isBoundOnPathToCall[index], !isBoundOnPathToCall, otherDeclarationsBoundOnPathsToCalls[label] == nil {
						otherDeclarationsBoundOnPathsToCalls[label] = declarationKeptSoFar
					}
					declarations[index] = declaration().handedOn(isHandedOn)
					self.isBoundOnPathToCall[index] = isBoundOnPathToCall
					if declarationKeptSoFar.property != property {
						addOfOtherType(declarationKeptSoFar.property, isHandedOn: true) { declarationKeptSoFar }
					}
				} else if declarations[index].property != property {
					addOfOtherType(property, isHandedOn: isHandedOn, declaration: declaration)
				}
				if isBoundOnPathToCall, !self.isBoundOnPathToCall[index], otherDeclarationsBoundOnPathsToCalls[label] == nil {
					otherDeclarationsBoundOnPathsToCalls[label] = declaration()
				}
			} else {
				indexByLabel[label] = declarations.count
				declarations.append(declaration().handedOn(isHandedOn))
				self.isBoundOnPathToCall.append(isBoundOnPathToCall)
			}
		}

		private mutating func addOfOtherType(_ property: Property, isHandedOn: Bool, declaration: () -> SeamSignature.Hole.UncarriedDeclaration) {
			if let index = indexOfOtherTypeByProperty[property] {
				if !isHandedOn, declarationsOfOtherTypes[index].isHandedOn {
					declarationsOfOtherTypes[index] = declaration().handedOn(isHandedOn)
				}
			} else {
				indexOfOtherTypeByProperty[property] = declarationsOfOtherTypes.count
				declarationsOfOtherTypes.append(declaration().handedOn(isHandedOn))
			}
		}

		/// The declaration of `property` that a call leads to the place beneath and that nothing on the way hands on.
		private func declarationNothingHandsOn(_ property: Property) -> SeamSignature.Hole.UncarriedDeclaration? {
			if let index = indexByLabel[property.label], declarations[index].property == property, !declarations[index].isHandedOn {
				declarations[index]
			} else if let index = indexOfOtherTypeByProperty[property], !declarationsOfOtherTypes[index].isHandedOn {
				declarationsOfOtherTypes[index]
			} else {
				nil
			}
		}

		/// What the scopes on the paths to the calls that present the site declare under `label`, or the fills around such a
		/// call bind, the first in the order the calls present them.
		private func declarationBoundOnPathToCall(_ label: String) -> SeamSignature.Hole.UncarriedDeclaration? {
			if let index = indexByLabel[label], isBoundOnPathToCall[index] {
				declarations[index]
			} else {
				otherDeclarationsBoundOnPathsToCalls[label]
			}
		}

		/// Adds the lists `reenteringCallDeclarations` and `reenteringPlaceFields` of `ReenteringTables` where not yet added.
		fileprivate mutating func add(reenteringCallDeclarations: Int, reenteringPlaceFields: Int) {
			self.reenteringCallDeclarations.insert(reenteringCallDeclarations)
			self.reenteringPlaceFields.insert(reenteringPlaceFields)
		}

		/// What the cycles of the passing-up seam's tree around the calls that present the site declare again, the first of
		/// each label, in the order the calls present them.
		private(set) var cycleReentryDeclarations = [SeamSignature.Hole.CycleReentryDeclaration]()
		private var cycleReentryLabels = Set<String>()

		/// Adds those of `newDeclarations` of labels not yet added.
		mutating func add(cycleReentryDeclarations newDeclarations: [SeamSignature.Hole.CycleReentryDeclaration]) {
			for declaration in newDeclarations where cycleReentryLabels.insert(declaration.property.label).inserted {
				cycleReentryDeclarations.append(declaration)
			}
		}

		/// The declarations added of properties none of `existing` has: those of a label that one has as another type too.
		func declarations(besides existing: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
			var isExisting = Array(repeating: false, count: declarations.count)
			var isExistingOfOtherType = Array(repeating: false, count: declarationsOfOtherTypes.count)
			for declaration in existing {
				let property = declaration.property
				if let index = indexByLabel[property.label], declarations[index].property == property {
					isExisting[index] = true
				}
				if !declarationsOfOtherTypes.isEmpty, let index = indexOfOtherTypeByProperty[property] {
					isExistingOfOtherType[index] = true
				}
			}
			let declarationsNotTold = zip(declarations, isExisting).filter { !$0.1 }.map(\.0)
			guard !declarationsOfOtherTypes.isEmpty else { return declarationsNotTold }
			GenerationWork.record(existing.count + declarationsOfOtherTypes.count, by: .comparingDeclarationsOfPresentingCalls)
			return declarationsNotTold + zip(declarationsOfOtherTypes, isExistingOfOtherType).filter { !$0.1 }.map(\.0)
		}

		/// `hole` as the calls that present its site present it: with the declarations added of labels it holds none of. A
		/// declaration its mock binds from its caller's argument (`isBoundFromCallersArgument`) whose label a call's path
		/// binds is the declaration on that path, which the mock is passed, and not the value of the caller of the type that
		/// passes the place up. `work` counts each value looked for on a call's path, and each declaration of the hole
		/// that one added takes the place of.
		func presenting(_ hole: SeamSignature.Hole, work: inout Int) -> SeamSignature.Hole {
			let fieldsHandedOn = fieldsHandedOn ?? []
			let labelsHandedOn = Set(fieldsHandedOn.map(\.property.label))
			let uncarried = declarations(besides: hole.uncarriedDeclarations).filter { !labelsHandedOn.contains($0.property.label) }
			var presented = hole.addingUncarriedDeclarations(uncarried, isSendable: isSendable)
			if !fieldsHandedOn.isEmpty {
				presented.fields += fieldsHandedOn
			}
			// Another call can lead to the place beneath a value that nothing hands on, which says more. It takes the place of the
			// same property alone: one of another type stands beside it. In a loop of library types each reads what the others
			// last told, and one that took another type’s place there would be told and left out in turn, without an end.
			for index in hole.uncarriedDeclarations.indices where hole.uncarriedDeclarations[index].isHandedOn {
				if let notHandedOn = declarationNothingHandsOn(hole.uncarriedDeclarations[index].property) {
					work += 1
					presented.uncarriedDeclarations[index] = notHandedOn
				}
			}
			for index in presented.uncarriedDeclarations.indices where presented.uncarriedDeclarations[index].isBoundFromCallersArgument {
				work += 1
				if let boundOnPath = declarationBoundOnPathToCall(presented.uncarriedDeclarations[index].property.label) {
					presented.uncarriedDeclarations[index] = boundOnPath
				}
			}
			return presented
		}
	}

	/// The value a mock's root binds for its child `property`, as its root level declares it. The mock builds every dependency
	/// it promotes to its root and binds the non-optional value it builds, even where it promotes the dependency for a
	/// receive of its optional form (`db: Db?`, which a call of another module's public mock receives only if available and
	/// builds when passed `nil`): the root level declares the non-optional form, so a fill that requires the value reads it,
	/// as the production twin's fill reads the seam's required parameter. The mocked type's own dependencies are bound as
	/// they are declared.
	static func mockRootBinding(ofChild property: Property, of mockedType: Instantiable) -> Property {
		mockRootBinding(ofChild: property, isDependencyOfMockedType: { mockedType.dependencies.contains { $0.property == property } })
	}

	/// The value a mock's root binds for its child `property`, as `mockRootBinding(ofChild:of:)` says, given whether
	/// `property` is a dependency of the mocked type.
	static func mockRootBinding(ofChild property: Property, isDependencyOfMockedType: () -> Bool) -> Property {
		guard case .optional = property.typeDescription, !isDependencyOfMockedType() else { return property }
		return property.asUnwrappedProperty
	}

	/// Whether a mock binds `property`, which a scope beneath its root receives, `onlyIfAvailable` or not, again under its label
	/// at the top of that scope, given `nearestDeclaration`, the nearest declaration of the label above the scope, which then
	/// provides no form it reads. The mock then supplies it from a parameter or override of its own,
	/// which `nearestDeclaration` makes it name apart (`user_Draft` beside `user: User`), and the scope binds that back to the
	/// label (`emitReceiverBindings`), so the scopes beneath it read the received value, never `nearestDeclaration`, as
	/// inline's do. A seam's tree binds no receive again: there Swift's lookup reads `nearestDeclaration` beneath a receive
	/// that is passed `nil`.
	static func mockBindsAgain(receiving property: Property, onlyIfAvailable: Bool, beneath nearestDeclaration: Property) -> Bool {
		if onlyIfAvailable {
			!ScopeGenerator.provides(nearestDeclaration, aFormReadBy: property)
		} else {
			!CycleParameter.forms(providedBy: nearestDeclaration).contains(property)
		}
	}
}

extension SeamSignature.Hole {
	/// The labels of the properties of `sitePath` but the last, the hole's own, without backticks, joined with `_`.
	static func pathLabels(of sitePath: [Property]) -> String {
		sitePath.dropLast().map(\.label.spelledWithoutBackticks).joined(separator: "_")
	}
}

// MARK: - Unfilled holes

extension DependencyTreeGenerator {
	/// Throws `unfilledHoles` for every hole a root's tree calls a seam with and cannot fill – no production declaration
	/// the root's module sees fulfills it, or the one that does is out of the tree's reach because the root's module does
	/// not list a module on the way to the hole, so the seam call would pass the builder up, which a root cannot – once
	/// per declaration of the hole's property per root, naming the first chain a declaration-order walk of the root's
	/// tree meets, the fills the root's module generates included. A fill that is itself a call of a seam hands that
	/// call's holes to the root too, at every depth: the walk judges them when it reaches the fill, depth first, in the
	/// order each call takes its builders, so a hole the root's own seam calls leave unfilled keeps the property and
	/// chain it was reported at before.
	/// - Parameters:
	///   - viewInstantiablesByModuleName: The declarations of the modules the root's module reads only through
	///     module info views, by module, among which a module on the way to the hole may fulfill it.
	///   - placeWays: The ways to a library's places, which its file tells one of.
	///   - isOwnFile: Whether a file is one of the module's own files, `nil` when every root is the module's own. Only
	///     a root the module generates has the calls of its fills judged: another module's root was judged by its own
	///     module, whose run fills what this run's view of it may not see.
	static func validateRootsFillEveryHole(
		roots: [Scope],
		callerModuleName: String?,
		instantiables: [TypeDescription: Instantiable],
		viewInstantiablesByModuleName: [String: [Instantiable]],
		placeWays: SeamPlaceWays,
		isReadableFile: (@Sendable (String) -> Bool)?,
		isOwnFile: (@Sendable (String) -> Bool)?,
	) throws {
		var unfilledHoles = [DependencyTreeGeneratorError.UnfilledHole]()
		var forwardedPropertyErrors = [DependencyTreeGeneratorError]()
		var fillersJudged = Set<HoleDeclaration>()
		// Read once for each library that a root leaves a place of unfilled, however many.
		var waysByLibrary = [TypeDescription: SeamPlaceWays.LibraryWays]()
		for root in roots {
			let judgesCallsOfFills = isOwnFile.map { isOwnFile in root.instantiable.sourceFilePath.map(isOwnFile) == true } ?? true
			var reportedDeclarations = Set<HoleDeclaration>()
			var visitedScopes = Set<ObjectIdentifier>()
			// The root's first dependency of each property, which names the dependency through which the tree reaches each of
			// the root's children: one pass over the root's dependencies, where a search per child grew with their square.
			var rootDependencyByProperty = [Property: Dependency]()
			for dependency in root.instantiable.dependencies where rootDependencyByProperty[dependency.property] == nil {
				rootDependencyByProperty[dependency.property] = dependency
			}
			// Each scope to visit with the chain of types to it and the root's dependency through which the tree reaches it.
			var scopesToVisit: [(scope: Scope, chain: [TypeDescription], rootDependency: Dependency?)] = [(root, [root.instantiable.concreteInstantiable], nil)]
			while let (scope, chain, rootDependency) = scopesToVisit.popLast() {
				guard visitedScopes.insert(ObjectIdentifier(scope)).inserted else { continue }
				var childrenToVisit = [(scope: Scope, chain: [TypeDescription], rootDependency: Dependency?)]()
				/// Judges each hole `call` takes, reached along `callChain` through `callRootDependency`: a fill's scope is
				/// visited after the call's, and a hole passed up is reported.
				func judgeHoles(of call: Scope, callChain: [TypeDescription], callRootDependency: Dependency?) {
					for holeArgument in call.holeArguments {
						let hole = holeArgument.hole
						// The first property on the way is the called seam's, which `callChain` ends with.
						let holeChain = callChain + (hole.passedUpRoute + hole.declaredSitePath).dropFirst().compactMap(\.declaringType)
						switch holeArgument {
						case let .fill(_, fulfillingScope):
							childrenToVisit.append((fulfillingScope, holeChain + [fulfillingScope.instantiable.concreteInstantiable], callRootDependency))
							if let owner = instantiables[hole.ownerType], owner.isFulfillerToldApart,
							   fillersJudged.insert(HoleDeclaration(owner: hole.ownerType, property: hole.property, fulfillerOfLibrary: nil)).inserted,
							   let dependency = owner.dependencies.first(where: { $0.property == hole.property }),
							   let error = forwardedPropertyError(for: dependency, instantiable: fulfillingScope.instantiable, parent: owner)
							{
								forwardedPropertyErrors.append(error)
							}
						case .passUp:
							guard !hole.builtType.isOptional else { continue }
							let fulfillerOfLibrary = fulfiller(of: hole, passedUpBy: call.instantiable, in: instantiables)
							guard reportedDeclarations.insert(HoleDeclaration(owner: hole.ownerType, property: hole.property, fulfillerOfLibrary: fulfillerOfLibrary?.type)).inserted else { continue }
							// The tree reaches only what the root's module lists, so a module on the way to the hole that it does not
							// list stops the walk before it meets the hole's type, and a declaration of that type gets no scope.
							let unlistedModuleNames = hole.typesToOwner
								.filter { instantiables[$0.type]?.moduleName != $0.moduleName }
								.compactMap(\.moduleName)
								.uniqued()
							// The library's file names the place by one way, so the shortest is read from the types.
							let library = call.instantiable.concreteInstantiable
							let ways = waysByLibrary[library] ?? placeWays.ways(from: library)
							waysByLibrary[library] = ways
							let shortestWay = ways.shortestWay(to: hole)
							unfilledHoles.append(DependencyTreeGeneratorError.UnfilledHole(
								hole: hole,
								// The seam that declares the place takes it under its own root enum's builder for the place's hole type and
								// family, which the called seam's signature carries; the label the called seam takes it under can be one it
								// named apart from its other places, which no other initializer takes.
								builderLabel: call.calledBuilders?.enumsByKey[SeamSignature.ScopeEnum.rootKey(of: hole)]?.builderLabel ?? hole.builderLabel,
								rootType: root.instantiable.concreteInstantiable,
								chain: shortestWay.map { callChain + $0.types } ?? holeChain,
								isOnlyWay: shortestWay?.isOnlyWay ?? true,
								location: callRootDependency?.declarationLocation,
								noteLocation: hole.declarationLocation.flatMap { location in isReadableFile.map { $0(location.filePath) } ?? true ? location : nil },
								callerModuleName: callerModuleName,
								unlistedModuleNames: unlistedModuleNames,
								unreachedFulfillingType: unlistedModuleNames.isEmpty ? nil : fulfillingType(of: hole, seenThroughListing: unlistedModuleNames, in: instantiables, viewInstantiablesByModuleName: viewInstantiablesByModuleName),
								fulfillerOfLibrary: fulfillerOfLibrary,
								fulfilledByMockOnlyDeclaration: instantiables[hole.instantiatedType]?.mockOnly == true,
								isBesideTypeOfTheName: productionInstantiable(fulfilling: hole.instantiatedType, in: instantiables).map { onlySharesName($0, ofProtocolAt: hole) } ?? false,
							))
						}
					}
				}
				// A scope this walk visits that is a seam call is a fill, since a call reached as a child is judged, never
				// visited: the fill's call takes holes of its own, which the root fills or reports.
				if judgesCallsOfFills, scope.seamCall != nil {
					judgeHoles(of: scope, callChain: chain, callRootDependency: rootDependency)
				}
				for case let .instantiated(property, childScope, _) in scope.propertiesToGenerate {
					let childRootDependency = rootDependency ?? rootDependencyByProperty[property]
					let childChain = chain + [childScope.instantiable.concreteInstantiable]
					judgeHoles(of: childScope, callChain: childChain, callRootDependency: childRootDependency)
					if childScope.seamCall == nil {
						childrenToVisit.append((childScope, childChain, childRootDependency))
					}
				}
				scopesToVisit.append(contentsOf: childrenToVisit.reversed())
			}
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: forwardedPropertyErrors) {
			throw error
		}
		if !unfilledHoles.isEmpty {
			throw DependencyTreeGeneratorError.unfilledHoles(unfilledHoles)
		}
	}

	/// The type that fulfills `hole` once the root's module lists `unlistedModuleNames`: one among the declarations it
	/// reads, or else one of those modules declares, the first in chain order. A module on the way to a hole can declare a
	/// fulfilling type its own run did not use: it need not list a module beneath the seam it calls, so its walk stops
	/// before the hole, which it passes up. `nil` when none does, and listing those modules alone leaves the builder unfilled.
	private static func fulfillingType(
		of hole: SeamSignature.Hole,
		seenThroughListing unlistedModuleNames: [String],
		in instantiables: [TypeDescription: Instantiable],
		viewInstantiablesByModuleName: [String: [Instantiable]],
	) -> TypeDescription? {
		fulfillingInstantiable(of: hole, in: instantiables)?.concreteInstantiable
			?? unlistedModuleNames.lazy
			.compactMap { viewInstantiablesByModuleName[$0]?.first { !$0.mockOnly && $0.instantiableTypes.contains(hole.instantiatedType) && !onlySharesName($0, ofProtocolAt: hole) } }
			.first?.concreteInstantiable
	}

	/// The type of `library`’s own module that fulfills `hole`, where this run tells the types several modules fulfill the name
	/// with apart (`Instantiable.fulfillersToldApart`). The library passes the hole up all the same only where its module does
	/// not list a module on the way to it, and no caller can fill it with that type.
	private static func fulfiller(of hole: SeamSignature.Hole, passedUpBy library: Instantiable, in instantiables: [TypeDescription: Instantiable]) -> DependencyTreeGeneratorError.UnfilledHole.FulfillerOfLibrary? {
		guard let moduleName = library.moduleName,
		      let type = hole.instantiatedType.withoutAny.qualified(byModuleNamed: moduleName).flatMap({ instantiables[$0] })?.concreteInstantiable
		else { return nil }
		return DependencyTreeGeneratorError.UnfilledHole.FulfillerOfLibrary(
			type: type,
			library: library.concreteInstantiable,
			moduleName: moduleName,
			moduleNamesOnTheWay: hole.typesToOwner.compactMap(\.moduleName).filter { $0 != moduleName }.uniqued(),
		)
	}

	/// The declaration of a hole's property, by which a hole is reported once however many sites it has, and once for each
	/// library that has a type of its own for it.
	private struct HoleDeclaration: Hashable {
		let owner: TypeDescription
		let property: Property
		let fulfillerOfLibrary: TypeDescription?
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// A hole whose builder a root's tree cannot fill: no production declaration the root's module sees fulfills it, or the
	/// one that does is out of the tree's reach.
	struct UnfilledHole {
		let hole: SeamSignature.Hole
		/// The label the generated initializer of the seam that declares the place takes its builder under.
		let builderLabel: String
		let rootType: TypeDescription
		/// The types from the root to the hole's owner, by the shortest way through the library.
		let chain: [TypeDescription]
		/// Whether no other way through the library leads to the hole's owner.
		let isOnlyWay: Bool
		/// The root's dependency through which its tree reaches the seam.
		let location: Dependency.DeclarationLocation?
		/// The hole's declaration, where its file can be read.
		let noteLocation: Dependency.DeclarationLocation?
		let callerModuleName: String?
		/// The modules that declare a type on the way from the seam the tree calls to the hole's owner, which the root's
		/// module does not read the declarations of, in chain order, each once. Each is a fact of the hole, so no order among
		/// modules decides which one the error names.
		let unlistedModuleNames: [String]
		/// The type that fulfills the hole among the declarations the root's module reads or the modules of
		/// `unlistedModuleNames` declare, when `unlistedModuleNames` is why the tree never reached it, so listing them is
		/// the whole fix.
		let unreachedFulfillingType: TypeDescription?
		/// The type of the called library's own module that fulfills the hole, where another module fills the same place too.
		let fulfillerOfLibrary: FulfillerOfLibrary?
		let fulfilledByMockOnlyDeclaration: Bool
		/// Whether the root's module sees an `@Instantiable` type that only shares the name of the hole's protocol
		/// (`fulfillingInstantiable(of:in:)`).
		let isBesideTypeOfTheName: Bool

		/// Whether listing `unlistedModuleNames` is the whole fix.
		var isFilledByListingModules: Bool {
			fulfillerOfLibrary == nil && unreachedFulfillingType != nil
		}

		/// A type that fulfills a place of the library type that passes the place up.
		struct FulfillerOfLibrary {
			let type: TypeDescription
			let library: TypeDescription
			/// The module that declares both.
			let moduleName: String
			/// The other modules that declare a type on the way to the place, in chain order.
			let moduleNamesOnTheWay: [String]
		}

		var sourceDiagnostics: [SourceDiagnostic] {
			let typeName = "`\(hole.instantiatedType.asSource)`"
			let seamName = "`\(hole.scopeSeamType.asSource)`"
			let callerModule = callerModuleName.map { "module `\($0)`" } ?? "this module"
			let reference = "\(typeName), which @\(Dependency.Source.instantiatedRawValue) property `\(hole.property.asSource)` instantiates in chain: \(chain.map(\.asSource).joined(separator: " -> "))\(isOnlyWay ? "" : ", and other ways to the same place")"
			let seamModule = if let seamModuleName = hole.scopeSeamModule.moduleName, seamModuleName != callerModuleName {
				"in module `\(seamModuleName)`, which cannot see one either"
			} else {
				"in \(callerModule)"
			}
			let unlistedModules = unlistedModuleNames.map { "`\($0)`" }.joinedAsList(conjunction: "or")
			let listRemedy = (unlistedModuleNames.count > 1 ? "for each, " : "") + DependencyTreeGenerator.DependencyTreeGeneratorError.listModuleRemedy
			let listUnlistedModules = unlistedModuleNames.isEmpty ? "" : " A module that declares a root lists every module beneath it, and \(callerModule) does not list \(unlistedModules): \(listRemedy) Listing \(unlistedModuleNames.count > 1 ? "them" : "it") lets SafeDI follow the chain, but \(typeName) still needs a declaration that fulfills it."
			let takenBuilder = hole.enumPlace.map { "`\(builderLabel)`, whose member `\($0.caseName)` builds `\(hole.property.label)`" } ?? "`\(builderLabel)`, which builds `\(hole.property.label)`"
			let fill = "\(seamName) generates its dependency tree \(seamModule), so the initializer SafeDI generated for it takes \(takenBuilder), and the root `\(rootType.asSource)` must fill it.\(listUnlistedModules)"
			let message = if let fulfillerOfLibrary {
				"`\(fulfillerOfLibrary.type.asSource)` fulfills \(reference), but the initializer SafeDI generated for `\(fulfillerOfLibrary.library.asSource)` does not build it, because module `\(fulfillerOfLibrary.moduleName)` does not list every module on that chain. List \(fulfillerOfLibrary.moduleNamesOnTheWay.map { "`\($0)`" }.joinedAsList(conjunction: "and")) both in module `\(fulfillerOfLibrary.moduleName)` and in \(callerModule): \(fulfillerOfLibrary.moduleNamesOnTheWay.count > 1 ? "for each, " : "")\(DependencyTreeGenerator.DependencyTreeGeneratorError.listModuleRemedy)"
			} else if let unreachedFulfillingType {
				"`\(unreachedFulfillingType.asSource)` fulfills \(reference), but SafeDI cannot follow that chain, because \(callerModule) does not list \(unlistedModules). A module that declares a root lists every module beneath it: \(listRemedy)"
			} else if fulfilledByMockOnlyDeclaration {
				"No production @\(InstantiableVisitor.macroName) declaration that \(callerModule) can see fulfills \(reference). \(fill) A `mockOnly: true` declaration fulfills it, but is used only to generate mocks. Add a production @\(InstantiableVisitor.macroName) declaration that fulfills \(typeName)."
			} else if isBesideTypeOfTheName {
				"No @\(InstantiableVisitor.macroName) type or extension that \(callerModule) can see fulfills \(reference). \(fill) The @\(InstantiableVisitor.macroName) type \(typeName) that \(callerModule) can see only shares the protocol’s name. Rename that type, and list the protocol \(typeName) in the `fulfillingAdditionalTypes` of an @\(InstantiableVisitor.macroName) type that conforms to it."
			} else {
				"No @\(InstantiableVisitor.macroName) type or extension that \(callerModule) can see fulfills \(reference). \(fill) Decorate \(typeName), or an extension of it, with @\(InstantiableVisitor.macroName); list \(typeName) in the `fulfillingAdditionalTypes` of an @\(InstantiableVisitor.macroName) type that conforms to it; \(DependencyTreeGenerator.DependencyTreeGeneratorError.fulfillingDeclarationInAnotherModuleRemedy)"
			}
			return [SourceDiagnostic(severity: .error, location: location, message: message)]
				+ (noteLocation.map { [SourceDiagnostic(severity: .note, location: $0, message: "`\(hole.ownerType.asSource)` instantiates `\(hole.property.asSource)` here.")] } ?? [])
		}
	}
}

// MARK: - What a fill cannot do

extension DependencyTreeGenerator {
	/// What a root's fills are judged from: the findings its world answers.
	enum FillFindingsSource {
		case facts(FillFindingsFromFacts.Recorded)
	}

	/// Reports the findings of `sources`' fills, in their order, merged as one walk of them all would merge them, as
	/// `validateFills(inTreesRootedAt:callerModule:compilesGeneratedMocks:)` does.
	static func validateFills(
		of sources: [FillFindingsSource],
		callerModule: ModuleIdentity,
		compilesGeneratedMocks: Bool = true,
	) throws {
		let findings = fillFindings(of: sources, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks)
		if !findings.isEmpty {
			throw DependencyTreeGeneratorError.fillFindings(findings)
		}
	}

	/// The findings of the fills of `sources`, in their order, each root's as its world answers them (`FillFindingsMerge`
	/// merges a finding recorded again as it merged it the first time), without advice that would leave another one standing: a
	/// mock that calls another module's public mock is told what a production root is.
	static func fillFindings(
		of sources: [FillFindingsSource],
		callerModule _: ModuleIdentity,
		compilesGeneratedMocks _: Bool,
	) -> [DependencyTreeGeneratorError.FillFinding] {
		var merge = FillFindingsMerge()
		// A seam's two forms of a label are one finding however many of its fills read the label (`SeamTreeReceives`): each fill
		// records it with no receivers, which the merge joins into one, completed once every root is read.
		var seamTreeReceives = SeamTreeReceives()
		for case let .facts(recorded) in sources {
			for finding in recorded.findings {
				merge.record(finding)
			}
			seamTreeReceives.add(recorded.seamTreeReceives)
		}
		return DependencyTreeGeneratorError.FillFinding.namingLastDeclarationBeforePlaces(DependencyTreeGeneratorError.FillFinding.leavingOutUselessAdvice(merge.findings(completedBy: seamTreeReceives)))
	}

	/// The findings of every fill judged, each once, by kind and location, as `validateFills` reports them: what the tree's
	/// check and a root's world (`FillFindingsFromFacts`) both hand their judgements to.
	struct FillFindingsMerge {
		// The groups of each key, in the order the keys, then the groups are first met: the findings whose diagnostics, printed
		// with no place named, are the same, under the key and those diagnostics. A group's findings are merged once all are
		// recorded, since merging each into those before it reads the places of all of them again.
		private var keys = [String]()
		private var groupsByKey = [String: [[String]]]()
		private var findingsByGroup = [[String]: [DependencyTreeGeneratorError.FillFinding]]()
		// Of the findings of a cycle a fill closes on the seam's path, one per case, closer, declaration closed on and depth beneath
		// it (`FillFinding.closer`): the one whose route to the place comes first in source order, by where the declarations
		// along it are, never by a name. The places of a case that reach the declaration at one depth differ only in the route
		// the message names, and one fix clears them all; a place that reaches it at another depth keeps a finding of its own,
		// whose remedy can differ. Kept apart until every fill is judged, so the route kept never follows the order they come in.
		private var leastFindingByCloser = TableByKey<DependencyTreeGeneratorError.FillFinding.Closer, DependencyTreeGeneratorError.FillFinding>()
		/// The places of every finding of a closer, the ones not reported among them.
		private var filledPlacesByCloser = TableByKey<DependencyTreeGeneratorError.FillFinding.Closer, [DependencyTreeGeneratorError.FillFinding.FilledPlace]>()

		mutating func record(_ finding: DependencyTreeGeneratorError.FillFinding) {
			if let closer = finding.closer {
				let filledPlaces = finding.filledPlaces
				GenerationWork.record(filledPlaces.count, by: .findingPlacesLeftNil)
				filledPlacesByCloser[closer, default: []].append(contentsOf: filledPlaces)
				if leastFindingByCloser[closer]?.precedesInSourceOrder(finding) != true {
					leastFindingByCloser.setValue(finding, for: closer)
				}
			} else {
				recordMerging(finding)
			}
		}

		private mutating func recordMerging(_ finding: DependencyTreeGeneratorError.FillFinding) {
			// Printed once: the key and the group both read what the finding prints.
			let diagnostics = finding.withoutPlaces.sourceDiagnostics
			let key = finding.key(printing: diagnostics)
			let group = [key] + diagnostics.map(\.formatted)
			if groupsByKey[key] == nil {
				keys.append(key)
			}
			if findingsByGroup[group] == nil {
				groupsByKey[key, default: []].append(group)
			}
			findingsByGroup[group, default: []].append(finding)
		}

		/// Every finding recorded, a seam's two forms of a label completed by `seamTreeReceives`.
		consuming func findings(completedBy seamTreeReceives: SeamTreeReceives) -> [DependencyTreeGeneratorError.FillFinding] {
			for finding in DependencyTreeGeneratorError.FillFinding.inSourceOrder(leastFindingByCloser.values) {
				var finding = finding
				finding.filledPlacesOfFindingsStoodFor = finding.closer.flatMap { filledPlacesByCloser[$0] }
				recordMerging(finding)
			}
			// Every finding of a key that differs from the others in more than the places it names: each is a fact of its own, with
			// a remedy of its own, so none is picked.
			return keys.flatMap { groupsByKey[$0] ?? [] }.compactMap { findingsByGroup[$0].flatMap(DependencyTreeGeneratorError.FillFinding.merging) }.map(seamTreeReceives.completing)
		}
	}

	struct CaseJudgementEntry {
		let hole: SeamSignature.Hole
		let fill: JudgedFill
		/// The declarations that the copies of the fill's place, which the calls inside the call's fills take, do not carry,
		/// by label.
		let declarationsCalledCopiesLeaveOut: [String: [SeamSignature.Hole.UncarriedDeclaration]]
	}

	/// What the judge of a call's fills reads of one fill beside the place it fills: what the fill binds and what its tree
	/// reads. Made of the fill's generator (`init(_:)`), so that the judge itself reads no generator and a root's world can
	/// hand it the same (`FillFindingsFromFacts`).
	struct JudgedFill {
		/// The type that the fill builds, and where it is declared.
		let filledType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		/// Whether the fill's code is generated: the fill of its case's first place (`ScopeGenerator.fillEmitsCode`).
		let emitsCode: Bool
		/// The fields the fill takes (`ScopeGenerator.fillFields`).
		let fields: [SeamSignature.Hole.Field]
		/// The fields the fill binds from its struct (`ScopeGenerator.fillBoundFields`).
		let boundFields: [SeamSignature.Hole.Field]
		/// The seams whose deferred parameter's memo some route hands the fill, by label (`ScopeGenerator.fillMemoOriginsByLabel`).
		let memoOriginsByLabel: [String: [SeamSignature.Hole.Field.SeamParameterOrigin]]
		/// The routes that hand the fill a plain memo of a label whose `Sendable` wrapper its tree reads
		/// (`ScopeGenerator.fillPlainMemoRoutesOfSendableWrapperReads`).
		let plainMemoRoutesOfSendableWrapperReads: [String: [ScopeGenerator.FillDispatcher.PlainMemoRoute]]
		/// Whether the fill binds a memo that serves a read of a wrapper (`ScopeGenerator.fillBoundMemo(servingWrapperRead:)`).
		let bindsMemoServingWrapperRead: (Property) -> Bool
		/// The reads of the fill's tree, or `nil` where the fill builds nothing.
		let reads: () -> FillTreeReads?

		init(
			filledType: TypeDescription,
			declarationLocation: Dependency.DeclarationLocation?,
			emitsCode: Bool,
			fields: [SeamSignature.Hole.Field],
			boundFields: [SeamSignature.Hole.Field],
			memoOriginsByLabel: [String: [SeamSignature.Hole.Field.SeamParameterOrigin]],
			plainMemoRoutesOfSendableWrapperReads: [String: [ScopeGenerator.FillDispatcher.PlainMemoRoute]],
			bindsMemoServingWrapperRead: @escaping (Property) -> Bool,
			reads: @escaping () -> FillTreeReads?,
		) {
			self.filledType = filledType
			self.declarationLocation = declarationLocation
			self.emitsCode = emitsCode
			self.fields = fields
			self.boundFields = boundFields
			self.memoOriginsByLabel = memoOriginsByLabel
			self.plainMemoRoutesOfSendableWrapperReads = plainMemoRoutesOfSendableWrapperReads
			self.bindsMemoServingWrapperRead = bindsMemoServingWrapperRead
			self.reads = reads
		}
	}

	/// What the judge of a call's fills reads of the call: the builders it calls, and what the fill of each of its places
	/// receives. Made of the call's generator (`init(_:)`), as `JudgedFill` is of a fill's.
	struct JudgedCall {
		/// The builders the call's seam or public mock takes, with their place graph (`ScopeGenerator.calledBuilders`).
		let calledBuilders: CalledBuilders?
		let isPublicMockCall: Bool
		/// The labels the tree of the fill that judges the place at a site receives (`ScopeGenerator.fill(judgingPlaceAt:)`),
		/// or `nil` where no fill of the call judges the place.
		let labelsReceivedByFillJudgingPlace: (SeamSignature.Hole.Site) -> Set<String>?

		init(calledBuilders: CalledBuilders?, isPublicMockCall: Bool, labelsReceivedByFillJudgingPlace: @escaping (SeamSignature.Hole.Site) -> Set<String>?) {
			self.calledBuilders = calledBuilders
			self.isPublicMockCall = isPublicMockCall
			self.labelsReceivedByFillJudgingPlace = labelsReceivedByFillJudgingPlace
		}
	}

	/// The places of each case of one call, judged per label by place (`placeCaseJudgement(of:call:callerModule:compilesGeneratedMocks:onlyFirstOfEachCase:seamTreeReceives:)`).
	static func caseJudgement(of entries: [CaseJudgementEntry], call: JudgedCall, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, onlyFirstOfEachCase: Bool, seamTreeReceives: inout SeamTreeReceives) -> [DependencyTreeGeneratorError.FillFinding] {
		placeCaseJudgement(of: entries, call: call, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, onlyFirstOfEachCase: onlyFirstOfEachCase, seamTreeReceives: &seamTreeReceives)
	}

	/// EXPERIMENT: the places of each case of one call judged once per distinct answer, each answer by the place whose
	/// path sorts first in source order, against the tree of the case's emitted fill. With `onlyFirstOfEachCase` a case's
	/// labels are judged in source order until one has a finding, which says that the case's fill is an error, and why: the
	/// places of a case are filled by one function, so a finding of any label says it of the whole case. A finding that stands at
	/// a library type's declaration (`FillFinding.standsInFill`) is that reason only where the fill has no other.
	private static func placeCaseJudgement(of entries: [CaseJudgementEntry], call: JudgedCall, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, onlyFirstOfEachCase: Bool, seamTreeReceives: inout SeamTreeReceives) -> [DependencyTreeGeneratorError.FillFinding] {
		var groupKeys = [String]()
		var groups = [String: [CaseJudgementEntry]]()
		for (index, entry) in entries.enumerated() {
			let key = entry.hole.enumPlace != nil ? ScopeGenerator.fillCaseKey(of: entry.hole) : "#\(index)"
			if groups[key] == nil {
				groupKeys.append(key)
			}
			groups[key, default: []].append(entry)
		}
		var findings = [DependencyTreeGeneratorError.FillFinding]()
		var levelsHandingInsideFunction = SeamLevelsHandingInsideFunction(calledBuilders: call.calledBuilders)
		for key in groupKeys {
			guard let group = groups[key] else { continue }
			// Only places of one case that are judged alike share a judgement, so a place alone is judged without comparing its labels.
			let isPlaceAlone = group.count == 1
			// Each label on its own: one representative per (label, what the place and its fill hold of that label, and the
			// tree's reads of it), the place whose path sorts first in source order. A closer is judged at every place, as the
			// graph's depths will judge it per route.
			var representatives = [LabelJudgementKey: (entry: CaseJudgementEntry, values: SeamSignature.Hole.ValuesByLabel, tree: FillTreeReads, reads: [FillTreeReads.Read])]()
			var keys = [LabelJudgementKey]()
			var labelsOfPlaceAlone = [(entry: CaseJudgementEntry, values: SeamSignature.Hole.ValuesByLabel, tree: FillTreeReads, reads: [FillTreeReads.Read])]()
			// The receives of each label a tree reads, compared once per tree: places whose fills share a tree compare a number.
			var numberByReceives = [[LabelJudgementKey.Receive]: Int]()
			var numbersByTree = [Int: [Int]]()
			for entry in group {
				if let declaration = entry.hole.declarationLeavingNil {
					findings.append(.init(hole: entry.hole, kind: .leftNilOnCycleReentry(filledType: entry.fill.filledType, declarationLocation: entry.fill.declarationLocation, declaration: declaration, seamModule: entry.hole.scopeSeamModule)))
				}
				guard let reads = entry.fill.reads() else { continue }
				// Listed once for the place: a fill reads as many labels as its place can hold, so a search through the place's lists
				// for each label would grow with the values read times those held.
				let values = reads.reads.isEmpty ? SeamSignature.Hole.ValuesByLabel() : entry.hole.valuesByLabel(fieldsBoundByFill: entry.fill.boundFields)
				let receivesNumbers: [Int]
				if isPlaceAlone {
					GenerationWork.record(reads.reads.count, by: .readingFillTrees)
					receivesNumbers = []
					labelsOfPlaceAlone = reads.receivesOfLabels.map { (entry, values, reads, $0.reads) }
				} else if let numbers = numbersByTree[reads.number] {
					receivesNumbers = numbers
				} else {
					GenerationWork.record(reads.reads.count, by: .readingFillTrees)
					receivesNumbers = reads.receivesOfLabels.map { labelReceives in
						let receives = LabelJudgementKey.receives(of: labelReceives.reads)
						let number = numberByReceives[receives] ?? numberByReceives.count
						numberByReceives[receives] = number
						return number
					}
					numbersByTree[reads.number] = receivesNumbers
				}
				GenerationWork.record(reads.receivesOfLabels.count, by: .readingFillTrees)
				findings += findingsOfFill(of: entry.hole, holding: values, fill: entry.fill, tree: reads, reads: reads.closers, call: call, declarationsCalledCopiesLeaveOut: entry.declarationsCalledCopiesLeaveOut, requirement: AccessLevel.required(toConstructFrom: callerModule, declaredIn: entry.hole.scopeSeamModule, isOwnFile: false), callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, seamTreeReceives: &seamTreeReceives, levelsHandingInsideFunction: &levelsHandingInsideFunction)
				for (labelReceives, receivesNumber) in zip(reads.receivesOfLabels, receivesNumbers) {
					let key = LabelJudgementKey(of: entry, values: values[labelReceives.label], label: labelReceives.label, receivesNumber: receivesNumber)
					if let known = representatives[key] {
						if entry.hole.declarationLocations.lexicographicallyPrecedes(known.entry.hole.declarationLocations, by: Dependency.DeclarationLocation.precedesInSourceOrder) {
							representatives[key] = (entry, values, reads, labelReceives.reads)
						}
					} else {
						keys.append(key)
						representatives[key] = (entry, values, reads, labelReceives.reads)
					}
				}
			}
			let judgedLabels = (labelsOfPlaceAlone + keys.compactMap { representatives[$0] })
			guard onlyFirstOfEachCase else {
				for (entry, values, tree, reads) in judgedLabels {
					findings += findingsOfFill(of: entry.hole, holding: values, fill: entry.fill, tree: tree, reads: reads, call: call, declarationsCalledCopiesLeaveOut: entry.declarationsCalledCopiesLeaveOut, requirement: AccessLevel.required(toConstructFrom: callerModule, declaredIn: entry.hole.scopeSeamModule, isOwnFile: false), callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, seamTreeReceives: &seamTreeReceives, levelsHandingInsideFunction: &levelsHandingInsideFunction)
				}
				continue
			}
			var firstSpanWithFinding: FillTreeReads.SourceSpan?
			// The first finding of each label that stands at a library type's declaration, wherever in the fill its label is
			// received, with what this case's fill receives. They are the reasons only where none stands in the fill.
			var findingsAtLibraryType = [DependencyTreeGeneratorError.FillFinding]()
			var receivesOfCase = SeamTreeReceives()
			// Labels that start together stay in the order in which the types that receive them declare them, whatever their names.
			let labelsInSourceOrder = judgedLabels
				.map { (entry: $0.entry, values: $0.values, tree: $0.tree, reads: $0.reads, span: FillTreeReads.SourceSpan(of: $0.reads)) }
				.enumerated()
				.sorted { $0.element.span.starts(before: $1.element.span) || !$1.element.span.starts(before: $0.element.span) && $0.offset < $1.offset }
				.map(\.element)
			for (entry, values, tree, reads, span) in labelsInSourceOrder {
				// A finding in the fill stands where a type receives its label, so none of the labels left stands before the one found.
				if let firstSpanWithFinding, firstSpanWithFinding.ends(before: span) {
					break
				}
				let findingsOfLabel = findingsOfFill(of: entry.hole, holding: values, fill: entry.fill, tree: tree, reads: reads, call: call, declarationsCalledCopiesLeaveOut: entry.declarationsCalledCopiesLeaveOut, requirement: AccessLevel.required(toConstructFrom: callerModule, declaredIn: entry.hole.scopeSeamModule, isOwnFile: false), callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, seamTreeReceives: &receivesOfCase, levelsHandingInsideFunction: &levelsHandingInsideFunction)
				let findingsInFill = findingsOfLabel.filter(\.standsInFill)
				if !findingsInFill.isEmpty {
					findings += findingsInFill
					firstSpanWithFinding = firstSpanWithFinding ?? span
				} else if let findingAtLibraryType = findingsOfLabel.first {
					findingsAtLibraryType.append(findingAtLibraryType)
				}
			}
			if firstSpanWithFinding == nil {
				findings += findingsAtLibraryType.map(receivesOfCase.completing)
			}
		}
		return findings
	}

	/// EXPERIMENT: what a place's judgement of one label reads, compared for meaning: the place's facts of the label, what
	/// its fill binds of it, and the tree's reads of it. Two places of one case with equal keys are judged alike but for the
	/// place a finding names, so one judgement serves both. Each fact is kept whole, its locations included, since a finding
	/// names them.
	private struct LabelJudgementKey: Hashable {
		struct CycleReentryDeclaration: Hashable {
			let property: Property
			let declaringType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			let parameterTakingType: TypeDescription?
			let closedOnProperty: Property
			let closedOnBuiltType: TypeDescription
			let closedOnDeclaringType: TypeDescription
			let reenteringType: TypeDescription
		}

		struct DeclarationHiddenByField: Hashable {
			let property: Property
			let declaringType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			let calledSeam: TypeDescription
			let receivingSeam: TypeDescription
		}

		struct Receive: Hashable {
			let property: Property
			let readerType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			let onlyIfAvailable: Bool
			let passingCall: DependencyTreeGeneratorError.FillFinding.PassingCall?
		}

		/// What `reads`, one label's receives of a tree, hold, compared for meaning.
		static func receives(of reads: [FillTreeReads.Read]) -> [Receive] {
			reads.compactMap { read in
				guard case let .receive(receive) = read else { return nil }
				return Receive(property: receive.property, readerType: receive.readerType, declarationLocation: receive.declarationLocation, onlyIfAvailable: receive.onlyIfAvailable, passingCall: receive.passingCall)
			}
		}

		init(of entry: CaseJudgementEntry, values: SeamSignature.Hole.ValuesOfLabel, label: String, receivesNumber: Int) {
			self.label = label
			fields = values.fields
			uncarriedDeclarations = values.uncarriedDeclarations
			cycleReentryDeclarations = values.declarationsReboundByCycles.map {
				CycleReentryDeclaration(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation, parameterTakingType: $0.parameterTakingType, closedOnProperty: $0.closedOnProperty, closedOnBuiltType: $0.closedOnBuiltType, closedOnDeclaringType: $0.closedOnDeclaringType, reenteringType: $0.reenteringType)
			}
			reenteringCallDeclarations = values.reenteringCallDeclarations
			reenteringPlaceFields = values.reenteringPlaceFields
			declarationsHiddenByFields = values.declarationsHiddenByFields.map {
				DeclarationHiddenByField(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation, calledSeam: $0.calledSeam, receivingSeam: $0.receivingSeam)
			}
			calledCopyDeclarations = entry.declarationsCalledCopiesLeaveOut[label]
			// What the place's own fill binds in the field's place, which its generator, not the hole, says.
			memoOrigins = entry.fill.memoOriginsByLabel[label]
			boundFields = values.fieldsBoundByFill
			self.receivesNumber = receivesNumber
		}

		let label: String
		let fields: [SeamSignature.Hole.Field]
		let uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
		let cycleReentryDeclarations: [CycleReentryDeclaration]
		let reenteringCallDeclarations: [SeamSignature.Hole.ReenteringCallDeclaration]
		let reenteringPlaceFields: [SeamSignature.Hole.ReenteringPlaceField]
		let declarationsHiddenByFields: [DeclarationHiddenByField]
		let calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration]?
		let memoOrigins: [SeamSignature.Hole.Field.SeamParameterOrigin]?
		let boundFields: [SeamSignature.Hole.Field]
		/// The number of the label's receives among those of the case's trees (`receives(of:)`), one for all that are equal.
		let receivesNumber: Int
	}

	/// What the findings of a case nested by type read of the fill that generates its code: whether its tree reads a label,
	/// as a receive it resolves outside the fill or a field a site in it carries, and the first place its tree builds or a
	/// call in it passes up (`firstPlaceBuilt(inFill:)`).
	struct EmittingFill {
		let readsLabel: (String) -> Bool
		let firstPlaceBuilt: () -> DependencyTreeGeneratorError.FillFinding.PlaceInsideFill?
	}

	/// The findings of the cases nested by type a call fills, each case's places in the order of the call's arguments, the
	/// cases in the order of their first places, read from the tree (`findingsOfCasesNestedByType(filledBy:standingFor:callerModule:)`)
	/// or from the world (`FillFindingsFromFacts`). A case whose code no fill generates has no findings.
	static func findingsOfCasesNestedByType(caseKeys: [String], placesByCaseKey: [String: [SeamSignature.Hole]], emittingFillByCaseKey: [String: EmittingFill], callerModule: ModuleIdentity) -> [DependencyTreeGeneratorError.FillFinding] {
		var findings = [DependencyTreeGeneratorError.FillFinding]()
		for caseKey in caseKeys {
			guard let places = placesByCaseKey[caseKey], let firstPlace = places.first, let emittingFill = emittingFillByCaseKey[caseKey] else { continue }
			let irreconcilableFields = ScopeGenerator.irreconcilableFields(of: places)
			for label in irreconcilableFields.keys.sorted() {
				guard let fields = irreconcilableFields[label], emittingFill.readsLabel(label) else { continue }
				findings.append(.init(hole: firstPlace, kind: .fieldFormsDifferBetweenPlaces(label: label, fields: fields, seamModule: firstPlace.scopeSeamModule)))
			}
			// Each root enum has a case and a fill of its own, so a fill that builds a place is handed the levels of its own way. But
			// where a place of the called library lies inside a fill of a library beneath it, some way to that fill can lack a value
			// that the library takes only if available, and its signature lists it as handed on every way (`hidesWayWithoutValue`).
			// A reader in this fill’s place would get `nil` there, or an outer value, without a word. This finding can go once a signature tells of such ways.
			if Set(places.map { SeamSignature.ScopeEnum.rootKey(of: $0).isSendable }).count > 1, places.contains(where: \.hidesWayWithoutValue), let place = emittingFill.firstPlaceBuilt() {
				// The case's places are of a builder of either root enum, so the message names both, whichever the call presents first.
				findings.append(.init(
					hole: firstPlace,
					kind: .placeInsideFillOfCaseOfBothRootEnums(place: place, callerModule: callerModule, seamModule: firstPlace.scopeSeamModule),
					mergedPlaces: DependencyTreeGeneratorError.FillFinding.eachPlaceOnce(places.map(SeamSignature.Hole.UncarriedDeclaration.PresentedPlace.init)),
				))
			}
		}
		return findings
	}

	/// The findings of the fill of `hole` whose tree `reads` walked, in the order the tree declares them. A closer is judged
	/// by what generation found (`ScopeGenerator.closesCycleOnFillPath`), so only against the stack it was built
	/// with: the walk goes on into a fill nested in this one, whose receives fall through to this fill's fields, but a closer
	/// beneath it is that fill's, which `validateFills` reaches itself. This generator tree holds a seam the fill calls as a
	/// leaf, so a property re-entered through such a call is never judged here; the validation walk of the module's roots
	/// (`validatePropertiesAreFulfillable(in:routeThatMayFail:)`), which inlines every seam, judges those.
	/// - Parameters:
	///   - valuesByLabel: What the place and its fill hold of each label.
	///   - fill: The fill's generator, whose fields say which memos it binds.
	///   - call: The seam call that declares this fill, whose fills decide whether a type above the seam can
	///     build a declaration whose tree holds the places they fill.
	///   - declarationsCalledCopiesLeaveOut: The declarations that the copies of this fill's place, which the calls inside
	///     the fills of that seam call take, do not carry, by label (`FillReentryHidings.calledCopyDeclarations`).
	///   - compilesGeneratedMocks: Whether the build compiles the generated mocks, where a finding about a mock's code alone
	///     is reported.
	///   - seamTreeReceives: The receives of each label and seam the fills walked so far gave, which this fill's walk adds to.
	///   - levelsHandingInsideFunction: What the levels of the call's builders hand on, kept for all fills of the call.
	private static func findingsOfFill(
		of hole: SeamSignature.Hole,
		holding valuesByLabel: SeamSignature.Hole.ValuesByLabel,
		fill: JudgedFill,
		tree: FillTreeReads,
		reads: [FillTreeReads.Read],
		call: JudgedCall,
		declarationsCalledCopiesLeaveOut: [String: [SeamSignature.Hole.UncarriedDeclaration]],
		requirement: AccessRequirement,
		callerModule: ModuleIdentity,
		compilesGeneratedMocks: Bool,
		seamTreeReceives: inout SeamTreeReceives,
		levelsHandingInsideFunction: inout SeamLevelsHandingInsideFunction,
	) -> [DependencyTreeGeneratorError.FillFinding] {
		GenerationWork.record(reads.count, by: .readingFillTrees)
		var findings = [DependencyTreeGeneratorError.FillFinding]()
		// The hole says which module declares each seam: this run may know a seam only through a module that calls it.
		let seamModule = hole.scopeSeamModule
		/// Whether the fill binds a memo of the label of `property`, a `LazilyInstantiated` or `SendableLazilyInstantiated` it
		/// receives, of the wrapper's own kind, which the tree reads where it reads that wrapper. The fill binds the memo where
		/// its tree reads the memo's instance; a tree that reads only the wrapper reads the caller's scope. The seam whose fill
		/// this is asks the same of its parameters (`ScopeGenerator.fillBoundMemo(servingWrapperRead:)`).
		func readsMemoOfItsOwnKind(_ property: Property) -> Bool {
			fill.bindsMemoServingWrapperRead(property)
		}
		/// The seams whose parameter a reader in the fill's tree receives in another form, each once per label and seam.
		var twoFormsKeys = Set<SeamTreeReceives.Key>()
		let sitePath = SeamTreeReceives.sitePath(of: hole)
		/// Reports, once per label and seam, that `origin`'s seam's tree, as the caller fills it, receives `label` in a form no
		/// one parameter takes together with `field`'s, the parameter's form: `validateFills` completes its receivers and remedy
		/// once every fill is walked (`SeamTreeReceives`).
		func reportTwoForms(of label: String, by origin: SeamSignature.Hole.Field.SeamParameterOrigin, field: SeamSignature.Hole.Field) {
			let key = SeamTreeReceives.Key(label: label, seamType: origin.seamType)
			// A receive of the parameter's own form is required where the parameter is.
			seamTreeReceives.addTwoForms(of: origin, requiredProperties: Set(field.isReceivedOnlyIfAvailable ? [] : origin.receivers.map(\.property).filter { $0 == field.property }), to: key)
			if twoFormsKeys.insert(key).inserted {
				findings.append(.init(hole: hole, kind: .parameterReceivedInAnotherForm(
					label: label,
					receivers: [],
					remedy: .receiveTheSameWay,
					seamType: origin.seamType,
					seamDeclarationLocation: origin.seamDeclarationLocation,
				)))
			}
		}
		func checkReceive(of property: Property, by readerType: TypeDescription, declaredAt declarationLocation: Dependency.DeclarationLocation?, onlyIfAvailable: Bool, passingCall: DependencyTreeGeneratorError.FillFinding.PassingCall?) {
			// The seam's tree, as the caller fills it, receives the label wherever the fill's tree resolves it outside the fill,
			// where the fill's field of the label is that seam's parameter. Where some route hands the fill the memo of a seam that
			// defers the label, which the fill binds in the field's place (`ScopeGenerator.fillMemoOriginsByLabel`), the tree of
			// each seam whose memo it is receives the label there too: the place's field is then a declaration further out, which
			// the levels hand on past that seam (`FillDispatcher.Case.handsOn`), or the parameter of another seam, further out,
			// that passes the place up and receives the label itself. A memo of the field's own seam is that parameter, whose
			// receives are recorded once. A field a public mock's root binds names no seam's
			// tree here: its origin serves only the check of an optional wrapper the fill requires the instance of
			// (`publicMockHandsOptionalWrapperOfRequiredValue`), the deliberate gap of contract rule 7.
			let values = valuesByLabel[property.label]
			let fieldOrigin = values.fields.first.flatMap { $0.isBoundByPublicMockRoot ? nil : $0.seamParameterOrigin }
			let memoOrigins = (fill.memoOriginsByLabel[property.label] ?? []).filter { $0.seamType != fieldOrigin?.seamType }
			for origin in [fieldOrigin].compactMap(\.self) + memoOrigins {
				seamTreeReceives.add(
					DependencyTreeGeneratorError.SeamError.Receiver(property: property, declaringType: readerType, declarationLocation: declarationLocation, aliasProperty: nil, isInstantiateMethodParameter: false),
					isRequired: !onlyIfAvailable,
					sitePath: sitePath,
					calledSeam: passingCall.map { _ in readerType },
					to: .init(label: property.label, seamType: origin.seamType),
				)
			}
			// Inline, a receive only if available of the property the fill builds finds it still being built and is handed
			// `nil`, which the fill's tree passes it too, unless the property is an instantiator, which is handed a wrapper of
			// its own (see `instantiatorBuildingSite`).
			guard !onlyIfAvailable || ScopeGenerator.isBuilder(hole.property) || !hole.builds(property) else { return }
			let reader = DependencyTreeGeneratorError.FillFinding.Reader(property: property, type: readerType, declarationLocation: declarationLocation, isOnlyIfAvailable: onlyIfAvailable, filledType: fill.filledType, fillingModule: callerModule, passingCall: passingCall)
			let sameLabelFields = values.fields
			// The seam hands the place a value of the label that it reads or binds in the round that builds the place. The place's own
			// case says so where it takes a required one. An optional one can be `nil` on a way to the place that binds none, and a
			// step above can have been taken in an earlier round, so both count only where each value that the place leaves out is
			// bound outside a `@Sendable` function, whose levels then hand on what that function binds itself. A public mock's call
			// keeps the error: SafeDI can't write the caller's mock of such a tree yet.
			let uncarriedReasons = values.uncarriedDeclarations.map(\.reason)
			let handsWhatSendableFunctionsBind = !uncarriedReasons.isEmpty && uncarriedReasons.allSatisfy(\.isBoundOutsideSendableFunction)
			let ownCaseHandsRequiredValue = values.fieldsOfOwnCase.contains { !$0.property.typeDescription.isOptional }
			let placeIsHandedLabel = !call.isPublicMockCall && (ownCaseHandsRequiredValue || handsWhatSendableFunctionsBind && call.calledBuilders?.handsLabel(property.label, to: hole) == true)
			// A type inside those functions can hand on what it receives, which is nearer the place than what stands outside.
			func isHandedLabelInsideFunctions() -> Bool {
				guard !call.isPublicMockCall, handsWhatSendableFunctionsBind else { return false }
				var functions = [SeamSignature.Hole.UncarriedDeclaration.SendableFunction]()
				for case let .boundOutsideSendableFunction(_, function, _, _, _) in uncarriedReasons {
					functions.append(function)
				}
				return levelsHandingInsideFunction.hand(property.label, to: hole, taking: values.fieldsOfOwnCase, inside: functions)
			}
			// Where a `@Sendable` function builds a place that a call fills again, no round hands that builder what the call's own
			// round makes, nor what stands outside the function. The reader is then told of the declaration outside, which it misses
			// from the first round on.
			func missesDeclarationOutsideSendableFunction(besides reenteringCallDeclarations: [SeamSignature.Hole.ReenteringCallDeclaration]) -> Bool {
				reenteringCallDeclarations.contains { $0.reenteredPlace.isBuiltBySendableBuilder || $0.reenteredPlace.property.propertyType.isSendable }
					&& sameLabelFields.isEmpty && handsWhatSendableFunctionsBind && !placeIsHandedLabel && !isHandedLabelInsideFunctions()
			}
			// Where the type that instantiates the place declares the value after it, the place is handed none in any round, and
			// a round's value once it stands before the place. The error for that names the order, where the one for the calls that
			// build a filled seam again names receives that can't be fulfilled: that type is itself what those calls build.
			func findingOfLaterDeclaration() -> DependencyTreeGeneratorError.FillFinding? {
				guard sameLabelFields.isEmpty, let declaration = values.uncarriedDeclaration(for: property),
				      values.reenteringCallDeclarations.allSatisfy({ $0.declaringType == declaration.declaringType && $0.property == declaration.property })
				else { return nil }
				let finding = DependencyTreeGeneratorError.FillFinding(hole: hole, kind: .declarationBoundAfterSite(reader: reader, declaration: declaration.resolvingBuildabilityAboveSeam(fillsOfCall: call.labelsReceivedByFillJudgingPlace), seamModule: seamModule))
				return finding.ownPropertyDeclaredBefore == nil ? nil : finding
			}
			// A declaration a called copy of a fill on the place's path leaves uncarried, which the place joins to its own
			// (`UnreadableInsideFills`), is nearer the place than every field of its label: each
			// field is a level's above that fill, since a label the fill's hole carries or a scope beneath its root declares is
			// never one. So it is tested before the field branch, as the visible build tests it, where the fill's hole carries no
			// field of the label. A declaration that presents the place itself, as every seam that passes the place up presents it,
			// is not one: the place's own fields are nearer than what that seam binds.
			let calledCopyDeclarations = values.uncarriedDeclarations.filter { declaration in
				guard case let .boundByPassingUpSeam(_, _, place) = declaration.reason else { return false }
				return !place.isPresentation(of: hole)
			}
			// Nothing the place's way binds of the label is what the reader asks for, so it is handed `nil`, as in one module, however
			// the way binds what it does.
			let isHandedNil = onlyIfAvailable && hole.bindsNothing(forOnlyIfAvailableReadOf: property, among: values, besides: declarationsCalledCopiesLeaveOut[property.label] ?? [])
			// A value a cycle in the seam's tree hands the site's owner when it builds it again is wrong at every level but the
			// first, whether a field carries the label or the fill reads it from the caller's scope.
			// This rejection keeps a builder struct's re-entry of a reopened level safe, which carries nothing bound above it (the
			// reopened level's deliberate gap in `SeamScopeEnumsByType.routeStep`).
			if !isHandedNil, let declaration = values.declarationsReboundByCycles.first(where: { !$0.isHandedToOptionalReads || !property.typeDescription.isOptional }) {
				// A read that may be `nil` gets the value of each round. Where a type on the way takes it only as an optional, that
				// alone keeps it from a read that requires it, and the error names the type that can require it too.
				if declaration.isHandedToOptionalReads, !onlyIfAvailable, !sameLabelFields.contains(where: { $0.provides(property) }), let field = sameLabelFields.first(where: { $0.holdsOnlyOptionally(property) }) {
					findings.append(.init(hole: hole, kind: .fieldHeldOnlyOptionally(reader: reader, field: field, seamModule: seamModule, isMadeInEachRound: true)))
				} else {
					findings.append(.init(hole: hole, kind: .declarationBoundOnCycleReentry(reader: reader, declaration: declaration, seamModule: seamModule)))
				}
			} else if !isHandedNil, !values.reenteringCallDeclarations.isEmpty, let findingOfOrder = findingOfLaterDeclaration() {
				findings.append(findingOfOrder)
			} else if !isHandedNil, case let reenteringCallDeclarations = values.reenteringCallDeclarations, !reenteringCallDeclarations.isEmpty, !missesDeclarationOutsideSendableFunction(besides: reenteringCallDeclarations) {
				// A place inside a fill of the call of a seam that fills another place again, which this module fills for that seam:
				// the seam recorded what its visible build rejects a read of, whether a field carries the label or the fill reads it
				// from the caller's scope, since the fill of the place built again reads the outer call's value on every route. A
				// field bound above the seam call does not lift it, a deliberate loss shared with the visible build's check below,
				// until each route is handed its own value. One finding per fill of a place built again, as the visible build
				// reports one per fill.
				var groups = [(first: SeamSignature.Hole.ReenteringCallDeclaration, hidings: [SeamSignature.Hole.ReenteringCallDeclaration])]()
				var groupIndexByIdentity = [[String]: Int]()
				for declaration in reenteringCallDeclarations {
					let identity = declaration.reenteredIdentity
					if let index = groupIndexByIdentity[identity] {
						groups[index].hidings.append(declaration)
					} else {
						groupIndexByIdentity[identity] = groups.count
						groups.append((declaration, [declaration]))
					}
				}
				for (first, hidings) in groups {
					findings.append(.init(hole: hole, kind: .declarationBoundOnPathToReenteringCall(reader: reader, readsOnlyIfAvailable: onlyIfAvailable, hidings: hidings, reenteredPlace: first.reenteredPlace, fillingModule: first.fillingModule, seamModule: first.reenteredSeamModule)))
				}
			} else if case let reenteringPlaceFields = values.reenteringPlaceFields.filter({ $0.carried.field.provides(property) }), !reenteringPlaceFields.isEmpty {
				// The same for a field of a place whose fill builds that seam again, which the visible build reports where the fill
				// reads the label from the caller's scope: tested after the declarations on the path,
				// as the visible build tests those first, and before the field branch, since a field bound above the seam call does
				// not lift it either. One finding per fill of a place built again.
				var groups = [(first: SeamSignature.Hole.ReenteringPlaceField, carried: [SeamSignature.Hole.FieldOfReenteringPlace])]()
				var groupIndexByIdentity = [[String]: Int]()
				for field in reenteringPlaceFields {
					let identity = field.reenteredIdentity
					if let index = groupIndexByIdentity[identity] {
						groups[index].carried.append(field.carried)
					} else {
						groupIndexByIdentity[identity] = groups.count
						groups.append((field, [field.carried]))
					}
				}
				for (first, carried) in groups {
					findings.append(.init(hole: hole, kind: .fieldOfReenteringPlace(reader: reader, isOnlyIfAvailable: onlyIfAvailable, carried: carried, reenteredPlace: first.reenteredPlace, fillingModule: first.fillingModule, seamModule: first.reenteredSeamModule)))
				}
			} else if !isHandedNil, !calledCopyDeclarations.isEmpty {
				for declaration in calledCopyDeclarations {
					if case let .boundByPassingUpSeam(_, passingUpSeamModule, _) = declaration.reason {
						findings.append(.init(hole: hole, kind: .declarationBoundAfterSite(reader: reader, declaration: declaration, seamModule: passingUpSeamModule)))
					}
				}
			} else if !onlyIfAvailable, sameLabelFields.contains(where: { $0.provides(property) }),
			          let field = values.fieldsOfOwnCase.first, field.holdsOnlyOptionally(property)
			{
				// Another way to the place binds the value, but on some way it is still being built where the library asks for what
				// the fill hands: a builder within which the place stands, say. The fill would be handed `nil` there.
				findings.append(.init(hole: hole, kind: .fieldHeldOnSomeWaysOnly(reader: reader, field: field, seamModule: seamModule)))
			} else if let field = sameLabelFields.first(where: { $0.provides(property) }) {
				if !field.access.satisfies(requirement) {
					findings.append(.init(hole: hole, kind: .fieldNotReadable(reader: reader, field: field, callerModule: callerModule, seamModule: seamModule, requirement: requirement)))
				} else if onlyIfAvailable, property.typeDescription.isOptional, property.asLazilyInstantiatedInstanceProperty != nil,
				          !memoOrigins.isEmpty,
				          let memoField = values.fieldsBoundByFill.first
				{
					// The place's field gives the read its wrapper, but the fill binds in its place the memo of a seam's deferred
					// parameter some route hands it, the parameter's value, which a read of the optional wrapper only if available
					// does not find: generation would hand the reader `nil`, where inline hands it the field's wrapper. Inline, that
					// seam's tree receives the label as the parameter's value and as the optional wrapper, which no one parameter
					// takes (`providingForm(among:)` finds none for a value and an optional wrapper), so one module reports that
					// seam's two forms. A fill whose tree reads the wrapper alone takes the place's field, no memo, and is handed the
					// wrapper inline hands (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`): accepted, though one module rejects the
					// graph, a deliberate gap `seam-hole-fills.md` names.
					for origin in memoOrigins {
						reportTwoForms(of: property.label, by: origin, field: memoField)
					}
				}
			} else if !onlyIfAvailable, let field = sameLabelFields.first(where: { $0.holdsOnlyOptionally(property) }) {
				findings.append(.init(hole: hole, kind: .fieldHeldOnlyOptionally(reader: reader, field: field, seamModule: seamModule, isMadeInEachRound: false)))
			} else if !readsMemoOfItsOwnKind(property), let (declaration, field) = hole.declarationHiddenByField(providing: property, among: values) {
				// The fill resolves a wrapper the tree reads from the caller's scope, while inline it reads the declaration that a
				// seam on the route to the place binds above its call of the seam whose parameter the field is: the struct carries
				// only that parameter. Reported before a memo the fill takes in another form, which follows from the same field.
				findings.append(.init(hole: hole, kind: .declarationHiddenByField(reader: reader, declaration: declaration, field: field, seamModule: seamModule)))
			} else if !readsMemoOfItsOwnKind(property), property.propertyType == .sendableLazilyInstantiated, !property.typeDescription.isOptional,
			          let instance = property.asLazilyInstantiatedInstanceProperty,
			          let routes = fill.plainMemoRoutesOfSendableWrapperReads[property.label],
			          let memo = fill.fields.first(where: { $0.property.label == property.label && $0.deferral == .deferred(isSendable: false) && $0.property.asUnwrappedProperty == instance }),
			          let instanceReader = tree.firstReader(of: instance)
			{
				// The fill takes a `LazilyInstantiated` some route hands, which is no `SendableLazilyInstantiated`, where its tree reads
				// the value too: generation found it (`ScopeGenerator.fillPlainMemoRoutesOfSendableWrapperReads`). Where the tree reads
				// the label inside a `@Sendable` function, the fill binds the memo's value rather than the memo
				// (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`), which the wrapper's reader cannot take either. A read of the
				// optional wrapper only if available, which generation leaves out (`fillSendableWrapperReads`), is the deferring seam's
				// two forms below (`parameterReceivedInAnotherForm`), as one module reports it.
				findings.append(.init(hole: hole, kind: .sendableWrapperReadBesidePlainMemo(reader: reader, memo: memo, instanceReader: instanceReader, routes: routes)))
			} else if !isHandedNil, sameLabelFields.isEmpty, !placeIsHandedLabel, !isHandedLabelInsideFunctions(), let declarations = values.uncarriedDeclaration(for: property).map({ [$0] })
				// A call inside a fill that passes it to a seam passing the site up hands it that seam's copy of the hole,
				// which does not carry what that seam binds on its path to the call presenting the site: each such call's.
				?? declarationsCalledCopiesLeaveOut[property.label]
			{
				for declaration in declarations.map({ $0.resolvingBuildabilityAboveSeam(fillsOfCall: call.labelsReceivedByFillJudgingPlace) }) {
					switch declaration.reason {
					case let .boundByPassingUpSeam(_, passingUpSeamModule, _):
						findings.append(.init(hole: hole, kind: .declarationBoundAfterSite(reader: reader, declaration: declaration, seamModule: passingUpSeamModule)))
					case .instantiatorBuildingSite:
						findings.append(.init(hole: hole, kind: .receivesInstantiatorBuildingSite(reader: reader, declaration: declaration, seamModule: seamModule)))
					case .receivesPathScopeOnlyIfAvailable, .requiresOtherCarrier, .other, .boundOutsideSendableFunction, .handedByLevelsAlone:
						findings.append(.init(hole: hole, kind: .declarationBoundAfterSite(reader: reader, declaration: declaration, seamModule: seamModule)))
					}
				}
			} else if compilesGeneratedMocks,
			          let field = sameLabelFields.first,
			          field.isBoundByPublicMockRoot,
			          let origin = field.seamParameterOrigin,
			          !onlyIfAvailable,
			          field.property.typeDescription.isOptional,
			          field.property.asLazilyInstantiatedInstanceProperty == property
			{
				// A called public mock's tree receives a wrapper only if available, which the mock binds as the field, an optional
				// wrapper, where the reader requires its instance: no value of the field gives it one. The production twin reports
				// the label its seam's tree receives in two forms here (the branch below), so the calling mock reports it at the
				// same sites, the mocked type's declaration and each receiver. Only where the build compiles the generated mocks:
				// elsewhere the mock, which no other code reads, is never compiled, and the fill is generated as it is.
				let receivers = origin.receivers.map {
					DependencyTreeGeneratorError.SeamError.Receiver(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation, aliasProperty: $0.aliasProperty, isInstantiateMethodParameter: $0.isInstantiateMethodParameter)
				} + [DependencyTreeGeneratorError.SeamError.Receiver(property: property, declaringType: readerType, declarationLocation: declarationLocation, aliasProperty: nil, isInstantiateMethodParameter: false)]
				findings.append(.init(hole: hole, kind: .publicMockHandsOptionalWrapperOfRequiredValue(
					label: property.label,
					field: field,
					receivers: receivers,
					remedy: DependencyTreeGenerator.labelCollisionRemedy(among: receivers.map(\.property), requiredProperties: [property]),
					mockedTypeDeclarationLocation: origin.seamDeclarationLocation,
				)))
			} else if let field = sameLabelFields.first,
			          let origin = field.originOfParameter(unableToTake: property, onlyIfAvailable: onlyIfAvailable)
			{
				// One finding per label and seam, across every fill the seam's tree holds, which names every receive of the label in
				// those fills' trees, as the seam names every receive of its own tree. A deliberate gap (contract rule 7 in
				// `seam-and-mock-contract.md`): a calling mock of the same graph is not rejected, since this check skips a field a
				// public mock's root level binds (`isBoundByPublicMockRoot`), and a fill that carries one on or is handed it as a
				// memo drops its origin, and the mock builds the called types inline, handing the reader inline's value.
				reportTwoForms(of: property.label, by: origin, field: field)
			}
			// A field of the label with another type that no parameter binds is the inline hidden-label error, which validation
			// reported. A public mock's root level binds a receive again where its declaration does not provide the form, so a
			// fill of a public mock's place that receives a root-level value in another form is judged here only where the
			// field is an optional wrapper and the fill requires its instance.
		}
		for read in reads {
			switch read {
			case let .receive(receive):
				checkReceive(of: receive.property, by: receive.readerType, declaredAt: receive.declarationLocation, onlyIfAvailable: receive.onlyIfAvailable, passingCall: receive.passingCall)
			case let .closer(closer):
				// Where the declaration lies on the path is read from the place judged, whose own fill another place's can stand
				// for: the two reach the declaration at depths of their own.
				// One that stands above the place on another way alone lies at no depth of the hole's own (`Hole.declarationsOnOtherWays`).
				let declarationsBeneath = hole.fillPathDeclarationsBeneath(closer.closedOnDeclaration)
				if declarationsBeneath != nil || hole.declarationsOnOtherWays.contains(closer.closedOnDeclaration) {
					findings.append(.init(hole: hole, kind: .closesCycleInSeamTree(
						closingProperty: closer.property,
						closingType: closer.closingType,
						declarationLocation: closer.declarationLocation,
						fillAncestors: closer.fillAncestors,
						way: SeamPlaceWays.ClosedWay(
							declaredPath: hole.declaredSitePath,
							isOnlyWay: true,
							closedOnDeclarations: declarationsBeneath.flatMap { hole.declaredSitePath.dropLast($0 + 1).last }.map { [SeamPlaceWays.ClosedOnDeclaration(declared: $0, receiver: nil)] } ?? [],
							moreDeclarationsCount: 0,
						),
						closesOnOwnerOfHole: declarationsBeneath == 0,
						seamModule: seamModule,
					), closer: .init(
						caseKey: ScopeGenerator.fillCaseKey(of: hole),
						closingProperty: closer.property,
						closingType: closer.closingType,
						declarationLocation: closer.declarationLocation,
						closedOnDeclaration: closer.closedOnDeclaration,
						declarationsBeneath: declarationsBeneath,
						isReceivedInFill: closer.isReceivedInTree,
					)))
				}
			}
		}
		return findings
	}

	/// Per label and seam, the receives of the label in the trees of the fills whose field of the label is that seam's
	/// parameter, and what a reader there that receives the label in another form says of the parameter. The seam's tree, as
	/// the caller fills it, receives the label at the parameter's receivers and at every receive in those fills' trees, which
	/// the seam's two forms name as the seam names its own tree's, so the error reads as one module's, once per label and
	/// seam however many fills the seam's tree holds (`completing(_:)`).
	struct SeamTreeReceives {
		struct Key: Hashable {
			let label: String
			let seamType: TypeDescription
		}

		/// The receives of one label and seam.
		struct Receives {
			/// Each receive a fill's walk meets, in the order the walks meet them – in each fill each type before the types
			/// beneath it, siblings in declaration order, as the seam's own tree lists its receivers – with whether it is required
			/// and where the place the fill fills is declared, from the root of the tree that holds it (`sitePath`).
			var fillTreeReceivers = [(receiver: DependencyTreeGeneratorError.SeamError.Receiver, isRequired: Bool, sitePath: [Dependency.DeclarationLocation?])]()
			/// The parameter, where a reader receives the label in another form.
			var origin: SeamSignature.Hole.Field.SeamParameterOrigin?
			/// The receives of the parameter's own form that are required where the parameter is.
			var originRequiredProperties = Set<Property>()
		}

		private var receivesByKey = [Key: Receives]()

		/// Where `hole`'s place is declared, from the root of the tree that holds it: the declarations of its path, then its own.
		static func sitePath(of hole: SeamSignature.Hole) -> [Dependency.DeclarationLocation?] {
			hole.declaredSitePath.map(\.declarationLocation) + [hole.declarationLocation]
		}

		/// Records `receiver`, a receive in a fill's tree, for `key`'s seam, unless it is the receive of a call of that seam
		/// itself inside the fill (`calledSeam`), which builds the seam again: the call receives what the seam's tree receives,
		/// which the parameter's receivers already name, and one module names each declaration once, never the seam for what
		/// its tree receives.
		mutating func add(_ receiver: DependencyTreeGeneratorError.SeamError.Receiver, isRequired: Bool, sitePath: [Dependency.DeclarationLocation?], calledSeam: TypeDescription?, to key: Key) {
			guard calledSeam != key.seamType else { return }
			receivesByKey[key, default: Receives()].fillTreeReceivers.append((receiver, isRequired, sitePath))
		}

		mutating func addTwoForms(of origin: SeamSignature.Hole.Field.SeamParameterOrigin, requiredProperties: Set<Property>, to key: Key) {
			receivesByKey[key, default: Receives()].origin = receivesByKey[key]?.origin ?? origin
			receivesByKey[key, default: Receives()].originRequiredProperties.formUnion(requiredProperties)
		}

		/// Adds what `other`, recorded by the walks of another root's fills, holds, after what this holds, as one walk of
		/// both roots' fills, this one's first, would have recorded it.
		mutating func add(_ other: SeamTreeReceives) {
			// Each key's receives are appended in the order the other root's walks met them, so no key's order follows the
			// dictionary's.
			for (key, receives) in other.receivesByKey {
				receivesByKey[key, default: Receives()].fillTreeReceivers.append(contentsOf: receives.fillTreeReceivers)
				if let origin = receives.origin {
					receivesByKey[key, default: Receives()].origin = receivesByKey[key]?.origin ?? origin
				}
				receivesByKey[key, default: Receives()].originRequiredProperties.formUnion(receives.originRequiredProperties)
			}
		}

		/// `finding`, where it is a seam's two forms, naming the parameter's receivers and every receive of the label in the
		/// trees of the seam's fills, with the remedy they give: each receive once, the fills in the order their places are
		/// declared, as the seam's own tree lists them, never the order the walks met them in, which follows the fills' names.
		func completing(_ finding: DependencyTreeGeneratorError.FillFinding) -> DependencyTreeGeneratorError.FillFinding {
			guard case let .parameterReceivedInAnotherForm(label, _, _, seamType, seamDeclarationLocation) = finding.kind,
			      let receives = receivesByKey[Key(label: label, seamType: seamType)],
			      let origin = receives.origin
			else { return finding }
			// By where the place is declared, then by the order the walks met them in.
			let inSiteOrder = receives.fillTreeReceivers.enumerated().sorted { lhs, rhs in
				lhs.element.sitePath.lexicographicallyPrecedes(rhs.element.sitePath, by: Dependency.DeclarationLocation.precedesInSourceOrder)
					|| (!rhs.element.sitePath.lexicographicallyPrecedes(lhs.element.sitePath, by: Dependency.DeclarationLocation.precedesInSourceOrder) && lhs.offset < rhs.offset)
			}.map(\.element)
			var fillTreeReceivers = [(receiver: DependencyTreeGeneratorError.SeamError.Receiver, isRequired: Bool)]()
			for (receiver, isRequired, _) in inSiteOrder where !fillTreeReceivers.contains(where: { $0.receiver.property == receiver.property && $0.receiver.declaringType == receiver.declaringType && $0.receiver.declarationLocation == receiver.declarationLocation }) {
				fillTreeReceivers.append((receiver, isRequired))
			}
			let receivers = origin.receivers.map {
				DependencyTreeGeneratorError.SeamError.Receiver(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation, aliasProperty: $0.aliasProperty, isInstantiateMethodParameter: $0.isInstantiateMethodParameter)
			} + fillTreeReceivers.map(\.receiver)
			let requiredProperties = receives.originRequiredProperties.union(fillTreeReceivers.filter(\.isRequired).map(\.receiver.property))
			var completed = DependencyTreeGeneratorError.FillFinding(hole: finding.hole, kind: .parameterReceivedInAnotherForm(
				label: label,
				receivers: receivers,
				remedy: DependencyTreeGenerator.labelCollisionRemedy(among: receivers.map(\.property), requiredProperties: requiredProperties),
				seamType: seamType,
				seamDeclarationLocation: seamDeclarationLocation,
			))
			completed.mergedPlaces = finding.mergedPlaces
			return completed
		}
	}
}

extension DependencyTreeGenerator {
	/// A declaration on the path from a fill's root to a call inside the fill that re-enters a fill of the same seam call,
	/// with that call. A fill holds one for each such call and each declaration on its path, so it refers to both: with copies
	/// of them, what 32 calls hide held two fifths of a run's memory.
	struct DeclarationOnPathToReenteringCall {
		/// What an error says of a declaration, which every call beneath it shares.
		final class Declaration: Sendable {
			init(_ declaration: SeamSignature.Hole.UncarriedDeclaration) {
				property = declaration.property
				declaringType = declaration.declaringType
				declarationLocation = declaration.declarationLocation
			}

			let property: Property
			let declaringType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?

			/// The declaration as a place that isn’t handed it, for `reason`.
			func uncarried(for reason: SeamSignature.Hole.UncarriedDeclaration.Reason) -> SeamSignature.Hole.UncarriedDeclaration {
				SeamSignature.Hole.UncarriedDeclaration(property: property, declaringType: declaringType, declarationLocation: declarationLocation, builtAfter: nil, reason: reason)
			}
		}

		/// A call that re-enters a fill, which every declaration on the path to it shares.
		final class Call: Sendable {
			init(pathHole: SeamSignature.Hole, callingType: TypeDescription, callProperty: Property, calledSeam: TypeDescription, isMadeByFill: Bool) {
				pathPlace = SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(pathHole)
				self.callingType = callingType
				self.callProperty = callProperty
				self.calledSeam = calledSeam
				self.isMadeByFill = isMadeByFill
			}

			/// The place of the fill whose tree holds the path.
			let pathPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace
			/// The type whose scope makes the call.
			let callingType: TypeDescription
			let callProperty: Property
			let calledSeam: TypeDescription
			/// Whether what fills a place of another library type makes the call. It passes on the levels that it was handed itself, so
			/// a place inside the fill gets nothing of what the way round makes. A type that the seam's own code builds opens a level of
			/// its own for its call.
			let isMadeByFill: Bool
		}

		let declaration: Declaration
		/// Whether the call hands the place the value that its own round makes: its type builds the value before the call, and
		/// no `@Sendable` function, whose level takes no value, stands between the two.
		let isHandedOn: Bool
		/// Whether a library type on the path only receives the value, which every round then gets from above the path.
		let isReceived: Bool
		let call: Call
		/// Whether the type whose scope makes the call declares the value itself, after the call, and could declare it before, for
		/// the call to hand on.
		let canBeDeclaredBeforeCall: Bool

		/// The declaration as a fill of a place inside the fill of `hole`, the place built again, cannot read it, where
		/// `fillingModule` fills `hole`.
		func reenteringCallDeclaration(reentering hole: SeamSignature.Hole, fillingModule: ModuleIdentity) -> SeamSignature.Hole.ReenteringCallDeclaration {
			SeamSignature.Hole.ReenteringCallDeclaration(
				property: declaration.property,
				declaringType: declaration.declaringType,
				declarationLocation: declaration.declarationLocation,
				pathPlace: call.pathPlace,
				callingType: call.callingType,
				callProperty: call.callProperty,
				canBeDeclaredBeforeCall: canBeDeclaredBeforeCall,
				calledSeam: call.calledSeam,
				reenteredPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(hole),
				reenteredSeamModule: hole.scopeSeamModule,
				fillingModule: fillingModule,
			)
		}
	}

	/// What the calls inside the fills of one seam call hide from a fill of that call they pass on: inline, the seam such a
	/// call re-enters hands its fill's reads from the caller's scope the nearest declaration of their label at the call,
	/// and a seam that passes the site up hands it what it binds on its path to the call presenting the site; the fill,
	/// one function, reads the outer call's values.
	struct FillReentryHidings {
		/// The declarations of the scopes on the paths from a fill's root to each call inside it that passes this fill on,
		/// by label: of each path, the first it declares of the label. Every path's, since which path a walk meets first
		/// follows the order of the files that declare the fills' places.
		var pathDeclarations = [String: [DeclarationOnPathToReenteringCall]]()
		/// The declarations the copies of this fill's hole that those calls' seams take do not carry, by label: every copy's,
		/// since which call a walk meets first follows the order of the files that declare the fills' places, and two seams'
		/// copies name different declarations. A declaration two calls hide gives findings that print the same, which
		/// `validateFills` merges.
		var calledCopyDeclarations = [String: [SeamSignature.Hole.UncarriedDeclaration]]()
		/// The declarations that the places whose fills make those calls leave uncarried, bound outside the `@Sendable` function
		/// that builds the place, by label, every place's: inline, the seam opened again sits beneath them too, so the fill
		/// would read them, but no field of the place tells of them.
		var declarationsOutsideReenteringPlaces = [String: [SeamSignature.Hole.UncarriedDeclaration]]()
		/// What the places that those calls pass this fill for carry of their own seams, by label, every place's.
		var fieldsOfReenteringCalls = [String: [SeamSignature.Hole.UncarriedDeclaration]]()
		/// The declarations on the paths to those calls that pass this fill for a place of another library type, by label. That
		/// place is handed what its own type receives, so the fill gets such a value in no round, whatever its own place carries.
		var declarationsOnPathsToOtherPlaces = [String: [SeamSignature.Hole.UncarriedDeclaration]]()
		/// The fields of the places whose fills make those calls, by label, every place's: inline, the seam such a call opens
		/// again sits beneath that place, so a read of the label this fill makes from the caller's scope would find that
		/// field. Every place's, since which a walk meets first follows the order of the files that declare them.
		var fieldsOfReenteringPlaces = [String: [SeamSignature.Hole.FieldOfReenteringPlace]]()
		/// The labels of those fields whose fill makes the call inside a `@Sendable` function.
		var labelsOfFieldsBehindSendableFunctions = Set<String>()
		/// The labels of those fields that some call doesn’t hand on: a `@Sendable` function, whose level takes no value, stands
		/// between the place and the call.
		var labelsOfReenteringPlacesNotHandedOn = Set<String>()

		mutating func add(declarationsOutsideReenteringPlace declarations: [SeamSignature.Hole.UncarriedDeclaration]) {
			for declaration in declarations {
				guard case .boundOutsideSendableFunction = declaration.reason else { continue }
				declarationsOutsideReenteringPlaces[declaration.property.label, default: []].append(declaration)
			}
		}

		/// Whether each call that these hide `label` for hands the place opened again the value of its own round.
		func isHandedOnByEveryCall(_ label: String) -> Bool {
			calledCopyDeclarations[label] == nil && !labelsOfReenteringPlacesNotHandedOn.contains(label) && pathDeclarations[label, default: []].allSatisfy(\.isHandedOn)
		}
	}
}

extension SeamSignature.Hole {
	/// Where the place is reached (`forwardingLocation`), where it is declared, and where each property of its route up
	/// and of its site's path is declared, in that order: what orders fills of one seam call, which no label decides.
	var declarationLocations: [Dependency.DeclarationLocation?] {
		[forwardingLocation, declarationLocation] + passedUpRoute.map(\.declarationLocation) + declaredSitePath.map(\.declarationLocation)
	}

	/// The plain builder on the way up to the place that opens a loop of libraries, where the loop builds the place again
	/// inside a `@Sendable` function: the builder has to be `Sendable` for that function to hand the place’s builder on.
	/// `nil` where the library that declares the builder calls the loop itself (`innerSeamType`), or a type of `callingModule`,
	/// the module of the library that passes the place up, does: either hands the place’s builder on as it is. `nil` too where
	/// another library called first leads to the place’s, since the builder then opens no loop, and for a `LazilyInstantiated`,
	/// which hands the builder on as it is. Reads the way up, only when an error is reported.
	fileprivate func plainBuilderOpeningSendableLoop(calledFrom callingModule: String?) -> (property: Property, declaringType: TypeDescription)? {
		guard isSendable, let enumPlace, !enumPlace.isBuiltBySendableBuilder,
		      let opening = passedUpRoute.last(where: { !$0.property.propertyType.isConstant }),
		      !passedUpRoute.contains(where: \.property.propertyType.isSendable),
		      let declaringType = opening.declaringType, declaringType != innerSeamType, scopeSeamType == innerSeamType,
		      opening.property.typeDescription.sendableTwinOfWrapper != opening.property.typeDescription,
		      typesToOwner.contains(where: { $0.type == declaringType && $0.moduleName != callingModule })
		else { return nil }
		return (property: opening.property, declaringType: declaringType)
	}

	/// The positions of `holes`, the places of one seam call's fills in the order the call lists them, sorted by their
	/// `declarationLocations`: the order every walk of a call's fills takes, in the tree and in the world alike.
	static func inDeclarationOrder(_ holes: [Self]) -> [Int] {
		let locations = holes.map(\.declarationLocations)
		return holes.indices.sorted { first, second in
			for (firstLocation, secondLocation) in zip(locations[first], locations[second]) where firstLocation != secondLocation {
				return Dependency.DeclarationLocation.precedesInSourceOrder(firstLocation, secondLocation)
			}
			// One place reached the same way: the same location everywhere, which no name decides.
			return locations[first].count == locations[second].count ? first < second : locations[first].count < locations[second].count
		}
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// What a fill of `hole` cannot do.
	struct FillFinding {
		/// A scope on the path from a fill's root down to a scope that closes a cycle: the property it builds, and the
		/// type it builds it with, which declares the next property on the path.
		struct FillAncestor {
			let property: Property
			let builtType: TypeDescription
			/// How many scopes between the one before it and this one are left out, which an error says: naming the way of every
			/// cycle would grow with the cycles times the length of a way, so the first `SeamPlaceWays.mostSearchedClosedWays`
			/// alone are named whole.
			let unnamedTypesAboveCount: Int
		}

		/// A receive in a fill's tree.
		struct Reader {
			let property: Property
			let type: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			/// Whether the reader receives it only if available.
			let isOnlyIfAvailable: Bool
			/// The type that fulfills the place, in whose tree the reader is: the reader itself or a type above it.
			let filledType: TypeDescription
			/// The module that generates the fill, which sees the reader's type.
			let fillingModule: ModuleIdentity
			/// For a receive of a seam's call, which passes it on to the seam's tree: the type that makes the call, the call's
			/// property, and where that property is declared.
			var passingCall: PassingCall?

			/// A declaration that receives the reader's property as the reader does: only if available, as an optional, where
			/// the reader receives it only if available.
			var receiveSpelling: String {
				isOnlyIfAvailable
					? "@\(Dependency.Source.receivedRawValue)(onlyIfAvailable: true) let \((property.typeDescription.isOptional ? property : property.asOptionalProperty).asSource)"
					: "@\(Dependency.Source.receivedRawValue) let \(property.asSource)"
			}
		}

		/// A receive in a fill's tree of the instance a wrapper another receive reads holds.
		struct InstanceReader {
			let property: Property
			let type: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
		}

		/// A call of a seam, by `callingType`'s `property`, declared at `declarationLocation`.
		struct PassingCall: Hashable {
			let callingType: TypeDescription
			let property: Property
			let declarationLocation: Dependency.DeclarationLocation?
		}

		enum Kind {
			/// The scope struct carries the value the reader receives at an access the caller's module cannot read.
			case fieldNotReadable(reader: Reader, field: SeamSignature.Hole.Field, callerModule: ModuleIdentity, seamModule: ModuleIdentity, requirement: AccessRequirement)
			/// The scope struct carries the value only as an optional value, which the reader requires. `isMadeInEachRound` tells whether
			/// each round of a loop makes the value anew.
			case fieldHeldOnlyOptionally(reader: Reader, field: SeamSignature.Hole.Field, seamModule: ModuleIdentity, isMadeInEachRound: Bool)
			/// Only some ways to the place hold the value that the reader requires.
			case fieldHeldOnSomeWaysOnly(reader: Reader, field: SeamSignature.Hole.Field, seamModule: ModuleIdentity)
			/// The reader receives a wrapper that `declaration`, which a seam on the route to the place binds above its call, provides
			/// inline, while the scope struct carries only `field`, a parameter of the seam whose tree receives its instance: the fill
			/// would read the caller's scope.
			case declarationHiddenByField(reader: Reader, declaration: SeamSignature.Hole.DeclarationHiddenByField, field: SeamSignature.Hole.Field, seamModule: ModuleIdentity)
			/// The reader receives a `SendableLazilyInstantiated` whose instance `instanceReader` receives too, while the fill takes
			/// `memo`, a `LazilyInstantiated`, since each of `routes` hands the `LazilyInstantiated` of a seam whose tree reads the
			/// value outside a `@Sendable` function, which no `@Sendable` function can capture.
			case sendableWrapperReadBesidePlainMemo(reader: Reader, memo: SeamSignature.Hole.Field, instanceReader: InstanceReader, routes: [ScopeGenerator.FillDispatcher.PlainMemoRoute])
			/// A cycle in the seam's tree builds the site's owner again with `declaration`, which a scope between the function
			/// the cycle closes on and the cycle-closing scope declares, while the fill reads the same value at every level.
			case declarationBoundOnCycleReentry(reader: Reader, declaration: SeamSignature.Hole.CycleReentryDeclaration, seamModule: ModuleIdentity)
			/// A loop in the tree builds the site's owner again inside a `@Sendable` function, which can't read the builder that
			/// `filledType` fills, so the place is `nil` there (`SeamSignature.Hole.declarationLeavingNil`).
			case leftNilOnCycleReentry(filledType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, declaration: SeamSignature.Hole.CycleReentryDeclaration, seamModule: ModuleIdentity)
			/// The nearest declaration of the reader's label on the site's path is bound after the site, or the seam
			/// that passes the builder up binds it; `seamModule` is the module that must see a fulfilling declaration.
			case declarationBoundAfterSite(reader: Reader, declaration: SeamSignature.Hole.UncarriedDeclaration, seamModule: ModuleIdentity)
			/// The reader receives an instantiator the seam's tree is building where it builds the site – the hole's own, or
			/// one that builds a scope on the site's path. Inline, the reader would get a wrapper made again of the function the
			/// seam's initializer declares, which code generated outside the seam's module cannot refer to.
			case receivesInstantiatorBuildingSite(reader: Reader, declaration: SeamSignature.Hole.UncarriedDeclaration, seamModule: ModuleIdentity)
			/// For each of `hidings`, a scope of the fill of its `pathPlace` – the fill of `reenteredPlace`, or another of the same
			/// seam call – declares the reader's label on the path from that fill's root to its `callingType`'s call of its
			/// `calledSeam` (`callProperty`), which passes the fill of `reenteredPlace` on: inline, the re-entered seam would read
			/// that declaration, and the fill, which `fillingModule` generates, reads the outer call's value. The reader is in
			/// that fill's tree, or, where a caller of the seam whose call that is fills a place inside it, in that caller's fill,
			/// whose hole carries the hidings (`SeamSignature.Hole.reenteringCallDeclarations`); the message is the same. It names
			/// every path, so none is picked by where its place is declared. `seamModule` declares `reenteredPlace`'s seam.
			case declarationBoundOnPathToReenteringCall(reader: Reader, readsOnlyIfAvailable: Bool, hidings: [SeamSignature.Hole.ReenteringCallDeclaration], reenteredPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace, fillingModule: ModuleIdentity, seamModule: ModuleIdentity)
			/// The fill of `reenteredPlace`, which `fillingModule` generates, resolves the reader's receive from the caller's
			/// scope, which a call inside the fill of each of `carried`'s places hands it from the outer call, while inline the
			/// seam that call opens again sits beneath that place, whose field gives the receive its value: the fill reads `nil`,
			/// or the outer call's value, in place of inline's. The reader is in that fill's tree, or, where a caller of the seam
			/// whose call that is fills a place inside it, in that caller's fill, whose hole carries the fields
			/// (`SeamSignature.Hole.reenteringPlaceFields`); the message is the same. It names every place, so none is picked by
			/// where it is declared. `seamModule` declares `reenteredPlace`'s seam.
			case fieldOfReenteringPlace(reader: Reader, isOnlyIfAvailable: Bool, carried: [SeamSignature.Hole.FieldOfReenteringPlace], reenteredPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace, fillingModule: ModuleIdentity, seamModule: ModuleIdentity)
			/// A scope in the fill closes a cycle on `closingProperty`, a property of the seam's path, declared by
			/// `closingType` beneath `fillAncestors`.
			/// `way` leads to the place through the declaration it repeats, and `closesOnOwnerOfHole` says that
			/// declaration builds the type that declares the hole, so a closer under another label would close at the hole.
			case closesCycleInSeamTree(closingProperty: Property, closingType: TypeDescription, declarationLocation: Dependency.DeclarationLocation?, fillAncestors: [FillAncestor], way: SeamPlaceWays.ClosedWay, closesOnOwnerOfHole: Bool, seamModule: ModuleIdentity)
			/// The routes to the places of the hole's case, nested by type, hold `label`, which the one fill of the case reads,
			/// as `fields`, whose forms differ in more than optionality: no one parameter takes them all.
			case fieldFormsDifferBetweenPlaces(label: String, fields: [SeamSignature.Hole.Field], seamModule: ModuleIdentity)
			/// The reader receives `label`, which a parameter of `seamType` carries in a form no one parameter takes together
			/// with the reader's (`DependencyTreeGenerator.providingForm(among:)`), or which the seam's own property carries in
			/// a form that does not provide the reader's: the seam's tree, as the caller fills it, receives the label in two
			/// forms, which the seam reports where its own tree holds both (`parametersShareLabel`), and the fill would be
			/// handed another value than inline. The seam is the one whose tree holds the site, or the one whose struct a fill
			/// on the site's path binds the field from (`SeamSignature.Hole.Field.SeamParameterOrigin`). Reported as the seam
			/// reports it, once per label and seam, at the seam, with a note at each of `receivers`: the parameter's, then each
			/// receive of the label in the trees of the seam's fills (`DependencyTreeGenerator.SeamTreeReceives`).
			case parameterReceivedInAnotherForm(label: String, receivers: [SeamError.Receiver], remedy: SeamError.LabelCollisionRemedy, seamType: TypeDescription, seamDeclarationLocation: Dependency.DeclarationLocation?)
			/// The reader requires the instance of `field`, the optional `LazilyInstantiated` or `SendableLazilyInstantiated` a
			/// called public mock's root binds where its tree receives `label` only if available, which gives the fill no value.
			/// The production twin reports `parameterReceivedInAnotherForm` there, so the calling mock reports at the same sites:
			/// the mocked type's declaration, with a note at each of `receivers`, the field's, then the reader.
			case publicMockHandsOptionalWrapperOfRequiredValue(label: String, field: SeamSignature.Hole.Field, receivers: [SeamError.Receiver], remedy: SeamError.LabelCollisionRemedy, mockedTypeDeclarationLocation: Dependency.DeclarationLocation?)
			/// The places of the hole's case, nested by type, are reached from both the inner seam's plain root enum and its
			/// `@Sendable` one, and the one fill of the case builds `place`, a place `callerModule` cannot fill, or passes one up,
			/// whose case would carry the scope value of either root enum.
			case placeInsideFillOfCaseOfBothRootEnums(place: PlaceInsideFill, callerModule: ModuleIdentity, seamModule: ModuleIdentity)
		}

		/// A place a fill's tree builds: the type that declares it, and the property.
		struct PlaceInsideFill {
			let ownerType: TypeDescription
			let property: Property
			let instantiatedType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
		}

		let hole: SeamSignature.Hole
		let kind: Kind

		/// Whether each round of a loop makes the value anew that the fill reads, behind a `@Sendable` builder, which can't be handed it.
		var losesValueOfRoundBehindSendableBuilder: Bool {
			if case .declarationBoundOnCycleReentry = kind {
				hole.isSendable
			} else if case .fieldHeldOnlyOptionally(_, _, _, isMadeInEachRound: true) = kind {
				hole.isSendable
			} else {
				false
			}
		}

		/// Whether the finding is reported where a type of the fill's tree reads or builds a value, not at the declaration of a
		/// library type.
		var standsInFill: Bool {
			switch kind {
			case .fieldNotReadable,
			     .fieldHeldOnlyOptionally,
			     .fieldHeldOnSomeWaysOnly,
			     .declarationHiddenByField,
			     .sendableWrapperReadBesidePlainMemo,
			     .declarationBoundOnCycleReentry,
			     .leftNilOnCycleReentry,
			     .declarationBoundAfterSite,
			     .receivesInstantiatorBuildingSite,
			     .declarationBoundOnPathToReenteringCall,
			     .fieldOfReenteringPlace,
			     .closesCycleInSeamTree:
				true
			case .fieldFormsDifferBetweenPlaces,
			     .parameterReceivedInAnotherForm,
			     .publicMockHandsOptionalWrapperOfRequiredValue,
			     .placeInsideFillOfCaseOfBothRootEnums:
				false
			}
		}

		/// The receive in the fill's tree that the finding is about, by the type that receives and the label, or `nil` where it is
		/// about none. Of a library type's call, the type is the library type.
		var receive: (type: TypeDescription, label: String)? {
			switch kind {
			case let .fieldNotReadable(reader, _, _, _, _),
			     let .fieldHeldOnlyOptionally(reader, _, _, _),
			     let .fieldHeldOnSomeWaysOnly(reader, _, _),
			     let .declarationHiddenByField(reader, _, _, _),
			     let .sendableWrapperReadBesidePlainMemo(reader, _, _, _),
			     let .declarationBoundOnCycleReentry(reader, _, _),
			     let .declarationBoundAfterSite(reader, _, _),
			     let .receivesInstantiatorBuildingSite(reader, _, _),
			     let .declarationBoundOnPathToReenteringCall(reader, _, _, _, _, _),
			     let .fieldOfReenteringPlace(reader, _, _, _, _, _):
				(reader.type, reader.property.label)
			case let .parameterReceivedInAnotherForm(label, receivers, _, _, _),
			     let .publicMockHandsOptionalWrapperOfRequiredValue(label, _, receivers, _, _):
				receivers.last.map { ($0.declaringType, label) }
			case .leftNilOnCycleReentry,
			     .closesCycleInSeamTree,
			     .fieldFormsDifferBetweenPlaces,
			     .placeInsideFillOfCaseOfBothRootEnums:
				nil
			}
		}

		/// The places whose fills gave the finding, each as the call that fills it holds it. A message
		/// names one place for many: it merges findings (`merging(_:)`), reports one of the ways that close a cycle alike
		/// (`DependencyTreeGenerator.FillFindingsMerge`) and names the shortest way there (`namingShortestWay(readFrom:)`), which
		/// can be another library's place. A call hands `nil` at its own, so these are kept apart from what the message names.
		var filledPlaces: [FilledPlace] {
			filledPlacesOfFindingsStoodFor ?? [FilledPlace(hole: hole, name: ownPlace)]
		}

		/// `filledPlaces` where the finding stands for others or names another place than its own.
		fileprivate(set) var filledPlacesOfFindingsStoodFor: [FilledPlace]?

		/// A place, with the place its finding names (`ownPlace`).
		struct FilledPlace {
			let hole: SeamSignature.Hole
			let name: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace
		}

		/// What the first diagnostic says of `place` alone. A finding that names many places would else repeat all their names in
		/// the comment of each.
		func message(naming place: FilledPlace) -> String {
			var finding = self
			if mergedPlaces != nil {
				finding.mergedPlaces = [place.name]
				finding.siblingsLeadingToPlaces = []
			}
			return finding.sourceDiagnostics.prefix(1).map(\.message).joined()
		}

		/// Every place the finding holds for, which its message names, where the fills of several places give it (`merging(_:)`),
		/// or `nil` for the one place it names of its own (`ownPlace`).
		var mergedPlaces: [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace]?
		/// Whether the remedy that moves the fill of the finding's places names the type that fills them (`fillToMove`): one type
		/// has to fill every place the finding names.
		private(set) var namesFillToMove = true
		/// Where the finding names several places, the first declared of the properties each place's declaration has to stand
		/// before (`firstPropertyDeclaredBefore`), or `nil` where one of the places has none.
		var mergedPropertyDeclaredBefore: SeamSignature.Hole.DeclaredProperty?
		/// The places' properties that the message says to declare after the finding's declaration where it can't say to declare
		/// that one before them (`propertyToDeclareBefore`), in declaration order (`offeringToDeclarePlacesAfterwards(readFrom:)`).
		private(set) var propertiesToDeclareAfter = [SeamSignature.Hole.DeclaredProperty]()
		/// Where other findings say to declare one of `propertiesToDeclareAfter` after a later declaration, the last of those.
		private(set) var lastDeclarationBeforePlaces: Property?
		/// Where the reader's module can only build the finding's declaration beside what leads to the place
		/// (`receiveInstantiatorRemedies`), every other property of the declaration's type that leads to a place the finding
		/// names, in declaration order (`SeamPlaceWays.properties(of:leadingTo:)`): a library's file tells only the first that
		/// the declaration is built after. Empty where the types the module reads don't show them.
		private(set) var siblingsLeadingToPlaces = [SeamSignature.Hole.DeclaredProperty]()
		/// The properties that the declaration's type declares from the one it is built after on, and that the fills of the places
		/// in the declaration receive, in declaration order: the declaration can stand before that one if these stand before it
		/// too. `nil` where they can't, or where the module doesn't tell.
		private(set) var siblingsReceivedByFills: [Property]?
		/// The builder that has to be `Sendable` too for a loop to hand the place’s builder on
		/// (`plainBuilderOpeningSendableLoop(calledFrom:)`), with the library type that declares it, or `nil` where none has to be.
		private(set) var builderOpeningLoop: (property: Property, declaringType: TypeDescription)?
		/// Whether a sibling above the first of the properties that the declaration is built after has to have one that leads to
		/// a place the message names, so the library builds that one first wherever the declaration stands.
		private(set) var isPlaceBuiltForEarlierSibling = false
		/// Whether the type that fills the place can't move to the seam's module alone (`filledType`).
		private(set) var movesWithTypesItInstantiates = false
		/// For a cycle a fill closes on the seam's path, what makes two such findings one fix: the case, the closer, the
		/// declaration it closes on, and how many declarations of the path lie beneath that declaration. The places of one
		/// case reach the declaration along routes of their own, which only name a path; of those at one depth only the
		/// least route in source order is reported (`DependencyTreeGenerator.fillFindings`).
		var closer: Closer?

		struct Closer: Hashable {
			let caseKey: String
			let closingProperty: Property
			let closingType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			let closedOnDeclaration: ScopeGenerator.BuiltDeclaration
			let declarationsBeneath: Int?
			/// Whether a type of the fill’s tree receives `closingProperty` as it is declared.
			let isReceivedInFill: Bool
		}

		/// The place the message names of its own: for a declaration a seam binds on its path to a call whose builder it
		/// passes up, the place that call presents; for a declaration on the path to a call that builds a seam again, or a field
		/// of a place whose fill makes that call, the place of the fill that call is passed, which a caller filling a place
		/// inside it does not fill; and otherwise the place
		/// the fill fills.
		private var ownPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace {
			if case let .declarationBoundAfterSite(_, declaration, _) = kind, case let .boundByPassingUpSeam(_, _, place) = declaration.reason {
				place
			} else if case let .declarationBoundOnPathToReenteringCall(_, _, _, reenteredPlace, _, _) = kind {
				reenteredPlace
			} else if case let .fieldOfReenteringPlace(_, _, _, reenteredPlace, _, _) = kind {
				reenteredPlace
			} else {
				SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(hole)
			}
		}

		/// The type that fills the place, where the message can say to move it to the seam's module.
		private var filledType: TypeDescription? {
			switch kind {
			case let .fieldNotReadable(reader, _, _, _, _),
			     let .fieldHeldOnlyOptionally(reader, _, _, _),
			     let .fieldHeldOnSomeWaysOnly(reader, _, _),
			     let .declarationHiddenByField(reader, _, _, _),
			     let .sendableWrapperReadBesidePlainMemo(reader, _, _, _),
			     let .declarationBoundOnCycleReentry(reader, _, _),
			     let .declarationBoundAfterSite(reader, _, _),
			     let .receivesInstantiatorBuildingSite(reader, _, _),
			     let .declarationBoundOnPathToReenteringCall(reader, _, _, _, _, _),
			     let .fieldOfReenteringPlace(reader, _, _, _, _, _):
				reader.filledType
			case let .leftNilOnCycleReentry(filledType, _, _, _):
				filledType
			case let .closesCycleInSeamTree(_, closingType, _, fillAncestors, _, _, _):
				fillAncestors.first?.builtType ?? closingType
			case .fieldFormsDifferBetweenPlaces,
			     .parameterReceivedInAnotherForm,
			     .publicMockHandsOptionalWrapperOfRequiredValue,
			     .placeInsideFillOfCaseOfBothRootEnums:
				nil
			}
		}

		/// The property on the way to the finding's own place that its declaration stands after in the declaring type: `nil` where
		/// the declaration already stands before it, as where its tree waits for that property.
		fileprivate var ownPropertyDeclaredBefore: SeamSignature.Hole.DeclaredProperty? {
			guard case let .declarationBoundAfterSite(_, declaration, _) = kind,
			      case .other = declaration.reason,
			      let declarationLocation = declaration.declarationLocation,
			      let next = hole.declaredSitePath.first(where: { $0.property == declaration.builtAfter && $0.declaringType == declaration.declaringType }),
			      let nextLocation = next.declarationLocation,
			      nextLocation.filePath == declarationLocation.filePath,
			      Dependency.DeclarationLocation.precedesInSourceOrder(nextLocation, declarationLocation)
			else { return nil }
			return next
		}

		/// The first property that leads to a place the message names and that the finding's declaration stands after, or `nil`
		/// where one of the places has none, where the library builds that property first anyway, and where a `@Sendable` function
		/// on the way to the place would read the declaration no more if that stood first.
		private var firstPropertyDeclaredBefore: SeamSignature.Hole.DeclaredProperty? {
			guard !isPlaceBuiltForEarlierSibling else {
				return nil
			}
			guard mergedPlaces == nil else {
				return mergedPropertyDeclaredBefore
			}
			guard let property = ownPropertyDeclaredBefore,
			      !hole.declaredSitePath.drop(while: { $0 != property }).contains(where: \.property.propertyType.isSendable)
			else { return nil }
			return property
		}

		/// The property the message says to declare the finding's declaration before, so that the library builds the declaration
		/// first and hands it to the place: `nil` where its tree receives a label no type above the seam holds, since that may
		/// be the property itself or a sibling that waits for it. Where only the fills of the places in its tree receive such a
		/// label, the declaring type tells whether it is one of these (`siblingsReceivedByFills`).
		private var propertyToDeclareBefore: SeamSignature.Hole.DeclaredProperty? {
			guard case let .declarationBoundAfterSite(_, declaration, _) = kind,
			      declaration.isBuildableAboveSeam || siblingsReceivedByFills != nil
			else { return nil }
			return firstPropertyDeclaredBefore
		}

		/// `findings`, where those that say to declare one place after different declarations all name the last of these, since
		/// moving the place behind each in turn could leave it before another.
		static func namingLastDeclarationBeforePlaces(_ findings: [FillFinding]) -> [FillFinding] {
			var lastDeclarationByProperty = [SeamSignature.Hole.DeclaredProperty: SeamSignature.Hole.UncarriedDeclaration]()
			func later(_ declaration: SeamSignature.Hole.UncarriedDeclaration, _ other: SeamSignature.Hole.UncarriedDeclaration?) -> SeamSignature.Hole.UncarriedDeclaration {
				guard let other, Dependency.DeclarationLocation.precedesInSourceOrder(declaration.declarationLocation, other.declarationLocation) else { return declaration }
				return other
			}
			for finding in findings {
				guard case let .declarationBoundAfterSite(_, declaration, _) = finding.kind else { continue }
				for property in finding.propertiesToDeclareAfter {
					lastDeclarationByProperty[property] = later(declaration, lastDeclarationByProperty[property])
				}
			}
			return findings.map { finding in
				guard case let .declarationBoundAfterSite(_, declaration, _) = finding.kind, !finding.propertiesToDeclareAfter.isEmpty else { return finding }
				var finding = finding
				finding.lastDeclarationBeforePlaces = finding.propertiesToDeclareAfter.reduce(declaration) { later($0, lastDeclarationByProperty[$1]) }.property
				return finding
			}
		}

		/// The places the message names, in the order of their types, then their labels.
		var namedPlaces: [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace] {
			mergedPlaces ?? [ownPlace]
		}

		/// The type that the remedy `remedyOfMovingFills` names, where the finding's own place is the one that type fills. A place
		/// that a call on the way back opens again is always another one.
		private var fillToMove: TypeDescription? {
			guard case let .declarationBoundAfterSite(reader, _, _) = kind, ownPlace.isPresentation(of: hole) else { return nil }
			return reader.filledType
		}

		/// The finding with no place named: two findings whose diagnostics differ only in the places they name print the same
		/// without them. Where a diagnostic is reported doesn't follow the places it names.
		var withoutPlaces: FillFinding {
			var finding = self
			finding.mergedPlaces = []
			finding.namesFillToMove = false
			finding.mergedPropertyDeclaredBefore = nil
			finding.propertiesToDeclareAfter = []
			finding.siblingsLeadingToPlaces = []
			return finding
		}

		/// `findings`, whose diagnostics differ only in the places they name, as one finding that names the places of all, each
		/// once, in the order of their types, then their labels: the finding that comes first in source order, which decides
		/// nothing it prints. So one diagnostic names every place it holds for, and what it names never depends on the order the
		/// findings are recorded in, nor on where each place is declared. `nil` for no findings.
		static func merging(_ findings: [FillFinding]) -> FillFinding? {
			// A finding alone is not printed, since it is compared with none.
			guard findings.count > 1, var merged = findings.map(Printed.init).min(by: { $0.precedesInSourceOrder($1) })?.finding else { return findings.first }
			let places = findings.flatMap(\.namedPlaces)
			GenerationWork.record(places.count, by: .mergingFillFindings)
			merged.mergedPlaces = eachPlaceOnce(places)
			merged.namesFillToMove = merged.fillToMove != nil && findings.allSatisfy { $0.namesFillToMove && $0.fillToMove == merged.fillToMove }
			merged.filledPlacesOfFindingsStoodFor = findings.flatMap(\.filledPlaces)
			// Before the first of them, the declaration is before every one, with the siblings that stand from that one on.
			let moves = findings.compactMap { finding in finding.firstPropertyDeclaredBefore.map { (property: $0, siblings: finding.siblingsReceivedByFills) } }
			let first = moves.min { Dependency.DeclarationLocation.precedesInSourceOrder($0.property.declarationLocation, $1.property.declarationLocation) }
			merged.mergedPropertyDeclaredBefore = moves.count < findings.count ? nil : first?.property
			merged.siblingsReceivedByFills = first?.siblings
			merged.propertiesToDeclareAfter = findings.contains(where: \.propertiesToDeclareAfter.isEmpty) ? [] : Self.inDeclarationOrder(findings.flatMap(\.propertiesToDeclareAfter))
			merged.siblingsLeadingToPlaces = Self.inDeclarationOrder(findings.flatMap(\.siblingsLeadingToPlaces))
			return merged
		}

		/// `siblings`, properties of one type, each once, in declaration order.
		private static func inDeclarationOrder(_ siblings: [SeamSignature.Hole.DeclaredProperty]) -> [SeamSignature.Hole.DeclaredProperty] {
			siblings.uniqued().sorted { Dependency.DeclarationLocation.precedesInSourceOrder($0.declarationLocation, $1.declarationLocation) }
		}

		/// `places`, each once, in the order of their types, then their labels.
		static func eachPlaceOnce(_ places: [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace]) -> [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace] {
			var placesOnce = [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace]()
			for place in places.sorted(by: { $0.nameOrder.lexicographicallyPrecedes($1.nameOrder) }) where placesOnce.last?.nameOrder != place.nameOrder {
				placesOnce.append(place)
			}
			return placesOnce
		}

		/// What identifies the finding: its kind and where it is reported, and, for a label the seam's tree receives in two
		/// forms, which the seam reports per label at its own declaration, the label. `diagnostics` is what the finding prints,
		/// which its caller has at hand, since printing a finding takes time that grows with its text.
		func key(printing diagnostics: [SourceDiagnostic]) -> String {
			let location = diagnostics.first?.location.map(\.identity) ?? ""
			if case let .parameterReceivedInAnotherForm(label, _, _, _, _) = kind {
				return "\(kindName) \(location) \(label)"
			} else if case let .publicMockHandsOptionalWrapperOfRequiredValue(label, _, _, _, _) = kind {
				return "\(kindName) \(location) \(label)"
			} else {
				return "\(kindName) \(location)"
			}
		}

		/// Whether this finding comes before `other`: by where each of its diagnostics is reported, then where the place it
		/// names is declared, then where each declaration of the path to that place is, then by kind, so the order of two at one
		/// location never depends on a name; it chooses nothing, and follows the file of each place. A seam that builds one type
		/// under two parents reaches one place through two paths that differ only in the declarations along them, so the
		/// path orders them, and of two that close one cycle the one with the shorter way beneath the fill comes first
		/// (`lengthOfWayBeneathFill`). Their messages break only a tie between findings that print the same.
		func precedesInSourceOrder(_ other: FillFinding) -> Bool {
			Printed(self).precedesInSourceOrder(Printed(other))
		}

		/// `findings` without those that advise a reader to receive the value only if available where another place is refused to
		/// the same reader however it receives the value: the advice would leave the other error standing. Where a place’s fill opens a
		/// library type again, one place of the reader can be refused for that and another for the loop it makes: the first error
		/// names the calls that make the loop, so the second one tells nothing new. Nor does the error of a place inside the fill of a
		/// `Sendable` builder, whose function binds the value outside, where the builder’s own place is refused for it: filling that
		/// place in the library, as its error advises, brings what the fill holds along.
		static func leavingOutUselessAdvice(_ findings: [FillFinding]) -> [FillFinding] {
			struct Receive: Hashable {
				let label: String
				let type: TypeDescription
			}
			/// A value that a reader gets from outside the function that builds `functionProperty`.
			struct ValueOutsideFunction: Hashable {
				let receive: Receive
				let declaringType: TypeDescription
				let functionProperty: Property
			}
			func valueOutsideFunction(of finding: FillFinding) -> ValueOutsideFunction? {
				if case let .declarationBoundAfterSite(reader, declaration, _) = finding.kind,
				   case let .boundOutsideSendableFunction(functionProperty, _, _, _, _) = declaration.reason
				{
					ValueOutsideFunction(receive: Receive(label: reader.property.label, type: reader.type), declaringType: declaration.declaringType, functionProperty: functionProperty)
				} else {
					nil
				}
			}
			var valuesRefusedAtFunctionsPlace = Set<ValueOutsideFunction>()
			var receivesRefusedInAnyForm = Set<Receive>()
			var receivesHeldOnlyOptionally = Set<Receive>()
			var receivesLosingValueOfRound = Set<Receive>()
			var typesDeclaringCarriedValues = [Receive: Set<TypeDescription>]()
			for finding in findings {
				if case let .declarationBoundAfterSite(reader, _, _) = finding.kind {
					receivesRefusedInAnyForm.insert(Receive(label: reader.property.label, type: reader.type))
					if let value = valueOutsideFunction(of: finding), value.functionProperty == finding.hole.property {
						valuesRefusedAtFunctionsPlace.insert(value)
					}
				} else if case let .fieldOfReenteringPlace(reader, _, carried, _, _, _) = finding.kind {
					typesDeclaringCarriedValues[Receive(label: reader.property.label, type: reader.type), default: []].formUnion(carried.map(\.field.declaringType))
				} else if case let .fieldHeldOnlyOptionally(reader, _, _, _) = finding.kind {
					receivesHeldOnlyOptionally.insert(Receive(label: reader.property.label, type: reader.type))
					if finding.losesValueOfRoundBehindSendableBuilder {
						receivesLosingValueOfRound.insert(Receive(label: reader.property.label, type: reader.type))
					}
				}
			}
			return findings.filter { finding in
				if case let .fieldHeldOnSomeWaysOnly(reader, _, _) = finding.kind {
					!receivesRefusedInAnyForm.contains(Receive(label: reader.property.label, type: reader.type))
				} else if case let .declarationBoundOnCycleReentry(reader, declaration, _) = finding.kind {
					// Where a read that may be `nil` gets the value of each round, the type that takes it only as an optional keeps it from
					// every place of the reader. A finding that keeps its place an error goes only where another one stays that does.
					typesDeclaringCarriedValues[Receive(label: reader.property.label, type: reader.type)]?.contains(declaration.declaringType) != true
						&& !(declaration.isHandedToOptionalReads && (finding.losesValueOfRoundBehindSendableBuilder ? receivesLosingValueOfRound : receivesHeldOnlyOptionally).contains(Receive(label: reader.property.label, type: reader.type)))
				} else if let value = valueOutsideFunction(of: finding), value.functionProperty != finding.hole.property {
					!valuesRefusedAtFunctionsPlace.contains(value)
				} else {
					true
				}
			}
		}

		/// `findings` in source order (`precedesInSourceOrder`), each printed once at most.
		static func inSourceOrder(_ findings: [FillFinding]) -> [FillFinding] {
			findings.map(Printed.init).sorted { $0.precedesInSourceOrder($1) }.map(\.finding)
		}

		/// `findings`, each with the position of the root it is of, in source order (`precedesInSourceOrder`), each printed once
		/// at most.
		static func inSourceOrder(_ findings: [(root: Int, finding: FillFinding)]) -> [(root: Int, finding: FillFinding)] {
			findings.map { (root: $0.root, printed: Printed($0.finding)) }.sorted { $0.printed.precedesInSourceOrder($1.printed) }.map { (root: $0.root, finding: $0.printed.finding) }
		}

		/// A finding with what it prints and where it is ordered, so that comparing it with many others prints it once. A cycle
		/// a fill closes is ordered without what it prints, so it is printed only to break a tie.
		private struct Printed {
			init(_ finding: FillFinding) {
				GenerationWork.record(1, by: .printingFillFindingsToOrder)
				self.finding = finding
				let reported: [Dependency.DeclarationLocation?]
				if case let .closesCycleInSeamTree(_, _, declarationLocation, _, _, _, _) = finding.kind {
					diagnostics = nil
					reported = [declarationLocation]
				} else {
					let printed = finding.sourceDiagnostics
					diagnostics = printed
					reported = printed.map(\.location)
				}
				locations = reported + [finding.hole.declarationLocation] + finding.hole.declaredSitePath.map(\.declarationLocation)
			}

			let finding: FillFinding
			private let diagnostics: [SourceDiagnostic]?
			/// Where each diagnostic of the finding is reported, then where its place and each declaration of the path to that
			/// place are declared. For a cycle a fill closes only the first diagnostic counts, and the path is the one the
			/// library's file tells: which of many cycles are named by a searched way follows this order, so it can't follow what
			/// a way tells.
			private let locations: [Dependency.DeclarationLocation?]

			func precedesInSourceOrder(_ other: Printed) -> Bool {
				guard locations.elementsEqual(other.locations) else {
					return locations.lexicographicallyPrecedes(other.locations, by: Dependency.DeclarationLocation.precedesInSourceOrder)
				}
				guard finding.kindName == other.finding.kindName else { return finding.kindName < other.finding.kindName }
				let (length, otherLength) = (finding.lengthOfWayBeneathFill, other.finding.lengthOfWayBeneathFill)
				guard length == otherLength else { return length < otherLength }
				return SourceDiagnostic.precedesInSourceOrder(diagnostics ?? finding.sourceDiagnostics, other.diagnostics ?? other.finding.sourceDiagnostics)
			}
		}

		/// For a cycle a fill closes, how many types stand on its way beneath the fill, the fill's own and those the message
		/// leaves out counted, so of two findings of one cycle the one with the shorter way comes first; 0 for a finding of
		/// another kind.
		private var lengthOfWayBeneathFill: Int {
			if case let .closesCycleInSeamTree(_, _, _, fillAncestors, _, _, _) = kind {
				fillAncestors.reduce(0) { $0 + 1 + $1.unnamedTypesAboveCount }
			} else {
				0
			}
		}

		/// This finding, where it is of a cycle a fill closes on the way to its place, named by the shortest way there through
		/// the declaration it closes on, with a note at each declaration it repeats (`SeamPlaceWays.closedWay(to:through:among:isSearched:)`):
		/// the library's file tells one way alone. Two that differ only in how far above the place that declaration stands then
		/// have equal closers, and are one finding once merged. `closedWays` holds the ways of the findings named before, so
		/// findings are named in source order (`precedesInSourceOrder(_:)`). A declaration bound after its place is named with
		/// every sibling that leads there too (`siblingsLeadingToPlaces`).
		func namingShortestWay(readFrom closedWays: inout ClosedWays) -> FillFinding {
			var named = namingShortestWayOrOrder(readFrom: &closedWays)
			named.movesWithTypesItInstantiates = filledType.map(closedWays.placeWays.instantiatesTypesOnlyItsCallersSee) ?? false
			return named
		}

		/// `namingShortestWay(readFrom:)`, less what moves with the type that fills the place.
		private func namingShortestWayOrOrder(readFrom closedWays: inout ClosedWays) -> FillFinding {
			guard case let .closesCycleInSeamTree(closingProperty, closingType, declarationLocation, fillAncestors, _, _, seamModule) = kind,
			      let closer
			else { return namingSiblings(readFrom: closedWays.placeWays).lookingForSiblingWithPlace(readFrom: closedWays.placeWays).lookingForSiblingsReceivedByFills(readFrom: closedWays.placeWays).offeringToDeclarePlacesAfterwards(readFrom: closedWays.placeWays).namingBuilderOpeningLoop(readFrom: closedWays.placeWays) }
			let namedCloser = Closer(
				caseKey: closer.caseKey,
				closingProperty: closer.closingProperty,
				closingType: closer.closingType,
				declarationLocation: closer.declarationLocation,
				closedOnDeclaration: closer.closedOnDeclaration.identity,
				declarationsBeneath: nil,
				isReceivedInFill: closer.isReceivedInFill,
			)
			guard let (namedHole, way) = closedWays.way(to: hole, closedBy: namedCloser) else { return self }
			var named = FillFinding(
				hole: namedHole,
				kind: .closesCycleInSeamTree(
					closingProperty: closingProperty,
					closingType: closingType,
					declarationLocation: declarationLocation,
					fillAncestors: fillAncestors,
					way: way,
					closesOnOwnerOfHole: closer.closedOnDeclaration.concreteType == namedHole.ownerType,
					seamModule: seamModule,
				),
				closer: namedCloser,
			)
			named.filledPlacesOfFindingsStoodFor = filledPlaces
			return named
		}

		/// The ways that the module's errors name for the cycles its fills close, each found once for all the roots that fill
		/// the place, and searched for the first `SeamPlaceWays.mostSearchedClosedWays` alone, each with the place it leads to.
		/// Where each root's error stands alone, that many are searched for each (`countSearchesAnew()`), so what a root's
		/// error tells doesn't follow the roots named before it, though each way is still found once.
		struct ClosedWays {
			init(placeWays: SeamPlaceWays) {
				self.placeWays = placeWays
			}

			mutating func way(to hole: SeamSignature.Hole, closedBy closer: Closer) -> (hole: SeamSignature.Hole, way: SeamPlaceWays.ClosedWay)? {
				let isSearched = searchedClosers.contains(closer) || searchedClosers.count < SeamPlaceWays.mostSearchedClosedWays
				if isSearched {
					searchedClosers.insert(closer)
				}
				let request = Request(closer: closer, isSearched: isSearched)
				if let known = wayByRequest[request] {
					return known
				} else {
					let library = hole.scopeSeamType
					placeWays.findStepsForReceivers(ofPublicMockOf: library)
					var ways = waysByLibrary[library] ?? placeWays.ways(from: library)
					defer { waysByLibrary[library] = ways }
					let found = placeWays.closedWay(to: hole, through: closer.closedOnDeclaration, among: &ways, isSearched: isSearched).map { way in
						(placeWays.place(way.declaredPath, leadsTo: hole), way)
					}
					// A cycle without a way is remembered too, and not searched again for the next root.
					wayByRequest.updateValue(found, forKey: request)
					return found
				}
			}

			/// Counts the closers searched for from none again, for the next root whose error stands alone.
			mutating func countSearchesAnew() {
				searchedClosers.removeAll(keepingCapacity: true)
			}

			/// A closer, and whether its way is searched for or the one the library's file tells.
			private struct Request: Hashable {
				let closer: Closer
				let isSearched: Bool
			}

			fileprivate private(set) var placeWays: SeamPlaceWays
			private var waysByLibrary = [TypeDescription: SeamPlaceWays.LibraryWays]()
			private var searchedClosers = Set<Closer>()
			private var wayByRequest = [Request: (hole: SeamSignature.Hole, way: SeamPlaceWays.ClosedWay)?]()
		}

		/// The finding with `siblingsLeadingToPlaces`, where its message names them.
		private func namingSiblings(readFrom placeWays: SeamPlaceWays) -> FillFinding {
			guard case let .declarationBoundAfterSite(_, declaration, _) = kind,
			      ScopeGenerator.isBuilder(declaration.property),
			      !declaration.isBuildableAboveSeam,
			      !declaration.holdsPlaceFilledElsewhere,
			      declaration.builtAfter != nil
			else { return self }
			var finding = self
			finding.siblingsLeadingToPlaces = Self.inDeclarationOrder(namedPlaces.flatMap { placeWays.properties(of: declaration.declaringType, leadingTo: $0) })
				.filter { $0.property != declaration.property }
			return finding
		}

		/// The finding with `isPlaceBuiltForEarlierSibling`. Of a sibling with a type that the module doesn't see it can't tell, and
		/// the message stays.
		private func lookingForSiblingWithPlace(readFrom placeWays: SeamPlaceWays) -> FillFinding {
			guard case let .declarationBoundAfterSite(_, declaration, _) = kind,
			      let builtAfter = firstPropertyDeclaredBefore?.property
			else { return self }
			let declaringType = declaration.declaringType
			var finding = self
			finding.isPlaceBuiltForEarlierSibling = placeWays.waits(
				for: Set([builtAfter.label] + namedPlaces.lazy.filter { $0.ownerType == declaringType }.map(\.property.label)),
				toBuild: Array(placeWays.instantiatedDependencies(of: declaringType).prefix { $0.property != builtAfter }),
				of: declaringType,
				countingUnseenTypes: false,
			)
			return finding
		}

		/// The finding with `siblingsReceivedByFills`, where the module sees the fills of the places in its declaration. A sibling
		/// can move only where its type, which the module sees, declares nothing that it could wait for. Work: the declaring
		/// type's own properties, once.
		private func lookingForSiblingsReceivedByFills(readFrom placeWays: SeamPlaceWays) -> FillFinding {
			guard case let .declarationBoundAfterSite(_, declaration, _) = kind,
			      !declaration.labelsOnlySeamHolds.isEmpty,
			      !declaration.holdsPlaceFilledElsewhere,
			      let builtAfter = firstPropertyDeclaredBefore?.property
			else { return self }
			let laterSiblings = placeWays.instantiatedDependencies(of: declaration.declaringType).drop { $0.property != builtAfter }
			let receivedSiblings = laterSiblings.filter { declaration.labelsOnlySeamHolds.contains($0.property.label) }
			guard !laterSiblings.isEmpty,
			      receivedSiblings.allSatisfy({ $0.property != builtAfter && placeWays.buildsFromNothing($0) })
			else { return self }
			var finding = self
			finding.siblingsReceivedByFills = receivedSiblings.map(\.property)
			return finding
		}

		/// The finding with `propertiesToDeclareAfter`, where the type of its declaration declares every place the message names
		/// before it, and builds the declaration first for certain once they stand after it: no type in the tree of the declaration,
		/// or of a sibling between the two, those that fill places included, receives one of them
		/// (`SeamPlaceWays.waits(for:toBuild:of:countingUnseenTypes:)`), and it helps the declaration to stand first at all
		/// (`firstPropertyDeclaredBefore`).
		private func offeringToDeclarePlacesAfterwards(readFrom placeWays: SeamPlaceWays) -> FillFinding {
			guard case let .declarationBoundAfterSite(_, declaration, _) = kind,
			      firstPropertyDeclaredBefore != nil
			else { return self }
			let declaringType = declaration.declaringType
			let namedProperties = Set(namedPlaces.lazy.filter { $0.ownerType == declaringType }.map(\.property))
			let dependencies = placeWays.instantiatedDependencies(of: declaringType)
			let earlierDependencies = dependencies.prefix { $0.property != declaration.property }
			let places = earlierDependencies.filter { namedProperties.contains($0.property) }
			let siblingsBuiltFirst = dependencies.prefix(earlierDependencies.count + 1).drop { !namedProperties.contains($0.property) }.filter { !namedProperties.contains($0.property) }
			guard places.count == namedPlaces.count, !placeWays.waits(for: Set(places.map(\.property.label)), toBuild: siblingsBuiltFirst, of: declaringType, countingUnseenTypes: true) else { return self }
			var finding = self
			finding.propertiesToDeclareAfter = places.map { SeamSignature.Hole.DeclaredProperty(property: $0.property, declaringType: declaringType, declarationLocation: $0.declarationLocation) }
			return finding
		}

		/// The finding with `builderOpeningLoop`, where a library type declares that builder. A type of another module that isn’t a
		/// library is built by the library that leads to it, which hands the place’s builder on as it is.
		private func namingBuilderOpeningLoop(readFrom placeWays: SeamPlaceWays) -> FillFinding {
			guard case let .declarationBoundAfterSite(_, _, seamModule) = kind,
			      let opening = hole.plainBuilderOpeningSendableLoop(calledFrom: seamModule.moduleName),
			      placeWays.isLibrary(opening.declaringType)
			else { return self }
			var finding = self
			finding.builderOpeningLoop = opening
			return finding
		}

		/// The kind's name, which orders findings that tie on every location, and which tests count findings by.
		var kindName: String {
			switch kind {
			case .fieldNotReadable:
				"fieldNotReadable"
			case .fieldHeldOnlyOptionally:
				"fieldHeldOnlyOptionally"
			case .fieldHeldOnSomeWaysOnly:
				"fieldHeldOnSomeWaysOnly"
			case .declarationHiddenByField:
				"declarationHiddenByField"
			case .sendableWrapperReadBesidePlainMemo:
				"sendableWrapperReadBesidePlainMemo"
			case .declarationBoundOnCycleReentry:
				"declarationBoundOnCycleReentry"
			case .leftNilOnCycleReentry:
				"leftNilOnCycleReentry"
			case .declarationBoundAfterSite:
				"declarationBoundAfterSite"
			case .receivesInstantiatorBuildingSite:
				"receivesInstantiatorBuildingSite"
			case .declarationBoundOnPathToReenteringCall:
				"declarationBoundOnPathToReenteringCall"
			case .fieldOfReenteringPlace:
				"fieldOfReenteringPlace"
			case .closesCycleInSeamTree:
				"closesCycleInSeamTree"
			case .fieldFormsDifferBetweenPlaces:
				"fieldFormsDifferBetweenPlaces"
			case .parameterReceivedInAnotherForm:
				"parameterReceivedInAnotherForm"
			case .publicMockHandsOptionalWrapperOfRequiredValue:
				"publicMockHandsOptionalWrapperOfRequiredValue"
			case .placeInsideFillOfCaseOfBothRootEnums:
				"placeInsideFillOfCaseOfBothRootEnums"
			}
		}

		var sourceDiagnostics: [SourceDiagnostic] {
			// Every place the finding holds for, which may be cases of one builder or of several, of one seam or of several.
			let places = namedPlaces
			let namesSeveralSeams = Set(places.map(\.seamType.asSource)).count > 1
			// A place in a scope enum is named by its case's name too, beside its builder, never qualified by a generated type,
			// and, where the places are several seams', by the seam whose tree holds it.
			func placeDescription(of place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace, namingSeam: Bool) -> String {
				"`\(place.ownerType.asSource)`’s `\(place.property.asSource)`\(place.caseName.map { " (`\($0)` of `\(place.builderLabel)`)" } ?? "")\(namingSeam ? " in `\(place.seamType.asSource)`’s tree" : "")"
			}
			func builderDescription(of hole: SeamSignature.Hole) -> String {
				"the builder for \(placeDescription(of: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(hole), namingSeam: false))"
			}
			/// `items`, joined as a sentence lists them, each once: places that differ only in what an item leaves out are next
			/// to each other in `nameOrder`.
			func listed(_ items: [String]) -> String {
				var distinctItems = [String]()
				for item in items where distinctItems.last != item {
					distinctItems.append(item)
				}
				return distinctItems.count > 2 ? distinctItems.dropLast().joined(separator: ", ") + ", and " + (distinctItems.last ?? "") : distinctItems.joined(separator: " and ")
			}
			/// `items`, each once, joined as a sentence offers alternatives.
			func listedAlternatives(_ items: [String]) -> String {
				items.count > 2 ? items.dropLast().joined(separator: ", ") + ", or " + (items.last ?? "") : items.joined(separator: " or ")
			}
			// A seam takes one builder per label, so places of several seams are cases of several builders.
			let namesSeveralBuilders = Set(places.map { "\($0.seamType.asSource) \($0.builderLabel)" }).count > 1
			let namedBuilders = "the builder\(namesSeveralBuilders ? "s" : "") for \(listed(places.map { placeDescription(of: $0, namingSeam: namesSeveralSeams) }))"
			let builderPronoun = namesSeveralBuilders ? "them" : "it"
			let buildersPossessive = namesSeveralBuilders ? "builders’" : "builder’s"
			let builder = builderDescription(of: hole)
			let seamName = "`\(hole.scopeSeamType.asSource)`"
			func module(_ identity: ModuleIdentity) -> String {
				identity.moduleName.map { "module `\($0)`" } ?? "this module"
			}
			func builderOfDeclaration(_ declaration: SeamSignature.Hole.UncarriedDeclaration) -> String {
				declaration.declaringType == hole.scopeSeamType ? "\(seamName)’s dependency tree" : "`\(declaration.declaringType.asSource)`"
			}
			/// How `seam` binds `declaration` on its path to its call of `calledSeam`.
			func boundOnPathToCall(of declaration: SeamSignature.Hole.UncarriedDeclaration, seam: TypeDescription, calledSeams: String) -> String {
				if let parameterTakingType = declaration.parameterTakingType {
					"`\(parameterTakingType.asSource)`’s builder function takes as a parameter above `\(seam.asSource)`’s call of \(calledSeams), because a cycle inside `\(parameterTakingType.asSource)`’s tree passes it"
				} else if declaration.declaringType == seam {
					"`\(seam.asSource)` builds where it calls \(calledSeams)"
				} else {
					"`\(declaration.declaringType.asSource)` builds above `\(seam.asSource)`’s call of \(calledSeams)"
				}
			}
			/// What `calls`, made inside a fill, instantiate, named as written: `seamBuiltAgain` itself, or a seam that builds it
			/// again, such as one that passes its place up. Each list is in name order, which only presents it.
			func instantiatesAgain(_ calls: [(calledSeam: TypeDescription, label: String)], seamBuiltAgain: TypeDescription) -> String {
				let seamBuiltAgainName = seamBuiltAgain.asSource
				let directLabels = Set(calls.filter { $0.calledSeam.asSource == seamBuiltAgainName }.map(\.label)).sorted()
				let callsThroughOtherSeams = calls.filter { $0.calledSeam.asSource != seamBuiltAgainName }
				var parts = [String]()
				if !directLabels.isEmpty {
					parts.append("`\(seamBuiltAgainName)` again (\(listed(directLabels.map { "`\($0)`" })))")
				}
				if !callsThroughOtherSeams.isEmpty {
					let otherSeams = Set(callsThroughOtherSeams.map(\.calledSeam.asSource)).sorted()
					let otherLabels = Set(callsThroughOtherSeams.map(\.label)).sorted()
					parts.append("\(listed(otherSeams.map { "`\($0)`" })) (\(listed(otherLabels.map { "`\($0)`" }))), which \(otherSeams.count > 1 ? "instantiate" : "instantiates") `\(seamBuiltAgainName)` again")
				}
				return parts.joined(separator: " and ")
			}
			/// The remedy that lets the seam's tree build the place itself where `reader`'s tree already holds the type that
			/// fulfills it: another declaration beside that one would be the second that fulfills the place's type.
			func moveRemedy(of reader: Reader, to seamModule: ModuleIdentity) -> String {
				SeamAccessExplanation.moveRemedy(moving: reader.filledType, withTypesItInstantiates: movesWithTypesItInstantiates || reader.type != reader.filledType, toSeamModuleName: seamModule.moduleName)
			}
			/// The remedy that lets the seams' trees build the places the finding names themselves. Each is filled already, by the
			/// type that holds the reader where the finding's own place is the one that type fills (`fillToMove`), and otherwise by
			/// a type of another caller's fill, which the finding knows by what it fulfills alone. Where several types fill the
			/// places, all are told by what they fulfill, so none is picked by the order the findings came in.
			func remedyOfMovingFills(ofNamedPlacesFor reader: Reader, to seamModule: ModuleIdentity) -> String {
				namesFillToMove && fillToMove != nil
					? moveRemedy(of: reader, to: seamModule)
					: SeamAccessExplanation.moveRemedy(movingTypesThatFulfill: Set(namedPlaces.map(\.instantiatedType)), toSeamModuleName: seamModule.moduleName)
			}
			/// The remedy that declares `property`, a plain lazy wrapper, on `declaringTypes` in a form that a `@Sendable` function
			/// can capture.
			func lazyFormRemedy(for property: Property, declaredOn declaringTypes: String, isDeclaredOnce: Bool) -> String {
				let instantiatedType = property.typeDescription.asInstantiatedType
				let sendableForm = TypeDescription.simple(name: Dependency.sendableLazilyInstantiatedType, generics: [instantiatedType])
				return "declare `\(property.label)` on \(declaringTypes) as `\(instantiatedType.asSource)`, or, to keep it lazy where \(isDeclaredOnce ? "\(declaringTypes) instantiates" : "they instantiate") it, as `\(sendableForm.asSource)`, which needs \(Dependency.sendableLazilyInstantiatedVersions)"
			}
			/// What a type of the reader's module has to build beside a declaration of `declaringType` that is built after
			/// `builtAfter`: every property of that type that leads to a place the finding names, the first 20 by name and the
			/// rest by their count.
			func siblingsToMove(besides builtAfter: Property, of declaringType: TypeDescription) -> [String] {
				let siblings = siblingsLeadingToPlaces.isEmpty ? [builtAfter.label] : siblingsLeadingToPlaces.map(\.property.label)
				let unnamedCount = siblings.count - 20
				let named = siblings.prefix(20).map { "`\($0)`" }
				return unnamedCount > 0
					? named + ["\(unnamedCount) more \(unnamedCount > 1 ? "properties" : "property") of `\(declaringType.asSource)` that \(unnamedCount > 1 ? "lead" : "leads") to the same \(places.count > 1 ? "places" : "place")"]
					: named
			}
			/// The remedies for `reader`'s receive in a fill's tree of `declaration`, an instantiator the seam's tree instantiates.
			/// Where the seam's caller holds everything the instantiator's tree receives, a type above the seam can build it: a
			/// parameter of the seam is bound before every site, and the seam's caller, which fills the builder, holds it.
			/// Otherwise, where the declaration's type builds it after a property that leads to the place, the reader's module
			/// can build it and each property that leads there in one type of its own, which fills one hole in their place, so the
			/// reader is in the tree that builds the instantiator, unless a place of that tree is one a module whose fill the reader's does not see fills.
			/// Otherwise none moves the instantiator.
			func receiveInstantiatorRemedies(_ declaration: SeamSignature.Hole.UncarriedDeclaration, reader: Reader) -> [String] {
				if declaration.isBuildableAboveSeam {
					["instantiate `\(declaration.property.label)` on a type above \(seamName), and receive it on `\(declaration.declaringType.asSource)` in place of its @\(Dependency.Source.instantiatedRawValue) declaration, so that the caller’s tree builds it"]
				} else if let builtAfter = declaration.builtAfter, !declaration.holdsPlaceFilledElsewhere {
					["declare \(listed(["`\(declaration.property.label)`"] + siblingsToMove(besides: builtAfter, of: declaration.declaringType))) on one type of \(module(reader.fillingModule)) instead, and have `\(declaration.declaringType.asSource)` instantiate a protocol that type fulfills in their place, so that type’s tree builds \(siblingsLeadingToPlaces.count > 1 ? "them all" : "both")"]
				} else {
					[]
				}
			}
			switch kind {
			case let .fieldNotReadable(reader, field, callerModule, seamModule, requirement):
				let level = "`\(field.access.spelledOnGeneratedDeclaration)`"
				// A caller SafeDI is told no package of may be in the seam's package all the same.
				let packageNameRemedy = ModuleIdentity.packageNameRemedy(emitter: callerModule, declarer: seamModule, declaredLevel: field.access)
				let reach = if field.access == .package, let packageName = seamModule.packageName {
					callerModule.packageName == nil
						? "\(module(callerModule)) is not told it is in package `\(packageName)`"
						: "\(module(callerModule)) is not in package `\(packageName)`"
				} else {
					"\(module(callerModule)) is not \(module(seamModule))"
				}
				// How the field's type is proven, and what proves it as widely as the filler needs, as the shared formatter
				// explains a seam parameter's access. A filler is never in the seam's own module, which then has no hole.
				let neededLevel: AccessLevel = requirement == .public ? .public : .package
				let causeText = field.accessCause.map { " " + SeamAccessExplanation.causeSentence($0, receivers: []) } ?? ""
				var remedies = [String]()
				if let packageNameRemedy {
					remedies.append(packageNameRemedy)
				}
				remedies += SeamAccessExplanation.causeRemedies(field.accessCause, neededLevel: neededLevel)
				remedies.append("\(moveRemedy(of: reader, to: seamModule)), so \(seamName)’s tree builds it")
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which SafeDI hands \(namedBuilders) only at \(level) access, and \(reach).\(causeText) \(SeamAccessExplanation.joined(remedies))"),
				] + SeamAccessExplanation.declarationNotes(for: field.accessCause, neededLevel: neededLevel) + [
					SourceDiagnostic(severity: .note, location: field.declarationLocation, message: "`\(field.declaringType.asSource)` declares `\(field.property.asSource)` here."),
				]
			case let .fieldHeldOnSomeWaysOnly(reader, field, seamModule):
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which SafeDI hands \(namedBuilders) only on some of the ways on which \(seamName)’s tree builds `\(hole.ownerType.asSource)`. Receive it on `\(reader.type.asSource)` with `@\(Dependency.Source.receivedRawValue)(onlyIfAvailable: true) let \(field.property.asSource)`, or \(moveRemedy(of: reader, to: seamModule))."),
				]
			case let .fieldHeldOnlyOptionally(reader, field, seamModule, _):
				let readerRemedy = "receive it on `\(reader.type.asSource)` with `@\(Dependency.Source.receivedRawValue)(onlyIfAvailable: true) let \(field.property.asSource)`"
				// A field is optional where the reader requires it only for a reason the seam adds: a declaration that is
				// optional itself (a forwarded `x: X?`, an optional rename, a pass-through every receiver requires as `x: X?`)
				// leaves no value of the required type above the fill, which the received-property walk reports first. So the
				// seam takes the label only if available, or a builder function a lazy cycle closes on takes it optionally,
				// since no type in its body requires it; inline, the reader would be in that body and make it required.
				// The remedy names the type that receives the label: the seam itself may instantiate it, above another library type
				// whose tree receives it, and so has no receive to change.
				let receiverRemedy = "Declare `@\(Dependency.Source.receivedRawValue) let \(reader.property.asSource)` on `\(field.declaringType.asSource)`, or \(readerRemedy)."
				let cause = if let parameterTakingType = field.parameterTakingType {
					"since `\(parameterTakingType.asSource)`’s builder function takes it as a parameter, because a cycle inside `\(parameterTakingType.asSource)`’s tree passes it, and no type \(seamName)’s tree builds in that function requires `\(reader.property.asSource)`. \(readerRemedy.prefix(1).uppercased())\(readerRemedy.dropFirst()), or \(moveRemedy(of: reader, to: seamModule))."
				} else if let calledSeamType = field.seamParameterOrigin?.seamType, calledSeamType != hole.scopeSeamType {
					// The value is the parameter of a seam that this seam's tree calls, whose tree receives it only if available,
					// whatever this seam receives: a receive on this seam leaves the field as it is, and a type of this module that
					// fulfills the place would be handed the same optional.
					"since `\(calledSeamType.asSource)`’s tree receives it only if available. \(receiverRemedy)"
				} else if !field.isSeamParameter, field.isReceivedOnlyIfAvailable {
					// A type of this seam's tree makes the value, and a type beneath it takes it only if available
					// (`SeamPlacesValuesTaken`).
					"since `\(field.declaringType.asSource)`’s tree receives it only if available. \(receiverRemedy)"
				} else {
					"since \(seamName)’s tree receives it only if available. \(receiverRemedy)"
				}
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which SafeDI hands \(namedBuilders) only as `\(field.property.asSource)`, \(cause)"),
					SourceDiagnostic(severity: .note, location: field.declarationLocation, message: "`\(field.declaringType.asSource)` receives `\(field.property.asSource)` here."),
				]
			case let .declarationHiddenByField(reader, declaration, field, _):
				let receivingSeam = "`\(declaration.receivingSeam.asSource)`"
				// The seam receives the wrapper the declaration provides, required, as its tree receives the instance: a seam
				// whose tree receives one label in two forms, an optional and a required one, is rejected.
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(declaration.declaringType.asSource)` builds where it calls `\(declaration.calledSeam.asSource)`, but SafeDI hands \(namedBuilders) only its instance, `\(field.property.asSource)`, which \(receivingSeam)’s tree receives. Declare `@\(Dependency.Source.receivedRawValue) let \(declaration.property.asSource)` on \(receivingSeam), so SafeDI hands it to the builder\(namesSeveralBuilders ? "s" : "")."),
					SourceDiagnostic(severity: .note, location: declaration.declarationLocation, message: "`\(declaration.declaringType.asSource)` declares `\(declaration.property.asSource)` here."),
				]
			case let .sendableWrapperReadBesidePlainMemo(reader, memo, instanceReader, routes):
				let memoProperty = Property(label: memo.property.label, typeDescription: memo.memoType ?? memo.property.typeDescription)
				var seams = [String]()
				// safedi-source-rule: allow stringScan — `seams` is the `[String]` of seam names one error message lists, built only when the error is reported.
				for route in routes where !seams.contains("`\(route.seamType.asSource)`’s") {
					seams.append("`\(route.seamType.asSource)`’s")
				}
				let trees = seams.count > 1 ? "trees read" : "tree reads"
				// The reader requires the wrapper, so the value it receives instead is required too.
				let instance = reader.property.asLazilyInstantiatedInstanceProperty ?? instanceReader.property
				let builderTrees = seams.count > 1 ? "those builders’ trees receive" : "that builder’s tree receives"
				let wrapperRemedy = "receive `\(reader.property.asSource)` wherever \(builderTrees) `\(instanceReader.property.asSource)`"
				// Where the tree reads the label inside a `@Sendable` function, the fill binds the memo's value, which it creates where
				// the fill is handed its values struct: a reader of the value there would read one created before inline creates it.
				let remedy = memo.bindsMemo
					? "Receive `\(instance.asSource)` on `\(reader.type.asSource)`, or \(wrapperRemedy)."
					: "\(wrapperRemedy.prefix(1).uppercased())\(wrapperRemedy.dropFirst())."
				var diagnostics = [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which SafeDI hands \(namedBuilders) only as `\(memoProperty.asSource)`, since \(listed(seams)) \(trees) `\(reader.property.label)` outside a `@Sendable` function and `\(instanceReader.type.asSource)` receives its instance, `\(instanceReader.property.asSource)`. \(remedy)"),
					SourceDiagnostic(severity: .note, location: instanceReader.declarationLocation, message: "`\(instanceReader.type.asSource)` receives `\(instanceReader.property.asSource)` here."),
				]
				// Seams that build one type in their trees note its receive once.
				for route in routes {
					let note = SourceDiagnostic(severity: .note, location: route.receivedAt, message: "`\(route.receivingType.asSource)` receives `\(route.receivedProperty.asSource)` here.")
					if !diagnostics.contains(note) {
						diagnostics.append(note)
					}
				}
				return diagnostics
			case let .declarationBoundOnCycleReentry(reader, declaration, seamModule):
				let declaringType = "`\(declaration.declaringType.asSource)`"
				let closedOnDeclaringType = "`\(declaration.closedOnDeclaringType.asSource)`"
				let builtType = "`\(declaration.closedOnBuiltType.asSource)`"
				let between = "between where \(closedOnDeclaringType) instantiates `\(declaration.closedOnProperty.asSource)` and where `\(declaration.reenteringType.asSource)` instantiates it again"
				let declared = if let parameterTakingType = declaration.parameterTakingType {
					"which `\(parameterTakingType.asSource)`’s builder function takes as a parameter \(between), because a cycle inside `\(parameterTakingType.asSource)`’s tree passes it (\(declaringType) declares `\(declaration.property.asSource)`). Inline, the \(builtType) built again receives the `\(declaration.property.label)` that parameter is passed"
				} else {
					"which \(declaringType) declares \(between). Inline, the \(builtType) built again receives \(declaringType)’s `\(declaration.property.label)`"
				}
				// A cycle around a call of the seam the place came from reaches the builder only through what that seam receives.
				let receiveRemedy: String? = if declaration.placeIsInFurtherSendableFunction {
					nil
				} else if let calledSeamType = declaration.calledSeamType {
					"Declare `\(reader.receiveSpelling)` on `\(calledSeamType.asSource)`, so each \(builtType) passes its `\(calledSeamType.asSource)` the `\(declaration.property.label)` of its own level, which the builder is then handed"
				} else {
					"Declare `\(reader.receiveSpelling)` on \(builtType), so each \(builtType) receives the `\(declaration.property.label)` of its own level and hands it on"
				}
				let moveRemedy = moveRemedy(of: reader, to: seamModule)
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, \(declared), but SafeDI can hand \(namedBuilders) the `\(declaration.property.label)` of an earlier level of that cycle. \(receiveRemedy.map { "\($0), or \(moveRemedy)" } ?? moveRemedy.prefix(1).uppercased() + moveRemedy.dropFirst())."),
				] + (declaration.declarationLocation.map { [SourceDiagnostic(severity: .note, location: $0, message: "\(declaringType) declares `\(declaration.property.asSource)` here.")] } ?? [])
			case let .leftNilOnCycleReentry(filledType, declarationLocation, declaration, seamModule):
				let builtType = "`\(declaration.closedOnBuiltType.asSource)`"
				let moveRemedy = SeamAccessExplanation.moveRemedy(moving: filledType, withTypesItInstantiates: movesWithTypesItInstantiates, toSeamModuleName: seamModule.moduleName)
				return [
					SourceDiagnostic(severity: .error, location: declarationLocation, message: "SafeDI cannot call \(namedBuilders) everywhere: a cycle builds \(builtType) again inside a `@Sendable` function, which cannot read \(builderPronoun), so its value, `\(filledType.asSource)`, would be `nil` there. \(moveRemedy.prefix(1).uppercased())\(moveRemedy.dropFirst())."),
				]
			case let .declarationBoundAfterSite(reader, declaration, seamModule):
				// A parameter of a builder function a lazy cycle closes on is declared, as far as the reader is told, by the first
				// type in the function's body that receives it, and an alias by the type that receives it under its label.
				let isAlias = if case .boundOutsideSendableFunction(_, _, _, _, _?) = declaration.reason {
					true
				} else {
					false
				}
				let noteVerb = declaration.parameterTakingType == nil && !isAlias && !declaration.isBoundFromCallersArgument ? "declares" : "receives"
				let declarationNote = SourceDiagnostic(severity: .note, location: declaration.declarationLocation, message: "`\(declaration.declaringType.asSource)` \(noteVerb) `\(declaration.property.asSource)` here.")
				let pathScope = "`\(declaration.builtAfter?.label ?? "")`"
				// An instantiator the seam's tree builds after the site can move above the seam, or beside the place.
				var remedies = [String]()
				let moveRemedy = moveRemedy(of: reader, to: seamModule)
				if ScopeGenerator.isBuilder(declaration.property) {
					remedies += receiveInstantiatorRemedies(declaration, reader: reader)
				}
				remedies.append(moveRemedy)
				if let propertyToDeclareBefore {
					// A sibling that a fill of the declaration's places receives is built before it.
					let siblings = siblingsReceivedByFills ?? []
					let siblingsFirst = siblings.isEmpty ? "" : "\(listed(siblings.map { "`\($0.label)`" })) and then "
					remedies.append("declare \(siblingsFirst)`\(declaration.property.label)` before `\(propertyToDeclareBefore.property.label)` in `\(declaration.declaringType.asSource)`")
				} else if !propertiesToDeclareAfter.isEmpty {
					remedies.append("declare \(listed(propertiesToDeclareAfter.map { "`\($0.property.label)`" })) after `\((lastDeclarationBeforePlaces ?? declaration.property).label)` in `\(declaration.declaringType.asSource)`")
				}
				// What a message about a place built inside a `@Sendable` function, `functionProperty`'s, says of the values its
				// builder is handed, and the remedy every such message ends with when it has no other.
				func outside(_ functionProperty: Property) -> String {
					"outside the `@Sendable` function that builds `\(functionProperty.asSource)`, and SafeDI hands \(namedBuilders) only what that function binds."
				}
				let capitalizedMoveRemedy = "\(moveRemedy.prefix(1).uppercased())\(moveRemedy.dropFirst())."
				/// The remedy that forwards `property` into `function`, the `@Sendable` function that builds `functionProperty`,
				/// `again` where an enclosing type forwards it already. Only an instantiator is passed forwarded values, so a lazy
				/// wrapper becomes an instantiator of the type as well; a function no forwarded value reaches leaves only moving
				/// the type that fulfills the place. The macro warns of a forwarded wrapper, so a lazy one is forwarded as the value it
				/// builds, which a reader of the wrapper itself can't receive, and an instantiator isn't.
				func forwardingRemedy(of declaredProperty: Property, into functionProperty: Property, function: SeamSignature.Hole.UncarriedDeclaration.SendableFunction, again: Bool) -> String {
					let property: Property
					if declaredProperty.propertyType.isConstant {
						property = declaredProperty
					} else if declaredProperty.propertyType.isLazilyInstantiated, reader.property.propertyType.isConstant {
						property = Property(label: declaredProperty.label, typeDescription: declaredProperty.typeDescription.asInstantiatedType)
					} else {
						return capitalizedMoveRemedy
					}
					func forward(on builtType: TypeDescription) -> String {
						"Declare `@\(Dependency.Source.forwardedRawValue) let \(property.asSource)` on `\(builtType.asSource)`\(again ? " too" : "")"
					}
					return switch function {
					case let .instantiator(builtType):
						"\(forward(on: builtType)), so that function binds it, or \(moveRemedy)."
					case let .sendableLazyWrapper(builtType):
						"\(forward(on: builtType)), and `\(functionProperty.label)` as `\(TypeDescription.simple(name: Dependency.sendableInstantiatorType, generics: [builtType]).asSource)`, so that function binds it, or \(moveRemedy)."
					case .other:
						capitalizedMoveRemedy
					}
				}
				/// The remedy for the declaration, which the seam's tree instantiates outside `function`, the `@Sendable` function
				/// that builds `functionProperty`: where the seam declares it and a type above the seam can build it, the seam
				/// receives it, which the function's caller then reads; otherwise the type the function builds takes it forwarded.
				/// Receiving it on the seam reaches the place only where the seam declares the value itself: a type of its tree, or a
				/// seam it calls, that declares it still binds it outside the function, and a seam it calls carries its own receive
				/// of it in the struct its fill binds, so the place would get the same error.
				func instantiatedOutsideFunctionRemedy(functionProperty: Property, function: SeamSignature.Hole.UncarriedDeclaration.SendableFunction) -> String {
					if declaration.isBuildableAboveSeam, declaration.declaringType == hole.scopeSeamType {
						"Instantiate `\(declaration.property.label)` outside \(seamName) and declare `@\(Dependency.Source.receivedRawValue) let \(declaration.property.asSource)` on \(seamName), so the \(buildersPossessive) caller reads its own, or \(moveRemedy)."
					} else {
						forwardingRemedy(of: declaration.property, into: functionProperty, function: function, again: false)
					}
				}
				/// The message of a declaration `seam` binds on a path to calls that present the places the finding names, whose
				/// builders it passes up: each place itself, or the place a fill fills, when the reader is beneath a place inside
				/// that fill. Every part a place decides – the seams whose calls present them, the builders, each remedy – comes
				/// from every place named, so two findings that differ only in their places print alike and merge, and none is
				/// picked by where its place is declared.
				func boundByPassingUpSeamMessage(seam: TypeDescription) -> String {
					/// The seams whose trees hold `orderedPlaces`, each once, in the order of the places the message names, which a
					/// renaming of the types moves together.
					func seamsInPlaceOrder(_ orderedPlaces: [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace]) -> [String] {
						var seams = [String]()
						// safedi-source-rule: allow stringScan — `seams` is the `[String]` of seam names one error message lists, built only when the error is reported.
						for place in orderedPlaces where !seams.contains("`\(place.seamType.asSource)`") {
							seams.append("`\(place.seamType.asSource)`")
						}
						return seams
					}
					let calledSeams = listed(seamsInPlaceOrder(places))
					let moveRemedy = "\(remedyOfMovingFills(ofNamedPlacesFor: reader, to: seamModule)), so `\(seam.asSource)` fills the builder\(namesSeveralBuilders ? "s" : "") itself"
					var message = places.allSatisfy { $0.seamType == seam }
						? "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(seam.asSource)`’s tree builds where it instantiates `\(seam.asSource)` again, but that call passes the builder\(namesSeveralBuilders ? "s" : "") `\(seam.asSource)` takes for \(listed(places.map { "`\($0.ownerType.asSource)`’s `\($0.property.asSource)`" })) on unchanged, so the caller that fills \(builderPronoun) cannot hand \(builderPronoun) those values."
						: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which \(boundOnPathToCall(of: declaration, seam: seam, calledSeams: calledSeams)), but `\(seam.asSource)` passes \(namedBuilders) on from its own caller, which cannot hand \(builderPronoun) \(declaration.declaringType == seam ? "`\(seam.asSource)`’s values" : "that value")."
					// A place a `@Sendable` function builds is handed only what that function binds, so no parameter of the place's
					// seam carries the value: its fill reads the caller's own. Places of both kinds take each remedy once.
					let sendablePlaces = places.filter(\.isBuiltBySendableBuilder)
					let plainPlaces = places.filter { !$0.isBuiltBySendableBuilder }
					if !sendablePlaces.isEmpty {
						message += " Instantiate `\(declaration.property.label)` outside `\(seam.asSource)` and declare `@\(Dependency.Source.receivedRawValue) let \(declaration.property.asSource)` on `\(seam.asSource)`, so the \(buildersPossessive) caller reads its own, or \(moveRemedy)."
					}
					if !plainPlaces.isEmpty {
						// The called seam receives the value as the reader does: a required receive of an optional there is
						// unfulfilled where the caller binds the value itself.
						// Where a loop of libraries builds a plain place again inside a `@Sendable` function, the place’s builder is
						// `@Sendable`, and that function can hand it on only if the builder that opens the loop is too.
						let openingRemedy = builderOpeningLoop.map { " and `\($0.property.label)` on `\($0.declaringType.asSource)` as `\($0.property.typeDescription.sendableTwinOfWrapper.asSource)`" } ?? ""
						message += " Declare `\(reader.receiveSpelling)` on \(listed(seamsInPlaceOrder(plainPlaces)))\(openingRemedy), so SafeDI hands it to the builder\(namesSeveralBuilders ? "s" : ""), or \(moveRemedy)."
					}
					return message
				}
				let message = switch declaration.reason {
				case let .boundByPassingUpSeam(seam, _, _):
					boundByPassingUpSeamMessage(seam: seam)
				case let .handedByLevelsAlone(seam, place):
					"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(declaration.declaringType.asSource)` declares in `\(seam.asSource)`’s tree. SafeDI hands it to what fills `\(place.ownerType.asSource)`’s `\(place.property.asSource)`, but not to \(namedBuilders) beneath it. \(SeamAccessExplanation.joined([remedyOfMovingFills(ofNamedPlacesFor: reader, to: seamModule)]))"
				case let .receivesPathScopeOnlyIfAvailable(type):
					"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which \(builderOfDeclaration(declaration)) builds after \(pathScope), since `\(type.asSource)` receives \(pathScope) only if available, so SafeDI does not hand it to \(namedBuilders). Receive \(pathScope) on `\(type.asSource)` some other way, or \(moveRemedy)."
				case let .requiresOtherCarrier(type, carrier):
					"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which \(builderOfDeclaration(declaration)) builds after \(pathScope), since `\(type.asSource)` requires `\(carrier.label)`, which carries another builder, so SafeDI does not hand it to \(namedBuilders). Declare `\(declaration.property.label)` before \(pathScope) in `\(declaration.declaringType.asSource)`, or \(moveRemedy)."
				case .other, .instantiatorBuildingSite:
					// The builder is named once, so the sentence that it does not carry the value refers back to it.
					"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which \(declaration.declaringType == hole.scopeSeamType ? "\(seamName)’s tree builds only after it calls" : "`\(declaration.declaringType.asSource)` builds only after \(seamName)’s tree calls") \(namedBuilders), so SafeDI does not hand it to \(namesSeveralBuilders ? "those builders" : "that builder"). \(SeamAccessExplanation.joined(remedies))"
				case let .boundOutsideSendableFunction(functionProperty, function, isForwarded, cycleParameter, alias):
					// A place built inside a `@Sendable` function is handed only what that function binds, whether the read is
					// required or only if available: a silent `nil` would hand the fill another value than inline's.
					if let cycleParameter {
						// A parameter of a builder function a cycle closes on is the value the cycle passes: only forwarding it
						// into the `@Sendable` function binds it there.
						"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(cycleParameter.takingType.asSource)`’s builder function takes as a parameter outside the `@Sendable` function that builds `\(functionProperty.asSource)`, because a cycle inside `\(cycleParameter.takingType.asSource)`’s tree passes it (`\(cycleParameter.declaringType.asSource)` \(cycleParameter.isForwarded ? "forwards" : "declares") `\(cycleParameter.property.asSource)`), and SafeDI hands \(namedBuilders) only what that function binds. "
							+ forwardingRemedy(of: cycleParameter.property, into: functionProperty, function: function, again: true)
					} else if let alias {
						// An alias binds the label to another value than the caller's own of that label, which is all a fill reads:
						// the type receives the label without the alias, and the seam's caller hands it the label's value.
						if alias.isSeams {
							"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(declaration.declaringType.asSource)` receives as the caller’s `\(alias.fulfillingProperty.label)` \(outside(functionProperty)) Declare `@\(Dependency.Source.receivedRawValue) let \(declaration.property.asSource)` on `\(declaration.declaringType.asSource)` without `fulfilledByDependencyNamed: \"\(alias.fulfillingProperty.label)\"`, so the \(buildersPossessive) caller reads its own, or \(moveRemedy)."
						} else {
							// The alias's type is inside the seam's tree, which binds the property the alias reads: without the alias,
							// the label comes from above the seam only once nothing in its tree declares it.
							"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(declaration.declaringType.asSource)` receives as `\(alias.fulfillingProperty.label)` \(outside(functionProperty)) Declare `@\(Dependency.Source.receivedRawValue) let \(declaration.property.asSource)` on `\(declaration.declaringType.asSource)` without `fulfilledByDependencyNamed: \"\(alias.fulfillingProperty.label)\"`, and instantiate `\(declaration.property.label)` outside \(seamName), so the \(buildersPossessive) caller reads its own, or \(moveRemedy)."
						}
					} else if declaration.isBoundFromCallersArgument {
						// A value a public mock binds at its root from what its caller passes, which this caller holds no
						// declaration of in that form to pass (`Scope.fillUnderConstruction`): the mock may build its own, which the
						// fill cannot read. A deliberate gap against the twin, whose seam takes the value as a parameter
						// (`seam-holes.md`).
						"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(declaration.declaringType.asSource)`’s public mock binds from the `\(declaration.property.label)` its caller passes, \(outside(functionProperty)) Its caller passes no `\(declaration.property.asSource)` of its own, so the mock may build its own. Instantiate `\(declaration.property.label)` above the call of `\(declaration.declaringType.asSource)`’s public mock, so the call passes it and the \(buildersPossessive) caller reads it, or \(moveRemedy)."
					} else {
						"`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which `\(declaration.declaringType.asSource)` \(isForwarded ? "forwards" : "declares") \(outside(functionProperty)) "
							+ (isForwarded
								? forwardingRemedy(of: declaration.property, into: functionProperty, function: function, again: true)
								: instantiatedOutsideFunctionRemedy(functionProperty: functionProperty, function: function))
					}
				}
				// A parameter of a builder function a cycle closes on is noted where the cycle declares the value it passes.
				let note = if case let .boundOutsideSendableFunction(_, _, _, cycleParameter?, _) = declaration.reason {
					SourceDiagnostic(severity: .note, location: cycleParameter.declarationLocation, message: "`\(cycleParameter.declaringType.asSource)` \(cycleParameter.isForwarded ? "forwards" : "declares") `\(cycleParameter.property.asSource)` here.")
				} else {
					declarationNote
				}
				return [SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: message), note]
			case let .receivesInstantiatorBuildingSite(reader, declaration, seamModule):
				let remedies = receiveInstantiatorRemedies(declaration, reader: reader) + [moveRemedy(of: reader, to: seamModule)]
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which \(seamName)’s tree is building where it calls \(namedBuilders). Inline, `\(reader.type.asSource)` can get an instantiator of its own, made from the function \(seamName)’s initializer declares for `\(declaration.property.label)`, which code generated outside \(module(seamModule)) cannot refer to. \(SeamAccessExplanation.joined(remedies))"),
					SourceDiagnostic(severity: .note, location: declaration.declarationLocation, message: "`\(declaration.declaringType.asSource)` instantiates `\(declaration.property.asSource)` here."),
				]
			case let .declarationBoundOnPathToReenteringCall(reader, readsOnlyIfAvailable, hidings, reenteredPlace, fillingModule, seamModule):
				// One clause per declaration and call, naming the places of every path that reaches that call from that
				// declaration, in the order of the declaring type, then the call, then the places: which path a walk meets first
				// follows the order of the files that declare the fills' places, so none is picked.
				struct Clause {
					let order: [String]
					let declaration: SeamSignature.Hole.ReenteringCallDeclaration
					var places: [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace]
				}
				var clauses = [Clause]()
				var clauseIndexByOrder = [[String]: Int]()
				for hiding in hidings {
					let order = hiding.clauseOrder
					if let index = clauseIndexByOrder[order] {
						clauses[index].places.append(hiding.pathPlace)
					} else {
						clauseIndexByOrder[order] = clauses.count
						clauses.append(Clause(order: order, declaration: hiding, places: [hiding.pathPlace]))
					}
				}
				clauses.sort { $0.order.lexicographicallyPrecedes($1.order) }
				let clauseTexts = clauses.map { clause in
					let places = clause.places.sorted { $0.nameOrder.lexicographicallyPrecedes($1.nameOrder) }
					let namesSeveralBuilders = Set(places.map { "\($0.seamType.asSource) \($0.builderLabel)" }).count > 1
					return "`\(clause.declaration.declaringType.asSource)` declares between the builder\(namesSeveralBuilders ? "s" : "") for \(listed(places.map { placeDescription(of: $0, namingSeam: false) })) and the call by which `\(clause.declaration.callingType.asSource)` instantiates \(instantiatesAgain([(clause.declaration.calledSeam, clause.declaration.callProperty.label)], seamBuiltAgain: reenteredPlace.seamType))"
				}
				let callsAreSeveral = Set(clauses.map { [$0.declaration.callingType.asSource, $0.declaration.calledSeam.asSource, $0.declaration.callProperty.label] }).count > 1
				// A declaration two calls hide from is noted once. Each note is a diagnostic of its own, so the notes follow where
				// the declarations are, not the names the clauses are ordered by.
				var notes = [SourceDiagnostic]()
				var notesMade = Set<SourceDiagnostic>()
				for clause in clauses {
					let note = SourceDiagnostic(severity: .note, location: clause.declaration.declarationLocation, message: "`\(clause.declaration.declaringType.asSource)` declares `\(clause.declaration.property.asSource)` here.")
					if notesMade.insert(note).inserted {
						notes.append(note)
					}
				}
				notes.sort(by: SourceDiagnostic.precedesInSourceOrder)
				let declaringTypes = listed(clauses.map { "`\($0.declaration.declaringType.asSource)`’s" })
				let moveRemedy = remedyOfMovingFills(ofNamedPlacesFor: reader, to: seamModule)
				// The seam built again carries the label for its fill when it receives it as the reader does. A receive only if
				// available stays one, since a route that binds no value hands the reader `nil` inline. A required receive there
				// needs a value on every route to the seam, which the seam's module cannot see past its own callers; the reader can
				// instead receive it only if available, as the seam then does.
				let seamBuiltAgain = "`\(reenteredPlace.seamType.asSource)`"
				let receiveOnlyIfAvailable = "@\(Dependency.Source.receivedRawValue)(onlyIfAvailable: true)"
				// A value the seam built again receives doesn't get past a `@Sendable` function, which takes no value.
				let isBuiltInSendableFunction = (places + [reenteredPlace]).contains { $0.isBuiltBySendableBuilder || $0.property.propertyType.isSendable }
				var remedies = if isBuiltInSendableFunction {
					[String]()
				} else if readsOnlyIfAvailable {
					["declare `\(receiveOnlyIfAvailable) let \(reader.property.asSource)` on \(seamBuiltAgain), so SafeDI hands it to the builder"]
				} else {
					[
						"declare `@\(Dependency.Source.receivedRawValue) let \(reader.property.asSource)` on \(seamBuiltAgain), with `\(reader.property.label)` declared above every \(seamBuiltAgain), so SafeDI hands it to the builder",
						"receive it only if available on \(seamBuiltAgain) and `\(reader.type.asSource)`, with `\(receiveOnlyIfAvailable) let \(reader.property.asOptionalProperty.asSource)`",
					]
				}
				remedies.append(moveRemedy)
				// A call hands on what its type built before it, but to no builder that is `Sendable` itself. Moving one declaration
				// helps only where every call could then hand its value on.
				let canBeDeclaredBeforeCalls = clauses.allSatisfy(\.declaration.canBeDeclaredBeforeCall) && !(places + [reenteredPlace]).contains(where: \.property.propertyType.isSendable)
				if canBeDeclaredBeforeCalls {
					let moves = clauses.map { "`\($0.declaration.property.label)` before `\($0.declaration.callProperty.label)` in `\($0.declaration.declaringType.asSource)`" }
					remedies.insert("declare \(listed(moves)), so \(callsAreSeveral ? "those calls hand" : "that call hands") it to the builder", at: 0)
				}
				// A `@Sendable` function captures the value itself, or its `Sendable` lazy wrapper, so a declaration in the plain one
				// stays where it is and changes its form. The `Sendable` wrapper is named only for an instantiated value, since
				// the macro warns of a forwarded wrapper.
				let declaredProperties = Set(clauses.map(\.declaration.property))
				let lazyProperty = declaredProperties.count == 1 ? declaredProperties.first.flatMap { $0.propertyType.isLazilyInstantiated && !$0.propertyType.isSendable ? $0 : nil } : nil
				let joinedRemedies = if isBuiltInSendableFunction, !canBeDeclaredBeforeCalls, let lazyProperty {
					"SafeDI hands \(namedBuilders) only what a `@Sendable` function binds, and none can bind a `\(Dependency.lazilyInstantiatedType)`: \(lazyFormRemedy(for: lazyProperty, declaredOn: listed(clauses.map { "`\($0.declaration.declaringType.asSource)`" }), isDeclaredOnce: Set(clauses.map(\.declaration.declaringType)).count == 1))."
				} else if isBuiltInSendableFunction, !canBeDeclaredBeforeCalls {
					"SafeDI hands \(namedBuilders) only what a `@Sendable` function binds, so no value \(seamBuiltAgain) receives reaches \(builderPronoun): \(moveRemedy)."
				} else {
					SeamAccessExplanation.joined(remedies)
				}
				return [
					SourceDiagnostic(severity: .error, location: reader.declarationLocation, message: "`\(reader.type.asSource)` receives `\(reader.property.asSource)`, which \(listed(clauseTexts)), but \(callsAreSeveral ? "those calls pass" : "that call passes") the builder on as \(module(fillingModule)) fills it, which cannot hand it \(declaringTypes) values. \(joinedRemedies)"),
				] + notes
			case let .fieldOfReenteringPlace(reader, isOnlyIfAvailable, carried, reenteredPlace, fillingModule, seamModule):
				// Every place whose fill reopens the seam, every type that declares what those places carry, and every call: which
				// place a walk meets first follows the order of the files that declare them, so none is picked. Each list is in
				// name order, which only presents them.
				var places = [SeamSignature.Hole.UncarriedDeclaration.PresentedPlace]()
				for place in carried.map(\.reenteringPlace).sorted(by: { $0.nameOrder.lexicographicallyPrecedes($1.nameOrder) }) where places.last?.nameOrder != place.nameOrder {
					places.append(place)
				}
				let carriedNamesSeveralBuilders = Set(places.map { "\($0.seamType.asSource) \($0.builderLabel)" }).count > 1
				let fillsInstantiate = places.count > 1 ? "each of their fills instantiates" : "that builder’s fill instantiates"
				// The seam built again, beneath the place whose fill reopens it, which a call names as written: it can be of a
				// seam that builds the seam built again, such as one that passes its place up.
				let seamBuiltAgain = "`\(reenteredPlace.seamType.asSource)`"
				let callsAreSeveral = Set(carried.map { "\($0.calledSeam.asSource) \($0.callProperty.label)" }).count > 1
				let carriers = "the builder\(carriedNamesSeveralBuilders ? "s" : "") for \(listed(places.map { placeDescription(of: $0, namingSeam: false) })) \(carriedNamesSeveralBuilders ? "carry" : "carries") from \(listed(Set(carried.map(\.field.declaringType.asSource)).sorted().map { "`\($0)`" })), and \(fillsInstantiate) \(instantiatesAgain(carried.map { ($0.calledSeam, $0.callProperty.label) }, seamBuiltAgain: reenteredPlace.seamType))"
				let declaringTypes = Set(carried.map(\.field.declaringType.asSource)).sorted().map { "`\($0)`’s" }
				// The forms the places carry differ at most in optionality, each providing the receive: the remedy spells the
				// first in name order.
				let field = carried.map(\.field).min { $0.property.asSource < $1.property.asSource } ?? SeamSignature.Hole.Field(property: reader.property, access: .public, declaringType: reenteredPlace.seamType, declarationLocation: nil)
				let receive = isOnlyIfAvailable
					? "@\(Dependency.Source.receivedRawValue)(onlyIfAvailable: true) let \((field.property.typeDescription.isOptional ? field.property : field.property.asOptionalProperty).asSource)"
					: "@\(Dependency.Source.receivedRawValue) let \(field.property.asSource)"
				let handed = isOnlyIfAvailable ? "`nil` or another value" : "another value"
				// A seam's call in the fill passes the value on to the seam's tree: it is reported where the call is declared.
				let (readerName, receives, location) = if let passingCall = reader.passingCall {
					("the call", "The call by which `\(passingCall.callingType.asSource)` instantiates `\(reader.type.asSource)` (`\(passingCall.property.label)`) passes on `\(reader.property.asSource)`", passingCall.declarationLocation)
				} else {
					("`\(reader.type.asSource)`", "`\(reader.type.asSource)` receives `\(reader.property.asSource)`", reader.declarationLocation)
				}
				let moveRemedy = remedyOfMovingFills(ofNamedPlacesFor: reader, to: seamModule)
				// A place a `@Sendable` function builds carries none of the seam's parameters (`fields(of:)`), so its fill reads the
				// outer caller's value whatever the seam receives: only filling the builder in the seam's module helps.
				let remedy = if reenteredPlace.isBuiltBySendableBuilder {
					"SafeDI hands \(namedBuilders) only what a `@Sendable` function binds, so no value \(seamBuiltAgain) receives reaches \(builderPronoun): \(moveRemedy)."
				} else {
					"Declare `\(receive)` on \(seamBuiltAgain), so SafeDI hands it to the builder, or \(moveRemedy)."
				}
				return [
					SourceDiagnostic(severity: .error, location: location, message: "\(receives), which \(carriers). Inline, \(readerName) would read \(listedAlternatives(declaringTypes)) `\(field.property.label)` inside that \(seamBuiltAgain), but \(callsAreSeveral ? "those calls pass" : "the call passes") the builder on as \(module(fillingModule)) fills it, whose scope there does not carry `\(field.property.label)`, so \(readerName) would get \(handed). \(remedy)"),
				]
			case let .closesCycleInSeamTree(closingProperty, closingType, declarationLocation, fillAncestors, way, closesOnOwnerOfHole, seamModule):
				let closingTypeName = "`\(closingType.asSource)`"
				// The type that fills the builder is the fill's root; a closer beneath it is named beneath it.
				let closer = fillAncestors.count > 1 ? "\(closingTypeName), beneath `\(fillAncestors[0].builtType.asSource)`, which fills it," : "\(closingTypeName), which fills it,"
				var chain = [String]()
				for declared in way.declaredPath {
					chain += [declared.declaringType?.asSource, declared.property.label].compactMap(\.self)
				}
				// Each property beneath the fill's root, after the type that builds it: the one its ancestor built.
				for (ancestor, property) in zip(fillAncestors, fillAncestors.dropFirst()) {
					chain += [ancestor.builtType.asSource] + (property.unnamedTypesAboveCount > 0 ? ["…"] : []) + [property.property.label]
				}
				chain += [closingType.asSource, closingProperty.label]
				// Under another label, the closing property builds the path's type again, inside the fill. Where that type
				// declares the hole, its tree reaches the hole beneath the closer, which is no longer a repeat of the path, and the
				// cycle closes at the hole itself with an instantiator along it (a cycle with none is reported as such before a
				// fill is judged). Where the type is further up, its tree reaches the closer's own property again, on a path the
				// fill's stack now holds, and the rename only moves the same error: re-entering through the initializer is then
				// the one remedy that stops it.
				// The suggested label is the seam's own name, without its enclosing types or generic arguments, which a label
				// cannot spell.
				let seamSpelling = hole.scopeSeamType.strippingGenerics.asSource
				let seamSimpleName = seamSpelling[(seamSpelling.lastIndex(of: ".").map { seamSpelling.index(after: $0) } ?? seamSpelling.startIndex)...]
				let advisedLabel = "\(seamSimpleName.prefix(1).lowercased() + seamSimpleName.dropFirst())Builder"
				let advisedProperty = "\(advisedLabel): \(Dependency.instantiatorType)<\(hole.scopeSeamType.asSource)>"
				var remedies = [String]()
				// The remedy says nothing to a reader whose closing property is already the one that it spells. A property with another
				// label, or another kind of builder, isn't: the new one is what makes the cycle re-enter through the initializer. Under the
				// same label, the new one hides the property from a type that receives it as it is: one of the fill's tree, or the
				// mocked type itself, whose mock then builds the property.
				let hidesReceivedProperty = closingProperty.label == advisedLabel && (self.closer?.isReceivedInFill == true || way.closedOnDeclarations.contains { $0.receiver != nil })
				if closingProperty.asSource != advisedProperty, !hidesReceivedProperty {
					remedies.append("instantiate `\(hole.scopeSeamType.asSource)` where \(closingTypeName) builds `\(closingProperty.typeDescription.asInstantiatedType.asSource)` (`@Instantiated let \(advisedProperty)`), so the cycle re-enters through the initializer SafeDI generates for \(seamName)")
				}
				remedies.append(SeamAccessExplanation.moveRemedy(moving: fillAncestors.first?.builtType ?? closingType, withTypesItInstantiates: movesWithTypesItInstantiates || fillAncestors.count > 1, toSeamModuleName: seamModule.moduleName))
				if closesOnOwnerOfHole {
					remedies.append("give `\(closingProperty.label)` on \(closingTypeName) another label, so the cycle closes at `\(hole.property.label)` itself")
				}
				return [
					SourceDiagnostic(severity: .error, location: declarationLocation, message: "SafeDI cannot fill \(builder) in \(seamName)’s dependency tree: \(closer) instantiates `\(closingProperty.asSource)`, which \(seamName)’s tree is building where it builds `\(hole.property.label)` (\(chain.joined(separator: " -> "))\(way.isOnlyWay ? "" : ", and other ways to the same place")). Code generated outside \(module(seamModule)) cannot refer to the function \(seamName)’s initializer builds `\(closingProperty.typeDescription.asInstantiatedType.asSource)` with, and building it again would hand it other values than \(seamName)’s tree holds. \(SeamAccessExplanation.joined(remedies))"),
				] + way.closedOnDeclarations.enumerated().map { index, closedOn in
					// The last note stands for the declarations that have none.
					let more = switch index + 1 == way.closedOnDeclarations.count ? way.moreDeclarationsCount : 0 {
					case 0:
						""
					case 1:
						", and 1 more place instantiates it"
					case let count:
						", and \(count) more places instantiate it"
					}
					let declaringType = "`\(closedOn.declared.declaringType?.asSource ?? "")`"
					let property = "`\(closedOn.declared.property.asSource)`"
					return if let receiver = closedOn.receiver {
						SourceDiagnostic(severity: .note, location: receiver.declarationLocation, message: "\(declaringType)’s mock builds \(property), which `\(receiver.type.asSource)` receives here\(more).")
					} else {
						SourceDiagnostic(severity: .note, location: closedOn.declared.declarationLocation, message: "\(declaringType) instantiates \(property) here\(more).")
					}
				}
			case let .fieldFormsDifferBetweenPlaces(label, fields, seamModule):
				let forms = fields.map { "`\($0.property.asSource)` (`\($0.declaringType.asSource)`)" }
				let formList = listed(forms)
				let firstForm = fields.first.map { "`\($0.property.asSource)`" } ?? "`\(label)`"
				return [
					SourceDiagnostic(severity: .error, location: fields.first?.declarationLocation, message: "SafeDI fills every place of \(builder) with one function, which reads `\(label)`, but the types above those places declare it in forms one value cannot carry: \(formList). Declare \(firstForm) on each, or \(SeamAccessExplanation.moveRemedy(movingTypesThatFulfill: [hole.instantiatedType], toSeamModuleName: seamModule.moduleName))."),
				] + fields.dropFirst().map { field in
					SourceDiagnostic(severity: .note, location: field.declarationLocation, message: "`\(field.declaringType.asSource)` declares `\(field.property.asSource)` here.")
				}
			case let .parameterReceivedInAnotherForm(label, receivers, remedy, seamType, seamDeclarationLocation):
				return [
					SourceDiagnostic(severity: .error, location: seamDeclarationLocation, message: SeamError.labelCollisionMessage(seamName: "`\(seamType.asSource)`", label: label, receivers: receivers, remedy: remedy)),
				] + SeamError.receiverNotes(receivers)
			case let .publicMockHandsOptionalWrapperOfRequiredValue(label, field, receivers, remedy, mockedTypeDeclarationLocation):
				return [
					SourceDiagnostic(severity: .error, location: mockedTypeDeclarationLocation, message: "SafeDI cannot fill \(namedBuilders) in a call of \(seamName)’s mock: its tree receives `\(label)` as \(SeamError.receivedForms(of: receivers)), so the mock hands the builder only `\(field.property.asSource)`, which holds no value where its caller passes none. \(SeamError.labelCollisionRemedyText(seamName: seamName, label: label, remedy: remedy))"),
				] + SeamError.receiverNotes(receivers)
			case let .placeInsideFillOfCaseOfBothRootEnums(place, callerModule, seamModule):
				let placeDescription = "`\(place.ownerType.asSource)`’s `\(place.property.asSource)`"
				let placeRemedy = SeamAccessExplanation.fulfillRemedy(fulfilling: place.instantiatedType, seamModuleName: callerModule.moduleName, effect: nil)
				return [
					SourceDiagnostic(severity: .error, location: place.declarationLocation ?? hole.declarationLocation, message: "SafeDI fills every place of \(namedBuilders) with one function, whose tree builds \(placeDescription), which no type that \(module(callerModule)) can see fulfills. \(seamName) builds `\(hole.ownerType.asSource)` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, \(placeRemedy), or \(SeamAccessExplanation.moveRemedy(movingTypesThatFulfill: [hole.instantiatedType], toSeamModuleName: seamModule.moduleName))."),
					SourceDiagnostic(severity: .note, location: hole.declarationLocation, message: "`\(hole.ownerType.asSource)` instantiates `\(hole.property.asSource)` here."),
				]
			}
		}
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.PresentedPlace {
	/// The order a diagnostic lists places in: by the type that declares the place, then its label, then everything else
	/// that tells two places apart. Two places of equal order are the same place.
	fileprivate var nameOrder: [String] {
		[ownerType.asSource, property.label, property.typeDescription.asSource, caseName ?? "", builderLabel, seamType.asSource, instantiatedType.asSource, isBuiltBySendableBuilder ? "@Sendable" : ""]
	}
}

/// What a call that builds a filled seam again passes on: a declaration on the path to it, or a field of the place whose fill
/// makes it.
private protocol ReenteringDeclaration {
	/// Everything that tells two apart, which a place's list holds once each.
	var identity: [String] { get }
	var declaredAt: Dependency.DeclarationLocation? { get }
	/// The label a fill cannot read because of it.
	var label: String { get }
}

extension SeamSignature.Hole.ReenteringCallDeclaration: ReenteringDeclaration {
	fileprivate var label: String {
		property.label
	}

	fileprivate var declaredAt: Dependency.DeclarationLocation? {
		declarationLocation
	}

	/// Everything that tells two such declarations apart, which a place's list holds once each.
	fileprivate var identity: [String] {
		var identity = [property.label, property.typeDescription.asSource, declaringType.asSource, declarationLocation.map(\.identity) ?? ""]
		identity += pathPlace.nameOrder
		identity += [callingType.asSource, callProperty.label, callProperty.typeDescription.asSource, calledSeam.asSource]
		identity += reenteredPlace.nameOrder
		identity += [reenteredSeamModule.moduleName ?? "", reenteredSeamModule.packageName ?? "", fillingModule.moduleName ?? "", fillingModule.packageName ?? ""]
		return identity
	}

	/// What tells the clauses of the message of `FillFinding.Kind.declarationBoundOnPathToReenteringCall` apart, and what
	/// they are ordered by: the declaration, then the call.
	fileprivate var clauseOrder: [String] {
		GenerationWork.record(1, by: .printingLostValues)
		return [declaringType.asSource, property.asSource, callingType.asSource, calledSeam.asSource, callProperty.asSource]
	}

	/// The reader's finding is grouped by this, as the visible build reports one per fill of a place built again.
	fileprivate var reenteredIdentity: [String] {
		reenteredPlace.nameOrder + [reenteredSeamModule.moduleName ?? "", reenteredSeamModule.packageName ?? "", fillingModule.moduleName ?? "", fillingModule.packageName ?? ""]
	}
}

extension SeamSignature.Hole.ReenteringPlaceField: ReenteringDeclaration {
	fileprivate var label: String {
		carried.field.property.label
	}

	fileprivate var declaredAt: Dependency.DeclarationLocation? {
		carried.field.declarationLocation
	}

	/// Everything that tells two such fields apart, which a place's list holds once each.
	fileprivate var identity: [String] {
		var identity = [carried.field.property.label, carried.field.property.typeDescription.asSource, carried.field.declaringType.asSource, carried.field.declarationLocation.map(\.identity) ?? ""]
		identity += carried.reenteringPlace.nameOrder
		identity += [carried.callProperty.label, carried.callProperty.typeDescription.asSource, carried.calledSeam.asSource]
		identity += reenteredIdentity
		return identity
	}

	/// The reader's finding is grouped by this, as the visible build reports one per fill of a place built again.
	fileprivate var reenteredIdentity: [String] {
		reenteredPlace.nameOrder + [reenteredSeamModule.moduleName ?? "", reenteredSeamModule.packageName ?? "", fillingModule.moduleName ?? "", fillingModule.packageName ?? ""]
	}
}

extension SeamSignature.Hole.UncarriedDeclaration {
	/// This declaration, bound after the site for `reason`.
	func with(reason: Reason) -> SeamSignature.Hole.UncarriedDeclaration {
		var declaration = SeamSignature.Hole.UncarriedDeclaration(property: property, declaringType: declaringType, declarationLocation: declarationLocation, parameterTakingType: parameterTakingType, builtAfter: builtAfter, reason: reason)
		declaration.isBuildableAboveSeam = isBuildableAboveSeam
		declaration.labelsHeldAboveSeam = labelsHeldAboveSeam
		declaration.placesInTree = placesInTree
		return declaration
	}

	/// This declaration where the way to the place leads through the tree of its own value. It still hides every declaration of its
	/// label further out there, but has no type, so a type that receives the value only if available is handed `nil`, as in one module.
	fileprivate var beingMade: SeamSignature.Hole.UncarriedDeclaration {
		SeamSignature.Hole.UncarriedDeclaration(property: Property(label: property.label, typeDescription: .void(.tuple)), declaringType: declaringType, declarationLocation: declarationLocation, builtAfter: builtAfter, reason: reason)
	}

	/// This declaration, with whether a library type on the way to the place hands it on.
	func handedOn(_ isHandedOn: Bool) -> SeamSignature.Hole.UncarriedDeclaration {
		var declaration = self
		declaration.isHandedOn = isHandedOn
		return declaration
	}

	/// This declaration, with `isBuildableAboveSeam` kept only where the fill of each place its tree holds, among the fills
	/// of the seam call whose fill reads it, receives only labels a type above the seam would hold for that tree
	/// (`labelsHeldAboveSeam`): `labelsReceivedByFillJudgingPlace` gives the labels the fill of the place at a site
	/// receives (`JudgedCall`). A place none of them fills is filled by a module whose fill this one does not see, which can
	/// read what that module binds, so neither a type above the seam nor one of this module could build the tree for
	/// certain: no remedy moves the declaration (`holdsPlaceFilledElsewhere`).
	func resolvingBuildabilityAboveSeam(fillsOfCall labelsReceivedByFillJudgingPlace: (SeamSignature.Hole.Site) -> Set<String>?) -> SeamSignature.Hole.UncarriedDeclaration {
		guard isBuildableAboveSeam, !placesInTree.isEmpty else { return self }
		var declaration = self
		let labelsReceivedByFills = placesInTree.map(labelsReceivedByFillJudgingPlace)
		declaration.holdsPlaceFilledElsewhere = labelsReceivedByFills.contains { $0 == nil }
		declaration.labelsOnlySeamHolds = labelsReceivedByFills.reduce(into: Set()) { labelsOnlySeamHolds, labels in
			labelsOnlySeamHolds.formUnion((labels ?? []).subtracting(labelsHeldAboveSeam))
		}
		declaration.isBuildableAboveSeam = !declaration.holdsPlaceFilledElsewhere && declaration.labelsOnlySeamHolds.isEmpty
		return declaration
	}
}

extension SeamSignature.Hole {
	/// This hole with `declarations` among the declarations a fill cannot read.
	func addingUncarriedDeclarations(_ declarations: [UncarriedDeclaration], isSendable: Bool) -> SeamSignature.Hole {
		guard !declarations.isEmpty || isSendable != self.isSendable else { return self }
		var hole = self
		hole.uncarriedDeclarations += declarations
		hole.isSendable = isSendable
		return hole
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// What a target the Xcode project plugin builds does for SafeDI to know its modules, in both errors that a run that
	/// names no module reports about a seam, so the two read alike. A sentence of its own, beside one for a run by hand.
	static let xcodeProjectPluginCannotNameModules = "Under the Xcode project plugin, which cannot name modules, move the modules and the root into a local Swift package that the app target depends on."

	/// What `package` access needs where SafeDI cannot tell whether two modules are in one package, which happens only in
	/// a run that names no module or no package: under the Xcode project plugin, which passes no `-package-name`, or in
	/// a run by hand. A clause that follows the suggestion to make a declaration `package`.
	static let unverifiedPackageAccessNeed = "which needs both modules compiled with one package name (`SWIFT_PACKAGE_NAME` in an Xcode project)"

	/// A hole in the tree of a seam whose module SafeDI does not know – a run without a module name, as a target the
	/// Xcode project plugin builds is – so the initializer it generates cannot take a builder: what the module's callers
	/// see is unknown, and they build the seam inline. The message leads with the remedies every such run can apply, and
	/// then says how SafeDI comes to know the module, under the Xcode project plugin and in a run by hand, the only runs
	/// that name no module. It never suggests reading a module that depends on this one, whose files the generated code
	/// could not see.
	struct HoleInSeamOfUnnamedModule {
		let seam: TypeDescription
		let owner: TypeDescription
		let dependency: Dependency

		var sourceDiagnostic: SourceDiagnostic {
			let seamName = "`\(seam.asSource)`"
			let typeName = "`\(dependency.asInstantiatedType.asSource)`"
			let label = "`\(dependency.property.label)`"
			return SourceDiagnostic(
				severity: .error,
				location: dependency.declarationLocation,
				message: "\(seamName) generates its dependency tree, and `\(owner.asSource)`’s @\(Dependency.Source.instantiatedRawValue) property `\(dependency.property.asSource)` in it instantiates \(typeName), which no @\(InstantiableVisitor.macroName) declaration this module reads fulfills. SafeDI does not know which module declares \(seamName), so it cannot know what that module’s callers see, and the initializer it generates cannot take a builder for \(label). Declare an @\(InstantiableVisitor.macroName) type that fulfills \(typeName) in this module or in a module it depends on, or declare \(seamName) without `generateDependencyTree: true`. For the initializer to take a builder instead, SafeDI must know \(seamName)’s module. \(DependencyTreeGenerator.DependencyTreeGeneratorError.xcodeProjectPluginCannotNameModules) A SafeDITool run by hand names this module with `--module-name`.",
			)
		}
	}
}

extension DependencyTreeGenerator {
	/// A fill of a seam call on a place's path: what the calls inside the fills of that call hide from it, its hole, and the
	/// labels the scopes beneath its root declare on the way down to the place.
	struct FillContext {
		let hidden: FillReentryHidings
		let fillHole: SeamSignature.Hole
		let declaredLabels: Set<String>
		/// Those of `declaredLabels` that only library types’ places beneath declare, which hand on what those types receive
		/// (`UnreadableInsideFills.declarationsLeft`).
		let labelsHandedByPlaces: [String: HandedByPlaces]
		/// The labels that the places of the call’s fills which build the same carry (`SeamSiteWalk.LabelsCarriedByFills`).
		let labelsCarried: SeamSiteWalk.LabelsCarriedByFills.Labels
		/// The position of `hidden` among those a walk of the seam's calls gathered, which tells that two contexts hold the same;
		/// `nil` where the context is made for one place.
		var hiddenPosition: Int?
	}

	/// How places on the way from a fill down to a call hand on a value that their library types receive.
	struct HandedByPlaces {
		/// The library types.
		var receivingTypes: Set<TypeDescription>
		/// Whether a `@Sendable` function stands between the outermost of the places and the call.
		var isLeftThroughSendableFunction: Bool
	}

	/// What one fill's tree reads, in the order its walk meets them: each receive it resolves outside the fill and each scope
	/// that closes a cycle on a declaration of the filled seam's path. A fact of the tree alone, never of the place it fills,
	/// so places that share a fill's tree are judged from one walk (`findingsOfFill`), each against its own hole.
	struct FillTreeReads {
		/// A receive the tree resolves outside the fill: no scope above it in the fill provides it.
		struct Receive {
			let property: Property
			let readerType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			let onlyIfAvailable: Bool
			/// The seam call the receive is made by, where a call in the fill passes it on to the seam's tree.
			let passingCall: DependencyTreeGeneratorError.FillFinding.PassingCall?
			/// EXPERIMENT: the scopes of the fill the receive is made beneath, its reader's own last: a route whose path builds
			/// one of them closes a cycle there and never reads it.
			let fillAncestors: [DependencyTreeGeneratorError.FillFinding.FillAncestor]
		}

		/// A scope of the tree that closes a cycle on a declaration of the filled seam's path. A closer beneath a fill nested in
		/// this one is that fill's, which `validateFills` reaches itself, and is not listed.
		struct Closer {
			let property: Property
			let closingType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			let fillAncestors: [DependencyTreeGeneratorError.FillFinding.FillAncestor]
			let closedOnDeclaration: ScopeGenerator.BuiltDeclaration
			/// Whether a type of the tree receives `property` as it is declared.
			let isReceivedInTree: Bool
		}

		enum Read {
			case receive(Receive)
			case closer(Closer)
		}

		/// Where in the source the types that receive one label declare it: from the first to the last.
		struct SourceSpan {
			init(of reads: [Read]) {
				var locations = [Dependency.DeclarationLocation?]()
				for case let .receive(receive) in reads {
					locations.append(receive.declarationLocation)
					// A finding of a receive that a call passes on can stand at the call.
					locations += receive.passingCall.map { [$0.declarationLocation] } ?? []
				}
				first = locations.min(by: Dependency.DeclarationLocation.precedesInSourceOrder) ?? nil
				last = locations.max(by: Dependency.DeclarationLocation.precedesInSourceOrder) ?? nil
			}

			/// Whether this one starts before `other`. Neither does where one position declares both labels, such as a call’s that
			/// passes both on.
			func starts(before other: SourceSpan) -> Bool {
				Dependency.DeclarationLocation.precedesInSourceOrder(first, other.first)
			}

			func ends(before other: SourceSpan) -> Bool {
				Dependency.DeclarationLocation.precedesInSourceOrder(last, other.first)
			}

			private let first: Dependency.DeclarationLocation?
			private let last: Dependency.DeclarationLocation?
		}

		/// The reads, in walk order: each type before the types beneath it, siblings in declaration order.
		let reads: [Read]
		/// The reads that close a cycle, in walk order.
		let closers: [Read]
		/// The receives by label, each label's in walk order, the labels in the order each is first read.
		let receivesOfLabels: [(label: String, reads: [Read])]
		/// The properties the tree receives, and their labels.
		let receivedProperties: Set<Property>
		let receivedLabels: Set<String>
		/// The tree's number among those of its call's fills: places whose fills read one tree hold equal numbers.
		let number: Int
		/// Finds `firstReader(of:)`, asked only where a finding names a reader: the world walks its declarations beneath the
		/// fill again.
		private let findsFirstReader: (Property) -> DependencyTreeGeneratorError.FillFinding.InstanceReader?

		/// Reads found without a generator tree (`FillFindingsFromFacts`), grouped once for every place that reads them.
		init(reads: [Read], number: Int, findsFirstReader: @escaping (Property) -> DependencyTreeGeneratorError.FillFinding.InstanceReader?) {
			var closers = [Read]()
			var labels = [String]()
			var readsByLabel = [String: [Read]]()
			var receivedProperties = Set<Property>()
			for read in reads {
				switch read {
				case let .receive(receive):
					let label = receive.property.label
					if readsByLabel[label] == nil {
						labels.append(label)
					}
					readsByLabel[label, default: []].append(read)
					receivedProperties.insert(receive.property)
				case .closer:
					closers.append(read)
				}
			}
			self.reads = reads
			self.closers = closers
			receivesOfLabels = labels.map { ($0, readsByLabel[$0] ?? []) }
			self.receivedProperties = receivedProperties
			receivedLabels = Set(labels)
			self.number = number
			self.findsFirstReader = findsFirstReader
		}

		/// The receive of `instance`, or of its optional form, in the tree declared first in source order, by the type
		/// that receives it: a receive of the label, or an alias whose fulfilling property is the instance, which the finding
		/// names by that property, as it names a reader through an alias.
		func firstReader(of instance: Property) -> DependencyTreeGeneratorError.FillFinding.InstanceReader? {
			findsFirstReader(instance)
		}
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.Reason {
	var isBoundOutsideSendableFunction: Bool {
		if case .boundOutsideSendableFunction = self {
			true
		} else {
			false
		}
	}

	/// Whether a fill that receives the label only if available would be handed the value in one module, though the place's
	/// struct can't carry it. Of a value that is still being built, or is built after the place, one module hands it `nil`.
	var losesValue: Bool {
		switch self {
		case .instantiatorBuildingSite, .boundByPassingUpSeam, .boundOutsideSendableFunction, .handedByLevelsAlone:
			true
		case .receivesPathScopeOnlyIfAvailable, .requiresOtherCarrier, .other:
			false
		}
	}
}
