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

/// The values a seam's own tree holds for parameters that the tiers of the seams it calls omit, or that no tier takes,
/// judged from a place graph of its facts, drafted to the calls whose tier omits a parameter
/// (`SeamPlacesDrafts.Targets.callsOmittingParameters`), never stored, and read as `TierOmissionLevels` reads it.
///
/// A provider in a file the run cannot read is reported where the module refers to what leads to the call, on each route
/// the level that declares it decides the label on.
enum SeamTierOmissionsFromPlaces {
	/// Every omission the graph finds of the production tree `world` was built from, a seam's own tree or any other root's,
	/// each once.
	/// - Parameters:
	///   - world: The root's world, built with `forMockGeneration: false`.
	///   - root: The root's type. A seam's own dependencies declare those of its parameters that are not passed through.
	///   - parameters: The seam's parameters, which its root declares first; empty for a root that is no seam.
	///   - isReadableFile: Whether the run can read a file a declaration records.
	///   - isOwnFile: Whether a file a declaration records is one of the module's own files.
	static func omissions(ofTreeIn world: TypeFactsGraph, root seam: Instantiable, parameters: [SeamSignature.Parameter], isReadableFile: (String) -> Bool, isOwnFile: (String) -> Bool) -> [ScopeGenerator.SeamTierOmission] {
		let drafts = SeamPlacesDrafts(world: world, tree: world.tree(ofRoot: 0), targets: .callsOmittingParameters)
		guard !drafts.levels.isEmpty else { return [] }
		var levels = TierOmissionLevels(world: world, assembly: drafts.assembledLevels(parameters: parameters, solvesCycleFunctionParameters: true), workStep: .judgingSeamTierOmissionsFromPlaces)

		// Where the module refers to what leads to a scope, on each route to it, as the walk finds it: a scope's construction is
		// referred to by its parent's dependency that builds it where the parent is declared in one of the module's own files,
		// and otherwise where the parent's construction is; the root's is its own declaration. Each route's location is paired
		// with the level that decides the label on it, as each route's call reads the value that level declares. Found only for
		// a provider in a file the run cannot read, which is reported there.
		func referenceLocation(of property: Property?, in instantiable: Instantiable, below enclosing: Dependency.DeclarationLocation?) -> Dependency.DeclarationLocation? {
			guard let property, instantiable.sourceFilePath.map(isOwnFile) ?? false else { return enclosing }
			return instantiable.dependencies.first { !$0.source.isReceived && $0.property == property }?.declarationLocation ?? enclosing
		}
		struct RouteReference: Hashable {
			let decidingLevel: Int?
			let location: Dependency.DeclarationLocation?
		}
		// Found again for each omission whose provider is unreadable, which only an error reports.
		func routeReferences(ofLabel label: String) -> [Set<RouteReference>] {
			let places = levels.places
			var references = [Set<RouteReference>](repeating: [], count: places.levels.count)
			let declares = places.levels.indices.map { !levels.hidingDeclarations(ofLabel: label, at: $0).isEmpty }
			let rootLevels = places.levels.indices.filter { places.levels[$0].parents.isEmpty }
			for level in rootLevels {
				references[level] = [RouteReference(decidingLevel: declares[level] ? level : nil, location: seam.declarationLocation)]
			}
			var levelsToVisit = rootLevels
			while let level = levelsToVisit.popLast() {
				let levelInstantiable = levels.instantiable(ofLevel: level)
				for child in levels.children[level] {
					let childProperty = world.graph.nodes[Int(world.declaration(of: levels.assembly.draftedLevels[child].variant))].property
					let reached = Set(references[level].map { reference in
						RouteReference(
							decidingLevel: declares[child] ? child : reference.decidingLevel,
							location: referenceLocation(of: childProperty, in: levelInstantiable, below: reference.location),
						)
					})
					guard !references[child].isSuperset(of: reached) else { continue }
					references[child].formUnion(reached)
					levelsToVisit.append(child)
				}
			}
			return references
		}

		var omissions = [ScopeGenerator.SeamTierOmission]()
		for (index, call) in levels.callLevels(inFills: false) {
			guard let seamCall = call.scope.seamCall else { continue }
			let leaf = call.scope.instantiable
			let omittedParameters = seamCall.omittedParameters.map { ($0, false) } + seamCall.noTierParameters.map { ($0, true) }
			for (parameter, isNoTierParameter) in omittedParameters {
				guard let leafDependency = leaf.dependencies.first(where: { $0.property.label == parameter.property.label }) else { continue }
				let unwrappedProperty = leafDependency.property.asUnwrappedProperty
				for decidingLevel in levels.decidingLevels(ofLabel: parameter.property.label)[index].sorted() {
					for provider in levels.providers(ofLabel: parameter.property.label, readingAs: unwrappedProperty, decidedAt: decidingLevel) {
						let (declaringType, location) = Self.declaringTypeAndLocation(of: provider, seam: seam)
						// Read only where the provider's file cannot be read: once for each location a route the level decides
						// refers to the call from.
						let referenceLocations: [Dependency.DeclarationLocation?] = if location.map({ isReadableFile($0.filePath) }) ?? false {
							[nil]
						} else {
							routeReferences(ofLabel: parameter.property.label)[index]
								.filter { $0.decidingLevel == decidingLevel }
								.map { referenceLocation(of: call.property, in: levels.instantiable(ofLevel: index), below: $0.location) }
								.uniqued()
						}
						for referenceLocation in referenceLocations {
							omissions.append(ScopeGenerator.SeamTierOmission(
								seam: leaf,
								seamCall: seamCall,
								parameter: parameter,
								isNoTierParameter: isNoTierParameter,
								providerProperty: provider.field.property,
								providerDeclaringType: declaringType,
								providerDeclarationLocation: location,
								referenceLocation: referenceLocation,
							))
						}
					}
				}
			}
		}
		return omissions
	}

	/// The type that declares `declaration` and where, as the walk names a provider: a parameter of the seam is declared by
	/// the seam where it is one of the seam's own dependencies, and by no type where it passes through.
	private static func declaringTypeAndLocation(of declaration: SeamSignature.Places.Declaration, seam: Instantiable) -> (TypeDescription?, Dependency.DeclarationLocation?) {
		guard declaration.isSeamParameter else { return (declaration.field.declaringType, declaration.field.declarationLocation) }
		let ownDependency = seam.dependencies.first { $0.property == declaration.field.property }
		return (ownDependency.map { _ in seam.concreteInstantiable }, ownDependency?.declarationLocation ?? seam.declarationLocation)
	}
}
