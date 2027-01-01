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

// A seam's place graph assembled from its facts drafts, which every run builds for a seam or a public mock whose tree holds a
// place or passes a builder up, for `ownHolesFromFacts(of:assembledPlaces:…)` to read each place's fields from.

/// A seam's place graph assembled from its facts drafts.
struct SeamAssembledPlaces {
	/// The levels and the declaration lists.
	let places: SeamSignature.Places
	/// The drafts the graph is assembled from, which place a site of the seam's tree (`ownerLevel(ofRoute:)`).
	let drafts: SeamPlacesDrafts
	/// The key of the fill each fill edge passes (`ScopeGenerator.fillKey(of:)`), by the edge's position among the graph's
	/// edges.
	let fillKeyByEdge: [Int32: String]
	/// The level each drafted level is built in line as, and each fill call's entry level (`SeamPlacesLevelAssembly`),
	/// which place a route of the facts walk (`SeamSiteWalk`) in the graph.
	let inLineLevelByDraft: [SeamPlacesLevelID: Int]
	let entryLevelByCall: [SeamPlacesLevelID: Int]
	/// The cycle parameters each variant's and each place's function takes (`SeamPlacesLevelAssembly.variantCycleParameters`).
	let variantCycleParameters: TypeFactsVariantCycleParameters?

	/// The route in the graph of the hole a `.place` event of a walk hands, with the steps on the walk's route at that event:
	/// each scope's level before its next edge, root first, a fill's call's level followed by the fill's entry level, the
	/// hole's owner level last; `nil` where a level was not assembled.
	func route(along steps: [SeamSiteWalkStep], to hole: SeamSiteWalkStep) -> SeamSignature.Places.Route? {
		guard let levels = levels(of: steps), let owner = inLineLevelByDraft[hole.level] else { return nil }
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

	/// For each level of the route `route(along:to:)` gives the same hole, the labels its variant's function takes as cycle
	/// parameters at the place the route builds it, in the order it takes them, for `SeamSignature.Places.RouteAnswers` to
	/// read only those of its level's cycle parameters, and whether that place is a later round's; empty for a fill's entry level. `nil` where no variant's function
	/// takes a cycle parameter.
	func cycleParametersAtPosition(along steps: [SeamSiteWalkStep], to level: SeamPlacesLevelID) -> [TypeFactsVariantCycleParameters.ParametersAtPlace]? {
		guard let variantCycleParameters, !variantCycleParameters.parametersByVariant.isEmpty else { return nil }
		var declarations = [DeclarationID?]()
		for step in steps {
			switch step.kind {
			case .property:
				declarations.append(drafts.world.declaration(of: step.level.variant))
			case .fill:
				declarations += [drafts.world.declaration(of: step.level.variant), nil]
			case .filled:
				break
			}
		}
		return variantCycleParameters.parametersAtEachPlace(along: declarations + [drafts.world.declaration(of: level.variant)], in: drafts.world)
	}
}

extension SeamPlacesDrafts {
	/// The graph assembled from the drafts.
	/// - Parameter solvedCycleParameters: The cycle parameters of the drafts' world, where the caller solved them already.
	func assembledPlaces(parameters: [SeamSignature.Parameter], access: SeamPlacesFieldAccess, cycleParameters solvedCycleParameters: SeamPlacesCycleParameters? = nil, listing labelsReceivedOnlyIfAvailable: Set<String>? = nil) -> SeamAssembledPlaces {
		let assembly = assembledLevels(parameters: parameters, access: access, cycleParameters: solvedCycleParameters ?? SeamPlacesCycleParameters(world: world, solvesCycleFunctionParameters: true), listing: labelsReceivedOnlyIfAvailable)
		return SeamAssembledPlaces(
			places: SeamSignature.Places(levels: assembly.levels, declarationLists: assembly.declarationLists),
			drafts: self,
			fillKeyByEdge: Dictionary(tree.fills.map { world.fills[Int($0)] }.map { ($0.edge, world.fillKeyTexts[Int($0.key)]) }, uniquingKeysWith: { first, _ in first }),
			inLineLevelByDraft: assembly.inLineLevelByDraft,
			entryLevelByCall: assembly.entryLevelByCall,
			variantCycleParameters: assembly.variantCycleParameters,
		)
	}
}
