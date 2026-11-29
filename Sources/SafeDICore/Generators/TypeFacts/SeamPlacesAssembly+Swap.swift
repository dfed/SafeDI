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

// A seam's whole place graph assembled from its facts drafts. Every run builds it for a seam whose tree holds a place or
// passes a builder up, for `holes(of:)` to read its fields by case. Where a test turns the switch on
// (`NodeRecordsObservation.assemblesPlacesFromFacts`), it also replaces the walk's graph, which is what the oracle runs the
// generator on. The per-case additions the facts do not give yet (the called copies, the declarations replaced on paths
// to calls, the re-entering declarations) are then carried over from the walk's case each assembled case matches.

/// A seam's place graph assembled from its facts drafts, without the per-case additions the walk's cases carry.
struct SeamAssembledPlaces {
	/// The levels, the declaration lists and the cases.
	let places: SeamSignature.Places
	/// The variant each case's owner level is drafted at, by case index.
	let ownerVariantOfCase: [VariantID]
	/// The drafts the graph is assembled from, which place a site of the seam's tree (`ownerLevel(ofRoute:)`).
	let drafts: SeamPlacesDrafts
	/// Each own case's index by its sites' owner declaration, hole edge and family.
	let ownCaseByKey: [SeamPlacesCaseAssembly.OwnKey: Int]
	/// Each passed-up case's index by its call's level, its family and the called case it refers to.
	let passedUpCaseByKey: [SeamPlacesCaseAssembly.PassedUpKey: Int]
	/// The cases whose levels were not assembled, which the graph leaves out.
	let unassembled: [String]
	/// The key of the fill each fill edge passes (`ScopeGenerator.fillKey(of:)`), by the edge's position among the graph's
	/// edges.
	let fillKeyByEdge: [Int32: String]
	/// Whether some variant's function takes different cycle parameters at different places
	/// (`SeamPlacesCycleParameters.takesDifferentParametersAtSomePlace`).
	let takesDifferentCycleParametersAtSomePlace: Bool
	/// The level each drafted level is built in line as, and each fill call's entry level (`SeamPlacesLevelAssembly`),
	/// which place a route of the facts walk (`SeamSiteWalk`) in the graph.
	let inLineLevelByDraft: [SeamPlacesLevelID: Int]
	let entryLevelByCall: [SeamPlacesLevelID: Int]
	/// The cycle parameters each variant's function takes, where some variant's function takes one
	/// (`SeamPlacesLevelAssembly.cycleParametersTakenAtSomePlace`).
	let cycleParametersTakenAtSomePlace: TypeFactsVariantCycleParameters?

	/// Whether the graph holds a level a cycle parameter is reached at along several routes
	/// (`SeamSignature.Places.holdsCycleParameterReachedAlongSeveralRoutes`) where some variant's function takes different
	/// parameters at different places: a seam whose graph holds one is handed to its callers as every place, as before.
	/// Where every variant takes one list of parameters wherever it is placed, its level's one list is that list.
	var holdsCycleParameterReachedAlongSeveralRoutes: Bool {
		takesDifferentCycleParametersAtSomePlace && places.holdsCycleParameterReachedAlongSeveralRoutes
	}

	/// The route in the graph of the hole a `.place` event of `walk` hands, with the route the walk holds at that event:
	/// each scope's level before its next edge, root first, a fill's call's level followed by the fill's entry level, the
	/// hole's owner level last; `nil` where a level was not assembled.
	func route(of walk: SeamSiteWalk, to hole: SeamSiteWalkStep) -> SeamSignature.Places.Route? {
		guard let levels = levels(of: walk.route), let owner = inLineLevelByDraft[hole.level] else { return nil }
		return SeamSignature.Places.Route(levels: levels + [owner])
	}

	/// The levels of the scopes `route` steps from, root first: each scope's level before the step's edge, a fill's call's
	/// level followed by the fill's entry level; `nil` where a level was not assembled.
	func levels(of route: [SeamSiteWalkStep]) -> [Int]? {
		var levels = [Int]()
		for step in route {
			switch step.kind {
			case .property:
				guard let level = inLineLevelByDraft[step.level] else { return nil }
				levels.append(level)
			case .fill:
				guard let level = inLineLevelByDraft[step.level], let entry = entryLevelByCall[step.level] else { return nil }
				levels += [level, entry]
			case .filled:
				break
			}
		}
		return levels
	}

