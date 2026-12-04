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

/// The values a mock root's tree holds for parameters that the tiers of the public mocks of other modules it calls omit,
/// judged from a place graph of its world rather than by the walk of its tree (`ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)`),
/// which they equal.
///
/// The graph is drafted to the calls whose tier omits a parameter (`SeamPlacesDrafts.Targets.publicMockCallsOmittingParameters`),
/// never stored, and read as the seam's writer reads its own (`TierOmissionLevels`): a call's leaf reads its label from
/// the nearest level above it on each route that declares the label, that level's first declaration of the label that
/// provides the leaf's form being the value, where it is bound before the level's next property. A mock root's level
/// declares, before its children, what its type forwards and the dependencies the mock is passed, as the walk's scope
/// does (`TypeFactsGraph.worldBindings`). Where the graph cannot answer yet, the walk judges the tree (`Fallback`).
enum PublicMockTierOmissionsFromPlaces {
	/// Why the walk of a mock root's tree judges its omissions instead of its graph.
	enum Fallback: String, Sendable {
		/// A call that omits a parameter may be made inside a fill of a call of another module's public mock, whose fields
		/// the graph's levels outside fills do not hold.
		case callInsideFill
		/// A level that lists a parameter of a builder function a lazy cycle closes on is reached along several routes, as
		/// for a seam (`SeamTierOmissionsFromPlaces.Fallback.cycleParameterReachedAlongSeveralRoutes`).
		case cycleParameterReachedAlongSeveralRoutes
		/// A call reads a value from a parameter of a builder function a lazy cycle closes on, which is judged at the calls of
		/// the function, as for a seam (`SeamTierOmissionsFromPlaces.Fallback.providerIsCycleParameter`).
		case providerIsCycleParameter

		/// The step a tree that falls back for this reason counts.
		var workStep: GenerationWork.Step {
			switch self {
			case .callInsideFill:
				.judgingPublicMockTierOmissionsByWalkForCallInsideFill
			case .cycleParameterReachedAlongSeveralRoutes:
				.judgingPublicMockTierOmissionsByWalkForCycleParameterReachedAlongSeveralRoutes
			case .providerIsCycleParameter:
				.judgingPublicMockTierOmissionsByWalkForProviderIsCycleParameter
			}
		}
	}

	/// What the graph finds of a mock root's tree.
	enum Judgement: Sendable {
		/// Every omission the walk finds, each one once.
		case omissions([ScopeGenerator.PublicMockTierOmission])
		/// The walk judges the tree.
		case fallback(Fallback)
	}

	/// What the graph finds of the mock tree `world` was built from.
	/// - Parameter world: The mock root's world, built with `forMockGeneration: true`.
	static func judgement(ofTreeIn world: TypeFactsGraph) -> Judgement {
		// A fill's tree is no level of the graph, so a call made in one is not judged here.
		if !world.fills.isEmpty, world.graph.nodes.contains(where: { node in node.scope.publicMockCall.map { !$0.omittedParameters.isEmpty } ?? false }) {
			return .fallback(.callInsideFill)
		}
		let drafts = SeamPlacesDrafts(world: world, targets: .publicMockCallsOmittingParameters)
		guard !drafts.levels.isEmpty else { return .omissions([]) }
		let assembly = drafts.assembledLevels(parameters: [], solvesCycleFunctionParameters: true)
		let places = SeamSignature.Places(levels: assembly.levels, cases: [], declarationLists: assembly.declarationLists)
		guard !(assembly.takesDifferentCycleParametersAtSomePlace && places.holdsCycleParameterReachedAlongSeveralRoutes) else { return .fallback(.cycleParameterReachedAlongSeveralRoutes) }
		var omissionLevels = TierOmissionLevels(places: places, workStep: .judgingPublicMockTierOmissionsFromPlaces)

		var omissions = [ScopeGenerator.PublicMockTierOmission]()
		for (index, (level, draft)) in zip(places.levels, assembly.draftedLevels).enumerated() where level.closesOn == nil && assembly.inLineLevelByDraft[draft] == index {
			let targets = world.edges(from: world.declaration(of: draft.variant))
			let call = world.graph.nodes[Int(targets[targets.startIndex + Int(draft.edge)])]
			guard !call.key.isFill, let publicMockCall = call.scope.publicMockCall else { continue }
			let leaf = call.scope.instantiable
			for parameter in publicMockCall.omittedParameters {
				guard case let .received(property, _) = parameter.role,
				      let leafDependency = leaf.dependencies.first(where: { $0.property.label == property.label })
				else { continue }
				let unwrappedProperty = leafDependency.property.asUnwrappedProperty
				for decidingLevel in omissionLevels.decidingLevels(ofLabel: property.label)[index].sorted() {
					guard let provider = omissionLevels.hidingDeclarations(ofLabel: property.label, at: decidingLevel).first(where: { TierOmissionLevels.provides(unwrappedProperty, $0.declaration) })?.declaration,
					      provider.isBoundBeforeNextProperty
					else { continue }
					guard !provider.isCycleParameter else { return .fallback(.providerIsCycleParameter) }
					// A declaration no dependency of its type states, such as a dependency the mock root promotes, is located
					// where the type that declares it is, as the walk locates it.
					let declaringInstantiable = world.graph.nodes[Int(world.declaration(of: assembly.draftedLevels[decidingLevel].variant))].scope.instantiable
					omissions.append(ScopeGenerator.PublicMockTierOmission(
						publicMockCall: publicMockCall,
						parameter: parameter,
						receivedProperty: property,
						providerProperty: provider.field.property,
						providerDeclaringType: provider.field.declaringType,
						providerDeclarationLocation: provider.field.declarationLocation ?? declaringInstantiable.declarationLocation,
						providerIsHandedToFill: false,
					))
				}
			}
		}
		return .omissions(omissions)
	}
}
