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
/// judged from a place graph of its facts rather than by the walk of its tree (`ScopeGenerator.seamTierOmissions(ofTreeRootedAt:isOwnFile:)`),
/// which they equal.
///
/// The graph is drafted to the calls whose tier omits a parameter (`SeamPlacesDrafts.Targets.callsOmittingParameters`),
/// never stored. A call's leaf reads its label from the nearest level above it on each route that declares the label, as
/// generation resolves it: a scope's own declarations hide the parameters of the builder function a lazy cycle closes on,
/// which hide everything above, and the seam's root's own declarations hide the seam's parameters. That level's first
/// declaration of the label that provides the leaf's form is the value, where it is bound before the level's next
/// property; one bound later is unavailable there, and the call passes `nil`. The levels each label is decided at are
/// found once per label, from the root down, so the work grows with the levels and the labels, never with the routes.
///
/// A provider in a file the run cannot read is reported where the module refers to what leads to the call, on each route
/// the level that declares it decides the label on. Where the graph cannot answer yet, the walk judges the tree (`Fallback`).
enum SeamTierOmissionsFromPlaces {
	/// Why the walk of a seam's tree judges its omissions instead of its graph.
	enum Fallback: String, Sendable {
		/// A level that lists a parameter of a builder function a lazy cycle closes on is reached along several routes, and
		/// some variant's function takes different parameters at different places, while the graph holds one list for each
		/// level (`SeamSignature.Places.holdsCycleParameterReachedAlongSeveralRoutes`,
		/// `SeamPlacesCycleParameters.takesDifferentParametersAtSomePlace`).
		case cycleParameterReachedAlongSeveralRoutes

		/// The step a tree that falls back for this reason counts.
		var workStep: GenerationWork.Step {
			switch self {
			case .cycleParameterReachedAlongSeveralRoutes:
				.judgingSeamTierOmissionsByWalkForCycleParameterReachedAlongSeveralRoutes
			}
		}
	}

	/// What the graph finds of a seam's own tree.
	enum Judgement: Sendable {
		/// Every omission the walk finds, each one once.
		case omissions([ScopeGenerator.SeamTierOmission])
		/// The walk judges the tree.
		case fallback(Fallback)
	}