	/// For each level of the route `route(of:to:)` gives the same hole, the labels its variant's function takes as cycle
	/// parameters at the place the route builds it, in the order it takes them, for `SeamSignature.Places.RouteAnswers` to
	/// read only those of its level's cycle parameters; empty for a fill's entry level. `nil` where no variant's function
	/// takes a cycle parameter.
	func cycleParameterLabelsAtPosition(of walk: SeamSiteWalk, to hole: SeamSiteWalkStep) -> [[String]]? {
		guard let cycleParametersTakenAtSomePlace else { return nil }
		var declarations = [DeclarationID?]()
		for step in walk.route {
			switch step.kind {
			case .property:
				declarations.append(drafts.world.declaration(of: step.level.variant))
			case .fill:
				declarations += [drafts.world.declaration(of: step.level.variant), nil]
			case .filled:
				break
			}
		}
		return cycleParametersTakenAtSomePlace.parameterLabelsAtEachPlace(along: declarations + [drafts.world.declaration(of: hole.level.variant)])
	}

	/// The case of the place `calledCase` names, which the call `callRoute` reaches presents in the family
	/// `isBuiltInSendableFunction` names, or `nil` where the drafts place no such call or its case was not assembled.
	func passedUpCaseIndex(presentedByCallAt callRoute: [SeamPlacesRouteStep], isBuiltInSendableFunction: Bool, calledCase: SeamSignature.Places.CalledCase) -> Int? {
		guard let callLevel = ownerLevel(ofRoute: callRoute) else { return nil }
		return passedUpCaseByKey[SeamPlacesCaseAssembly.PassedUpKey(owner: callLevel, isSendable: isBuiltInSendableFunction, calledCase: calledCase)]
	}

	/// The own case of the place `siteRoute` reaches, built in the family `isBuiltInSendableFunction` names, or `nil` where
	/// the drafts place no such site or its case was not assembled.
	func ownCaseIndex(ofSiteReachedBy siteRoute: [SeamPlacesRouteStep], isBuiltInSendableFunction: Bool) -> Int? {
		guard let ownerLevel = ownerLevel(ofRoute: siteRoute) else { return nil }
		return ownCaseByKey[SeamPlacesCaseAssembly.OwnKey(declaration: drafts.world.declaration(of: ownerLevel.variant), edge: ownerLevel.edge, isSendable: isBuiltInSendableFunction)]
	}

	/// The level of the scope `route` reaches the last step from, a route down the seam's tree from its root: the variant
	/// the route's scopes reach from the seam's root, each step an edge its body builds or a fill its call passes, and the
	/// last step's edge there. `nil` for a route that leaves the drafts' edges, or that names a fill by a key two fills of
	/// one call share.
	private func ownerLevel(ofRoute route: [SeamPlacesRouteStep]) -> SeamPlacesLevelID? {
		var variant = drafts.world.rootVariant(0)
		for (index, step) in route.enumerated() {
			guard let (level, callee) = level(of: step, from: variant) else { return nil }
			guard index + 1 < route.count else { return level }
			variant = callee
		}
		return nil
	}

	/// The level of the edge `step` takes from the scope at `variant`, and the variant the edge's scope is at: one O(1) step
	/// of a cursor down the seam's tree. `nil` for a step that leaves the drafts' edges, or that names a fill by a key two
	/// fills of one call share.
	func level(of step: SeamPlacesRouteStep, from variant: VariantID) -> (level: SeamPlacesLevelID, callee: VariantID)? {
		let declaration = drafts.world.declaration(of: variant)
		let targets = drafts.world.edges(from: declaration)
		let matching = targets.indices.filter { edge in
			let target = drafts.world.graph.nodes[Int(targets[edge])]
			switch step {
			case let .property(property):
				return !target.key.isFill && target.property == property
			case let .fill(key):
				return target.key.isFill && fillKeyByEdge[Int32(drafts.world.graph.edgeOffset(of: Int(declaration)) + edge - targets.startIndex)] == key
			}
		}
		guard matching.count == 1, let edge = matching.first else { return nil }
		let edgeIndex = edge - targets.startIndex
		let callees = drafts.world.calls(of: variant)
		return (SeamPlacesLevelID(variant: variant, edge: Int32(edgeIndex)), callees[callees.startIndex + edgeIndex])
	}

