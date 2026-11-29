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

	/// Whether the graph holds a level a cycle parameter is reached at along several routes
	/// (`SeamSignature.Places.holdsCycleParameterReachedAlongSeveralRoutes`): a seam whose graph holds one is handed to its
	/// callers as every place, as before.
	var holdsCycleParameterReachedAlongSeveralRoutes: Bool {
		places.holdsCycleParameterReachedAlongSeveralRoutes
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

extension SeamAssembledPlaces {
	/// The graph with the per-case additions of `stored`'s cases, the walk's, and each of `stored`'s cases' index in it: the
	/// assembled case of the same spelling (`SeamPlacesLevelAssembly.spellings(of:levels:)`), else the first of the same
	/// kind, family and owner, each assembled case matched once; `nil` for a stored case none matches.
	///
	/// The walk keeps a place reached again through a loop of builders, or on another lap of a ring, in a case of its own,
	/// whose sites' fills can differ, where the facts keep one case at one level (`SeamPlacesCaseAssembly.OwnKey`) until
	/// the cycle fold splits it. `ownCaseOfUnmatchedStoredCase` places a stored case none matches in the own case of its
	/// sites' owner declaration, hole edge and family. Such an assembled case is split: it becomes the stored case it
	/// matched, and each stored case it holds that none matches is appended, each carried with the stored levels its
	/// questions walk, so that every lap keeps the walk's levels and fills.
	func replacing(_ stored: SeamSignature.Places, ownCaseOfUnmatchedStoredCase: [Int: Int]) -> (places: SeamSignature.Places, assembledIndexOfStoredCase: [Int?]) {
		// Each stored case's match among the assembled ones.
		let assembledSpellings = SeamPlacesLevelAssembly.spellings(of: places.cases, levels: places.levels)
		let storedSpellings = SeamPlacesLevelAssembly.spellings(of: stored.cases, levels: stored.levels)
		func head(_ spelling: String) -> Substring {
			spelling.prefix { $0 != ";" }
		}
		var unmatched = Set(places.cases.indices)
		var assembledIndexOfStoredCase = [Int?]()
		for storedSpelling in storedSpellings {
			let match = places.cases.indices.first { unmatched.contains($0) && assembledSpellings[$0] == storedSpelling }
				?? places.cases.indices.first { unmatched.contains($0) && head(assembledSpellings[$0]) == head(storedSpelling) }
			if let match {
				unmatched.remove(match)
			}
			assembledIndexOfStoredCase.append(match)
		}
		var storedCaseOfAssembled = [Int: Int]()
		for (storedIndex, assembledIndex) in assembledIndexOfStoredCase.enumerated() {
			if let assembledIndex {
				storedCaseOfAssembled[assembledIndex] = storedIndex
			}
		}
		var cases = places.cases.enumerated().map { index, placeCase in
			let storedCase = storedCaseOfAssembled[index].map { stored.cases[$0] }
			return SeamSignature.Places.Case(
				ownerLevel: placeCase.ownerLevel,
				isBuiltInSendableFunction: placeCase.isBuiltInSendableFunction,
				siteOpensSendableFunction: placeCase.siteOpensSendableFunction,
				passedUp: placeCase.passedUp,
				firstCasePresentingSamePlaces: placeCase.firstCasePresentingSamePlaces,
				isPassedOnSendable: placeCase.isPassedOnSendable,
				calledCopyDeclarations: storedCase?.calledCopyDeclarations ?? [],
				uncarriedReplacedOnPathsToCalls: storedCase?.uncarriedReplacedOnPathsToCalls ?? [],
				reenteringCallDeclarations: storedCase?.reenteringCallDeclarations ?? [],
				reenteringPlaceFields: storedCase?.reenteringPlaceFields ?? [],
				namingRoute: placeCase.namingRoute,
				narrowestAccess: placeCase.narrowestAccess,
			)
		}
		// The stored cases to carry, and the stored levels their questions walk: each one's owner level and naming route and
		// every level that can enclose those, and the levels beneath those that say where a cycle re-enters a scope.
		let splitCases = Set(stored.cases.indices.compactMap { assembledIndexOfStoredCase[$0] == nil ? ownCaseOfUnmatchedStoredCase[$0] : nil })
		let carried = stored.cases.indices.filter { assembledIndexOfStoredCase[$0].map(splitCases.contains) ?? (ownCaseOfUnmatchedStoredCase[$0] != nil) }
		var carriedLevels = Set<Int>()
		var pending = carried.flatMap { [stored.cases[$0].ownerLevel] + stored.cases[$0].namingRoute }
		while let level = pending.popLast() {
			if carriedLevels.insert(level).inserted {
				pending.append(contentsOf: stored.levels[level].parents)
			}
		}
		for (index, level) in stored.levels.enumerated() where level.closesOn != nil && level.parents.contains(where: carriedLevels.contains) {
			carriedLevels.insert(index)
		}
		let carriedLevelOrder = carriedLevels.sorted()
		var levelOfStoredLevel = [Int: Int]()
		var listOfStoredList = [Int: Int]()
		var declarationLists = places.declarationLists
		for storedLevel in carriedLevelOrder {
			levelOfStoredLevel[storedLevel] = places.levels.count + levelOfStoredLevel.count
			let list = stored.levels[storedLevel].declarationList
			if listOfStoredList[list] == nil {
				listOfStoredList[list] = declarationLists.count
				declarationLists.append(stored.declarationLists[list])
			}
		}
		let levels = places.levels + carriedLevelOrder.map { storedLevel in
			let level = stored.levels[storedLevel]
			let kept = level.parents.indices.filter { carriedLevels.contains(level.parents[$0]) }
			return SeamSignature.Places.Level(
				key: level.key,
				declarationList: listOfStoredList[level.declarationList] ?? level.declarationList,
				nextPosition: level.nextPosition,
				nextLoop: level.nextLoop,
				opensSendableFunction: level.opensSendableFunction,
				fillBaseStack: level.fillBaseStack,
				fillOwnerType: level.fillOwnerType,
				pathSegment: level.pathSegment,
				pathTypes: level.pathTypes,
				parents: kept.compactMap { levelOfStoredLevel[level.parents[$0]] },
				declaredSegmentByParent: kept.map { level.declaredSegmentByParent[$0] },
				closesOn: level.closesOn,
			)
		}
		for storedIndex in carried {
			let storedCase = stored.cases[storedIndex]
			let carriedCase = SeamSignature.Places.Case(
				ownerLevel: levelOfStoredLevel[storedCase.ownerLevel] ?? storedCase.ownerLevel,
				isBuiltInSendableFunction: storedCase.isBuiltInSendableFunction,
				siteOpensSendableFunction: storedCase.siteOpensSendableFunction,
				passedUp: storedCase.passedUp,
				firstCasePresentingSamePlaces: storedCase.firstCasePresentingSamePlaces,
				isPassedOnSendable: storedCase.isPassedOnSendable,
				calledCopyDeclarations: storedCase.calledCopyDeclarations,
				uncarriedReplacedOnPathsToCalls: storedCase.uncarriedReplacedOnPathsToCalls,
				reenteringCallDeclarations: storedCase.reenteringCallDeclarations,
				reenteringPlaceFields: storedCase.reenteringPlaceFields,
				namingRoute: storedCase.namingRoute.map { levelOfStoredLevel[$0] ?? $0 },
				narrowestAccess: storedCase.narrowestAccess,
			)
			if let index = assembledIndexOfStoredCase[storedIndex] {
				cases[index] = carriedCase
			} else {
				assembledIndexOfStoredCase[storedIndex] = cases.count
				cases.append(carriedCase)
			}
		}
		return (SeamSignature.Places(levels: levels, cases: cases, declarationLists: declarationLists), assembledIndexOfStoredCase)
	}
}

extension SeamSignature.Places {
	/// Whether a level whose declarations hold a parameter of a builder function a lazy cycle closes on is reached along more
	/// than one route: it has two parents or more, or a level above it has. The parameters a type's builder function takes
	/// follow from where the cycles beneath it close, which can differ between those routes, while the graph holds one level,
	/// and so one list of parameters, for all of them. A stand-in until the per-variant cycle fold drafts such a type's levels
	/// per variant, which its readers fall back from to the per-place walks. One pass down from each level with several
	/// parents, then one read of each level reached.
	var holdsCycleParameterReachedAlongSeveralRoutes: Bool {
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
		return levels.indices.contains { index in
			isReachedAlongSeveralRoutes[index] && declarationLists[levels[index].declarationList].contains(where: \.isCycleParameter)
		}
	}
}
