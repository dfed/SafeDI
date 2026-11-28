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
	/// Each own case by its sites' owner declaration, hole edge and family.
	let ownCaseByKey: [SeamPlacesCaseAssembly.OwnKey: Int]

	/// The own case that holds the site at `path`, a site of the seam's tree built in the `@Sendable` family where
	/// `isBuiltInSendableFunction`: the case of its owner's declaration, hole edge and family. `nil` for a path the drafts
	/// do not place (`SeamPlacesDrafts.ownerLevel(ofSitePath:)`).
	func ownCaseIndex(ofSitePath path: [Property], isBuiltInSendableFunction: Bool) -> Int? {
		guard let level = drafts.ownerLevel(ofSitePath: path) else { return nil }
		return ownCaseByKey[SeamPlacesCaseAssembly.OwnKey(declaration: drafts.world.declaration(of: level.variant), edge: level.edge, isSendable: isBuiltInSendableFunction)]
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
