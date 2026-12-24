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

extension FillFindingsFromFacts {
	/// The findings of the cases nested by type that a seam call whose scope is `scope` fills, as the tree's check finds
	/// them at the call (`DependencyTreeGenerator.findingsOfCasesNestedByType(caseKeys:placesByCaseKey:emittingFillByCaseKey:callerModule:)`):
	/// each case's places in the order of the call's arguments (`holeArguments`), each with the hole its fill binds (`entries`, every fill of
	/// the call, where the tree builds some and lets another stand for the rest), and of the fill that generates the case's
	/// code, the labels its tree reads outside the fill (`labelsReceivedBySite`) and the first place its tree builds or a call
	/// in it passes up (`firstPlaceBuilt`, by the fill's key), which a case of both root enums is reported for
	/// (`placeInsideFillOfCaseOfBothRootEnums`).
	static func findingsOfCasesNestedByType(
		filledBy scope: ConstructionScope,
		passing holeArguments: [ConstructionScope.HoleArgument],
		entries: [DependencyTreeGenerator.CaseJudgementEntry],
		labelsReceivedBySite: [SeamSignature.Hole.Site: Set<String>],
		firstPlaceBuilt: @escaping (_ fillKey: String) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PlaceInsideFill?,
		callerModule: ModuleIdentity,
	) -> [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding] {
		// A call of a public mock judges no case nested by type, as the tree's check judges a seam call's alone.
		guard scope.seamCall != nil else { return [] }
		// One entry for each way to the place, the first way's first.
		var entriesByKey = [String: [DependencyTreeGenerator.CaseJudgementEntry]]()
		for entry in entries {
			entriesByKey[ScopeGenerator.fillKey(of: entry.hole), default: []].append(entry)
		}
		var caseKeys = [String]()
		var placesByCaseKey = [String: [SeamSignature.Hole]]()
		var emittingFillByCaseKey = [String: DependencyTreeGenerator.EmittingFill]()
		for case let .fill(argumentHole, _, _) in holeArguments where argumentHole.enumPlace != nil {
			// The world makes every fill the call passes (`judgedFills`), so each place has its fill's entry, whose place is the
			// hole the fill binds; it declines a call that passes an enclosing fill on, the one fill it would not make.
			guard let entriesOfPlace = entriesByKey[ScopeGenerator.fillKey(of: argumentHole)], let entry = entriesOfPlace.first else { continue }
			let caseKey = ScopeGenerator.fillCaseKey(of: argumentHole)
			if placesByCaseKey[caseKey] == nil {
				caseKeys.append(caseKey)
			}
			placesByCaseKey[caseKey, default: []] += entriesOfPlace.map(\.hole)
			if entry.fill.emitsCode {
				let labels = labelsReceivedBySite[entry.hole.site] ?? []
				let fillKey = ScopeGenerator.fillKey(of: argumentHole)
				emittingFillByCaseKey[caseKey] = DependencyTreeGenerator.EmittingFill(readsLabel: { labels.contains($0) }, firstPlaceBuilt: { firstPlaceBuilt(fillKey) })
			}
		}
		return DependencyTreeGenerator.findingsOfCasesNestedByType(
			caseKeys: caseKeys,
			placesByCaseKey: placesByCaseKey,
			emittingFillByCaseKey: emittingFillByCaseKey,
			callerModule: callerModule,
		)
	}

	/// A step of the walk for the first place a fill builds (`firstPlaceBuilt(inFillAt:enclosingKeys:in:)`).
	private enum PlaceStep {
		/// A fill's generator, whose one child is the type at the node.
		case fill(DeclarationID, enclosingKeys: Set<String>)
		/// The scope at the node.
		case scope(DeclarationID, enclosingKeys: Set<String>)
	}

	/// The first place the tree of the fill whose node is `fillNode` builds or a call in it passes up, as the tree's walk
	/// finds it (`firstPlaceBuilt(inFill:)` in `SeamBuilderParameters`): the scopes in the order the tree declares them, each
	/// looking at its children, the fill's own type first, which a fill's generator, building no type of its own, is the
	/// parent of. A site is a child of the type that declares its property; a call passes a place up where it passes a
	/// hole of its seam on. A call that passes a fill of a call around it on re-enters that fill by name, which builds none
	/// of its tree (`edgesBuilt(from:reenteringKeys:in:)`), so the walk skips such a fill, whose keys are those of
	/// `enclosingKeys` and of every call the walk entered. A scope that builds a declaration the fill is built beneath closes
	/// a cycle there and builds nothing, and one the walk met before found nothing then.
	static func firstPlaceBuilt(inFillAt fillNode: DeclarationID, enclosingKeys: Set<String>, in world: some FillJudgeWorld) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PlaceInsideFill? {
		var builtAbove = Set<DeclarationID>()
		var pendingAbove = [fillNode]
		while let declaration = pendingAbove.popLast() {
			for parent in world.parentDeclarations(of: declaration) where builtAbove.insert(parent).inserted {
				pendingAbove.append(parent)
			}
		}
		var steps = [PlaceStep.fill(fillNode, enclosingKeys: enclosingKeys)]
		var visited = builtAbove
		while let step = steps.popLast() {
			switch step {
			case let .fill(node, keys):
				// The fulfilling type is no site of its own fill.
				if let place = passedUpPlace(of: node, in: world) {
					return place
				} else {
					steps.append(.scope(node, enclosingKeys: keys))
				}
			case let .scope(declaration, keys):
				guard visited.insert(declaration).inserted else { continue }
				let edges = world.edges(from: declaration)
				// The fill edges are last (`TypeFactsGraph.reentryFillEdges(of:)`), one fill of the world each.
				let fillEdges = world.reentryFillEdges(of: declaration)
				let keysInsideCall = keys.union(fillEdges.map(\.key))
				let instantiable = world.scope(of: declaration).instantiable
				var children = [PlaceStep]()
				for child in edges.dropLast(fillEdges.count) {
					switch world.kind(of: child) {
					case .hole:
						if let place = world.property(of: child).map({ sitePlace(of: $0, declaredBy: instantiable) }) {
							return place
						}
					case .alias:
						break
					case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
						if let place = passedUpPlace(of: child, in: world) {
							return place
						}
						children.append(.scope(child, enclosingKeys: keys))
					}
				}
				for fillEdge in fillEdges where !keys.contains(fillEdge.key) {
					children.append(.fill(fillEdge.target, enclosingKeys: keysInsideCall))
				}
				steps.append(contentsOf: children.reversed())
			}
		}
		return nil
	}

	/// The place of a site of `property`, which `instantiable` declares.
	private static func sitePlace(of property: Property, declaredBy instantiable: Instantiable) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PlaceInsideFill {
		let dependency = instantiable.dependencies.first { $0.property == property }
		return .init(ownerType: instantiable.concreteInstantiable, property: property, instantiatedType: dependency?.asInstantiatedType ?? property.typeDescription.asInstantiatedType, declarationLocation: dependency?.declarationLocation)
	}

	/// The first hole the call at `declaration` passes up, as a place, or `nil` where it passes none.
	private static func passedUpPlace(of declaration: DeclarationID, in world: some FillJudgeWorld) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PlaceInsideFill? {
		for case let .passUp(hole) in world.scope(of: declaration).holeArguments {
			return .init(ownerType: hole.ownerType, property: hole.property, instantiatedType: hole.instantiatedType, declarationLocation: hole.declarationLocation)
		}
		return nil
	}
}