	/// What the places of a case are presented with beyond what the facts give, the union over its places in site order:
	/// the declarations the calls on their paths copy in, the uncarried declarations those replace, and what re-enters them.
	struct CasePresentation {
		var calledCopyDeclarations = UnionOfDistinct<SeamSignature.Hole.UncarriedDeclaration>()
		var uncarriedReplacedOnPathsToCalls = UnionOfDistinct<SeamSignature.Hole.UncarriedDeclaration>()
		var reenteringCallDeclarations = UnionOfDistinct<SeamSignature.Hole.ReenteringCallDeclaration>()
		var reenteringPlaceFields = UnionOfDistinct<SeamSignature.Hole.ReenteringPlaceField>()

		/// Adds one place's presentation.
		mutating func add(
			calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration],
			uncarriedReplacedOnPathsToCalls: [SeamSignature.Hole.UncarriedDeclaration],
			reenteringCallDeclarations: [SeamSignature.Hole.ReenteringCallDeclaration],
			reenteringPlaceFields: [SeamSignature.Hole.ReenteringPlaceField],
		) {
			self.calledCopyDeclarations.add(calledCopyDeclarations)
			self.uncarriedReplacedOnPathsToCalls.add(uncarriedReplacedOnPathsToCalls)
			self.reenteringCallDeclarations.add(reenteringCallDeclarations)
			self.reenteringPlaceFields.add(reenteringPlaceFields)
		}
	}

	/// The graph with each case's presentation, by case index, in place of the empty lists the facts give.
	func places(presentedWith presentationByCase: [Int: CasePresentation]) -> SeamSignature.Places {
		let cases = places.cases.enumerated().map { index, placeCase in
			let presentation = presentationByCase[index] ?? CasePresentation()
			return SeamSignature.Places.Case(
				ownerLevel: placeCase.ownerLevel,
				isBuiltInSendableFunction: placeCase.isBuiltInSendableFunction,
				siteOpensSendableFunction: placeCase.siteOpensSendableFunction,
				passedUp: placeCase.passedUp,
				firstCasePresentingSamePlaces: placeCase.firstCasePresentingSamePlaces,
				isPassedOnSendable: placeCase.isPassedOnSendable,
				calledCopyDeclarations: presentation.calledCopyDeclarations.elements,
				uncarriedReplacedOnPathsToCalls: presentation.uncarriedReplacedOnPathsToCalls.elements,
				reenteringCallDeclarations: presentation.reenteringCallDeclarations.elements,
				reenteringPlaceFields: presentation.reenteringPlaceFields.elements,
				namingRoute: placeCase.namingRoute,
				narrowestAccess: placeCase.narrowestAccess,
			)
		}
		return SeamSignature.Places(levels: places.levels, cases: cases, declarationLists: places.declarationLists)
	}
}

