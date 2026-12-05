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
/// judged from a place graph of its world, drafted to the calls whose tier omits a parameter
/// (`SeamPlacesDrafts.Targets.publicMockCallsOmittingParameters`), never stored, and read as `TierOmissionLevels` reads
/// it. A mock root's level declares, before its children, what its type forwards and the dependencies the mock is
/// passed, as the walk's scope does (`TypeFactsGraph.worldBindings`). A call made inside a fill of another call reads the
/// fill's entry level, which binds the fields of the hole's struct, then the levels above the call that passes the fill.
enum PublicMockTierOmissionsFromPlaces {
	/// Every omission the graph finds of the mock tree `world` was built from, each once.
	/// - Parameter world: The mock root's world, built with `forMockGeneration: true`.
	static func omissions(ofTreeIn world: TypeFactsGraph) -> [ScopeGenerator.PublicMockTierOmission] {
		omissionsAndOmittingCalls(ofTreeIn: world).omissions
	}

	/// The same, beside every call of another module's public mock in the tree that omits a parameter, in the order of
	/// their levels, which is the tree's order: a node's own call, then the calls in the trees of the fills it passes, depth
	/// first. Both come from one pass over the levels drafted for this mock, once.
	static func omissionsAndOmittingCalls(ofTreeIn world: TypeFactsGraph) -> (omissions: [ScopeGenerator.PublicMockTierOmission], omittingCalls: [PublicMockCall]) {
		let drafts = SeamPlacesDrafts(world: world, targets: .publicMockCallsOmittingParameters)
		guard !drafts.levels.isEmpty else { return ([], []) }
		var levels = TierOmissionLevels(world: world, assembly: drafts.assembledLevels(parameters: [], solvesCycleFunctionParameters: true, declaresRootForwardedProperties: true), workStep: .judgingPublicMockTierOmissionsFromPlaces)
		var omissions = [ScopeGenerator.PublicMockTierOmission]()
		var omittingCalls = [PublicMockCall]()
		for (index, call) in levels.callLevels(inFills: true) {
			guard let publicMockCall = call.scope.publicMockCall else { continue }
			if !publicMockCall.omittedParameters.isEmpty {
				omittingCalls.append(publicMockCall)
			}
			let leaf = call.scope.instantiable
			for parameter in publicMockCall.omittedParameters {
				guard case let .received(property, _) = parameter.role,
				      let leafDependency = leaf.dependencies.first(where: { $0.property.label == property.label })
				else { continue }
				let unwrappedProperty = leafDependency.property.asUnwrappedProperty
				for decidingLevel in levels.decidingLevels(ofLabel: property.label, at: index).sorted() {
					let level = levels.places.levels[decidingLevel]
					for provider in levels.providers(ofLabel: property.label, readingAs: unwrappedProperty, decidedAt: decidingLevel) {
						let omission = if level.key.builtType == nil, let filledType = level.key.filledType {
							// A field of the hole's struct is built by the called mock's tree and handed to the fill through the call,
							// located at the dependency that leads to the outermost call, as the walk locates it.
							ScopeGenerator.PublicMockTierOmission(
								publicMockCall: publicMockCall,
								parameter: parameter,
								receivedProperty: property,
								providerProperty: provider.field.property,
								providerDeclaringType: filledType,
								providerDeclarationLocation: referenceLocation(ofFillEntry: decidingLevel, in: levels),
								providerIsHandedToFill: true,
							)
						} else {
							// A declaration no dependency of its type states, such as a dependency the mock root promotes, is located
							// where the type that declares it is, as the walk locates it.
							ScopeGenerator.PublicMockTierOmission(
								publicMockCall: publicMockCall,
								parameter: parameter,
								receivedProperty: property,
								providerProperty: provider.field.property,
								providerDeclaringType: provider.field.declaringType,
								providerDeclarationLocation: provider.field.declarationLocation ?? levels.instantiable(ofLevel: decidingLevel).declarationLocation,
								providerIsHandedToFill: false,
							)
						}
						omissions.append(omission)
					}
				}
			}
		}
		return (omissions, omittingCalls)
	}

	/// The location of the dependency in the mock's tree that leads to the outermost call whose fills enclose the fill entry
	/// level `entryLevel`: above the levels in fills is the outermost call's own level, whose parent builds it under a
	/// dependency of its type, else at its type's declaration.
	private static func referenceLocation(ofFillEntry entryLevel: Int, in levels: TierOmissionLevels) -> Dependency.DeclarationLocation? {
		var level = entryLevel
		while levels.places.levels[level].key.isInFill, let parent = levels.places.levels[level].parents.first {
			level = parent
		}
		let caller = levels.places.levels[level].parents.first ?? level
		let instantiable = levels.instantiable(ofLevel: caller)
		let nextProperty = levels.places.levels[caller].key.nextProperty
		return instantiable.dependencies.first { $0.property == nextProperty && !$0.source.isReceived }?.declarationLocation ?? instantiable.declarationLocation
	}
}