	/// What the graph finds of the production tree `world` was built from: a seam's own tree, or any other root's.
	/// - Parameters:
	///   - world: The root's world, built with `forMockGeneration: false`.
	///   - root: The root's type. A seam's own dependencies declare those of its parameters that are not passed through.
	///   - parameters: The seam's parameters, which its root declares first; empty for a root that is no seam.
	///   - isReadableFile: Whether the run can read a file a declaration records.
	///   - isOwnFile: Whether a file a declaration records is one of the module's own files.
	static func judgement(ofTreeIn world: TypeFactsGraph, root seam: Instantiable, parameters: [SeamSignature.Parameter], isReadableFile: (String) -> Bool, isOwnFile: (String) -> Bool) -> Judgement {
		let drafts = SeamPlacesDrafts(world: world, targets: .callsOmittingParameters)
		guard !drafts.levels.isEmpty else { return .omissions([]) }
		let assembly = drafts.assembledLevels(parameters: parameters, solvesCycleFunctionParameters: true)
		let places = SeamSignature.Places(levels: assembly.levels, cases: [], declarationLists: assembly.declarationLists)
		guard !(assembly.takesDifferentCycleParametersAtSomePlace && places.holdsCycleParameterReachedAlongSeveralRoutes) else { return .fallback(.cycleParameterReachedAlongSeveralRoutes) }
		var children = [[Int]](repeating: [], count: places.levels.count)
		for (index, level) in places.levels.enumerated() {
			for parent in level.parents {
				children[parent].append(index)
			}
		}

		/// The declarations of `label` at `level` that a read of it there chooses among: the scope's own, else the
		/// parameters of its builder function a lazy cycle closes on, else, at the root, the seam's parameters. Empty where
		/// the level declares none, and the read looks above.
		func hidingDeclarations(ofLabel label: String, at level: Int) -> [(index: Int, declaration: SeamSignature.Places.Declaration)] {
			let labelled = places.declarations(ofLevel: level).enumerated().filter { $0.element.field.property.label == label && !$0.element.isReboundByBuilderFunction }
			let own = labelled.filter { !$0.element.isSeamParameter && !$0.element.isCycleParameter }
			guard own.isEmpty else { return own.map { ($0.offset, $0.element) } }
			let cycleParameters = labelled.filter(\.element.isCycleParameter)
			guard cycleParameters.isEmpty else { return cycleParameters.map { ($0.offset, $0.element) } }
			return labelled.filter(\.element.isSeamParameter).map { ($0.offset, $0.element) }
		}

		// For each label a call reads, the levels that decide it on the routes to each level: a level that declares it
		// decides it for itself; any other is decided where its parents are.
		var decidingLevelsByLabel = [String: [Set<Int>]]()
		func decidingLevels(ofLabel label: String) -> [Set<Int>] {
			if let known = decidingLevelsByLabel[label] {
				return known
			}
			var deciding = [Set<Int>](repeating: [], count: places.levels.count)
			let declares = places.levels.indices.map { !hidingDeclarations(ofLabel: label, at: $0).isEmpty }
			var levelsToVisit = [Int]()
			for index in places.levels.indices where declares[index] {
				deciding[index] = [index]
				levelsToVisit.append(index)
			}
			while let level = levelsToVisit.popLast() {
				for child in children[level] where !declares[child] && !deciding[child].isSuperset(of: deciding[level]) {
					deciding[child].formUnion(deciding[level])
					levelsToVisit.append(child)
				}
			}
			GenerationWork.record(places.levels.count, by: .judgingSeamTierOmissionsFromPlaces)
			decidingLevelsByLabel[label] = deciding
			return deciding
		}

		// Where the module refers to what leads to a scope, on each route to it, as the walk finds it: a scope's construction is
		// referred to by its parent's dependency that builds it where the parent is declared in one of the module's own files,
		// and otherwise where the parent's construction is; the root's is its own declaration. Each route's location is paired
		// with the level that decides the label on it, as each route's call reads the value that level declares. Found only for
		// a provider in a file the run cannot read, which is reported there.
		func instantiable(ofLevel level: Int) -> Instantiable {
			world.graph.nodes[Int(world.declaration(of: assembly.draftedLevels[level].variant))].scope.instantiable
		}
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
			var references = [Set<RouteReference>](repeating: [], count: places.levels.count)
			let declares = places.levels.indices.map { !hidingDeclarations(ofLabel: label, at: $0).isEmpty }
			let rootLevels = places.levels.indices.filter { places.levels[$0].parents.isEmpty }
			for level in rootLevels {
				references[level] = [RouteReference(decidingLevel: declares[level] ? level : nil, location: seam.declarationLocation)]
			}
			var levelsToVisit = rootLevels
			while let level = levelsToVisit.popLast() {
				let levelInstantiable = instantiable(ofLevel: level)
				for child in children[level] {
					let childProperty = world.graph.nodes[Int(world.declaration(of: assembly.draftedLevels[child].variant))].property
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

		// The levels that call the builder function of `level`, which a lazy cycle closes on: each level that builds it, and
		// each level whose next property is a call that closes the cycle on it (`closesOn`) beneath a level of its scope, one
		// for each property the scope builds next, in level order.
		func callers(ofFunctionAt level: Int) -> [Int] {
			let variant = assembly.draftedLevels[level].variant
			let scopeLevels = places.levels.indices.filter { assembly.draftedLevels[$0].variant == variant && places.levels[$0].parents == places.levels[level].parents }
			// A call closes on the scope's declaration by its label and type: a constant that closes a cycle on a lazily
			// instantiated declaration names it by the instance's property.
			let builtType = places.levels[level].key.builtType
			let entries = Set(places.levels[level].parents.compactMap { parent in places.levels[parent].key.nextProperty?.label })
			var closingLevels = Set<Int>()
			var visited = Set<Int>()
			var levelsToVisit = scopeLevels.flatMap { children[$0] }
			while let visitedLevel = levelsToVisit.popLast() {
				guard visited.insert(visitedLevel).inserted else { continue }
				if let closesOn = places.levels[visitedLevel].closesOn, closesOn.concreteType == builtType, entries.contains(closesOn.property.label) {
					closingLevels.insert(visitedLevel)
				}
				levelsToVisit.append(contentsOf: children[visitedLevel])
			}
			return places.levels[level].parents + closingLevels.sorted()
		}
		// The declarations a read of `unwrappedProperty` under `label` resolves to, each with the level that declares it,
		// where the first such declaration of the label at `decidingLevel` provides it: that declaration itself, or, where it
		// is a parameter of a builder function a lazy cycle closes on, what each call of the function passes it, and the calls
		// of an enclosing function in turn where a call passes its own parameter on.
		func providers(ofLabel label: String, readingAs unwrappedProperty: Property, decidedAt decidingLevel: Int) -> [SeamSignature.Places.Declaration] {
			func provider(at level: Int) -> SeamSignature.Places.Declaration? {
				guard let provider = hidingDeclarations(ofLabel: label, at: level).first(where: { Self.provides(unwrappedProperty, $0.declaration) })?.declaration,
				      provider.isBoundBeforeNextProperty
				else { return nil }
				return provider
			}
			guard let first = provider(at: decidingLevel) else { return [] }
			guard first.isCycleParameter else { return [first] }
			var found = [SeamSignature.Places.Declaration]()
			var judgedFunctions: Set = [decidingLevel]
			var functionsToJudge = [decidingLevel]
			while let function = functionsToJudge.popLast() {
				for caller in callers(ofFunctionAt: function) {
					for callerDecidingLevel in decidingLevels(ofLabel: label)[caller].sorted() {
						guard let passed = provider(at: callerDecidingLevel) else { continue }
						if !passed.isCycleParameter {
							found.append(passed)
						} else if judgedFunctions.insert(callerDecidingLevel).inserted {
							// A call that passes a function's parameter passes what that function's calls pass.
							functionsToJudge.append(callerDecidingLevel)
						}
					}
				}
			}
			return found
		}

		var omissions = [ScopeGenerator.SeamTierOmission]()
		for (index, (level, draft)) in zip(places.levels, assembly.draftedLevels).enumerated() where level.closesOn == nil && !level.key.isInFill && assembly.inLineLevelByDraft[draft] == index {
			let targets = world.edges(from: world.declaration(of: draft.variant))
			let call = world.graph.nodes[Int(targets[targets.startIndex + Int(draft.edge)])]
			guard !call.key.isFill, let seamCall = call.scope.seamCall else { continue }
			let leaf = call.scope.instantiable
			let omittedParameters = seamCall.omittedParameters.map { ($0, false) } + seamCall.noTierParameters.map { ($0, true) }
			for (parameter, isNoTierParameter) in omittedParameters {
				guard let leafDependency = leaf.dependencies.first(where: { $0.property.label == parameter.property.label }) else { continue }
				let unwrappedProperty = leafDependency.property.asUnwrappedProperty
				for decidingLevel in decidingLevels(ofLabel: parameter.property.label)[index].sorted() {
					for provider in providers(ofLabel: parameter.property.label, readingAs: unwrappedProperty, decidedAt: decidingLevel) {
					let (declaringType, location) = Self.declaringTypeAndLocation(of: provider, seam: seam)
					// Read only where the provider's file cannot be read: once for each location a route the level decides
					// refers to the call from.
					let referenceLocations: [Dependency.DeclarationLocation?] = if location.map({ isReadableFile($0.filePath) }) ?? false {
						[nil]
					} else {
						routeReferences(ofLabel: parameter.property.label)[index]
							.filter { $0.decidingLevel == decidingLevel }
							.map { referenceLocation(of: call.property, in: instantiable(ofLevel: index), below: $0.location) }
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
		return .omissions(omissions)
	}

	/// Whether a read of `unwrappedProperty`, or of its optional form, resolves to `declaration`: its property, or the
	/// instance a lazy wrapper offers, as the scope that declares it binds it (`ScopeGenerator.VisibleDeclaration`).
	private static func provides(_ unwrappedProperty: Property, _ declaration: SeamSignature.Places.Declaration) -> Bool {
		let property = declaration.field.property
		let instanceProperty = declaration.isForwarded || declaration.alias != nil || declaration.isSeamParameter
			? property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			: property.asLazilyInstantiatedInstanceProperty
		return property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
	}

	/// The type that declares `declaration` and where, as the walk names a provider: a parameter of the seam is declared by
	/// the seam where it is one of the seam's own dependencies, and by no type where it passes through.
	private static func declaringTypeAndLocation(of declaration: SeamSignature.Places.Declaration, seam: Instantiable) -> (TypeDescription?, Dependency.DeclarationLocation?) {
		guard declaration.isSeamParameter else { return (declaration.field.declaringType, declaration.field.declarationLocation) }
		let ownDependency = seam.dependencies.first { $0.property == declaration.field.property }
		return (ownDependency.map { _ in seam.concreteInstantiable }, ownDependency?.declarationLocation ?? seam.declarationLocation)
	}
}