extension SeamPlacesDrafts {
	/// The graph assembled from the drafts.
	func assembledPlaces(parameters: [SeamSignature.Parameter], access: SeamPlacesFieldAccess) -> SeamAssembledPlaces {
		let assembly = assembledLevels(parameters: parameters, access: access, solvesCycleFunctionParameters: true)
		let caseAssembly = assembly.cases(of: self, access: access)
		var fold = SeamPlacesCaseAssembly.PlacesInTreeFold(drafts: self, cases: caseAssembly)
		// Each child's places in its tree, the union over the levels that share its list.
		struct ListedDeclaration: Hashable {
			let list: Int
			let declaration: Int
		}
		var placesByListed = [ListedDeclaration: [Int]]()
		for (level, draft) in zip(assembly.levels, assembly.draftedLevels) where level.key.builtType != nil {
			let declaration = world.declaration(of: draft.variant)
			let targets = world.edges(from: declaration)
			let familyFlags = [(SeamPlacesFamilies.plain, false), (.sendable, true)].filter { families[Int(draft.variant)].contains($0.0) }.map(\.1)
			for (index, listed) in assembly.declarationLists[level.declarationList].enumerated() where listed.buildability != nil {
				guard let edge = targets.firstIndex(where: { !world.graph.nodes[Int($0)].key.isFill && world.graph.nodes[Int($0)].property == listed.field.property }) else { continue }
				let edgeLevel = SeamPlacesLevelID(variant: draft.variant, edge: Int32(edge - targets.startIndex))
				let found = (familyFlags.isEmpty ? [false] : familyFlags).flatMap { fold.cases(beneath: edgeLevel, isSendable: $0) }
				let key = ListedDeclaration(list: level.declarationList, declaration: index)
				placesByListed[key] = ((placesByListed[key] ?? []) + found).uniqued()
			}
		}
		let lists = assembly.declarationLists.enumerated().map { listIndex, list in
			list.enumerated().map { index, declaration in
				guard let buildability = declaration.buildability else { return declaration }
				return declaration.withBuildability(SeamSignature.Places.Buildability(
					labelsHeldAboveSeam: buildability.labelsHeldAboveSeam,
					placesInTree: placesByListed[ListedDeclaration(list: listIndex, declaration: index)] ?? [],
				))
			}
		}
		return SeamAssembledPlaces(
			places: SeamSignature.Places(levels: assembly.levels, cases: caseAssembly.cases, declarationLists: lists),
			ownerVariantOfCase: caseAssembly.cases.map { assembly.draftedLevels[$0.ownerLevel].variant },
			drafts: self,
			ownCaseByKey: caseAssembly.ownCaseByKey,
			passedUpCaseByKey: caseAssembly.passedUpCaseByKey,
			unassembled: caseAssembly.unassembled,
			fillKeyByEdge: Dictionary(world.fills.map { ($0.edge, world.fillKeyTexts[Int($0.key)]) }, uniquingKeysWith: { first, _ in first }),
			takesDifferentCycleParametersAtSomePlace: assembly.takesDifferentCycleParametersAtSomePlace,
			inLineLevelByDraft: assembly.inLineLevelByDraft,
			entryLevelByCall: assembly.entryLevelByCall,
			cycleParametersTakenAtSomePlace: assembly.cycleParametersTakenAtSomePlace,
		)
	}
}

/// A step of a route down a seam's tree, from a scope to one it builds: the property of an edge its body builds, or the key
/// of a fill its call passes (`ScopeGenerator.fillKey(of:)`).
enum SeamPlacesRouteStep: Hashable {
	case property(Property)
	case fill(key: String)

	/// The step from `parent` to `generator`, its child in the seam's tree: the fill's key for a fill, nothing for the root
	/// of a fill's tree, which the fill's edge builds, and the child's property otherwise.
	static func step(to generator: ScopeGenerator, from parent: ScopeGenerator) -> SeamPlacesRouteStep? {
		if let fillKey = generator.fillKey {
			.fill(key: fillKey)
		} else if parent.fillKey != nil {
			nil
		} else {
			generator.property.map { .property($0) }
		}
	}
}

extension SeamSignature.Places {
	/// Whether a level whose declarations hold a parameter of a builder function a lazy cycle closes on is reached along more
	/// than one route: it has two parents or more, or a level above it has. The parameters a type's builder function takes
	/// follow from where the cycles beneath it close, which can differ between those routes, while the graph holds one level,
	/// and so one list of parameters, for all of them. Its readers fall back from it to the per-place walks only where the
	/// one cycle fold finds a variant whose function takes different parameters at different places
	/// (`SeamPlacesCycleParameters.takesDifferentParametersAtSomePlace`). One read of each level
	/// `levelsReachedAlongSeveralRoutes` finds reached.
	var holdsCycleParameterReachedAlongSeveralRoutes: Bool {
		let isReachedAlongSeveralRoutes = levelsReachedAlongSeveralRoutes
		return levels.indices.contains { index in
			isReachedAlongSeveralRoutes[index] && declarationLists[levels[index].declarationList].contains(where: \.isCycleParameter)
		}
	}

	/// Per level, whether it is reached along more than one route: it has two parents or more, or a level above it has. One
	/// pass down from each level with several parents.
	var levelsReachedAlongSeveralRoutes: [Bool] {
		var children = [[Int]](repeating: [], count: levels.count)
		for (index, level) in levels.enumerated() {
			for parent in level.parents {
				children[parent].append(index)
			}
		}
		var isReachedAlongSeveralRoutes = levels.map { $0.parents.count > 1 }
		var levelsToVisit = levels.indices.filter { isReachedAlongSeveralRoutes[$0] }
		while let level = levelsToVisit.popLast() {
			for child in children[level] where !isReachedAlongSeveralRoutes[child] {
				isReachedAlongSeveralRoutes[child] = true
				levelsToVisit.append(child)
			}
		}
		return isReachedAlongSeveralRoutes
	}
}
