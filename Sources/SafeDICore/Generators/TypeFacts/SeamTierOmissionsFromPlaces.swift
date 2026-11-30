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
/// Where the graph cannot answer yet, the walk judges the tree (`Fallback`).
enum SeamTierOmissionsFromPlaces {
	/// Why the walk of a seam's tree judges its omissions instead of its graph.
	enum Fallback: String, Sendable {
		/// A level that lists a parameter of a builder function a lazy cycle closes on is reached along several routes, and
		/// some variant's function takes different parameters at different places, while the graph holds one list for each
		/// level (`SeamSignature.Places.holdsCycleParameterReachedAlongSeveralRoutes`,
		/// `SeamPlacesCycleParameters.takesDifferentParametersAtSomePlace`).
		case cycleParameterReachedAlongSeveralRoutes
		/// A call reads a value from a parameter of a builder function a lazy cycle closes on, which is judged at the calls of
		/// the function (`OmissionFindings`), which the graph does not read yet.
		case providerIsCycleParameter
		/// A provider is declared in a file the run cannot read, which is reported where the module refers to what leads to
		/// the call, a location of each route that the graph does not read yet.
		case providerInUnreadableFile

		/// The step a tree that falls back for this reason counts.
		var workStep: GenerationWork.Step {
			switch self {
			case .cycleParameterReachedAlongSeveralRoutes:
				.judgingSeamTierOmissionsByWalkForCycleParameterReachedAlongSeveralRoutes
			case .providerIsCycleParameter:
				.judgingSeamTierOmissionsByWalkForProviderIsCycleParameter
			case .providerInUnreadableFile:
				.judgingSeamTierOmissionsByWalkForProviderInUnreadableFile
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

	/// - Parameters:
	///   - rootScope: The root of the seam's own tree.
	///   - seam: The seam.
	///   - signature: The seam's signature, whose parameters its root declares first.
	///   - isReadableFile: Whether the run can read a file a declaration records.
	static func judgement(ofSeamRootedAt rootScope: ConstructionScope, seam: Instantiable, signature: SeamSignature, isReadableFile: (String) -> Bool) -> Judgement {
		// Building the world is no run's work, as the world is the root's own only until the seam world reads the module's set,
		// so the tests that count a run's graph work count none of it; judging from it is counted.
		let world = GenerationWork.$observer.withValue(nil) { TypeFactsGraph(root: rootScope, forMockGeneration: false) }
		let drafts = SeamPlacesDrafts(world: world, targets: .callsOmittingParameters)
		guard !drafts.levels.isEmpty else { return .omissions([]) }
		let assembly = drafts.assembledLevels(parameters: signature.parameters, solvesCycleFunctionParameters: true)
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
					guard let provider = hidingDeclarations(ofLabel: parameter.property.label, at: decidingLevel).first(where: { Self.provides(unwrappedProperty, $0.declaration) })?.declaration,
					      provider.isBoundBeforeNextProperty
					else { continue }
					guard !provider.isCycleParameter else { return .fallback(.providerIsCycleParameter) }
					let (declaringType, location) = Self.declaringTypeAndLocation(of: provider, seam: seam)
					guard location.map({ isReadableFile($0.filePath) }) ?? false else { return .fallback(.providerInUnreadableFile) }
					omissions.append(ScopeGenerator.SeamTierOmission(
						seam: leaf,
						seamCall: seamCall,
						parameter: parameter,
						isNoTierParameter: isNoTierParameter,
						providerProperty: provider.field.property,
						providerDeclaringType: declaringType,
						providerDeclarationLocation: location,
						// Read only where the provider's file cannot be read, which falls back to the walk.
						referenceLocation: nil,
					))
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
