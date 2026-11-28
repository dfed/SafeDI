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
	/// The drafts the graph is assembled from, which place a site of the seam's tree (`SeamPlacesDrafts.ownerLevel(ofSitePath:)`).
	let drafts: SeamPlacesDrafts
	/// Each own case's index by its sites' owner declaration, hole edge and family.
	let ownCaseByKey: [SeamPlacesCaseAssembly.OwnKey: Int]
	/// Each passed-up case's index by its call's level, its family and the called case it refers to.
	let passedUpCaseByKey: [SeamPlacesCaseAssembly.PassedUpKey: Int]
	/// The cases whose levels were not assembled, which the graph leaves out.
	let unassembled: [String]

	/// Whether a level whose declarations hold a parameter of a builder function a lazy cycle closes on is reached along more
	/// than one route: it has two parents or more, or a level above it has. The parameters a type's builder function takes
	/// follow from where the cycles beneath it close, which can differ between those routes, while the graph holds one level,
	/// and so one list of parameters, for all of them. A stand-in until the per-variant cycle fold drafts such a type's levels
	/// per variant: a seam whose graph holds one is handed to its callers as every place, as before. One pass down from each
	/// level with several parents, then one read of each level reached.
	var holdsCycleParameterReachedAlongSeveralRoutes: Bool {
		let levels = places.levels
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
			isReachedAlongSeveralRoutes[index] && places.declarationLists[levels[index].declarationList].contains(where: \.isCycleParameter)
		}
	}

	/// The case of the place `calledCase` names, which the call at `callPath`, a path of the seam's tree, presents in the
	/// family `isBuiltInSendableFunction` names, or `nil` where the drafts place no such call: its path crosses a fill, or
	/// its case was not assembled.
	func passedUpCaseIndex(presentedByCallAt callPath: [Property], isBuiltInSendableFunction: Bool, calledCase: SeamSignature.Places.CalledCase) -> Int? {
		guard let callLevel = drafts.ownerLevel(ofSitePath: callPath) else { return nil }
		return passedUpCaseByKey[SeamPlacesCaseAssembly.PassedUpKey(owner: callLevel, isSendable: isBuiltInSendableFunction, calledCase: calledCase)]
	}

	/// The own case of the place at `sitePath`, a site of the seam's tree, built in the family `isBuiltInSendableFunction`
	/// names, or `nil` where the drafts place no such site: its path crosses a fill, or its case was not assembled.
	func ownCaseIndex(ofSiteAt sitePath: [Property], isBuiltInSendableFunction: Bool) -> Int? {
		guard let ownerLevel = drafts.ownerLevel(ofSitePath: sitePath) else { return nil }
		return ownCaseByKey[SeamPlacesCaseAssembly.OwnKey(declaration: drafts.world.declaration(of: ownerLevel.variant), edge: ownerLevel.edge, isSendable: isBuiltInSendableFunction)]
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
		)
	}

	/// The level of the scope that owns the site at `path`, a site of the seam's tree, from the root to the hole's own
	/// property: the variant the path's scopes reach from the seam's root, each property an edge its body builds in
	/// order, and the hole's edge there. `nil` for a path that leaves the drafts' edges, as one inside a fill does, which the
	/// facts world starts again beneath.
	func ownerLevel(ofSitePath path: [Property]) -> SeamPlacesLevelID? {
		var variant = world.rootVariant(0)
		for (index, property) in path.enumerated() {
			let targets = world.edges(from: world.declaration(of: variant))
			guard let edge = targets.firstIndex(where: { world.graph.nodes[Int($0)].property == property }), !world.graph.nodes[Int(targets[edge])].key.isFill else { return nil }
			let edgeIndex = edge - targets.startIndex
			guard index + 1 < path.count else { return SeamPlacesLevelID(variant: variant, edge: Int32(edgeIndex)) }
			let callees = world.calls(of: variant)
			variant = callees[callees.startIndex + edgeIndex]
		}
		return nil
	}
}

extension SeamAssembledPlaces {
	/// The graph with the per-case additions of `stored`'s cases, the walk's, and each of `stored`'s cases' index in it: the
	/// assembled case of the same spelling (`SeamPlacesLevelAssembly.spellings(of:levels:)`), else the first of the same
	/// kind, family and owner, each assembled case matched once; `nil` for a stored case none matches.
	func replacing(_ stored: SeamSignature.Places) -> (places: SeamSignature.Places, assembledIndexOfStoredCase: [Int?]) {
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
		let cases = places.cases.enumerated().map { index, placeCase in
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
		return (SeamSignature.Places(levels: places.levels, cases: cases, declarationLists: places.declarationLists), assembledIndexOfStoredCase)
	}
}
