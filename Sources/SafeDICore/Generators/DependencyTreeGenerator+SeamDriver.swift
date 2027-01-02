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

import Foundation

extension DependencyTreeGenerator {
	/// A module declaring seams that this module's trees, or a computed module's visible trees, reach: its name and
	/// its seams, in type order.
	private struct ReachedForeignModule {
		let moduleName: String
		let seams: [(type: TypeDescription, seam: SeamResolution.ForeignSeam)]
	}

	/// Validates that this run reads each seam of another module that the trees it generates call as that module reads
	/// it. Under the SwiftPM plugin's target graph, this run computes such a seam's signature from the module's files as
	/// it parsed them, under its own mock condition, which selects the module's mock-only declarations – whose mock
	/// methods can prove a parameter's type – as the module's own run does only when the two conditions are spelled the
	/// same. A seam whose module's condition is spelled otherwise is reported at the first dependency, in source order,
	/// that instantiates it in a tree this module generates: an own root's, since a root another module declares is left
	/// to that module, or an own seam's, without entering another module's seam, whose tree that module generates.
	func validateCalledSeamModulesShareMockCondition() throws {
		var seamModuleMockConditionBySeam = [TypeDescription: (seam: SeamResolution.ForeignSeam, mockCondition: MockCondition)]()
		for (seamType, foreignSeam) in seams.foreignSeams {
			if let mockCondition = foreignSeam.declaringModuleMockCondition, mockCondition != seams.currentModuleMockCondition {
				seamModuleMockConditionBySeam[seamType] = (foreignSeam, mockCondition)
			}
		}
		// A run that reads another module's files under its own mock condition knows its module.
		guard let emittingModule, !seamModuleMockConditionBySeam.isEmpty else { return }
		let ownRoots = rootInstantiables.filter { root in
			typeDescriptionToFulfillingInstantiableMap[root]?.sourceFilePath.map(emittingModule.isOwnFile) == true
		}
		var differenceBySeam = [TypeDescription: DependencyTreeGeneratorError.SeamModuleMockConditionDifference]()
		var visitedTypes = Set<TypeDescription>()
		// A worklist rather than recursion, since a chain of types can be as long as the module has types.
		var typesToVisit = Array(ownRoots.union(generatedSeamTypes))
		while let visitedType = typesToVisit.popLast() {
			guard visitedTypes.insert(visitedType).inserted,
			      let instantiable = typeDescriptionToFulfillingInstantiableMap[visitedType]
			else { continue }
			for dependency in instantiable.dependencies where dependency.isInstantiated {
				let instantiatedType = dependency.asInstantiatedType
				guard let seamType = typeDescriptionToFulfillingInstantiableMap[instantiatedType]?.concreteInstantiable else { continue }
				if seams.foreignSeams[seamType] == nil {
					typesToVisit.append(instantiatedType)
				} else if let (foreignSeam, mockCondition) = seamModuleMockConditionBySeam[seamType],
				          differenceBySeam[seamType].map({ Self.declarationPrecedes(dependency.declarationLocation, $0.callingDependencyLocation) }) ?? true
				{
					differenceBySeam[seamType] = DependencyTreeGeneratorError.SeamModuleMockConditionDifference(
						seam: seamType,
						seamModule: foreignSeam.declaringModule,
						seamModuleMockCondition: mockCondition,
						callingModule: seams.currentModule,
						callingModuleMockCondition: seams.currentModuleMockCondition,
						callingDependencyLocation: dependency.declarationLocation,
					)
				}
			}
		}
		if !differenceBySeam.isEmpty {
			throw DependencyTreeGeneratorError.seamModuleMockConditionDiffers(Array(differenceBySeam.values))
		}
	}

	/// The signature of each foreign seam this module's trees reach, by concrete type, or `nil` for a seam whose
	/// generated signature equals its own initializer's (see `computeSeamRoots(foreignSeamRoots:)`), computed once per
	/// run, before the inlined trees are validated: a module info this run lacks is then reported with its remedy, rather
	/// than as the dependencies that module's declarations would have fulfilled.
	/// - Parameter foreignSeamRootsReached: The signatures of the seams this module's trees reach, where those of every other
	///   library type the module sees are asked for besides (`seesLibraryThatLeavesNoPlaceNil(foreignSeamRoots:)`).
	func computeForeignSeamRoots(besides foreignSeamRootsReached: [TypeDescription: ScopeGenerator.SeamRoot?]? = nil) async throws -> [TypeDescription: ScopeGenerator.SeamRoot?] {
		// Kept by the module that declares the seam: a module that doesn't see it can declare a type of its name.
		var seamRootsByModuleName = storedSeamSignaturesByModuleName.mapValues { storedSignatures in
			storedSignatures.reduce(into: [TypeDescription: ScopeGenerator.SeamRoot?]()) { seamRoots, stored in
				seamRoots[stored.seamType] = .some(stored.signature.map { ScopeGenerator.SeamRoot(signature: $0) })
			}
		}
		for (seamType, seamRoot) in foreignSeamRootsReached ?? [:] {
			if let moduleName = seams.foreignSeams[seamType]?.declaringModule.moduleName {
				seamRootsByModuleName[moduleName, default: [:]][seamType] = .some(seamRoot)
			}
		}
		func seamRoots(of seams: [TypeDescription: SeamResolution.ForeignSeam]) -> [TypeDescription: ScopeGenerator.SeamRoot?] {
			seams.reduce(into: [:]) { seamRoots, seam in
				if let moduleName = seam.value.declaringModule.moduleName, let seamRoot = seamRootsByModuleName[moduleName]?[seam.key] {
					seamRoots[seam.key] = .some(seamRoot)
				}
			}
		}
		var errors = [DependencyTreeGeneratorError]()
		// Only the foreign seams this module's trees reach are computed, each from what its module sees, and a seam
		// of a third module that such a module's visible trees reach before it, so the modules are computed in
		// dependency order, each once, from an explicit stack: a module is pushed back under the modules it needs.
		// A module's own trees find the seams of the modules it sees, which are this run's direct dependencies' for
		// this module's trees, and the declaring module's, from its view, for a computed module's: a seam this module
		// reads only in a view is never matched against this module's own types.
		var seamsByModuleName = [String: [TypeDescription: SeamResolution.ForeignSeam]]()
		// A module's seams are read from one declaration of each, so every map that holds one holds the same.
		let seenModuleMaps = (seams.foreignDeclarationsSeenByModule ?? [:]).sorted { $0.key < $1.key }.map(\.value.seams)
		for foreignSeams in [seams.foreignSeams] + seenModuleMaps {
			for (type, seam) in foreignSeams {
				if let moduleName = seam.declaringModule.moduleName {
					seamsByModuleName[moduleName, default: [:]][type] = seam
				}
			}
		}
		let foreignModulesByName = seamsByModuleName.map { moduleName, seamsByType in
			ReachedForeignModule(moduleName: moduleName, seams: seamsByType.map { (order: TypeDescription.SpellingOrderKey($0.key), type: $0.key, seam: $0.value) }.sorted { $0.order < $1.order }.map { (type: $0.type, seam: $0.seam) })
		}
		func foreignModules(amongTypesReached typesReached: Set<TypeDescription>, in instantiables: [TypeDescription: Instantiable], seenBy moduleName: String?) -> [ReachedForeignModule] {
			let foreignSeams = moduleName.map { seams.foreignDeclarations(seenByModuleNamed: $0).seams } ?? seams.foreignSeams
			// A reached key is looked up through the map, so a seam reached as one of its additional types counts,
			// and a key the map does not hold – a type the module cannot see – reaches nothing.
			let reachedModuleNames = Set(typesReached.compactMap { instantiables[$0].flatMap { foreignSeams[$0.concreteInstantiable]?.declaringModule.moduleName } }).subtracting([moduleName].compactMap(\.self))
			return foreignModulesByName.filter { reachedModuleNames.contains($0.moduleName) }.sorted { $0.moduleName < $1.moduleName }
		}
		// A module is computed whole, so one whose every seam has a root here is done.
		var computedModules = Set(foreignModulesByName.filter { module in module.seams.allSatisfy { seamRootsByModuleName[module.moduleName]?[$0.type] != nil } }.map(\.moduleName))
		// The types that each module's roots and library types reach among the declarations it sees, listed on its first visit.
		var typesReachedByModuleName = [String: Set<TypeDescription>]()
		var visibleDeclarationsByModuleName = [String: SeamResolution.VisibleDeclarations]()
		// The modules whose library types left a place `nil`, with what was settled so: whether they may is known once every
		// library type they see has its signature.
		var computationsLeavingPlaceNil = [String: SeamSignatureComputation]()
		let rootsOfReach = foreignSeamRootsReached == nil ? reachableTypeDescriptions : Set(seams.foreignSeams.keys)
		var modulesToCompute = Array(foreignModules(amongTypesReached: Self.typesReachable(fromRoots: rootsOfReach, in: typeDescriptionToFulfillingInstantiableMap), in: typeDescriptionToFulfillingInstantiableMap, seenBy: nil).filter { !computedModules.contains($0.moduleName) }.reversed())
		// The stored signatures of the modules this module's trees reach are decoded side by side, each once, before the
		// loop reads them: decoding is most of reading a module info file, and the loop runs one module at a time.
		let modulesWithStoredSignatures = modulesToCompute.compactMap { module in
			module.seams.allSatisfy { $0.seam.storedSignatures != nil } ? module.seams[0].seam.storedSignatures.map { (moduleName: module.moduleName, storedSignatures: $0) } : nil
		}
		var decodedStoredSignaturesByModuleName = try await Dictionary(
			zip(
				modulesWithStoredSignatures.map(\.moduleName),
				// safedi-source-rule: allow outsideRead — the processor count decides only how many tasks decode at once; the result is keyed by module, in no completion order.
				BoundedConcurrency.map(modulesWithStoredSignatures.map(\.storedSignatures), width: ProcessInfo.processInfo.activeProcessorCount) { [hiddenNames] storedSignatures, _ in
					try storedSignatures.read(hiddenNames)
				},
			),
			uniquingKeysWith: { first, _ in first },
		)
		func settle(_ module: ReachedForeignModule, as computation: SeamSignatureComputation) {
			computedModules.insert(module.moduleName)
			errors += computation.errors
			for (seamType, var seamRoot) in computation.seamRoots where !computation.failedSeams.contains(seamType) {
				seamRoot?.isSettledLeavingNoPlaceNil = computation.placesLeftNil.isEmpty
				seamRootsByModuleName[module.moduleName, default: [:]][seamType] = .some(seamRoot)
			}
		}
		while let module = modulesToCompute.last {
			guard !computedModules.contains(module.moduleName) else {
				modulesToCompute.removeLast()
				continue
			}
			let moduleSeam = module.seams[0].seam
			// A module info carries the signatures its module's own run computed, beside the declarations it computed them
			// from and only once every validation passed, so a module whose every seam has one is read, never computed again.
			// A foreign public mock's plan is read the same way (`computePublicMockPlans`).
			// The module's stored signatures are decoded here, once, and only for a module whose every seam has one.
			let storedSeamRoots: [(type: TypeDescription, seamRoot: ScopeGenerator.SeamRoot?)]
			if module.seams.allSatisfy({ $0.seam.storedSignatures != nil }), let storedSignatures = moduleSeam.storedSignatures {
				var storedSignatureBySeam = [TypeDescription: StoredSeamSignature]()
				// Of two signatures of one seam, the first is kept.
				for stored in try decodedStoredSignaturesByModuleName.removeValue(forKey: module.moduleName) ?? storedSignatures.read(hiddenNames) where storedSignatureBySeam[stored.seamType] == nil {
					storedSignatureBySeam[stored.seamType] = stored
				}
				storedSeamRoots = module.seams.compactMap { seam in
					storedSignatureBySeam[seam.type].map { (type: seam.type, seamRoot: $0.signature.map { ScopeGenerator.SeamRoot(signature: $0) }) }
				}
			} else {
				storedSeamRoots = []
			}
			if storedSeamRoots.count == module.seams.count {
				modulesToCompute.removeLast()
				computedModules.insert(module.moduleName)
				for (seamType, seamRoot) in storedSeamRoots {
					seamRootsByModuleName[module.moduleName, default: [:]][seamType] = .some(seamRoot)
				}
				continue
			}
			// Resolved once per module, on its first visit.
			let visible: SeamResolution.VisibleDeclarations
			var rootsFoundNow = Set<TypeDescription>()
			if let resolved = visibleDeclarationsByModuleName[module.moduleName] {
				visible = resolved
			} else {
				let declarations = try moduleSeam.visibleDeclarations()
				var instantiables = declarations.instantiables
				Self.readEach(of: &instantiables, marking: hiddenNames) { _, instantiable in
					if instantiable.isRoot {
						rootsFoundNow.insert(instantiable.concreteInstantiable)
					}
				}
				visible = SeamResolution.VisibleDeclarations(instantiables: instantiables, plainTypeDeclarations: declarations.plainTypeDeclarations)
				visibleDeclarationsByModuleName[module.moduleName] = visible
			}
			// A module's reached modules are pushed above it on its first visit only; on its second it is computed
			// with the signatures found by then, so the loop ends whatever the module infos claim to reach.
			let typesReached: Set<TypeDescription>
			if let typesListed = typesReachedByModuleName[module.moduleName] {
				typesReached = typesListed
			} else {
				typesReached = Self.typesReachable(fromRoots: rootsFoundNow.union(module.seams.map(\.type)), in: visible.instantiables)
				GenerationWork.record(typesReached.count, by: .listingTypesBeneathLibraryTypes)
				typesReachedByModuleName[module.moduleName] = typesReached
				let dependencies = foreignModules(amongTypesReached: typesReached, in: visible.instantiables, seenBy: module.moduleName)
					.filter { !computedModules.contains($0.moduleName) }
				if !dependencies.isEmpty {
					modulesToCompute.append(contentsOf: dependencies.reversed())
					continue
				}
			}
			let seenSeams = seams.resolution(seenByModuleNamed: module.moduleName)
			let seenSeamRoots = seamRoots(of: seenSeams.foreignSeams)
			let isSettledWithoutPlacesLeftNil: Bool
			if let computation = computationsLeavingPlaceNil[module.moduleName] {
				isSettledWithoutPlacesLeftNil = Self.leavesNoPlaceNil(calling: seenSeamRoots.values)
				if !isSettledWithoutPlacesLeftNil {
					settle(module, as: computation)
					continue
				}
			} else {
				isSettledWithoutPlacesLeftNil = false
			}
			// A module info a build wrote holds seams that module's own run validated from the declarations it saw,
			// which this run reads the same way; one from a run that failed, or that was given other declarations,
			// can hold a tree this run cannot build, which is reported with the other seam errors.
			GenerationLayerObservation.record(.seamSignatures(ofModule: module.moduleName, inCallersView: false), inRunOf: seams.currentModule.moduleName)
			let computation = try await Self.seamSignatures(
				forSeams: Set(module.seams.map(\.type)),
				construction: .foreignModule(typesReached: typesReached),
				in: visible.instantiables,
				plainTypeDeclarations: visible.plainTypeDeclarations,
				fixedSignatures: seenSeamRoots.compactMapValues(\.self),
				leavesNoPlaceNil: isSettledWithoutPlacesLeftNil,
				callerModule: moduleSeam.declaringModule,
				seams: seenSeams,
				// Another module's own run checks its constructions; whether that check reports a call is not known
				// here, so an omission such a call would let its seam skip is reported.
				checkingModule: nil,
				// Another module's seams are computed from its named module's declarations.
				proof: {
					GenerationLayerObservation.record(.accessProof(ofModule: module.moduleName, inCallersView: false), inRunOf: seams.currentModule.moduleName)
					return TypeAccessProof(
						instantiables: visible.instantiables,
						plainTypeDeclarations: visible.plainTypeDeclarations,
						isOwnFile: nil,
						reach: Self.moduleReach(viewedFrom: moduleSeam.declaringModule, instantiables: visible.instantiables, plainTypeDeclarations: visible.plainTypeDeclarations, modulesReadByRunOfModule: emittingModule?.modulesReadByRunOfModule),
					)
				},
				internerSpace: internerSpace,
			)
			if computation.leavesPlaceNil {
				computationsLeavingPlaceNil[module.moduleName] = computation
				modulesToCompute.append(contentsOf: foreignModules(amongTypesReached: Self.typesReachable(fromRoots: Set(seenSeams.foreignSeams.keys), in: visible.instantiables), in: visible.instantiables, seenBy: module.moduleName)
					.filter { !computedModules.contains($0.moduleName) && computationsLeavingPlaceNil[$0.moduleName] == nil }
					.reversed())
			} else {
				settle(module, as: computation)
			}
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
		return seamRoots(of: seams.foreignSeams)
	}

	/// The signature of each seam this module generates or calls, by concrete type, or `nil` for a seam whose
	/// generated signature would equal its own initializer's – one with no `@Instantiated` or aliased dependency and
	/// no pass-through – which is built with that initializer wherever a tree reaches it, as any other type is, and
	/// whose file holds no code. With them, the places that the seams of a component left `nil` to settle
	/// (`settleLoop`), which every call of the module gives `nil`. Computed once per run, from the signatures of the foreign seams, `foreignSeamRoots`, and
	/// over the proof of every type's access the public mock context reads too, `ownAccessProof`.
	private func computeSeamRoots(construction: SignatureConstruction, foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], ownAccessProof: OwnAccessProof) async throws -> (seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], placesLeftNil: PlacesLeftNilByType) {
		var seamRoots = foreignSeamRoots
		GenerationLayerObservation.record(.seamSignatures(ofModule: seams.currentModule.moduleName, inCallersView: false), inRunOf: seams.currentModule.moduleName)
		var ownComputation = try await Self.seamSignatures(
			forSeams: generatedSeamTypes,
			construction: construction,
			in: typeDescriptionToFulfillingInstantiableMap,
			plainTypeDeclarations: plainTypeDeclarations,
			fixedSignatures: seamRoots.compactMapValues(\.self),
			callerModule: seams.currentModule,
			seams: seams,
			checkingModule: emittingModuleToCheck,
			proof: { ownAccessProof.proof },
			internerSpace: internerSpace,
			builtInlineSeamComment: { [seams] in Self.builtInlineSeamComment(for: $0, seams: seams) },
		)
		// Whether the module sees a library type that lets no place stay `nil` is asked only once one did.
		var leavesNoPlaceNil = false
		if ownComputation.leavesPlaceNil, let proof = ownComputation.proof, try await seesLibraryThatLeavesNoPlaceNil(foreignSeamRoots: foreignSeamRoots) {
			leavesNoPlaceNil = true
			ownComputation = try await Self.seamSignatures(
				forSeams: generatedSeamTypes,
				construction: construction,
				in: typeDescriptionToFulfillingInstantiableMap,
				plainTypeDeclarations: plainTypeDeclarations,
				fixedSignatures: seamRoots.compactMapValues(\.self),
				leavesNoPlaceNil: true,
				callerModule: seams.currentModule,
				seams: seams,
				checkingModule: emittingModuleToCheck,
				proof: { proof },
				internerSpace: internerSpace,
				builtInlineSeamComment: { [seams] in Self.builtInlineSeamComment(for: $0, seams: seams) },
			)
		}
		var errors = ownComputation.errors
		// Each generated seam is computed again over the declarations its callers see, when those differ from this
		// run's (under the target graph, a directory the configuration adds). A seam whose call shape – what a call depends on, and the guard hashes: each parameter's label, type,
		// tier access and default, and the tiers, never the receivers or the uncapped access – the callers compute
		// otherwise, or cannot compute, is reported at the seam, naming a declaration the callers cannot see: one that
		// declares a receiver of a parameter the callers would not take – where they could not compute it, one the
		// error they hit names – else one that fulfills such a parameter's type, else one the seam's tree reaches, the
		// first by source location in each. A seam whose call shape the callers compute the same is not reported,
		// whatever its tree reaches, and a seam this run could not compute is reported with its own error alone.
		// `reportingAll` orders the errors by source location.
		if let callersVisibleInstantiables = seams.callersVisibleInstantiables, let ownProof = ownComputation.proof {
			let unseenDeclarations = Set(typeDescriptionToFulfillingInstantiableMap.values.map(\.concreteInstantiable))
				.subtracting(callersVisibleInstantiables.values.map(\.concreteInstantiable))
			GenerationLayerObservation.record(.seamSignatures(ofModule: seams.currentModule.moduleName, inCallersView: true), inRunOf: seams.currentModule.moduleName)
			let callersComputation = try await Self.seamSignatures(
				forSeams: generatedSeamTypes,
				construction: construction,
				in: callersVisibleInstantiables,
				plainTypeDeclarations: seams.callersVisiblePlainTypeDeclarations,
				fixedSignatures: seamRoots.compactMapValues(\.self),
				leavesNoPlaceNil: leavesNoPlaceNil,
				callerModule: seams.currentModule,
				seams: seams,
				checkingModule: emittingModuleToCheck,
				proof: {
					GenerationLayerObservation.record(.accessProof(ofModule: seams.currentModule.moduleName, inCallersView: true), inRunOf: seams.currentModule.moduleName)
					return TypeAccessProof(
						instantiables: callersVisibleInstantiables,
						plainTypeDeclarations: seams.callersVisiblePlainTypeDeclarations,
						isOwnFile: emittingModule?.isOwnFile,
						reach: Self.moduleReach(viewedFrom: seams.currentModule, instantiables: callersVisibleInstantiables, plainTypeDeclarations: seams.callersVisiblePlainTypeDeclarations, modulesReadByRunOfModule: emittingModule?.modulesReadByRunOfModule),
					)
				},
				internerSpace: internerSpace,
			)
			for seamType in generatedSeamTypes.sorted() {
				guard let seam = typeDescriptionToFulfillingInstantiableMap[seamType],
				      !ownComputation.failedSeams.contains(seamType),
				      let ownSeamRoot = ownComputation.seamRoots[seamType]
				else { continue }
				let ownSignature = ownSeamRoot?.signature
				let callersFailed = callersComputation.failedSeams.contains(seamType)
				let callersSignature: SeamSignature? = callersFailed ? nil : (callersComputation.seamRoots[seamType] ?? nil)?.signature
				guard callersFailed || ownSignature?.callShape != callersSignature?.callShape else { continue }
				let labelsCallersFailedOn = callersFailed ? Self.parameterLabels(namedBy: callersComputation.errors, about: seam) : nil
				if let declaration = Self.unseenDeclarationToName(
					for: seam,
					ownSignature: ownSignature,
					callersSignature: callersSignature,
					labelsCallersFailedOn: labelsCallersFailedOn,
					unseenDeclarations: unseenDeclarations,
					in: typeDescriptionToFulfillingInstantiableMap,
					proof: ownProof,
				) {
					errors.append(.seam(.init(seam: seam, kind: .treeReachesDeclarationCallersCannotSee(declaration: declaration))))
				} else if let plainDeclaration = Self.unseenPlainDeclarationToName(
					ownSignature: ownSignature,
					callersSignature: callersSignature,
					labelsCallersFailedOn: labelsCallersFailedOn,
				) {
					errors.append(.seam(.init(
						seam: seam,
						kind: .treeReachesPlainDeclarationCallersCannotSee(declaration: plainDeclaration),
					)))
				}
			}
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
		for (seamType, seamRoot) in ownComputation.seamRoots {
			seamRoots[seamType] = seamRoot
		}
		return (seamRoots, Self.reasonsLeftNil(ofPlaces: ownComputation.placesLeftNil))
	}

	/// The parameters of `ownSignature` a seam's callers would not pass as this run declares them: those
	/// `labelsCallersFailedOn` names, where the callers could not compute the signature and the error they hit names a
	/// parameter, else those whose call shape `callersSignature` does not hold.
	static func differingParameters(
		ownSignature: SeamSignature?,
		callersSignature: SeamSignature?,
		labelsCallersFailedOn: Set<String>?,
	) -> [SeamSignature.Parameter] {
		let callersParameterShapes = Set(callersSignature?.callShape.parameters ?? [])
		return (ownSignature?.parameters ?? []).filter { parameter in
			if let labelsCallersFailedOn, !labelsCallersFailedOn.isEmpty {
				labelsCallersFailedOn.contains(parameter.property.label)
			} else {
				!callersParameterShapes.contains(SeamSignature.CallShape.Parameter(parameter))
			}
		}
	}

	/// The declaration the callers of `seam` cannot see that a report of the seam names, from `unseenDeclarations`, in
	/// three tiers: the earliest by source location of those that declare a receiver of a parameter of `ownSignature`
	/// the callers would not take as such – one whose call shape `callersSignature` lacks, or, when the callers'
	/// computation threw, one whose label the thrown error names (`labelsCallersFailedOn`; every parameter when it
	/// names none); only if there is none, the earliest of those that fulfill such a parameter's type; only if there is
	/// none, the earliest the seam's tree reaches. So a name decides nothing, and a declaration whose absence alone
	/// changes nothing is named only when no other can be. `nil` when the callers see every declaration the seam
	/// reaches.
	private static func unseenDeclarationToName(
		for seam: Instantiable,
		ownSignature: SeamSignature?,
		callersSignature: SeamSignature?,
		labelsCallersFailedOn: Set<String>?,
		unseenDeclarations: Set<TypeDescription>,
		in typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable],
		proof: TypeAccessProof,
	) -> TypeDescription? {
		let differingParameters = differingParameters(ownSignature: ownSignature, callersSignature: callersSignature, labelsCallersFailedOn: labelsCallersFailedOn)
		func declarationPrecedes(_ left: TypeDescription, _ right: TypeDescription) -> Bool {
			Self.declarationPrecedes(typeDescriptionToFulfillingInstantiableMap[left]?.declarationLocation, typeDescriptionToFulfillingInstantiableMap[right]?.declarationLocation)
		}
		func earliestUnseen(_ types: [TypeDescription]) -> TypeDescription? {
			types.filter { unseenDeclarations.contains($0) }.min { left, right in
				declarationPrecedes(left, right) || (!declarationPrecedes(right, left) && left < right)
			}
		}
		if let receiver = earliestUnseen(differingParameters.flatMap { $0.receivers.map(\.declaringType) }) {
			return receiver
		} else if let provingDeclaration = earliestUnseen(differingParameters.flatMap { parameter in
			// The declarations a parameter's access depends on: the entries of the types it names, and the declarations
			// whose members mention those types, transitively through an extension's raised type.
			let admittedModules = Set([seam.moduleName] + parameter.receivers.map { typeDescriptionToFulfillingInstantiableMap[$0.declaringType]?.moduleName })
			let namedTypes = TypeAccessProof.mentionedTypes(in: parameter.property.typeDescription).compactMap { typeDescriptionToFulfillingInstantiableMap[$0]?.concreteInstantiable }
			return (namedTypes + proof.declarationsProving(typesNamedBy: parameter.property.typeDescription, admittedModules: admittedModules)).sorted()
		}) {
			return provingDeclaration
		} else {
			let reachedTypes = Self.typesReachable(fromRoots: [seam.concreteInstantiable], in: typeDescriptionToFulfillingInstantiableMap)
			return earliestUnseen(reachedTypes.compactMap { typeDescriptionToFulfillingInstantiableMap[$0]?.concreteInstantiable })
		}
	}

	/// The plain declaration the callers of a seam cannot see that a report of the seam names when no `@Instantiable`
	/// declaration explains why they compute its signature otherwise: the earliest by source location of the plain
	/// declarations whose module SafeDI knows no name of – which the callers' view drops – that prove a parameter of
	/// `ownSignature` the callers would not take as such (`unseenDeclarationToName(for:…)` decides which). Without it,
	/// the callers count the parameter's type as one SafeDI reads no declaration of, which is `public`. `nil` when no
	/// such declaration proves one.
	private static func unseenPlainDeclarationToName(
		ownSignature: SeamSignature?,
		callersSignature: SeamSignature?,
		labelsCallersFailedOn: Set<String>?,
	) -> PlainTypeDeclaration? {
		earliestUnseenPlainDeclaration(provingAnyOf: differingParameters(ownSignature: ownSignature, callersSignature: callersSignature, labelsCallersFailedOn: labelsCallersFailedOn).map(\.accessCause))
	}

	/// The earliest by source location of the plain declarations whose module SafeDI knows no name of – which a
	/// callers' view drops – that prove one of `causes`; `nil` when none does.
	static func earliestUnseenPlainDeclaration(provingAnyOf causes: [TypeAccessProof.Cause?]) -> PlainTypeDeclaration? {
		causes
			.flatMap { $0?.provingPlainDeclarations ?? [] }
			.filter { $0.moduleName == nil }
			.min { left, right in
				Dependency.DeclarationLocation.precedesInSourceOrder(left.access.declarationStartLocation, right.access.declarationStartLocation)
			}
	}

	/// The labels of the parameters of `seam` that `errors` – what a computation of the module's seams threw – name: the
	/// parameter a tier omits, the label two receives share, and the parameters of an initializer a tier would
	/// redeclare. Only a `SeamError.ParameterKind` names a parameter.
	private static func parameterLabels(namedBy errors: [DependencyTreeGeneratorError], about seam: Instantiable) -> Set<String> {
		var labels = Set<String>()
		var errorsToRead = errors
		while let error = errorsToRead.popLast() {
			if case let .independentErrors(errors) = error {
				errorsToRead += errors
			} else if case let .seam(seamError) = error,
			          seamError.seam.concreteInstantiable == seam.concreteInstantiable,
			          case let .parameters(parameterKind) = seamError.kind
			{
				switch parameterKind {
				case let .parametersShareLabel(label, _, _):
					labels.insert(label)
				case let .tierOmitsRequiredParameter(parameter, _, _, _, _, _):
					labels.insert(parameter.label)
				case let .initializerCollides(parameters, _, _):
					labels.formUnion(parameters.map(\.property.label))
				}
			}
		}
		return labels
	}

	/// Whether a declaration at `leftLocation` comes before one at `rightLocation` in source: by file path, then
	/// line, then column, with a declaration whose location is unknown – which none read from a file is – after every
	/// known one.
	private static func declarationPrecedes(_ leftLocation: Dependency.DeclarationLocation?, _ rightLocation: Dependency.DeclarationLocation?) -> Bool {
		Dependency.DeclarationLocation.precedesInSourceOrder(leftLocation, rightLocation)
	}

	/// Whether the interface of `libraryType`, of this module, whose signature is `signature`, writes `any` before the name of a class, struct, actor or
	/// enum of this module, where it means another module’s type of that name: a parameter of its initializer, or a value it hands to
	/// what fills its places.
	private func writesAnyBeforeOwnConcreteType(in signature: SeamSignature, of libraryType: TypeDescription) -> Bool {
		let properties = Self.propertiesInInterface(signature, of: libraryType)
		GenerationWork.record(properties.count, by: .markingHiddenNames)
		return properties.contains { $0.typeDescription.writesAnyBeforeHiddenName(ofConcreteTypeIn: declaredTypeNames) }
	}

	/// The values that `libraryType`, whose signature is `signature`, asks its callers for, then those it hands to what fills its places.
	private static func propertiesInInterface(_ signature: SeamSignature, of libraryType: TypeDescription) -> [Property] {
		signature.parameters.map(\.property)
			+ signature.scopeEnums.filter { $0.key.seamType == libraryType }.flatMap(\.cases).flatMap { $0.values?.fields ?? [] }.map(\.property)
	}

	/// The types that the file of each library type of this module, by its position in `roots`, imports by themselves, as its interface names
	/// them and another module has a type of the name too. Swift then takes the name for the type imported by itself.
	/// - Throws: `HiddenProtocolInInterfaceError` where an interface writes `any` before the name of such a type, or of one of this module’s
	///   own: it means another module’s protocol, and Swift refuses it in a file that sees both, as no import tells it to overlook the class.
	private func typesToImportForInterfaces(of roots: [RootToWrite]) throws -> [Int: Set<FulfillerImports.Fulfiller>] {
		guard let emittingModule = emittingModule?.identity, let emittingModuleName = emittingModule.moduleName else { return [:] }
		let namesOfModulesImportedWhole = Set(importStatements.lazy.filter(\.type.isEmpty).map(\.moduleName.spelledWithoutBackticks))
		var typesToImport = [Int: Set<FulfillerImports.Fulfiller>]()
		var hiddenProtocols = [HiddenProtocolInInterfaceError.Value]()
		for (index, root) in roots.enumerated() {
			guard let signature = root.ownSeamRoot?.signature else { continue }
			for property in Self.propertiesInInterface(signature, of: root.typeDescription) {
				let names = property.typeDescription.outermostNames.sorted()
				GenerationWork.record(names.count, by: .findingTypesNamedInInterfaces)
				for name in names {
					if let isConcrete = declaredTypeNames.isConcreteByNameOfEmittingModule[name] {
						// The module’s own type hides every other one of its name.
						if isConcrete, property.typeDescription.writesAny(before: name) {
							hiddenProtocols.append(HiddenProtocolInInterfaceError.Value(libraryType: root.scope.instantiable, property: property, name: name, moduleName: emittingModuleName))
						}
					} else if let instantiable = typeDescriptionToFulfillingInstantiableMap[.simple(name: name, generics: [])],
					          instantiable.concreteInstantiable == .simple(name: name, generics: []),
					          let importKind = instantiable.declarationType.importKind,
					          let moduleName = instantiable.moduleName, moduleName != emittingModuleName, namesOfModulesImportedWhole.contains(moduleName.spelledWithoutBackticks),
					          AccessLevel.effective(ofTypeDeclaredBy: instantiable).satisfies(AccessLevel.required(toConstructFrom: emittingModule, declaredIn: ModuleIdentity(moduleName: moduleName, packageName: instantiable.packageName), isOwnFile: false))
					{
						if property.typeDescription.writesAny(before: name) {
							hiddenProtocols.append(HiddenProtocolInInterfaceError.Value(libraryType: root.scope.instantiable, property: property, name: name, moduleName: moduleName))
						} else if declaredTypeNames.isDeclared(name, outsideModuleNamed: moduleName) {
							typesToImport[index, default: []].insert(FulfillerImports.Fulfiller(importingByItself: name, ofModuleNamed: moduleName, kind: importKind))
						}
					}
				}
			}
		}
		guard hiddenProtocols.isEmpty else { throw HiddenProtocolInInterfaceError(values: hiddenProtocols) }
		return typesToImport
	}

	/// The generators of the trees this module generates, in a world where every reach of a seam calls its generated
	/// initializer: the roots of the dependency tree, then the seams this module generates, each with its signature; and
	/// the roots another module declares, in type order.
	/// - Parameters:
	///   - foreignSeamRoots: The signatures of the foreign seams this module's trees reach (`computeForeignSeamRoots()`).
	///   - unreadTypeComment: The comment the `public` initializers of the seams this module generates carry.
	///   - ownAccessProof: The proof of every type's access over the module's declarations (`ownAccessProof()`).
	///   - drawsTrees: Whether the run draws the DOT graph of each root.
	///   - storesBodySteps: Whether the run writes a module info file, which keeps what the bodies of the module's library types do.
	func seamWorldRootScopeGenerators(
		validationPassed: ValidationPassed,
		foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		unreadTypeComment: UnreadTypeComment?,
		ownAccessProof: OwnAccessProof,
		drawsTrees: Bool,
		storesBodySteps: Bool,
		typeFacts: inout TypeFactsModuleSet,
	) async throws -> (roots: [RootScopeInfo], rootsOfOtherModules: [Instantiable], storedSeamSignatures: [StoredSeamSignature], fillFindingsFromFacts: [FillFindingsFromFactsRoot], loopLabelsHandedInOneForm: [UnpassableCycleLabel], storedBodySteps: StoredBodySteps?, unreachableOpenPlaces: [DependencyTreeGeneratorError.UnreachableOpenPlace], errorsOfWrongValues: [DependencyTreeGeneratorError], rootsNotFollowed: [(root: TypeDescription, reason: LoopValueWalk.ReasonNotFollowed)], valuesKeptUnread: [DependencyTreeGeneratorError.ValueKeptUnread], callsLeavingPlacesNil: [SeamCall], errorOfPlacesLeftNil: DependencyTreeGeneratorError?) {
		let (seamRoots, placesLeftNilToSettle) = try await computeSeamRoots(construction: .ownSeams(validationPassed), foreignSeamRoots: foreignSeamRoots, ownAccessProof: ownAccessProof)
		let (world, hasRefusedFills, errorOfPlacesLeftNil) = try await seamWorldLeavingRefusedPlacesNil(of: seamRoots, foreignSeamRoots: foreignSeamRoots, unreadTypeComment: unreadTypeComment, leavingNil: placesLeftNilToSettle, typeFacts: &typeFacts)
		let judgements = hasRefusedFills ? fillJudgements(in: world) : [FillFindingsFromFacts.Recorded?](repeating: nil, count: world.roots.count)
		let (generatedSeams, rootScopesToGenerate, rootTypes, roots, placeWays) = (world.generatedSeams, world.rootScopesToGenerate, world.rootTypes, world.roots, world.placeWays)
		// Made once the places left `nil` are known, since only the code written reads them.
		func typeBodies(takingValuesFromOutsideLoops: Bool) throws -> TypeBodies {
			try TypeBodies(of: world.declarations, boundByRoots: world.rootBindings, takesValuesFromOutsideLoops: takingValuesFromOutsideLoops, declaredTypeNames: declaredTypeNames, instantiables: typeDescriptionToFulfillingInstantiableMap, mentionedDeclarations: { self.mentionedDeclarations() })
		}
		// Only a value whose type has the name of a library's is taken so. Following the values shows that one taken from outside a loop
		// is the right one.
		var bodies = try typeBodies(takingValuesFromOutsideLoops: hiddenNames != nil)
		if bodies.takesSomeValueFromOutsideLoop, roots.contains(where: { root in root.ownSeamRoot.map { writesAnyBeforeOwnConcreteType(in: $0.signature, of: root.typeDescription) } == true }) {
			// Swift refuses the library type’s interface, whatever its body takes. So each round reads the library’s value, which is an
			// error where a type of this module takes its own type, and that error says what to rename.
			bodies = try typeBodies(takingValuesFromOutsideLoops: false)
		}
		var fillFindingsFromFacts = [FillFindingsFromFactsRoot]()
		var refused = Set<Int>()
		let valuesTiersOmit = valuesTiersOmit(in: bodies, signatures: roots.map { $0.ownSeamRoot?.signature })
		// A root whose only errors the bodies prove false is generated. So is a library type of this module that leaves no place to its callers:
		// its tree makes all that its places’ types need, as a root’s does, or takes it from the callers, each of which hands on the nearest value
		// that it has.
		let appRoots = rootScopesToGenerate.rootScopes.indices
		let refusedRoots = Set(roots.indices.filter { index in
			guard let findings = judgements[index]?.findings, findings.allSatisfy(\.isOfValueThatLoopWalkCanProveRight) else { return false }
			guard let signature = roots[index].ownSeamRoot?.signature else { return true }
			// The signature asks the callers for a value that a library binds above its place, though the place gets the library's. A caller
			// without one would pass `nil`, which Swift refuses where the value is required.
			let labelsRequired = Set(signature.parameters.lazy.filter { !$0.isOnlyIfAvailable }.map(\.property.label))
			return signature.holes.isEmpty && !findings.contains { $0.labelBoundByPassingUpSeam.map(labelsRequired.contains) == true }
		})
		var followedValues = try await followValues(ofRoots: appRoots.count, refusedRoots: refusedRoots, hasOtherErrors: !valuesTiersOmit.isEmpty || roots.indices.contains { judgements[$0] != nil && !refusedRoots.contains($0) }, in: bodies, of: world.declarations, foreignSeamRoots: foreignSeamRoots)
		if bodies.takesSomeValueFromOutsideLoop, !followedValues.areAllRight {
			// Some round may have a value of its own. Each then reads the library's, which is an error where a type of this module takes its
			// own type.
			bodies = try typeBodies(takingValuesFromOutsideLoops: false)
			followedValues = try await followValues(ofRoots: appRoots.count, refusedRoots: refusedRoots, hasOtherErrors: !valuesTiersOmit.isEmpty || roots.indices.contains { judgements[$0] != nil && !refusedRoots.contains($0) }, in: bodies, of: world.declarations, foreignSeamRoots: foreignSeamRoots)
		}
		for (index, root) in roots.enumerated() {
			guard let recorded = judgements[index], !followedValues.rootsProvenRight.contains(index) else { continue }
			fillFindingsFromFacts.append(FillFindingsFromFactsRoot(position: index - refused.count, typeDescription: root.typeDescription, recorded: recorded))
			refused.insert(index)
		}
		let rootScopeGenerators = try await rootTrees(
			of: roots,
			bodies: bodies,
			leavingOut: refused,
			dotGraph: { index in
				drawsTrees ? TypeFactsDOT(graph: TypeFactsGraph(root: roots[index].scope, forMockGeneration: false), placeWays: placeWays).unfolded : nil
			},
			valuesTiersOmit: valuesTiersOmit,
			// Where a root is refused, its error comes first: what it tells to change may change the interfaces.
			typesToImportForInterfaces: refused.isEmpty && adviceTrial == nil ? typesToImportForInterfaces(of: roots) : [:],
		)
		// The signature of each seam this module generates, sorted by seam, which its module info carries for the modules
		// that call the seams (`SeamResolution.ForeignSeam.storedSignature`).
		let holeTypesRefusedWhereFilled = bodies.holeTypesRefusedWhereFilled
		let storedSeamSignatures = generatedSeamTypes.sorted().compactMap { seamType in
			seamRoots[seamType].map { seamRoot in
				var signature = seamRoot?.signature
				if let holes = signature?.holes {
					func inOrderOfHoles(_ holeTypes: Set<SeamSignature.HoleType>?) -> [SeamSignature.HoleType] {
						holeTypes.map { holeTypes in holeTypes.isEmpty ? [] : holes.map(\.holeType).uniqued().filter(holeTypes.contains) } ?? []
					}
					signature?.holeTypesEmptyInLaterRounds = inOrderOfHoles(bodies.holeTypesEmptyInLaterRounds[seamType])
					signature?.holeTypesRefusedWhereFilled = inOrderOfHoles(holeTypesRefusedWhereFilled[seamType])
				}
				return StoredSeamSignature(seamType: seamType, signature: signature)
			}
		}
		let storedBodySteps = try storesBodySteps ? StoredBodySteps(of: bodies, in: world.declarations, calling: libraryTypesWithSteps(among: foreignSeamRoots.keys)) : nil
		var unreachableOpenPlaces = [DependencyTreeGeneratorError.UnreachableOpenPlace]()
		for (index, generated) in generatedSeams.enumerated() where !refused.contains(rootTypes.count - generatedSeams.count + index) {
			unreachableOpenPlaces += openPlacesNotReached(ofLibrary: generated.seamRoot.signature, lacking: bodies.levelsLacking(atRoot: rootTypes.count - generatedSeams.count + index))
		}
		// A fill that is an error already names the same place where a `@Sendable` function builds the round.
		if refused.isEmpty {
			unreachableOpenPlaces += try await filledPlacesEmptyInLaterRounds(in: world, calling: seamRoots, foreignSeamRoots: foreignSeamRoots)
		}
		let rootsNotFollowed = followedValues.rootsNotFollowed.map { (roots[$0].typeDescription, $1) }
		return (rootScopeGenerators, rootScopesToGenerate.rootsOfOtherModules, storedSeamSignatures, fillFindingsFromFacts, bodies.loopLabelsHandedInOneForm(callerModuleName: seams.currentModule.moduleName), storedBodySteps, unreachableOpenPlaces, refused.isEmpty ? errors(ofWrongValuesIn: followedValues) : [], rootsNotFollowed, refused.isEmpty ? bodies.valuesKeptUnread() : [], world.callsLeavingPlacesNil, errorOfPlacesLeftNil)
	}

	/// Of `reachableTypes`, those that spell a seam of another module whose signature takes a builder, sorted: one look-up for
	/// each type this module's trees reach, and none where no such seam is among those whose signatures it read.
	func typesOfCalledSeamsTakingABuilder(among reachableTypes: Set<TypeDescription>, foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> [TypeDescription] {
		let seamsTakingABuilder = Set(foreignSeamRoots.compactMap { seamType, seamRoot in
			seamRoot?.signature.takesNoBuilder == false ? seamType : nil
		})
		guard !seamsTakingABuilder.isEmpty else { return [] }
		return reachableTypes.filter { type in
			typeDescriptionToFulfillingInstantiableMap[type].map { seamsTakingABuilder.contains($0.concreteInstantiable) } ?? false
		}.sorted()
	}

	/// Why each call of a library type hands `nil` at a case that a type of the module would fill, by the type called and the
	/// case (`SeamCall.reasonsLeftNil`).
	private typealias PlacesLeftNilByType = [TypeDescription: [String: String]]

	/// `places`, which the module's library types left `nil` to settle, with what the generated code says of each.
	private static func reasonsLeftNil(ofPlaces places: [PlaceOfCallLeftNil]) -> PlacesLeftNilByType {
		var reasonsLeftNil = PlacesLeftNilByType()
		for place in places {
			reasonsLeftNil[place.calledType, default: [:]][place.fillCaseKey] = "`\(place.fulfillingType.asSource)` leads back to a library type whose own places, once filled, read a value that isn’t handed to it here."
		}
		return reasonsLeftNil
	}

	/// Whether a module that sees the library types of `seamRoots`, its own among them, leaves no place `nil` where filling it is
	/// an error: the module of one of them has a required place beneath a fulfiller’s own level or a loop that SafeDI 2.4.6 refused
	/// (`PlacesLeftNil`).
	private static func leavesNoPlaceNil(calling seamRoots: some Sequence<ScopeGenerator.SeamRoot?>) -> Bool {
		seamRoots.contains { $0?.signature.isOfModuleWithRequiredPlaceBeneathFulfillersLevel == true }
	}

	/// `leavesNoPlaceNil(calling:)` of every library type of another module that this one sees, those that no tree of the module
	/// reaches included: SafeDI 2.4.6 gave the required place `nil`, so no build that holds such a library compiled, whether or
	/// not a tree calls it, and none relies on a place left `nil` here. Also `true` where the generator only asks which errors
	/// stand behind such places (`AdviceTrial.reportingPlacesLeftNil`).
	private func seesLibraryThatLeavesNoPlaceNil(foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> Bool {
		if adviceTrial == .reportingPlacesLeftNil {
			true
		} else {
			try await Self.leavesNoPlaceNil(calling: computeForeignSeamRoots(besides: foreignSeamRoots).values)
		}
	}

	/// Whether no place of `world` stays `nil` where filling it is an error: SafeDI 2.4.6 built no app with this module, for one of
	/// its own fills (`ValuesNeverHandedBefore`), a loop of library types (`LoopsRefusedBefore`) or a library type that it sees.
	private func leavesNoPlaceNil(in world: SeamWorld, calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> Bool {
		if ValuesNeverHandedBefore.areRequired(byFillsIn: world.scopes.compactMap { type, scope in type == scope.instantiable.concreteInstantiable ? scope : nil }) || holdsLoopRefusedBefore(world, calling: seamRoots) {
			true
		} else {
			try await seesLibraryThatLeavesNoPlaceNil(foreignSeamRoots: foreignSeamRoots)
		}
	}

	/// The roots and library types of a module, with what the judge of their fills and their bodies are made from.
	private struct SeamWorld {
		let generatedSeams: [(seam: Instantiable, seamRoot: ScopeGenerator.SeamRoot, rootScope: Scope)]
		let rootScopesToGenerate: (rootScopes: [(typeDescription: TypeDescription, scope: Scope)], rootsOfOtherModules: [Instantiable])
		/// The module's declarations, as the fill judge reads them too (`ModuleFillJudgeWorld`): made once for all roots, from
		/// `scopes`, in which each call of a seam holds one place per case of the seam's enums
		/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`), so that nothing made for the calls grows with the paths of
		/// a seam's tree.
		let declarations: TypeFactsModuleDeclarations
		/// What each root's initializer binds before its tree, in the roots' order.
		let rootBindings: [TypeBody.RootBindings]
		let rootTypes: [TypeDescription]
		let roots: [RootToWrite]
		/// The ways to the places of the library types called.
		let placeWays: SeamPlaceWays
		/// Each scope that the bodies are made from, a library type's as its call, under every type it fulfills.
		let scopes: [TypeDescription: Scope]

		/// The calls that hand a place `nil` though a type of the module would fill it, in the order of the types called.
		var callsLeavingPlacesNil: [SeamCall] {
			scopes
				.filter { type, scope in type == scope.instantiable.concreteInstantiable && scope.seamCall?.reasonsLeftNil.isEmpty == false }
				.sorted { $0.key < $1.key }
				.compactMap(\.value.seamCall)
		}
	}

	/// The places that the calls of library types hand `nil`, since filling them is one of the errors `refusedFills` holds or leads
	/// to one: those built only if available that SafeDI 2.4.6 never asked for, and gave `nil` in an app it built (`PlacesLeftNil`). Each
	/// is named by the type called, so another library type's place of the same type is filled.
	///
	/// Deliberate gap (item 143 of the 2.4.8 list): one module builds an outer place that stays `nil` here for an inner one, and
	/// can hand the inner one its value.
	private func placesLeftNil(for refusedFills: FillFindingsFromFacts.Recorded, in scopes: [TypeDescription: Scope], of seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> PlacesLeftNilByType {
		guard scopes.values.contains(where: { $0.seamCall?.leavesNoPlaceNil == false }) else { return [:] }
		let ways = WaysThroughScopes(scopes.keys.sortedBySpelling().compactMap { type in
			scopes[type].flatMap { type == $0.instantiable.concreteInstantiable ? $0 : nil }
		})
		func step(ofFillOf hole: SeamSignature.Hole) -> Int? {
			ways.stepByPlace[hole.passedUpRoute.first?.declaringType ?? hole.scopeSeamType]?[hole.fillCaseKey]
		}
		// A place whose fill loses a value that each round makes anew stays an error, whatever else is wrong with its fill: `nil` would
		// drop it from every round without a word, and the message names the one line that brings the value there.
		var stepsThatStayErrors = Set<Int>()
		for finding in refusedFills.findings where finding.losesValueOfRoundBehindSendableBuilder {
			let filledPlaces = finding.filledPlaces
			GenerationWork.record(filledPlaces.count, by: .findingPlacesLeftNil)
			stepsThatStayErrors.formUnion(filledPlaces.compactMap { step(ofFillOf: $0.hole) })
		}
		// Each fill that is an error, by its step, with its findings.
		var refused = [Int]()
		var findingsByRefusedStep = [Int: [(finding: DependencyTreeGeneratorError.FillFinding, place: DependencyTreeGeneratorError.FillFinding.FilledPlace)]]()
		for finding in refusedFills.findings {
			let filledPlaces = finding.filledPlaces
			GenerationWork.record(filledPlaces.count, by: .findingPlacesLeftNil)
			for place in filledPlaces {
				if let step = step(ofFillOf: place.hole), !stepsThatStayErrors.contains(step) {
					if findingsByRefusedStep[step] == nil {
						refused.append(step)
					}
					findingsByRefusedStep[step, default: []].append((finding, place))
				}
			}
		}
		// What each called library type's tree receives, in the order of `labelsReceived(beneath:)`.
		var labelsReceivedByType = [TypeDescription: [String]]()
		var messageByRefusedStep = [Int: String]()
		func message(ofRefusedStep step: Int) -> String? {
			if let message = messageByRefusedStep[step] {
				return message
			} else {
				guard let findings = findingsByRefusedStep[step], var named = findings.first else { return nil }
				// A call lists the values that only types beneath the library type receive by label, so of several that it passes on
				// the comment names the one that the library's tree receives first.
				if let type = named.finding.receive?.type, seamRoots[type] != nil {
					let findingsByLabel = Dictionary(findings.compactMap { named in
						named.finding.receive.flatMap { $0.type == type ? ($0.label, named) : nil }
					}, uniquingKeysWith: { first, _ in first })
					if findingsByLabel.count > 1 {
						let labelsReceived = labelsReceivedByType[type] ?? labelsReceived(beneath: type)
						labelsReceivedByType[type] = labelsReceived
						named = labelsReceived.lazy.compactMap { findingsByLabel[$0] }.first ?? named
					}
				}
				let message = named.finding.message(naming: named.place)
				messageByRefusedStep[step] = message
				return message
			}
		}
		var placesLeftNil = PlacesLeftNilByType()
		for (step, refusedStep) in ways.stepsLeftNil(for: refused, calling: seamRoots) {
			if let (calledType, hole) = ways.steps[step].place, let message = message(ofRefusedStep: refusedStep) {
				placesLeftNil[calledType, default: [:]][hole.fillCaseKey] = step == refusedStep ? message : "what fulfills it leads to a place that nothing can fill. \(message)"
			}
		}
		return placesLeftNil
	}

	/// Whether the trees of the module's roots and library types hold a loop that SafeDI 2.4.6 refused (`LoopsRefusedBefore`).
	private func holdsLoopRefusedBefore(_ world: SeamWorld, calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> Bool {
		LoopsRefusedBefore.areHeld(
			byTreesOf: world.rootTypes.compactMap { typeDescriptionToFulfillingInstantiableMap[$0] },
			in: typeDescriptionToFulfillingInstantiableMap,
			calling: seamRoots,
		)
	}

	/// The labels that the types of `libraryType`'s tree receive, in the order in which a walk of the tree first meets them: each
	/// type's in declaration order, before those of the types it builds.
	private func labelsReceived(beneath libraryType: TypeDescription) -> [String] {
		var labels = [String]()
		var visitedTypes = Set<TypeDescription>()
		var typesToVisit = [libraryType]
		while let type = typesToVisit.popLast() {
			guard visitedTypes.insert(type).inserted, let dependencies = typeDescriptionToFulfillingInstantiableMap[type]?.dependencies else { continue }
			GenerationWork.record(1 + dependencies.count, by: .findingPlacesLeftNil)
			for dependency in dependencies {
				switch dependency.source {
				case .received:
					labels.append(dependency.property.label)
				case let .aliased(fulfillingProperty, _, _):
					labels.append(fulfillingProperty.label)
				case .instantiated, .forwarded:
					continue
				}
			}
			typesToVisit += dependencies.filter(\.isInstantiated).map(\.asInstantiatedType).reversed()
		}
		return labels
	}

	/// The module's roots and library types, whose calls hand `nil` at `placesLeftNilToSettle` and at each place whose fill is an
	/// error that SafeDI 2.4.6 left `nil` (`placesLeftNil(for:in:of:)`), and whether a fill of theirs can be an error. The trial
	/// of an error’s advice also gets what the fills of those places are refused for (`DependencyTrees.errorOfPlacesLeftNil`).
	private func seamWorldLeavingRefusedPlacesNil(
		of seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		unreadTypeComment: UnreadTypeComment?,
		leavingNil placesLeftNilToSettle: PlacesLeftNilByType,
		typeFacts: inout TypeFactsModuleSet,
	) async throws -> (world: SeamWorld, hasRefusedFills: Bool, errorOfPlacesLeftNil: DependencyTreeGeneratorError?) {
		var world = try seamWorld(of: seamRoots, unreadTypeComment: unreadTypeComment, leavingNil: placesLeftNilToSettle, typeFacts: &typeFacts)
		// Asked only once a place is about to stay `nil`, since it reads library types that no tree of the module reaches.
		var leavesNoPlaceNil = false
		if world.scopes.values.contains(where: { $0.seamCall?.reasonsLeftNil.isEmpty == false }), try await self.leavesNoPlaceNil(in: world, calling: seamRoots, foreignSeamRoots: foreignSeamRoots) {
			leavesNoPlaceNil = true
			world = try seamWorld(of: seamRoots, unreadTypeComment: unreadTypeComment, leavesNoPlaceNil: true, leavingNil: [:], typeFacts: &typeFacts)
		}
		let (refusedAtFirst, readsFillsMadeAgain) = refusedFills(in: world, readsFillsMadeAgain: true)
		guard let refusedAtFirst else { return (world, false, nil) }
		// A fill that is an error only for what a fill made again inside it reads leaves no place `nil`: the app would lose the
		// place without a word, or an error that another fill has.
		let refusedOtherwise = readsFillsMadeAgain ? refusedFills(in: world, readsFillsMadeAgain: false).recorded : refusedAtFirst
		let placesRefused = if let refusedFills = refusedOtherwise {
			placesLeftNil(for: refusedFills, in: world.scopes, of: seamRoots)
		} else {
			PlacesLeftNilByType()
		}
		if !placesRefused.isEmpty, !leavesNoPlaceNil {
			leavesNoPlaceNil = try await self.leavesNoPlaceNil(in: world, calling: seamRoots, foreignSeamRoots: foreignSeamRoots)
		}
		var errorOfPlacesLeftNil: DependencyTreeGeneratorError?
		if !placesRefused.isEmpty, !leavesNoPlaceNil {
			// The world still holds every fill, unless a library type of the module left a place `nil` as it was settled.
			if adviceTrial != nil, placesLeftNilToSettle.isEmpty {
				errorOfPlacesLeftNil = .fillFindings(Self.fillFindings(of: fillJudgements(in: world).compactMap { $0.map(FillFindingsSource.facts) }, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks))
			}
			// Judged again with those places left out, a run reports only what stays an error. No further place can come to
			// be refused, since each fill left is judged as it was.
			let placesLeftNil = placesLeftNilToSettle.merging(placesRefused) { toSettle, refused in toSettle.merging(refused) { reason, _ in reason } }
			world = try seamWorld(of: seamRoots, unreadTypeComment: unreadTypeComment, leavingNil: placesLeftNil, typeFacts: &typeFacts)
		}
		return (world, true, errorOfPlacesLeftNil)
	}

	/// The module's roots and library types, whose calls hand `nil` at `placesLeftNil`.
	private func seamWorld(
		of seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		unreadTypeComment: UnreadTypeComment?,
		leavesNoPlaceNil knownToLeaveNoPlaceNil: Bool = false,
		leavingNil placesLeftNil: PlacesLeftNilByType,
		typeFacts: inout TypeFactsModuleSet,
	) throws -> SeamWorld {
		// The generated code ends each construction with the comment the validated scopes would carry, the call of a
		// seam's tier included, whose construction the leaf's initializer at the tier's level describes.
		// Every call holds one place per case of each library level, which the module's bodies are made from
		// (`SeamWorld.declarations`).
		let placeWays = SeamPlaceWays(instantiables: typeDescriptionToFulfillingInstantiableMap, viewInstantiablesByModuleName: viewInstantiablesByModuleName, signatures: seamRoots.values.compactMap { $0?.signature })
		let seamScopeMap = makeSeamScopeMap(
			reachableTypeDescriptions: Self.typesBuilt(beneath: validatedRootInstantiables, calling: seamRoots, within: reachableTypeDescriptions, in: typeDescriptionToFulfillingInstantiableMap),
			seamRoots: seamRoots,
			placeWays: placeWays,
			leavesNoPlaceNil: knownToLeaveNoPlaceNil || Self.leavesNoPlaceNil(calling: seamRoots.values),
			leavingNil: placesLeftNil,
		)
		// A root that calls a seam whose builder it cannot fill is reported before any tree is generated.
		try Self.validateRootsFillEveryHole(
			roots: rootInstantiables.sorted().compactMap { seamScopeMap[$0] },
			callerModuleName: seams.currentModule.moduleName,
			instantiables: typeDescriptionToFulfillingInstantiableMap,
			viewInstantiablesByModuleName: viewInstantiablesByModuleName,
			placeWays: placeWays,
			isReadableFile: emittingModule?.isReadableFile,
			isOwnFile: emittingModule?.isOwnFile,
		)
		// A seam whose signature equals its own initializer's generates no code: its file holds the header alone.
		var generatedSeams = [(seam: Instantiable, seamRoot: ScopeGenerator.SeamRoot, rootScope: Scope)]()
		// Once for every seam: taken for each, it copied every scope's declaration once per seam.
		let seamScopeInstantiables = seamScopeMap.mapValues(\.instantiable)
		for seamType in generatedSeamTypes.sorted() {
			guard let seam = typeDescriptionToFulfillingInstantiableMap[seamType],
			      var seamRoot = seamRoots[seamType] ?? nil
			else { continue }
			seamRoot.unreadTypeComment = unreadTypeComment
			seamRoot.generatesPlainInitializers = seams.generatesPlainDependencyTreeInitializers
			generatedSeams.append((seam, seamRoot, Self.seamRootScope(of: seam, in: seamScopeMap, instantiables: seamScopeInstantiables, callerModule: seams.currentModule)))
		}
		// Creating a generator starts generating its code, so every construction must be known to compile first: a
		// root's tree constructs a seam with the tier of its generated initializer the root's module can reach, and a
		// seam's tree compiles in this module, which declares the seam.
		let rootScopesToGenerate = try rootScopesThisModuleGenerates(
			from: rootInstantiables.sorted().compactMap { typeDescription in
				seamScopeMap[typeDescription].map { (typeDescription: typeDescription, scope: $0) }
			},
			checkingSeamTrees: generatedSeams.map { (instantiable: $0.seam, scope: $0.rootScope) },
		)
		let rootScopes = frozen(rootScopesToGenerate.rootScopes.map(\.scope) + generatedSeams.map(\.rootScope), in: seamScopeMap)
		let declarations = typeFacts.declarations(of: rootScopes, forMockGeneration: false)
		let rootTypes = rootScopesToGenerate.rootScopes.map(\.typeDescription) + generatedSeams.map(\.seam.concreteInstantiable)
		let roots = zip(rootTypes, rootScopes).enumerated().map { index, root in
			TypeFactsReportObservation.observe(root: root.1, forMockGeneration: false)
			let library = index - rootScopesToGenerate.rootScopes.count
			return RootToWrite(typeDescription: root.0, scope: root.1, ownSeamRoot: library < 0 ? nil : generatedSeams[library].seamRoot)
		}
		// A place's erased instantiator that does not forward its fill's properties throws first, as each root's world
		// throws it before judging any fill.
		if let error = Self.erasedInstantiatorForwardedPropertiesMismatchAtHole(of: declarations.fillJudgeWorld.fillHoles, in: declarations.fillJudgeWorld.graph, declaredTypeNames: declaredTypeNames) {
			throw error
		}
		return SeamWorld(
			generatedSeams: generatedSeams,
			rootScopesToGenerate: rootScopesToGenerate,
			declarations: declarations,
			rootBindings: [TypeBody.RootBindings](repeating: TypeBody.RootBindings(), count: rootScopesToGenerate.rootScopes.count) + generatedSeams.map { Self.rootBindings(of: $0.seam, seamRoot: $0.seamRoot) },
			rootTypes: rootTypes,
			roots: roots,
			placeWays: placeWays,
			scopes: seamScopeMap,
		)
	}

	/// The fills of `world` that are errors, each with one reason, or `nil` where none is, with or without those that are errors
	/// only for what a fill made again inside them reads, and whether any fill was judged for that.
	private func refusedFills(in world: SeamWorld, readsFillsMadeAgain: Bool) -> (recorded: FillFindingsFromFacts.Recorded?, readsFillsMadeAgain: Bool) {
		let (refusedFills, readsFillsMadeAgain) = FillFindingsFromFacts.refusedFills(ofRoots: world.declarations.roots.map(DeclarationID.init), in: world.declarations.fillJudgeWorld, readsFillsMadeAgain: readsFillsMadeAgain, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, declaredTypeNames: declaredTypeNames)
		return (FillFindingsFromFacts.Recorded.namingShortestWays(in: [refusedFills], readFrom: world.placeWays).compactMap(\.self).first, readsFillsMadeAgain)
	}

	/// The findings of the fills of each root of `world`, or `nil` for a root without findings.
	///
	/// A root whose fills the judge finds findings of generates nothing: the run reports them before the roots after it.
	/// The module's declarations judge every root's fills at once.
	private func fillJudgements(in world: SeamWorld) -> [FillFindingsFromFacts.Recorded?] {
		FillFindingsFromFacts.Recorded.namingShortestWays(in: FillFindingsFromFacts.reportedInPlaceOfTrees(ofRoots: world.declarations.roots.map(DeclarationID.init), in: world.declarations.fillJudgeWorld, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, declaredTypeNames: declaredTypeNames), readFrom: world.placeWays)
	}

	/// The first place, in source order, of each hole type whose level the bodies of a library type's tree read where nothing
	/// hands it to them (`TypeBodies.levelsLacking(atRoot:)`). A place of a library type of another module counts as reached,
	/// and is reported, at the property of this library type's tree that leads to it (`SeamSignature.Hole.forwardingLocation`).
	private func openPlacesNotReached(ofLibrary signature: SeamSignature, lacking levels: [SeamSignature.HoleType: DependencyTreeGeneratorError.UnreachableOpenPlace.Reason]) -> [DependencyTreeGeneratorError.UnreachableOpenPlace] {
		guard !levels.isEmpty else { return [] }
		var levelsLeft = levels
		return signature.holes
			.filter { levels[$0.holeType] != nil }
			.sortedByForwardingLocation
			.compactMap { hole in
				levelsLeft.removeValue(forKey: hole.holeType).map { reason in
					DependencyTreeGeneratorError.UnreachableOpenPlace(
						seamType: hole.scopeSeamType,
						ownerType: hole.ownerType,
						property: hole.property,
						instantiatedType: hole.instantiatedType,
						location: hole.forwardingLocation,
						seamModuleName: seams.currentModule.moduleName,
						reason: reason,
					)
				}
			}
	}

	/// The places built only if available that a type of the module fills though a later round of a loop inside another module's
	/// library type finds them empty, each hole type of each such library type once, at the declaration of the type that
	/// fills it.
	///
	/// Such a round gets `nil` without a word. The library's own run can't refuse it, since the place is right as long as
	/// nothing fills it, so the module that fills it is told. The library's file says which places those are
	/// (`SeamSignature.holeTypesEmptyInLaterRounds`). Where this run read the library's sources instead, it works them out as that
	/// module does (`bodiesOfLibraries(ofModule:declaring:seeing:calling:)`): once for each module, and only where the
	/// library type reaches a dependency loop.
	///
	/// SafeDI 2.4.6 left the same `nil`, so an app that it built stays as it is: only one that it never built is refused
	/// (`leavesNoPlaceNil(in:calling:foreignSeamRoots:)`). Where the library's own code lacks a way to the place
	/// (`SeamSignature.holeTypesRefusedWhereFilled`), every app that fills it is refused.
	private func filledPlacesEmptyInLaterRounds(in world: SeamWorld, calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> [DependencyTreeGeneratorError.UnreachableOpenPlace] {
		// The library types that hold each place, with the first type that fills it: the one that declares it and each on the way
		// up to this module's call.
		var fills = [(library: TypeDescription, hole: SeamSignature.Hole, location: Dependency.DeclarationLocation?)]()
		var fillsMet = [TypeDescription: Set<SeamSignature.HoleType>]()
		let judgeWorld = world.declarations.fillJudgeWorld
		for (edge, hole) in judgeWorld.fillHoles where hole.holeType.builtType.isOptional {
			GenerationWork.record(1 + hole.passedUpRoute.count, by: .findingPlacesLeftNil)
			for library in hole.passedUpRoute.compactMap(\.declaringType) + [hole.scopeSeamType] where fillsMet[library, default: []].insert(hole.holeType).inserted {
				fills.append((library, hole, judgeWorld.graph.nodes[Int(judgeWorld.graph.edgeTargets[Int(edge)])].scope.instantiable.declarationLocation))
			}
		}
		guard !fills.isEmpty else { return [] }
		var foreignSeams = seams.foreignSeams
		for declarations in (seams.foreignDeclarationsSeenByModule ?? [:]).values {
			// A module's seams are read from one declaration of each, so every map that holds one holds the same.
			foreignSeams.merge(declarations.seams) { first, _ in first }
		}
		// Asked only where a loop may be met, since it reads library types that no tree of the module reaches.
		guard Self.mayReachLoop(fromRoots: Set(fills.map(\.library)), in: typeDescriptionToFulfillingInstantiableMap) else { return [] }
		var holeTypesByLibrary = foreignSeamRoots.compactMapValues { seamRoot -> HoleTypesFoundEmpty? in
			if let inLaterRounds = seamRoot?.signature.holeTypesEmptyInLaterRounds, let refusedWhereFilled = seamRoot?.signature.holeTypesRefusedWhereFilled {
				HoleTypesFoundEmpty(inLaterRounds: Set(inLaterRounds), refusedWhereFilled: Set(refusedWhereFilled))
			} else {
				nil
			}
		}
		// Asked once a place may be left `nil`, since it reads library types that no tree of the module reaches.
		var leavesNoPlaceNil: Bool?
		var modulesAsked = Set<String>()
		// Only what a loop builds again can be left empty there, and only by a module that writes a part of the loop.
		var typesBuiltInLoopsByModule = [String: Set<TypeDescription>]()
		var places = [DependencyTreeGeneratorError.UnreachableOpenPlace]()
		for (library, hole, location) in fills {
			guard let foreignSeam = foreignSeams[library], let moduleName = foreignSeam.declaringModule.moduleName else { continue }
			if holeTypesByLibrary[library] == nil, !modulesAsked.contains(moduleName) {
				let visible = try foreignSeam.visibleDeclarations()
				let libraries = Set(foreignSeams.compactMap { $1.declaringModule.moduleName == moduleName ? $0 : nil })
				let typesBuiltInLoops = if let types = typesBuiltInLoopsByModule[moduleName] {
					types
				} else if Self.onlyPassesPlacesOn(libraries, calling: foreignSeamRoots, of: foreignSeams, in: visible.instantiables) {
					Set<TypeDescription>()
				} else {
					Self.typesBuiltInLoops(fromRoots: libraries, in: visible.instantiables)
				}
				typesBuiltInLoopsByModule[moduleName] = typesBuiltInLoops
				if typesBuiltInLoops.contains(hole.ownerType) {
					modulesAsked.insert(moduleName)
					try await holeTypesByLibrary.merge(bodiesOfLibraries(ofModule: foreignSeam.declaringModule, declaring: libraries, seeing: visible, calling: foreignSeamRoots).holeTypesEmpty) { stored, _ in stored }
				}
			}
			guard let holeTypes = holeTypesByLibrary[library] else { continue }
			var isRefused = holeTypes.refusedWhereFilled.contains(hole.holeType)
			if !isRefused, holeTypes.inLaterRounds.contains(hole.holeType) {
				if let leavesNoPlaceNil {
					isRefused = leavesNoPlaceNil
				} else {
					isRefused = try await self.leavesNoPlaceNil(in: world, calling: seamRoots, foreignSeamRoots: foreignSeamRoots)
					leavesNoPlaceNil = isRefused
				}
			}
			if isRefused {
				places.append(DependencyTreeGeneratorError.UnreachableOpenPlace(
					seamType: library,
					ownerType: hole.ownerType,
					property: hole.property,
					instantiatedType: hole.instantiatedType,
					location: location,
					seamModuleName: moduleName,
					reason: .inLaterRound,
				))
			}
		}
		return places
	}

	/// The hole types built only if available that a library type's own code leaves empty where a loop builds their owners again.
	struct HoleTypesFoundEmpty {
		/// `SeamSignature.holeTypesEmptyInLaterRounds`.
		let inLaterRounds: Set<SeamSignature.HoleType>
		/// `SeamSignature.holeTypesRefusedWhereFilled`.
		let refusedWhereFilled: Set<SeamSignature.HoleType>
	}

	/// Whether a type that the trees rooted at `roots` build may be built again beneath itself in the module that declares one of
	/// them: it is where `instantiables`, what this module sees, hold such a loop, and nothing is known where they lack a type.
	private static func mayReachLoop(fromRoots roots: Set<TypeDescription>, in instantiables: [TypeDescription: Instantiable]) -> Bool {
		typesReachable(fromRoots: roots, in: instantiables).contains { instantiables[$0] == nil } || !typesInLoops(fromRoots: roots, in: instantiables).isEmpty
	}

	/// Whether the module that declares `libraries` fills no place of another module’s library type and closes no loop, as its own
	/// types build them: then each place that it leaves open is one that it hands on as it gets it.
	private static func onlyPassesPlacesOn(_ libraries: Set<TypeDescription>, calling foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], of foreignSeams: [TypeDescription: SeamResolution.ForeignSeam], in instantiables: [TypeDescription: Instantiable]) -> Bool {
		var typesBuiltByType = [TypeDescription: [TypeDescription]]()
		var typesToVisit = Array(libraries)
		while let type = typesToVisit.popLast() {
			guard typesBuiltByType[type] == nil else { continue }
			if !libraries.contains(type), foreignSeams[type] != nil {
				guard let holes = foreignSeamRoots[type]??.signature.holes else { return false }
				GenerationWork.record(holes.count, by: .listingTypesBeneathLibraryTypes)
				guard holes.allSatisfy({ instantiables[$0.instantiatedType] == nil }) else { return false }
				typesBuiltByType[type] = []
			} else {
				let types = (instantiables[type]?.dependencies ?? []).compactMap { $0.isInstantiated ? instantiables[$0.asInstantiatedType]?.concreteInstantiable : nil }
				typesBuiltByType[type] = types
				typesToVisit += types
			}
		}
		GenerationWork.record(typesBuiltByType.count, by: .listingTypesBeneathLibraryTypes)
		return !stronglyConnectedComponents(of: Array(typesBuiltByType.keys)) { typesBuiltByType[$0] ?? [] }.contains { component in
			component.count > 1 || component.contains { typesBuiltByType[$0]?.contains($0) == true }
		}
	}

	/// The types that the trees rooted at `roots` build again: those that lead back to themselves, and all beneath them.
	private static func typesBuiltInLoops(fromRoots roots: Set<TypeDescription>, in instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		let typesInLoops = typesInLoops(fromRoots: roots, in: instantiables)
		return typesInLoops.isEmpty ? [] : Set(typesReachable(fromRoots: typesInLoops, in: instantiables).lazy.compactMap { instantiables[$0]?.concreteInstantiable })
	}

	/// The types that the trees rooted at `roots` build again beneath themselves.
	private static func typesInLoops(fromRoots roots: Set<TypeDescription>, in instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		func typesBuilt(by type: TypeDescription) -> [TypeDescription] {
			(instantiables[type]?.dependencies ?? []).compactMap { $0.isInstantiated ? instantiables[$0.asInstantiatedType]?.concreteInstantiable : nil }
		}
		let types = Set(typesReachable(fromRoots: roots, in: instantiables).lazy.compactMap { instantiables[$0]?.concreteInstantiable })
		GenerationWork.record(types.count, by: .listingTypesBeneathLibraryTypes)
		return Set(stronglyConnectedComponents(of: Array(types), edges: typesBuilt).lazy.filter { component in
			component.count > 1 || component.contains { typesBuilt(by: $0).contains($0) }
		}.joined())
	}

	/// What the bodies of the library types of `module` do, as that module's own run writes its code: from the declarations it sees,
	/// `visible`. With it, the hole types of the places that a later round of a loop finds empty, by the library type whose tree
	/// holds the loop.
	func bodiesOfLibraries(
		ofModule module: ModuleIdentity,
		declaring libraries: Set<TypeDescription>,
		seeing visible: SeamResolution.VisibleDeclarations,
		calling foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
	) async throws -> (holeTypesEmpty: [TypeDescription: HoleTypesFoundEmpty], steps: BodySteps) {
		let foreignDeclarations = module.moduleName.map { seams.foreignDeclarations(seenByModuleNamed: $0) }
		let generator = DependencyTreeGenerator(
			importStatements: [],
			mockImportStatements: [],
			typeDescriptionToFulfillingInstantiableMap: visible.instantiables,
			compilesGeneratedMocks: compilesGeneratedMocks,
			seams: SeamResolution(
				currentModule: module,
				generatedSeams: libraries,
				foreignSeams: foreignDeclarations?.seams ?? [:],
				foreignDeclarationsSeenByModule: seams.foreignDeclarationsSeenByModule,
			),
			plainTypeDeclarations: visible.plainTypeDeclarations,
			ownsRoots: false,
		)
		// The module can call, or declare, another library type than the one that this run knows by its name.
		var moduleNameByLibraryType = (foreignDeclarations?.seams ?? [:]).mapValues(\.declaringModule.moduleName)
		for library in libraries {
			moduleNameByLibraryType[library] = module.moduleName
		}
		let knownSeamRoots = moduleNameByLibraryType.reduce(into: [TypeDescription: ScopeGenerator.SeamRoot?]()) { knownSeamRoots, library in
			if seams.foreignSeams[library.key]?.declaringModule.moduleName == library.value {
				knownSeamRoots[library.key] = foreignSeamRoots[library.key]
			}
		}
		// The generator computes for this run, or for the run this generator computes for in turn.
		let run = GenerationLayerObservation.runOfOtherModulesGenerator ?? GenerationLayerObservation.Run(moduleName: seams.currentModule.moduleName)
		return try await GenerationLayerObservation.$runOfOtherModulesGenerator.withValue(run) {
			try await GenerationWork.$observer.withValue(GenerationWork.observerOfAskedModules) {
				try await generator.bodiesOfOwnLibraries(knowing: knownSeamRoots)
			}
		}
	}

	/// `bodiesOfLibraries(ofModule:declaring:seeing:calling:)` in a generator of that module, for its library types alone.
	private func bodiesOfOwnLibraries(knowing knownSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> (holeTypesEmpty: [TypeDescription: HoleTypesFoundEmpty], steps: BodySteps) {
		// The run that asks read or computed the signatures of the library types that these call, but for those of a module that it
		// reached through stored signatures alone.
		let calledTypes = Set(reachableTypeDescriptions.compactMap { typeDescriptionToFulfillingInstantiableMap[$0]?.concreteInstantiable }).filter { seams.foreignSeams[$0] != nil && !generatedSeamTypes.contains($0) }
		let foreignSeamRoots = if calledTypes.allSatisfy({ knownSeamRoots[$0] != nil }) {
			knownSeamRoots.filter { calledTypes.contains($0.key) }
		} else {
			try await computeForeignSeamRoots()
		}
		let settledSeamRoots = knownSeamRoots.filter { generatedSeamTypes.contains($0.key) }
		let (seamRoots, placesLeftNilToSettle) = if settledSeamRoots.count == generatedSeamTypes.count, settledSeamRoots.values.contains(where: { $0?.isSettledLeavingNoPlaceNil == true }) {
			(foreignSeamRoots.merging(settledSeamRoots) { _, settled in settled }, PlacesLeftNilByType())
		} else {
			try await computeSeamRoots(construction: .foreignModule(typesReached: Self.typesReachable(fromRoots: Set(generatedSeamTypes), in: typeDescriptionToFulfillingInstantiableMap)), foreignSeamRoots: foreignSeamRoots, ownAccessProof: ownAccessProof())
		}
		var typeFacts = TypeFactsModuleSet()
		let world = try await seamWorldLeavingRefusedPlacesNil(of: seamRoots, foreignSeamRoots: foreignSeamRoots, unreadTypeComment: nil, leavingNil: placesLeftNilToSettle, typeFacts: &typeFacts).world
		let bodies = try TypeBodies(of: world.declarations, boundByRoots: world.rootBindings, declaredTypeNames: declaredTypeNames, instantiables: typeDescriptionToFulfillingInstantiableMap, mentionedDeclarations: { self.mentionedDeclarations() })
		let holeTypesRefusedWhereFilled = bodies.holeTypesRefusedWhereFilled
		let holeTypesEmpty = generatedSeamTypes.reduce(into: [TypeDescription: HoleTypesFoundEmpty]()) { holeTypesByLibrary, library in
			holeTypesByLibrary[library] = HoleTypesFoundEmpty(inLaterRounds: bodies.holeTypesEmptyInLaterRounds[library] ?? [], refusedWhereFilled: holeTypesRefusedWhereFilled[library] ?? [])
		}
		return (holeTypesEmpty, BodySteps(of: bodies, in: world.declarations))
	}

	/// Whose seams a computation of signatures builds trees for, which decides the guard those trees are built under.
	enum SignatureConstruction: Sendable {
		/// This module's own seams, once the validated world's walks have passed.
		case ownSeams(ValidationPassed)
		/// Another module's seams, which read the declarations alone: exempt, since that module's own run validated
		/// them, and bounded by the passes a component may take. `typesReached` are the types that the module's roots and
		/// library types reach.
		case foreignModule(typesReached: Set<TypeDescription>)
	}

	/// A receive in a seam's tree, as `seamRoot(of:rootScope:generator:)` sees it: the property the tree receives
	/// from outside the seam – the received property, or an alias's fulfilling property – and the type that declares
	/// the receive, whose initializer bounds how widely the property's type is visible.
	struct SeamReceiver {
		let property: Property
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		/// The access a parameter that passes the receive takes, for a receive inside a nested seam the access that
		/// seam's signature gives it; `seamRoot` proves each parameter again over its own computation's declarations.
		var access: AccessLevel
		/// The module of the type that declares the receive, whose declarations prove a type with no entry of its own.
		let moduleName: String?
		/// Whether the receive is a parameter of an extension's `instantiate(…)` method, which has no only-if-available
		/// form.
		let isInstantiateMethodParameter: Bool
		/// Whether the receive reaches this seam only through a nested seam's call that omits it, so no tier of this seam
		/// can pass it on (`SeamSignature.noTierParameters`).
		var isNoTier = false
		/// For a no-tier receive, the level of the nested seam's tier that omits it: the level that seam would have to
		/// take it at.
		var noTierCallTier: AccessLevel?
		/// For a no-tier receive, the nested seam call that omits it.
		var nestedSeamCall: SeamSignature.NestedSeamCall?
		/// The alias's own property when the receive is an alias's fulfilling property, else `nil`. See
		/// `SeamSignature.Receiver.aliasProperty`.
		let aliasProperty: Property?
		/// Whether the receive reaches this seam through a nested seam call that the module building the tree reaches
		/// no tier of and that the check of every construction is certain to report: it then reports the nested seam's
		/// type, whose widening makes a tier of that seam reachable, with its fix-it, so a tier of this seam that omits
		/// the parameter reports no omission for it (`SeamCall.unreachableTierIsReported`). A declaration reached on
		/// several paths is from such a call only when every path reaches it through one.
		var isFromReportedSeamCall: Bool

		init(property: Property, instantiable: Instantiable, declarationLocation: Dependency.DeclarationLocation?, access: AccessLevel, aliasProperty: Property? = nil, isFromReportedSeamCall: Bool = false) {
			self.property = property
			declaringType = instantiable.concreteInstantiable
			self.declarationLocation = declarationLocation
			self.access = access
			moduleName = instantiable.moduleName
			isInstantiateMethodParameter = aliasProperty == nil && instantiable.declarationType.isExtension
			self.aliasProperty = aliasProperty
			self.isFromReportedSeamCall = isFromReportedSeamCall
		}

		/// A receive inside a nested seam, which that seam's signature carries on the parameter passing it.
		init(_ receiver: SeamSignature.Receiver, moduleName: String?, isFromReportedSeamCall: Bool = false) {
			property = receiver.property
			declaringType = receiver.declaringType
			declarationLocation = receiver.declarationLocation
			access = receiver.access
			self.moduleName = moduleName
			isInstantiateMethodParameter = receiver.isInstantiateMethodParameter
			aliasProperty = receiver.aliasProperty
			self.isFromReportedSeamCall = isFromReportedSeamCall
		}

		var asErrorReceiver: DependencyTreeGeneratorError.SeamError.Receiver {
			.init(property: property, declaringType: declaringType, declarationLocation: declarationLocation, aliasProperty: aliasProperty, isInstantiateMethodParameter: isInstantiateMethodParameter)
		}

		/// The receive with `access`, the access the proof gives the parameter that passes it.
		func with(access: AccessLevel) -> SeamReceiver {
			var receiver = self
			receiver.access = access
			return receiver
		}

		var asSignatureReceiver: SeamSignature.Receiver {
			.init(property: property, declaringType: declaringType, declarationLocation: declarationLocation, access: access, aliasProperty: aliasProperty, isInstantiateMethodParameter: isInstantiateMethodParameter)
		}
	}

	/// The enums `seamRoot`'s signature declares itself, rather than carries from a seam it reaches, as a module that
	/// calls the seam is handed them (`SeamSignature.placesHandedToCallers`): a seam that carries them hands on the
	/// places its own call of the seam held, and no other.
	private static func ownScopeEnums(of seamRoot: ScopeGenerator.SeamRoot) -> [SeamSignature.ScopeEnum] {
		seamRoot.signature.placesHandedToCallers(onePlacePerCase: false).scopeEnums.filter { $0.key.seamType == seamRoot.signature.seamType }
	}

	/// The passes a strongly connected component of `seamCount` seams may take to settle before
	/// `signaturesDidNotSettle` is reported. Each pass adds at least one parameter or receiver to the component's
	/// signatures, or strengthens a parameter's form, or ends the computation (see `seamSignatures`), so a
	/// component settles in at most as many passes as it has things to add. A pass takes what a seam asks for all the way round
	/// a loop (`seamsCalledFirst`), so most take three. Eight per seam and eight more is a guard against a shape that argument misses, which is
	/// then reported rather than computed with a stale signature; the argument says no input reaches it, so a test
	/// reaches it by lowering the limit (`seamSignatureComputationLimitOverride`).
	private static func seamSignatureComputationLimit(forComponentOf seamCount: Int) -> Int {
		seamSignatureComputationLimitOverride ?? 8 * (seamCount + 1)
	}

	/// The passes every component may take to settle, in the task that sets it, in place of the bound
	/// `seamSignatureComputationLimit(forComponentOf:)` computes; `nil`, as outside a test, keeps that bound.
	@TaskLocal static var seamSignatureComputationLimitOverride: Int?

	/// The signatures of `seamTypes`, the seams one module declares, computed over `instantiables`, the declarations
	/// that module sees, with the seams of other modules among them built from `fixedSignatures`. The module's seams
	/// can reach one another, and a seam's parameters change what its tree receives, so each is computed from trees
	/// built with the signatures found so far, until none changes. A seam whose
	/// signature equals its own initializer's – no `@Instantiated` or aliased dependency, no pass-through – is `nil`:
	/// it is built with that initializer, and its file holds no code.
	/// - Parameter callerModule: The module whose seams are computed, which decides the tier each tree calls of a seam
	///   another module declares.
	private static func seamSignatures(
		forSeams seamTypes: Set<TypeDescription>,
		construction: SignatureConstruction,
		in instantiables: [TypeDescription: Instantiable],
		plainTypeDeclarations: [PlainTypeDeclaration],
		fixedSignatures: [TypeDescription: ScopeGenerator.SeamRoot],
		leavesNoPlaceNil knownToLeaveNoPlaceNil: Bool = false,
		callerModule: ModuleIdentity,
		seams: SeamResolution,
		checkingModule: EmittingModule?,
		proof makeProof: () -> TypeAccessProof,
		internerSpace: ConstructionInternerSpace,
		builtInlineSeamComment: @escaping @Sendable (Instantiable) -> String? = { _ in nil },
		isolation _: isolated (any Actor)? = #isolation,
	) async throws -> SeamSignatureComputation {
		let seamInstantiables = seamTypes.sorted().compactMap { instantiables[$0] }.filter(\.generatesDependencyTree)
		guard !seamInstantiables.isEmpty else { return SeamSignatureComputation(seamRoots: [:], errors: [], failedSeams: [], placesLeftNil: [], leavesPlaceNil: false, proof: nil) }
		// One proof of every type's access over `instantiables`, which every seam of the computation reads, made only when
		// the computation has a seam.
		let proof = makeProof()
		let ownSeamTypes = Set(seamInstantiables.map(\.concreteInstantiable))
		let declaredTypeNames = namesOfTypesDeclaredAtFileScope(instantiables: Array(instantiables.values), plainTypeDeclarations: plainTypeDeclarations)
		// The declarations of this map are given the interner before any of its scopes is frozen, as the generator's own
		// are: a seam module's view, or the callers', can hold declarations the generator's map does not.
		internerSpace.internDeclarations(of: declarationsInInterningOrder(of: instantiables))
		let selfContainedTypes = Self.selfContainedTypes(in: instantiables)
		func scopeMap(callingSeamsOf seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> [TypeDescription: Scope] {
			var callsMade = SeamCallsMade()
			return Self.createSeamScopeMapping(
				in: instantiables,
				reachableTypeDescriptions: Set(instantiables.keys),
				seamRoots: seamRoots,
				ownSeamTypes: ownSeamTypes,
				callerModule: callerModule,
				seams: seams,
				checkingModule: checkingModule,
				builtInlineSeamComment: builtInlineSeamComment,
				placeWays: nil,
				selfContainedTypes: selfContainedTypes,
				leavesNoPlaceNil: false,
				callsMade: &callsMade,
			)
		}
		// The base of every pass's table: the seam world of every declaration, in which every seam is built and none is
		// called. A record of a type that is no seam depends on the declarations alone, so every pass reads it from here; a
		// pass overlays the records of the seams it calls (`FrozenScopeMap.overlaying`).
		let baseScopeMap = scopeMap(callingSeamsOf: [:])
		// No scope of the base calls a seam, but the trees the passes make call those of other modules, whose declarations this
		// module may not read beneath the seam. So where it sees such a seam, the names are those of the scopes that call each
		// with its signature, which no pass changes; where nothing declares a name, no such scope is made.
		let baseScopes = Set(baseScopeMap.values)
		let calledSeamRoots = baseScopes.reduce(into: [TypeDescription: ScopeGenerator.SeamRoot?]()) { calledSeamRoots, scope in
			if let seamRoot = fixedSignatures[scope.instantiable.concreteInstantiable] {
				calledSeamRoots[scope.instantiable.concreteInstantiable] = seamRoot
			}
		}
		let callsDecideNames = !calledSeamRoots.isEmpty && (
			calledSeamRoots.values.contains { $0?.signature.typesDeclaredEscaping.isEmpty == false }
				|| baseScopes.contains { !$0.instantiable.typesDeclaredEscapingByItsDeclaration.isEmpty }
		)
		let escapingTypeNames = EscapingTypeNames(of: callsDecideNames ? Set(scopeMap(callingSeamsOf: calledSeamRoots).values) : baseScopes)
		let baseFrozenScopeMap = FrozenScopeMap(freezing: baseScopeMap.lazy.map { (key: $0.key, scope: $0.value) }, interningIn: internerSpace, escapingTypeNames: escapingTypeNames)
		func initialSeamRoot(of seam: Instantiable) -> ScopeGenerator.SeamRoot {
			let parameters = Self.ownParameters(of: seam, proof: proof)
			return ScopeGenerator.SeamRoot(
				signature: SeamSignature(seamType: seam.concreteInstantiable, parameters: parameters, tiers: Self.tiers(of: seam, parameters: parameters)),
			)
		}
		// Until a seam's signature is computed, a tree that reaches it calls an initializer taking the seam's own
		// `@Received` and `@Forwarded` properties alone. Each seam type is the concrete type of a production declaration
		// (`seamResolution` rejects a `mockOnly` seam), which `resolveSafeDIFulfilledTypes` keeps under its own concrete
		// type in every map this is given – two production declarations fulfilling one type throw there, and a
		// `mockOnly` declaration merges into the slot or loses it – so no key repeats.
		var seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?] = Dictionary(seamInstantiables.map { ($0.concreteInstantiable, initialSeamRoot(of: $0)) }, uniquingKeysWith: { first, _ in first })
		var errors = [DependencyTreeGeneratorError]()
		var failedSeams = Set<TypeDescription>()
		// A seam's parameters depend on the signatures of the seams its tree reaches, so the seams are settled inner
		// first: each strongly connected component of the seam-reaches-seam graph sees the final signatures of the seams
		// it reaches outside it, and only seams that reach one another are computed again until none changes.
		// Every seam's latest root, the other modules' from `fixedSignatures`, and the enums each seam declares itself,
		// which a seam's builders read from the seam that declares them: a copy another seam carries can be from an
		// earlier pass, and copies of different ages taken from different neighbors would keep a cycle of seams from
		// settling. Brought up to date with each component's own seams once the component settles.
		var knownSeamRoots = fixedSignatures.mapValues { Optional($0) }
		for (seamType, seamRoot) in seamRoots {
			knownSeamRoots[seamType] = seamRoot
		}
		var ownScopeEnumsBySeamType = [TypeDescription: [SeamSignature.ScopeEnum]]()
		for case let (seamType, seamRoot?) in knownSeamRoots {
			ownScopeEnumsBySeamType[seamType] = Self.ownScopeEnums(of: seamRoot)
		}
		// Each seam's position in `seamInstantiables`, so that a component's seams are listed in that order without a
		// scan of every seam per component.
		let seamIndicesBySeamType = Dictionary(grouping: seamInstantiables.indices, by: { seamInstantiables[$0].concreteInstantiable })
		// The types that fill the places of each library type settled so far, found once for all that reach it.
		var fulfillersBySeamType = [TypeDescription: [Instantiable]]()
		func fulfillers(ofPlaces holes: [SeamSignature.Hole], of seamType: TypeDescription) -> [Instantiable] {
			if let fulfillers = fulfillersBySeamType[seamType] {
				return fulfillers
			} else {
				GenerationWork.record(holes.count, by: .findingFulfillersOfPlaces)
				var typesMet = Set<TypeDescription>()
				let fulfillers = holes.compactMap { Self.fulfillingInstantiable(of: $0, in: instantiables) }
					.filter { typesMet.insert($0.concreteInstantiable).inserted }
				fulfillersBySeamType[seamType] = fulfillers
				return fulfillers
			}
		}
		let seamComponents = Self.stronglyConnectedComponents(of: seamInstantiables, in: instantiables, among: ownSeamTypes) { calledType in
			guard let holes = fixedSignatures[calledType]?.signature.holes else { return [] }
			// Each library type that calls this one goes over the types found.
			let fulfillers = fulfillers(ofPlaces: holes, of: calledType)
			GenerationWork.record(fulfillers.count, by: .findingFulfillersOfPlaces)
			return fulfillers.map(\.concreteInstantiable)
		}
		// The components come in reverse topological order: a component after every component it reaches. A component
		// whose trees reach no other component's seam is in level 0, and every other one in the level after the latest
		// level of a component it reaches, so the components of one level reach none of one another and are computed at
		// once, each from what the levels before it settled. Each reads only the seams its own trees reach
		// (`createSeamScopeMapping` reads the signature of a reached seam alone, and `seamRoot(of:)` the enums of the
		// seams the builders reach), so each computes what it would one after another.
		var componentIndexBySeamType = [TypeDescription: Int]()
		for (index, component) in seamComponents.components.enumerated() {
			for seamType in component {
				componentIndexBySeamType[seamType] = index
			}
		}
		var plans = [SeamComponentPlan]()
		var levelOfComponent = [Int]()
		for (index, component) in seamComponents.components.enumerated() {
			let reachableTypeDescriptions = Self.typesReachable(fromRoots: component, in: instantiables)
			GenerationWork.record(reachableTypeDescriptions.count, by: .listingTypesBeneathLibraryTypes)
			var level = 0
			var reachedSeamTypes = [TypeDescription]()
			for typeDescription in reachableTypeDescriptions.sorted() {
				guard let concreteType = instantiables[typeDescription]?.concreteInstantiable, knownSeamRoots[concreteType] != nil else { continue }
				reachedSeamTypes.append(concreteType)
				if let reachedComponent = componentIndexBySeamType[concreteType], reachedComponent != index {
					level = max(level, levelOfComponent[reachedComponent] + 1)
				}
			}
			levelOfComponent.append(level)
			let seamIndices = component.flatMap { seamIndicesBySeamType[$0] ?? [] }.sorted()
			plans.append(SeamComponentPlan(
				index: index,
				component: component,
				seams: seamIndices.map { seamInstantiables[$0] },
				seamsCalledFirst: Self.calledFirst(seamIndices.map { seamInstantiables[$0] }, calling: { seamType in
					(seamComponents.reachedSeamsBySeam[seamType] ?? []).filter(component.contains)
				}),
				reachableTypeDescriptions: reachableTypeDescriptions,
				reachedSeamTypes: reachedSeamTypes,
			))
		}
		// The library types that these reach. What the module sees besides is read only where a place would stay `nil`, by the
		// caller of this function (`knownToLeaveNoPlaceNil`).
		let calledFixedSignatures: [ScopeGenerator.SeamRoot?] = Set(plans.flatMap(\.reachedSeamTypes)).map { fixedSignatures[$0] }
		let leavesNoPlaceNil = knownToLeaveNoPlaceNil || Self.leavesNoPlaceNil(calling: calledFixedSignatures)
		let context = SeamComponentContext(
			construction: construction,
			leavesNoPlaceNil: leavesNoPlaceNil,
			instantiables: instantiables,
			selfContainedTypes: selfContainedTypes,
			ownSeamTypes: ownSeamTypes,
			callerModule: callerModule,
			seams: seams,
			checkingModule: checkingModule,
			builtInlineSeamComment: builtInlineSeamComment,
			proof: proof,
			declaredTypeNames: declaredTypeNames,
			seamsReachingThemselves: seamComponents.seamsReachingThemselves,
			// Only the records of the types the components' own trees build: a module's other types no pass reads, and those
			// beneath another module's seam no pass reads either, since the seam is a leaf of its caller's tree. A record of
			// the module's own seam, or of a seam call, is one no pass reads either: each pass freezes its seams' roots and the
			// calls they reach anew (`FrozenScopeMap.freezing(seamRoots:)` and `overlaying`).
			recordFacts: TypeFactsRecordFacts.ByRecord.Frozen(
				ofRecordsOf: baseFrozenScopeMap.table,
				forKeys: Self.typesBuilt(beneath: ownSeamTypes, calling: fixedSignatures.mapValues(\.self), in: instantiables),
			) { record in
				record.seamCall == nil && !ownSeamTypes.contains(record.instantiable.concreteInstantiable)
			},
		)
		// safedi-source-rule: allow outsideRead — the processor count decides only how many tasks run a level at once; what they produce depends on no completion order.
		let processorCount = SeamSignatureObservation.processorCount ?? ProcessInfo.processInfo.activeProcessorCount
		// Made only when a level runs on more than one task: each task freezes its passes in an ID space of its own.
		var base: FrozenScopeMap.Base?
		var settledComponents = [Int: SettledSeamComponent]()
		// The places that the levels before left `nil` to settle, by the type called: a component that would fill one too reads
		// the final signatures alone, which don't tell that the place is `nil`.
		var placesLeftNil = [TypeDescription: [PlaceOfCallLeftNil]]()
		// Every level holds a component: one is in a level after the first only for a component it reaches in the level
		// before. A component's computation throws only an error no pass reports, which no input is known to reach (every
		// error a pass meets is a `SourceLocatedError`, which the pass reports); the level's earliest such component in
		// component order decides it, as computing the level's components one after another would.
		for level in 0..<((levelOfComponent.max() ?? -1) + 1) {
			let inputs = plans.filter { levelOfComponent[$0.index] == level }.map { plan in
				var reachedSeamRoots = [TypeDescription: ScopeGenerator.SeamRoot?]()
				var reachedScopeEnums = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]()
				for seamType in plan.reachedSeamTypes {
					reachedSeamRoots[seamType] = knownSeamRoots[seamType]
					for scopeEnum in ownScopeEnumsBySeamType[seamType] ?? [] {
						reachedScopeEnums[scopeEnum.key] = scopeEnum
					}
				}
				let passesOnWhatAnotherFills = plan.reachedSeamTypes.contains { seamType in
					// A library type of the component itself has only its first root yet, which lists no place.
					guard componentIndexBySeamType[seamType] != plan.index, let holes = (knownSeamRoots[seamType] ?? nil)?.signature.holes else { return false }
					let fulfillers = fulfillers(ofPlaces: holes, of: seamType)
					// Each library type that calls this one goes over the types found.
					GenerationWork.record(fulfillers.count, by: .findingFulfillersOfPlaces)
					return fulfillers.contains { plan.reachableTypeDescriptions.isDisjoint(with: $0.instantiableTypes) }
				}
				// The component can spell what fills a place as any type it fulfills. Looked for by its own name alone, a place was
				// missing here and came back from whichever other component the same task settled with it (`settle(together:)`), so
				// what the initializer asks for followed the number of tasks.
				let placesReachedLeftNil = placesLeftNil.isEmpty ? [] : plan.reachedSeamTypes.flatMap { placesLeftNil[$0] ?? [] }.filter { place in
					instantiables[place.fulfillingType].map { !plan.reachableTypeDescriptions.isDisjoint(with: $0.instantiableTypes) } == true
				}
				return SeamComponentInput(plan: plan, knownSeamRoots: reachedSeamRoots, ownScopeEnums: reachedScopeEnums, passesOnWhatAnotherFills: passesOnWhatAnotherFills, placesLeftNil: placesReachedLeftNil)
			}
			// Every level runs on as many tasks as it has components, up to the processors, whatever types they share, where the
			// components have enough to go through for each task (`stepsPerTask`): they read the shared scopes and records and
			// write nothing of one another's. Measured on Linux with four processors against settling in turn the levels whose
			// components reach mostly the same types: 50 seams over one tree of 400 types took 0.75 s of wall time against
			// 1.98 s, ten layers of four seams each reaching the layers beneath it (N5i-10) 0.44 s against 0.68 s at 1.22 times
			// the CPU, at the same peak memory.
			let stepCount = inputs.reduce(0) { $0 + $1.stepCount }
			let taskCount = min(SeamSignatureObservation.width ?? min(processorCount, max(1, stepCount / Self.stepsPerTask)), inputs.count)
			SeamSignatureObservation.observesLevels?(SeamSignatureLevel(componentCount: inputs.count, taskCount: taskCount))
			let settledInputs: [SettledSeamComponent]
			if taskCount <= 1 {
				settledInputs = try Self.settle(inputs, context: context, baseFrozenScopeMap: baseFrozenScopeMap)
			} else {
				let levelBase = base ?? baseFrozenScopeMap.base
				base = levelBase
				// Contiguous runs of the level's components, one per task, so that each task makes its map once.
				let runs = (0..<taskCount).map { run in
					Array(inputs[(inputs.count * run / taskCount)..<(inputs.count * (run + 1) / taskCount)])
				}
				settledInputs = try await BoundedConcurrency.map(runs, width: taskCount) { run, _ in
					let taskBaseFrozenScopeMap = FrozenScopeMap(base: levelBase)
					return try SettledSeamComponentRun(components: Self.settle(run, context: context, baseFrozenScopeMap: taskBaseFrozenScopeMap))
				}.flatMap(\.components)
			}
			for (input, settled) in zip(inputs, settledInputs) {
				settledComponents[input.plan.index] = settled
				for place in settled.placesLeftNil {
					placesLeftNil[place.calledType, default: []].append(place)
				}
				for (seamType, seamRoot) in settled.seamRoots {
					seamRoots[seamType] = seamRoot
					knownSeamRoots[seamType] = .some(seamRoot)
					ownScopeEnumsBySeamType[seamType] = seamRoot.map(Self.ownScopeEnums(of:)) ?? []
				}
			}
		}
		for (_, settled) in settledComponents.sorted(by: { $0.key < $1.key }) {
			errors += settled.errors
			failedSeams.formUnion(settled.failedSeams)
		}
		// Every enum of a cycle is generated by one module, whose seams are the ones settled here.
		let seamTypesInOrder = seamRoots.keys.sorted()
		let markedSeamRoots = Self.markingIndirectCases(in: seamTypesInOrder.map { seamRoots[$0] ?? nil })
		for (seamType, seamRoot) in zip(seamTypesInOrder, markedSeamRoots) {
			seamRoots[seamType] = seamRoot
		}
		let hasRequiredPlaceBeneathFulfillersLevel = leavesNoPlaceNil
			|| markedSeamRoots.contains { $0?.signature.hasRequiredPlaceBeneathFulfillersLevel == true }
			|| LoopsRefusedBefore.areHeld(byTreesOf: seamInstantiables, in: instantiables, calling: fixedSignatures.mapValues(\.self).merging(seamRoots) { _, own in own })
		if hasRequiredPlaceBeneathFulfillersLevel, !leavesNoPlaceNil, (markedSeamRoots + calledFixedSignatures).contains(where: { $0?.signature.hasPlaceThatCanStayNil == true }) {
			// Only a settled signature tells that a library type passes up a required place beneath a fulfiller’s own level. The
			// others may have been settled with places left `nil`, so all are settled once more without: twice at most, and only in
			// a module that has such a place and none of whose dependencies does.
			return try await seamSignatures(
				forSeams: seamTypes,
				construction: construction,
				in: instantiables,
				plainTypeDeclarations: plainTypeDeclarations,
				fixedSignatures: fixedSignatures,
				leavesNoPlaceNil: true,
				callerModule: callerModule,
				seams: seams,
				checkingModule: checkingModule,
				proof: { proof },
				internerSpace: internerSpace,
				builtInlineSeamComment: builtInlineSeamComment,
			)
		}
		if hasRequiredPlaceBeneathFulfillersLevel {
			for case let (seamType, seamRoot?) in seamRoots {
				var signature = seamRoot.signature
				signature.isOfModuleWithRequiredPlaceBeneathFulfillersLevel = true
				seamRoots[seamType] = seamRoot.with(signature: signature)
			}
		}
		return SeamSignatureComputation(seamRoots: seamRoots, errors: errors, failedSeams: failedSeams, placesLeftNil: placesLeftNil.keys.sorted().flatMap { placesLeftNil[$0] ?? [] }, leavesPlaceNil: !hasRequiredPlaceBeneathFulfillersLevel && settledComponents.values.contains(where: \.leavesPlaceNil), proof: proof)
	}

	/// One strongly connected component of a module's seams, as `seamSignatures` plans its computation.
	private struct SeamComponentPlan: Sendable {
		/// The component's position in reverse topological order, which orders its errors among the others'.
		let index: Int
		let component: Set<TypeDescription>
		/// The component's seams, in the order of the computation's seams.
		let seams: [Instantiable]
		/// The component's seams, each after those that its tree calls, but for the calls that close a loop.
		let seamsCalledFirst: [Instantiable]
		let reachableTypeDescriptions: Set<TypeDescription>
		/// The seams, of this module or another, that the component's trees reach, its own included, in type order.
		let reachedSeamTypes: [TypeDescription]
	}

	/// What a component is computed from: its plan, and the roots and enums of the seams it reaches as the levels before
	/// it left them.
	private struct SeamComponentInput: Sendable {
		let plan: SeamComponentPlan
		let knownSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]
		let ownScopeEnums: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
		/// Whether the component calls a library type with a place whose fulfilling type its own trees don't reach, so that it
		/// passes the place on. Beside a component that reaches the type it would fill it, so it settles alone.
		let passesOnWhatAnotherFills: Bool
		/// The places that the levels before left `nil` to settle and that the component would fill.
		let placesLeftNil: [PlaceOfCallLeftNil]
		/// What the component's passes go through: the types its trees reach, and the places of the library types they call. No
		/// step takes less than one of either, and a component that reaches a hundred types counts as much as fifty that
		/// reach two each.
		var stepCount: Int {
			knownSeamRoots.values.reduce(plan.reachableTypeDescriptions.count) { $0 + ($1?.signature.holes.count ?? 0) }
		}
	}

	/// What every component of one computation reads alike.
	private struct SeamComponentContext: Sendable {
		let construction: SignatureConstruction
		/// Whether no place stays `nil` where filling it is an error (`SeamCall.leavesNoPlaceNil`).
		let leavesNoPlaceNil: Bool
		let instantiables: [TypeDescription: Instantiable]
		/// The types whose trees no pass reads (`selfContainedTypes(in:)`).
		let selfContainedTypes: Set<TypeDescription>
		let ownSeamTypes: Set<TypeDescription>
		let callerModule: ModuleIdentity
		let seams: SeamResolution
		let checkingModule: EmittingModule?
		let builtInlineSeamComment: @Sendable (Instantiable) -> String?
		let proof: TypeAccessProof
		let declaredTypeNames: DeclaredTypeNames
		let seamsReachingThemselves: Set<TypeDescription>
		/// The facts of every record of the base map, which every table of every pass shares (`FrozenScopeMap.overlaying`):
		/// made once per run, before the components fan out, so that a pass makes only those of the records it freezes
		/// anew, its seams' roots and the seam calls they reach, where a store per pass made every record's again.
		let recordFacts: TypeFactsRecordFacts.ByRecord.Frozen
	}

	/// What settling one component found: the latest root of each of its seams, in the component's order, and the errors of
	/// its last pass, with the seams they belong to.
	private struct SettledSeamComponent: Sendable {
		let seamRoots: [(TypeDescription, ScopeGenerator.SeamRoot?)]
		let errors: [DependencyTreeGeneratorError]
		let failedSeams: Set<TypeDescription>
		/// The places of a loop that stay `nil` though what the loop settled to doesn't tell so (`settleLoop`).
		let placesLeftNil: [PlaceOfCallLeftNil]
		/// The places beside those that the last pass found to stay `nil`, each once.
		let placesFoundNil: [PlaceOfCallLeftNil]
		/// Whether a call of the seams’ trees gives a place `nil` that a type fulfills.
		let leavesPlaceNil: Bool
		/// Whether the last pass changed a seam's signature.
		let changedInitializers: Bool
	}

	/// What one task of a level settled, in its components' order.
	private struct SettledSeamComponentRun: Sendable {
		let components: [SettledSeamComponent]
	}

	/// How many components a task settles together: enough that what a step's code costs to load is shared, and few enough
	/// that what the steps hold for a group at once stays small beside the module's declarations.
	private static let settledTogether = 64

	/// How many of the steps its components take (`SeamComponentInput.stepCount`) are worth a further task for a level. Each
	/// task numbers the names, types and properties it meets in tables of its own, whatever another task numbered, so tasks
	/// with a few small library types each worked mostly on their tables: ten tasks took 10% more steps than one for 16
	/// library types that reach eight types each.
	private static let stepsPerTask = 64

	/// `inputs`, one task's components of a level, in groups that settle together (`settle(_:context:baseFrozenScopeMap:)`),
	/// in the order given. A component whose seams call one another is a group of its own (`settleLoop`).
	private static func groups(of inputs: [SeamComponentInput], context: SeamComponentContext) -> [[SeamComponentInput]] {
		var groups = [[SeamComponentInput]]()
		var group = [SeamComponentInput]()
		for input in inputs {
			if input.passesOnWhatAnotherFills || isLoop(input, context: context) {
				groups.append([input])
			} else {
				group.append(input)
				if group.count == settledTogether {
					groups.append(group)
					group = []
				}
			}
		}
		if !group.isEmpty {
			groups.append(group)
		}
		return groups
	}

	/// Whether the component's seams call one another, or its one seam calls itself.
	private static func isLoop(_ input: SeamComponentInput, context: SeamComponentContext) -> Bool {
		input.plan.seams.count > 1 || context.seamsReachingThemselves.contains(input.plan.seams[0].concreteInstantiable)
	}

	/// Settles `inputs`, components of one level of `seamSignatures`, from the roots and enums of the seams each reaches.
	private static func settle(_ inputs: [SeamComponentInput], context: SeamComponentContext, baseFrozenScopeMap: FrozenScopeMap) throws -> [SettledSeamComponent] {
		try groups(of: inputs, context: context).flatMap { group in
			if isLoop(group[0], context: context) {
				[try settleLoop(group[0], context: context, baseFrozenScopeMap: baseFrozenScopeMap)]
			} else {
				try settle(together: group, context: context, baseFrozenScopeMap: baseFrozenScopeMap)
			}
		}
	}

	/// Settles a component of seams that call one another.
	///
	/// A place stays `nil` where its fill is an error, and then nothing asks for what the fill reads. But what a fill reads can
	/// be what makes another fill of the loop an error, and what it asked for can go on asking for itself round the loop. So
	/// the component is never settled while places come and go. It is settled as if every fill were made, which finds each
	/// place whose fill can be an error, and then with those places `nil` from the first pass on, which finds the fills that are
	/// errors whatever the others ask for. `FillsRefusedInTurn` works out what follows from these for the rest, and settling
	/// checks it. Where it isn’t right, the first step is repeated with the places `nil` that are errors in any case and finds
	/// fewer, until both agree. A place that is still in doubt then stays `nil`, as SafeDI 2.4.6 left it: its fill is an error only
	/// while another one in doubt is made. Each step only adds parameters, so what it finds depends on no order.
	///
	/// A seam with an error keeps the signature it had, so where the seams are read one at a time, which of them have an error
	/// depends on which was read first. A loop with an error is therefore settled again, each pass reading its seams from what
	/// the pass before found, but only those that read something which changed in it.
	private static func settleLoop(_ input: SeamComponentInput, context: SeamComponentContext, baseFrozenScopeMap: FrozenScopeMap) throws -> SettledSeamComponent {
		let settled = try settleLoop(input, readingSeamsTogether: false, context: context, baseFrozenScopeMap: baseFrozenScopeMap)
		return if settled.errors.isEmpty {
			settled
		} else {
			try settleLoop(input, readingSeamsTogether: true, context: context, baseFrozenScopeMap: baseFrozenScopeMap)
		}
	}

	private static func settleLoop(_ input: SeamComponentInput, readingSeamsTogether: Bool, context: SeamComponentContext, baseFrozenScopeMap: FrozenScopeMap) throws -> SettledSeamComponent {
		func settle(makingRefusedFills: Bool, startingFrom settledBefore: SettledSeamComponent? = nil, leavingNil placesLeftNil: [PlaceOfCallLeftNil] = []) throws -> SettledSeamComponent {
			try Self.settle(together: [input], isLoop: true, readsSeamsOneByOne: !readingSeamsTogether && settledBefore == nil, makingRefusedFills: makingRefusedFills, startingFrom: settledBefore, leavingNil: placesLeftNil, context: context, baseFrozenScopeMap: baseFrozenScopeMap)[0]
		}
		let settledWithEveryFill = try settle(makingRefusedFills: true)
		func placesInDoubt(leavingNil refusedPlaces: [PlaceOfCallLeftNil]) throws -> [PlaceOfCallLeftNil] {
			guard !refusedPlaces.isEmpty else { return settledWithEveryFill.placesFoundNil }
			return refusedPlaces + (try settle(makingRefusedFills: true, leavingNil: refusedPlaces)).placesFoundNil
		}
		var places = settledWithEveryFill.placesFoundNil
		guard !places.isEmpty else { return settledWithEveryFill }
		var settled = try settle(makingRefusedFills: false, leavingNil: places)
		var confirmed = try settle(makingRefusedFills: false, startingFrom: settled)
		if confirmed.changedInitializers {
			let placesLeft = FillsRefusedInTurn(
				placesInDoubt: places,
				refusedPlaces: confirmed.placesFoundNil,
				seamRoots: input.knownSeamRoots.merging(settledWithEveryFill.seamRoots) { _, settled in settled },
				loopTypes: input.plan.seams,
				instantiables: context.instantiables,
				fulfillingType: { Self.fulfillingInstantiable(of: $0, in: context.instantiables)?.concreteInstantiable },
			).placesThatStayNil
			if placesLeft.count < places.count {
				let settledInTurn = try settle(makingRefusedFills: false, leavingNil: placesLeft)
				let confirmedInTurn = try settle(makingRefusedFills: false, startingFrom: settledInTurn)
				guard confirmedInTurn.changedInitializers else { return confirmedInTurn }
				guard try !Self.arePlacesTheSame(placesInDoubt(leavingNil: confirmedInTurn.placesFoundNil), placesLeft) else { return settledInTurn }
			}
		}
		while confirmed.changedInitializers {
			let placesFound = try placesInDoubt(leavingNil: confirmed.placesFoundNil)
			guard placesFound.count < places.count else { return settled }
			places = placesFound
			settled = try settle(makingRefusedFills: false, leavingNil: places)
			confirmed = try settle(makingRefusedFills: false, startingFrom: settled)
		}
		return confirmed
	}

	private static func arePlacesTheSame(_ first: [PlaceOfCallLeftNil], _ second: [PlaceOfCallLeftNil]) -> Bool {
		func fillCaseKeysByCalledType(_ places: [PlaceOfCallLeftNil]) -> [TypeDescription: Set<String>] {
			Dictionary(grouping: places, by: \.calledType).mapValues { Set($0.map(\.fillCaseKey)) }
		}
		return fillCaseKeysByCalledType(first) == fillCaseKeysByCalledType(second)
	}

	/// A component as the passes of its group settle it.
	private struct SettlingComponent {
		let plan: SeamComponentPlan
		/// The latest root of each of the component's seams.
		var seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]
		/// Whether a pass that would confirm the component's first may be skipped.
		let maySkipConfirmingPass: Bool
		var errorsOfLastPass = [DependencyTreeGeneratorError]()
		var failedSeamsOfLastPass = Set<TypeDescription>()
		var isSettled = false
		var skippedPass: SkippedPass?
		/// Whether the pass that runs changed a signature, and whether it makes the pass after it needless.
		var changed = false
		var skipsConfirmingPass = false
	}

	/// What a library type of a loop was read from when it was read last, and what that reading found beside its signature.
	private struct LibraryTypeReading {
		/// The library types that its tree calls, and those whose enums they hand on.
		let librariesRead: Set<TypeDescription>
		/// How often what callers copy from a signature had changed before it.
		let changesBefore: Int
		let error: DependencyTreeGeneratorError?
		let placesLeftNil: [PlaceOfCallLeftNil]

		/// Whether nothing that it read has changed since, so that another reading would find the same.
		func isCurrent(after changes: [TypeDescription: Int]) -> Bool {
			librariesRead.allSatisfy { changes[$0, default: 0] <= changesBefore }
		}
	}

	/// Whether a caller copies the same from both signatures of a library type, `nil` where its own initializer is enough.
	private static func isCopiedAlike(_ signature: SeamSignature?, _ other: SeamSignature?) -> Bool {
		if let signature, let other {
			signature.isCopiedAlike(other)
		} else {
			signature == nil && other == nil
		}
	}

	/// The library types that a tree which builds `types` calls, with those whose enums they hand on.
	private static func librariesRead(byBuilding types: Set<TypeDescription>, calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], in instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		types.reduce(into: []) { librariesRead, type in
			guard let instantiable = instantiables[type], instantiable.generatesDependencyTree else { return }
			librariesRead.insert(instantiable.concreteInstantiable)
			for scopeEnum in (seamRoots[instantiable.concreteInstantiable] ?? nil)?.signature.scopeEnums ?? [] {
				librariesRead.insert(scopeEnum.key.seamType)
			}
		}
	}

	/// Settles `inputs`, components of one level, none of which reaches another, each step of a pass for all of them before
	/// the next step: the code of one step at a time is then in a processor's cache, where a component taken through every
	/// step loads all of it again for each.
	///
	/// - Parameters:
	///   - isLoop: Whether `inputs` is one component whose seams call one another (`settleLoop`).
	///   - readsSeamsOneByOne: Whether a pass reads each seam of that component after those it calls, from what it found of them, and
	///     not from what the pass before found.
	///   - makingRefusedFills: Whether what a fill reads that is an error is asked for too, though its place stays `nil`.
	///   - settledBefore: What was settled before, from which every seam is read once more.
	///   - placesLeftNil: The places that stay `nil` whether or not their fills are errors.
	private static func settle(together inputs: [SeamComponentInput], isLoop: Bool = false, readsSeamsOneByOne: Bool = false, makingRefusedFills: Bool = false, startingFrom settledBefore: SettledSeamComponent? = nil, leavingNil placesLeftNil: [PlaceOfCallLeftNil] = [], context: SeamComponentContext, baseFrozenScopeMap: FrozenScopeMap) throws -> [SettledSeamComponent] {
		var knownSeamRoots = [TypeDescription: ScopeGenerator.SeamRoot?]()
		var ownScopeEnums = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]()
		for input in inputs {
			// Two components that reach one seam were given the same root of it, which the levels before settled.
			knownSeamRoots.merge(input.knownSeamRoots) { first, _ in first }
			ownScopeEnums.merge(input.ownScopeEnums) { first, _ in first }
		}
		for (seamType, seamRoot) in settledBefore?.seamRoots ?? [] {
			knownSeamRoots[seamType] = .some(seamRoot)
			for scopeEnum in seamRoot.map(Self.ownScopeEnums(of:)) ?? [] {
				ownScopeEnums[scopeEnum.key] = scopeEnum
			}
		}
		// A component settles in a fixed point in which every input to `seamRoot` only grows, since the places that stay
		// `nil` are the same in every pass (`settleLoop`): a tree built with more parameters in scope receives no less from
		// outside it, each label's form only strengthens (`X?` received only if available, then a required `X?`, `X`, a
		// wrapper), a parameter that stops being received only if available never is again, and the receivers of each
		// parameter only accumulate. Nothing else a pass finds feeds the next: an alias bound from a parameter that may be
		// `nil` is bound from that parameter alone, as an optional value passed to its declaring type, and every other read
		// of it is rejected before emission, so it adds no parameter. The computation ends when a pass changes no
		// signature's content – never the receivers' order, which a tree carrying the receivers of a seam that carries its
		// own meets differently on every pass – or at the limit, which reports the component. The argument needs each seam
		// to be read from one state of the component's other seams: an enum a seam's builders reach is read from the seam
		// that declares it (`ownScopeEnums`), since copies of different ages, each carried by a different neighbor, would
		// differ on every pass around a cycle of four seams. For the same reason a place a seam passes up is labeled by the
		// seam that declares it, with that seam's own builder label for the place's hole type and family (`holes(of:…)`),
		// which follows only from that seam's hole types and parameters, both of which only grow: a label is a function of
		// the places a pass settles, and never an input to another seam's label. A label a passing seam named apart from its
		// own holes would carry each seam's names into the next around a ring, and change on every pass. The rest of a
		// passed-up place – its fields, the values its case carries, its uncarried declarations – is still copied from the
		// seam that presents it first, which inside a ring can be a neighbor's copy from the pass before: a ring in which a
		// value reaches a place only after the first pass can alternate between two copies until the limit, or settle on a
		// stale one, as every release has. Reading the whole place from the seam that declares it, as its label is, is the
		// follow-up that closes this.
		var components = inputs.map { input in
			SettlingComponent(
				plan: input.plan,
				seamRoots: Dictionary(input.plan.seams.map { ($0.concreteInstantiable, input.knownSeamRoots[$0.concreteInstantiable] ?? nil) }, uniquingKeysWith: { first, _ in first }).merging(settledBefore?.seamRoots.map { ($0.0, $0.1) } ?? []) { _, settled in settled },
				// A component of one seam that does not reach itself settles after its first pass: the pass that would
				// confirm it reads nothing the first pass changed. In a test, the confirming pass runs anyway and must find
				// the same signature (`SeamSignatureObservation.confirmsSkippedPasses`).
				maySkipConfirmingPass: !isLoop,
			)
		}
		// The record facts of every seam the pass reads from its facts: those of the
		// base map's records read from the run's (`SeamComponentContext.recordFacts`), and those of the records the pass
		// freezes anew (`FrozenScopeMap.freezing(seamRoots:)` and `overlaying`) made in one store per pass, emptied at each
		// pass, since no other pass holds them. Seams of one pass that reach one record make its facts once.
		var passRecordFacts = TypeFactsRecordFacts.ByRecord(reading: context.recordFacts)
		// A reading of one library type calls all the others, of which only those read since have a new signature.
		var callsMade = SeamCallsMade()
		var pass = 0
		let reasonsLeftNil = Self.reasonsLeftNil(ofPlaces: inputs.flatMap(\.placesLeftNil) + placesLeftNil)
		// The places that the last pass left `nil` beside those, each once.
		var placesLeftNilByLastPass = [PlaceOfCallLeftNil]()
		// What a pass finds to stay `nil` stays so in the passes after it, since the places only grow.
		var leavesPlaceNil = !reasonsLeftNil.isEmpty
		// What each library type of a loop was last read from.
		var lastReadings = [TypeDescription: LibraryTypeReading]()
		// The change at which anything that callers copy from each library type’s signature changed last, in the order of all
		// changes.
		var changes = [TypeDescription: Int]()
		var changeCount = 0
		// Each library type of a loop is read alone, and again only once something that it read has changed.
		let readsEachSeamAlone = isLoop && settledBefore == nil
		// What the trees of such a component can build.
		let typesOfComponent = readsEachSeamAlone ? Set(components[0].plan.reachableTypeDescriptions.compactMap { productionInstantiable(fulfilling: $0, in: context.instantiables)?.concreteInstantiable }) : []
		while true {
			for index in components.indices where !components[index].isSettled && pass == Self.seamSignatureComputationLimit(forComponentOf: components[index].plan.component.count) {
				// A component holds at least one seam, so the first by location exists.
				if let firstSeam = components[index].plan.seams.min(by: { left, right in
					Dependency.DeclarationLocation.precedesInSourceOrder(left.declarationLocation, right.declarationLocation)
				}) {
					components[index].errorsOfLastPass = [.seam(.init(seam: firstSeam, kind: .signaturesDidNotSettle(seams: components[index].plan.component.sorted())))]
				}
				components[index].failedSeamsOfLastPass = components[index].plan.component
				components[index].isSettled = true
			}
			let componentsOfPass = components.indices.filter { !components[$0].isSettled }
			guard !componentsOfPass.isEmpty else { break }
			var passErrors = [Int: [TypeDescription: DependencyTreeGeneratorError]]()
			for index in componentsOfPass {
				components[index].changed = false
				components[index].skipsConfirmingPass = false
			}
			// Seams that call one another are read one at a time, each after those it calls, so that a pass takes what a seam asks
			// for all the way round their loop, not one call further. Each such component settles alone (`groups(of:context:)`). The
			// pass after `settledBefore` reads all of them from what was settled, as every pass of a loop with an error reads them
			// from what the pass before found, so that the answer depends on no order.
			let seamsReadTogether: [[(component: Int, seam: Instantiable)]] = if readsEachSeamAlone {
				(readsSeamsOneByOne ? components[0].plan.seamsCalledFirst : components[0].plan.seams).map { [(0, $0)] }
			} else {
				[componentsOfPass.flatMap { index in components[index].plan.seams.map { (component: index, seam: $0) } }]
			}
			placesLeftNilByLastPass = []
			var positionsInLastPass = [TypeDescription: [String: Int]]()
			func addPlacesLeftNil(_ places: [PlaceOfCallLeftNil]) {
				for place in places where reasonsLeftNil[place.calledType]?[place.fillCaseKey] == nil {
					if let position = positionsInLastPass[place.calledType]?[place.fillCaseKey] {
						// One fill serves every call’s place of a case, and reads each label that one of them doesn’t hand it.
						let labelsOfOtherCalls = placesLeftNilByLastPass[position].labelsNotHanded
						placesLeftNilByLastPass[position].labelsNotHanded = place.labelsNotHanded.flatMap { labelsOfOtherCalls?.union($0) }
					} else {
						positionsInLastPass[place.calledType, default: [:]][place.fillCaseKey] = placesLeftNilByLastPass.count
						placesLeftNilByLastPass.append(place)
					}
				}
			}
			// What was read and isn’t handed to the seams read next yet, with the types of which callers copy something else.
			var seamsFound = [(component: Int, seam: Instantiable)]()
			var changedTypes = [TypeDescription]()
			func handOnWhatWasFound() {
				for seamType in changedTypes {
					changeCount += 1
					changes[seamType] = changeCount
				}
				for (index, seam) in seamsFound {
					let seamType = seam.concreteInstantiable
					if case let previousSeamRoot?? = knownSeamRoots[seamType] {
						for scopeEnum in Self.ownScopeEnums(of: previousSeamRoot) {
							ownScopeEnums[scopeEnum.key] = nil
						}
					}
					let seamRoot = components[index].seamRoots[seamType] ?? nil
					knownSeamRoots[seamType] = .some(seamRoot)
					callsMade.forget(seamType)
					if let seamRoot {
						for scopeEnum in Self.ownScopeEnums(of: seamRoot) {
							ownScopeEnums[scopeEnum.key] = scopeEnum
						}
					}
				}
				changedTypes = []
				seamsFound = []
			}
			for seamsRead in seamsReadTogether {
				if readsEachSeamAlone, let lastReading = lastReadings[seamsRead[0].seam.concreteInstantiable], lastReading.isCurrent(after: changes) {
					// It would be found again as it was, with the same error.
					if let error = lastReading.error {
						passErrors[0, default: [:]][seamsRead[0].seam.concreteInstantiable] = error
					}
					addPlacesLeftNil(lastReading.placesLeftNil)
					continue
				}
				let typesBuilt = readsEachSeamAlone ? Self.typesBuilt(beneath: seamsRead[0].seam, calling: knownSeamRoots, among: typesOfComponent, leavingOutTreesOf: context.selfContainedTypes, in: context.instantiables) : []
				let changesBefore = changeCount
				let typesRead = readsEachSeamAlone
					? typesBuilt.union([seamsRead[0].seam.concreteInstantiable])
					: componentsOfPass.dropFirst().reduce(into: components[componentsOfPass[0]].plan.reachableTypeDescriptions) { $0.formUnion(components[$1].plan.reachableTypeDescriptions) }
				if isLoop {
					GenerationWork.record(typesRead.count, by: .readingTypesOfLoopsOfLibraryTypes)
				}
				let (readings, placesLeftNilByPass, leavesPlacesThatLeadToRequiredOnesNil) = Self.seamReadings(
					of: seamsRead,
					reaching: typesRead,
					knownSeamRoots: knownSeamRoots,
					ownScopeEnums: ownScopeEnums,
					leavingNil: reasonsLeftNil,
					makingRefusedFills: makingRefusedFills,
					context: context,
					baseFrozenScopeMap: baseFrozenScopeMap,
					recordFacts: &passRecordFacts,
					callsMade: &callsMade,
				)
				for reading in readings {
					let index = reading.component
					let seamType = reading.seam.concreteInstantiable
					do {
						let seamRoot = try reading.result()
						// A seam found to equal its own initializer is computed again from that initializer's parameters:
						// a change to the trees of the module's other seams can make it a seam after all.
						let previousSignature = (components[index].seamRoots[seamType] ?? nil)?.signature
						if !Self.isCopiedAlike(seamRoot?.signature, previousSignature) {
							// Its callers are read again: what they copied may be a declaration that another one replaced behind the
							// same label. Whether the component goes on hangs on what it solves for alone.
							changedTypes.append(seamType)
							if seamRoot?.signature.settledContent != previousSignature?.settledContent {
								components[index].changed = true
							}
						}
						// The facts read nothing of the seam's own root, and the seams it calls settled before it, so a second
						// pass finds the same signature. No tree is kept for emission, which builds the seam's tree from its
						// final signature.
						if components[index].maySkipConfirmingPass, pass == 0 {
							components[index].skipsConfirmingPass = true
						}
						components[index].seamRoots[seamType] = seamRoot
					} catch let error as DependencyTreeGeneratorError {
						// A seam with an error keeps the signature it had, so the others' errors are found too.
						passErrors[index, default: [:]][seamType] = error
					} catch let error as ErasedInstantiatorForwardedPropertiesMismatchError {
						// A seam whose facts do not read its signature has an erased instantiator whose generic argument mismatches its type.
						passErrors[index, default: [:]][seamType] = .sourceLocated(error)
					}
				}
				addPlacesLeftNil(placesLeftNilByPass)
				leavesPlaceNil = leavesPlaceNil || leavesPlacesThatLeadToRequiredOnesNil || !placesLeftNilByPass.isEmpty
				if isLoop {
					GenerationWork.record(readings.count, by: .settlingLoopsOfLibraryTypes)
				}
				if readsEachSeamAlone {
					let seamType = seamsRead[0].seam.concreteInstantiable
					lastReadings[seamType] = LibraryTypeReading(
						librariesRead: Self.librariesRead(byBuilding: typesBuilt, calling: knownSeamRoots, in: context.instantiables),
						changesBefore: changesBefore,
						error: passErrors[0]?[seamType],
						placesLeftNil: placesLeftNilByPass,
					)
				}
				seamsFound += seamsRead
				if readsSeamsOneByOne {
					// The next is read from what this one found.
					handOnWhatWasFound()
				}
			}
			handOnWhatWasFound()
			if settledBefore != nil {
				components[0].isSettled = true
			}
			for index in componentsOfPass {
				let errorsBySeam = passErrors[index] ?? [:]
				let errors = errorsBySeam.isEmpty ? [] : components[index].plan.seams.compactMap { errorsBySeam[$0.concreteInstantiable] }
				let failedSeams = Set(errorsBySeam.keys)
				if let skippedPass = components[index].skippedPass {
					// The test's confirming pass, run as every second pass runs, must have found what the first found. Its root is
					// put back to the first pass's, so the test generates what the tool generates.
					let seamType = components[index].plan.seams[0].concreteInstantiable
					skippedPass.confirm(StoredSeamSignature(seamType: seamType, signature: failedSeams.isEmpty ? (components[index].seamRoots[seamType] ?? nil)?.signature : nil), !failedSeams.isEmpty)
					components[index].seamRoots[seamType] = .some(skippedPass.seamRoot)
					components[index].isSettled = true
				} else if !components[index].changed || components[index].skipsConfirmingPass && errors.isEmpty {
					if components[index].changed, let confirmsSkippedPass = SeamSignatureObservation.confirmsSkippedPasses {
						let seamType = components[index].plan.seams[0].concreteInstantiable
						let seamRoot = components[index].seamRoots[seamType] ?? nil
						components[index].skippedPass = SkippedPass(seamRoot: seamRoot, confirm: { confirmed, threw in
							confirmsSkippedPass(SkippedConfirmingPass(
								skipped: StoredSeamSignature(seamType: seamType, signature: seamRoot?.signature),
								confirmed: confirmed,
								confirmingPassThrew: threw,
							))
						})
					} else {
						components[index].errorsOfLastPass = errors
						components[index].failedSeamsOfLastPass = failedSeams
						components[index].isSettled = true
					}
				}
			}
			pass += 1
		}
		return components.map { component in
			SettledSeamComponent(
				seamRoots: component.plan.seams.map { ($0.concreteInstantiable, component.seamRoots[$0.concreteInstantiable] ?? nil) },
				errors: component.errorsOfLastPass,
				failedSeams: component.failedSeamsOfLastPass,
				placesLeftNil: placesLeftNil,
				placesFoundNil: placesLeftNilByLastPass,
				leavesPlaceNil: leavesPlaceNil,
				changedInitializers: component.changed,
			)
		}
	}

	/// What one pass has read of one seam so far, a step at a time (`seamReadings(of:reaching:…)`): each step's value is given
	/// up once the last step that reads it is done.
	private struct SeamReading {
		/// The component of the seam, by its position in the group.
		let component: Int
		let seam: Instantiable
		/// What the seam's scopes say the facts read of its tree, or the error of a place in it.
		let tree: Result<TreeReadFromFacts, ErasedInstantiatorForwardedPropertiesMismatchError>
		let constructionScope: ConstructionScope
		var reads: SeamTreeReads?
		var parameters: SeamParameters?
		var world: SeamFactsView?
		var assembledPlaces: SeamAssembledPlaces?
		var siteWalk: SeamSiteWalk?
		var holes = [SeamSignature.Hole]()
		var shapedBuilders = ShapedBuilders(holes: [], builders: [], scopeEnums: [], builderBySite: [:])
		/// The places the seam's tree gives `nil` because the seam's widest initializer can't take a builder for them.
		var placesLeftNil = [PlaceLeftNil]()
		/// The properties of each type of the seam's tree that start after their siblings
		/// (`ScopeGenerator.SeamRoot.propertiesStartingLast`).
		var propertiesStartingLast = [TypeDescription: [Property: SiblingOrder.Start]]()
		/// The seam's root or why it has none, once a step has found it.
		var found: Result<ScopeGenerator.SeamRoot?, any Error>?

		var passesPlacesUp: Bool {
			switch tree {
			case let .success(tree): tree.passesUp
			case .failure: false
			}
		}

		var readsPlaces: Bool {
			switch tree {
			case let .success(tree): tree.readsPlaces
			case .failure: false
			}
		}

		/// The seam's root, `nil` for a seam whose signature equals its own initializer's.
		func result() throws -> ScopeGenerator.SeamRoot? {
			try found?.get()
		}
	}

	/// Reads the signature of each of `seams`, which one pass reads from the signatures `knownSeamRoots` holds, in the order
	/// given: each step for every seam before the next step. With them, the places that the seams' trees leave `nil` because
	/// filling them is an error, beside those of `placesLeftNil`, and whether they leave places `nil` whose fills lead to required
	/// ones.
	private static func seamReadings(
		of seams: [(component: Int, seam: Instantiable)],
		reaching reachableTypeDescriptions: Set<TypeDescription>,
		knownSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		ownScopeEnums: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum],
		leavingNil placesLeftNil: PlacesLeftNilByType,
		makingRefusedFills: Bool,
		context: SeamComponentContext,
		baseFrozenScopeMap: FrozenScopeMap,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
		callsMade: inout SeamCallsMade,
	) -> (readings: [SeamReading], placesLeftNil: [PlaceOfCallLeftNil], leavesPlacesThatLeadToRequiredOnesNil: Bool) {
		recordFacts.removeAll()
		let instantiables = context.instantiables
		let declaredTypeNames = context.declaredTypeNames
		let proof = context.proof
		let scopeMap = Self.createSeamScopeMapping(
			in: instantiables,
			// A call reads nothing beneath the library type it calls, so no scope is made there.
			reachableTypeDescriptions: Self.typesBuilt(beneath: Set(seams.map(\.seam.concreteInstantiable)), calling: knownSeamRoots, within: reachableTypeDescriptions, in: instantiables),
			seamRoots: knownSeamRoots,
			ownSeamTypes: context.ownSeamTypes,
			callerModule: context.callerModule,
			seams: context.seams,
			checkingModule: context.checkingModule,
			builtInlineSeamComment: context.builtInlineSeamComment,
			placeWays: nil,
			selfContainedTypes: context.selfContainedTypes,
			leavesNoPlaceNil: context.leavesNoPlaceNil,
			leavingNil: placesLeftNil,
			makingRefusedFills: makingRefusedFills,
			callsMade: &callsMade,
		)
		let scopeInstantiables = scopeMap.mapValues(\.instantiable)
		let rootScopes = seams.map { Self.seamRootScope(of: $0.seam, in: scopeMap, instantiables: scopeInstantiables, callerModule: context.callerModule) }
		let fulfillingKey = { (hole: SeamSignature.Hole) in
			Self.fulfillingInstantiable(of: hole, in: instantiables)?.concreteInstantiable
		}
		let frozenScopeMap = baseFrozenScopeMap.overlaying(passScopeMap: scopeMap, rootScopes: rootScopes, fulfillingKey: fulfillingKey)
		Self.observeOverlay(frozenScopeMap, of: scopeMap, rootScopes: rootScopes, fulfillingKey: fulfillingKey, instantiables: instantiables, internerSpace: baseFrozenScopeMap.space)
		let (table, records) = frozenScopeMap.freezing(seamRoots: rootScopes)
		var readings = zip(seams, zip(rootScopes, records)).map { seam, root in
			SeamReading(
				component: seam.component,
				seam: seam.seam,
				tree: Self.treeReadFromFacts(of: root.0, declaredTypeNames: declaredTypeNames),
				constructionScope: ConstructionScope(table: table, record: root.1),
			)
		}
		/// Takes one step for each seam that no step before has decided.
		func step(_ body: (inout SeamReading) throws -> Void) {
			for index in readings.indices where readings[index].found == nil {
				do {
					try body(&readings[index])
				} catch {
					readings[index].found = .failure(error)
				}
			}
		}
		step { reading in
			_ = try reading.tree.get()
		}
		// One world holds the trees of the pass's seams side by side, so its tables are set up once for the pass: each tree has
		// its own declarations, which no other seam's root reaches.
		let undecided = readings.indices.filter { readings[$0].found == nil }
		var placesLeftNilByWorld = [PlaceOfCallLeftNil]()
		if !undecided.isEmpty {
			let roots = undecided.enumerated().map { tree, index in
				TypeFactsDeclaration(scope: readings[index].constructionScope, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false).inTree(Int32(tree))
			}
			let world = TypeFactsGraph(roots: roots, forMockGeneration: false, hasRoot: true, recordFacts: &recordFacts)
			placesLeftNilByWorld = world.placesLeftNil
			let readsFromAbove = ReadsOfSubtrees(of: world)
			for (tree, index) in undecided.enumerated() {
				let view = SeamFactsView(world: world, tree: world.tree(ofRoot: tree))
				readings[index].world = view
				readings[index].reads = SeamTreeReads(view: view, readsFromAbove: readsFromAbove, instantiables: instantiables)
				if let observer = SeamDrawnFillsObservation.observer {
					observer(readings[index].seam.concreteInstantiable.asSource, SeamDrawnFillsObservation.drawnFillKeys(of: view))
				}
			}
		}
		// Solved once for the world's trees, where one of them reads places.
		let cycleParameters = readings.first { $0.found == nil && $0.readsPlaces }.flatMap(\.world).map { SeamPlacesCycleParameters(world: $0.world, solvesCycleFunctionParameters: true) }
		// The labels each node reads from above it, folded once for the world's trees where a seam's parameters first ask.
		var labelsReadBeneathFills: ParameterReads.ReadsBeneathFills?
		step { reading in
			guard let view = reading.world, let reads = reading.reads else { return }
			reading.parameters = try Self.seamParameters(of: reading.seam, reads: reads, parameterReads: {
				let readsBeneathFills = labelsReadBeneathFills ?? ParameterReads.ReadsBeneathFills(graph: view.world)
				labelsReadBeneathFills = readsBeneathFills
				return ParameterReads(view: view, readsBeneathFills: readsBeneathFills)
			}, proof: proof, instantiables: instantiables)
			if reading.parameters == nil {
				reading.found = .success(nil)
			}
		}
		// The seam's facts, and the place graph its drafts assemble: the holes of the seam's own sites and the places its
		// calls pass up take their contents from the facts' walk of its tree (`SeamSiteWalk`, `ownHolesFromFacts`).
		func assemblePlaces(of reading: inout SeamReading, listing labelsReceivedOnlyIfAvailable: Set<String>) {
			guard reading.readsPlaces, let world = reading.world, let parameters = reading.parameters else { return }
			reading.assembledPlaces = SeamPlacesDrafts(world: world.world, tree: world.tree).assembledPlaces(parameters: parameters.parameters, access: SeamPlacesFieldAccess(proof: proof, seam: reading.seam, instantiables: instantiables), cycleParameters: cycleParameters, listing: labelsReceivedOnlyIfAvailable)
			// Made once for the holes of the seam's own sites and its builders.
			guard let assembledPlaces = reading.assembledPlaces else { return }
			reading.siteWalk = SeamSiteWalk(view: world, foldedBuildsInLine: assembledPlaces.drafts.buildsInLine, enteringScopesAgainOnlyWhereALabelDiffersIn: assembledPlaces)
		}
		// The holes of the seam's own sites and the places its calls pass up.
		func readHoles(of reading: inout SeamReading) throws {
			guard let world = reading.world, let assembledPlaces = reading.assembledPlaces, var siteWalk = reading.siteWalk, let parameters = reading.parameters else { return }
			// Held once, so that what the walk keeps is freed as it is read.
			reading.siteWalk = nil
			// Where the facts decline a place, the seam is refused: a seam with no signature to go on must not generate code.
			reading.holes = try Self.ownHolesFromFacts(
				of: reading.seam,
				assembledPlaces: assembledPlaces,
				factsView: world,
				siteWalk: &siteWalk,
				parameters: parameters.parameters,
				builderFunctionNames: parameters.builderFunctionNames,
				passesPlacesUp: reading.passesPlacesUp,
				holesReadBefore: (knownSeamRoots[reading.seam.concreteInstantiable] ?? nil)?.signature.holes ?? [],
				fulfillersHaveLevels: true,
				proof: proof,
				instantiables: instantiables,
				refusal: TreeFallback.seamOwnRootTree,
			)
			reading.siteWalk = siteWalk
		}
		// The places each call hands `nil` because their fill leads to a required one: no initializer takes a builder for them.
		let placesLeadingToRequiredOnes = Set(scopeMap.values).flatMap { scope -> [PlaceLeftNil] in
			guard let seamCall = scope.seamCall, !seamCall.reasonsLeftNil.isEmpty else { return [] }
			return seamCall.holes.filter { seamCall.reasonsLeftNil[$0.fillCaseKey] != nil }.map {
				PlaceLeftNil(ownerType: scope.instantiable.concreteInstantiable, property: $0.property, site: $0.site, holeTypeNamedBefore: nil, accessCause: nil)
			}
		}
		// The builders that take them.
		func shapeBuilders(of reading: inout SeamReading, listing labelsReceivedOnlyIfAvailable: Set<String>) {
			guard let world = reading.world, var siteWalk = reading.siteWalk, let reads = reading.reads, let parameters = reading.parameters, !reading.holes.isEmpty else { return }
			func shaped(leavingOut placesLeftNil: [PlaceLeftNil]) -> ShapedBuilders {
				Self.shapedBuilders(
					of: reading.seam,
					generator: SeamFactsNode.root(of: world, walk: &siteWalk, cycleParameters: cycleParameters, listing: labelsReceivedOnlyIfAvailable, leavingOut: Set(placesLeftNil.map(\.leftOutPlace))),
					holes: reading.holes,
					parameters: parameters.parameters,
					treeFunctionNames: reads.builderFunctionNames(includingHoleSites: false),
					proof: proof,
					instantiables: instantiables,
					declaredTypeNames: declaredTypeNames,
					ownScopeEnums: ownScopeEnums,
					holeTypesLeftNil: Set(placesLeftNil.compactMap(\.holeTypeNamedBefore)),
				)
			}
			reading.shapedBuilders = shaped(leavingOut: placesLeadingToRequiredOnes)
			if !reading.shapedBuilders.placesLeftNil.isEmpty {
				// The seam's widest initializer can't take a builder for these, so they stay `nil`, as they were in SafeDI 2.4.6, and
				// the builders are shaped again without them.
				reading.placesLeftNil = reading.shapedBuilders.placesLeftNil
				reading.shapedBuilders = shaped(leavingOut: placesLeadingToRequiredOnes + reading.placesLeftNil)
			}
			reading.siteWalk = siteWalk
		}
		/// Reads the places and builders of a seam. Of the values that a function takes only if available, its levels list those of
		/// `labels` (`SeamPlacesValuesTaken`).
		func readPlaces(of reading: inout SeamReading, listing labels: Set<String>) throws {
			assemblePlaces(of: &reading, listing: labels)
			let holdsLoopThroughFill = reading.world.map { world in
				reading.siteWalk?.reentryMemo.holdLoopThroughFill(from: world.world.declaration(of: world.rootVariant), in: world.world) == true
			} ?? false
			if holdsLoopThroughFill, let world = reading.world {
				// What a loop through a fill binds anew is told to the places whose levels it hands on, and the levels are known only
				// from the builders. The places are read with the levels that the reading before this one found, and once more only
				// where the builders show others, or where no reading came before and such a loop has a step without a level of its own.
				func canTell(ofLevelsIn scopeEnums: [SeamSignature.ScopeEnum]) -> Bool {
					reading.siteWalk?.reentryMemo.levelsOfSteps = SeamLevelsOfSteps(scopeEnums: scopeEnums, of: reading.seam.concreteInstantiable, in: world.world)
					return reading.siteWalk?.reentryMemo.canTellOfLoops() == true
				}
				let scopeEnumsBefore = (knownSeamRoots[reading.seam.concreteInstantiable] ?? nil)?.signature.scopeEnums ?? []
				let startsFromLevelsBefore = !scopeEnumsBefore.isEmpty && canTell(ofLevelsIn: scopeEnumsBefore)
				if !startsFromLevelsBefore {
					reading.siteWalk?.reentryMemo.levelsOfSteps = nil
				}
				reading.siteWalk?.sitesRead = .keepsFirstReading
				try readHoles(of: &reading)
				shapeBuilders(of: &reading, listing: labels)
				let foundLevelsBefore = startsFromLevelsBefore && reading.shapedBuilders.scopeEnums == scopeEnumsBefore
				if !foundLevelsBefore, canTell(ofLevelsIn: reading.shapedBuilders.scopeEnums) || startsFromLevelsBefore {
					try readHoles(of: &reading)
					reading.shapedBuilders.hold(placesToldMore: reading.holes)
				}
			} else {
				try readHoles(of: &reading)
				shapeBuilders(of: &reading, listing: labels)
			}
			if let world = reading.world {
				reading.siteWalk?.reentryMemo.leaveOutLabelsHandedInEachRound(ofPlaces: &reading.shapedBuilders.holes, of: reading.seam.concreteInstantiable, scopeEnums: reading.shapedBuilders.scopeEnums, root: world.world.declaration(of: world.rootVariant), in: world.world)
				SeamCycleReentryMemo.tellLabelsOfWaysWithoutPlace(to: &reading.shapedBuilders.holes, of: reading.seam.concreteInstantiable, among: reading.holes, scopeEnums: reading.shapedBuilders.scopeEnums, in: world.world)
				SeamValuesTakenIntoFills(intoFillsAbove: reading.shapedBuilders.holes, from: world.world.declaration(of: world.rootVariant), in: world.world)
					.leaveOutLabelsTakenAlong(ofPlaces: &reading.shapedBuilders.holes)
				reading.siteWalk?.reentryMemo.tellValuesLeftOutOfLevels(to: &reading.shapedBuilders.holes, of: reading.seam.concreteInstantiable, scopeEnums: reading.shapedBuilders.scopeEnums, root: world.world.declaration(of: world.rootVariant), in: world.world)
			}
		}
		step { reading in
			// A level that lists a value its function takes only if available hides the value itself, which a level around it may hand
			// a type that requires it. So the places are read without such values first, and once more only where a place goes
			// without one.
			let labelsByType = reading.readsPlaces ? reading.world.map { SeamPlacesValuesTaken(world: $0.world, tree: $0.tree).labelsTakenOnlyIfAvailableByType } ?? [:] : [:]
			if labelsByType.isEmpty {
				try readPlaces(of: &reading, listing: [])
			} else {
				let unread = reading
				try readPlaces(of: &reading, listing: [])
				let labelsLacking = SeamPlacesValuesTaken.labelsLacking(atPlaces: reading.shapedBuilders.holes, scopeEnums: reading.shapedBuilders.scopeEnums, of: reading.seam.concreteInstantiable, among: labelsByType, instantiables: instantiables)
				if !labelsLacking.isEmpty {
					reading = unread
					try readPlaces(of: &reading, listing: labelsLacking)
				}
			}
			reading.propertiesStartingLast = reading.world.map { $0.world.propertiesStartingLast(in: $0.tree) } ?? [:]
			reading.world = nil
			reading.siteWalk = nil
			reading.assembledPlaces = nil
		}
		step { reading in
			guard let reads = reading.reads, let parameters = reading.parameters else { return }
			var seamRoot = try Self.seamRoot(
				of: reading.seam,
				reads: reads,
				parameters: parameters,
				shapedBuilders: reading.shapedBuilders,
				placesLeftNil: reading.placesLeftNil,
				instantiables: instantiables,
				generatesPlainInitializers: context.seams.generatesPlainDependencyTreeInitializers,
				declaredTypeNames: declaredTypeNames,
			)
			seamRoot.propertiesStartingLast = reading.propertiesStartingLast
			reading.found = .success(seamRoot)
		}
		return (readings, placesLeftNilByWorld, !placesLeadingToRequiredOnes.isEmpty)
	}

	/// Hands the overlay oracle (`ScopeTableObservation.overlayOracle`), where a test sets it, what the test compares by key:
	/// the records of the table `passScopeMap` would freeze to and those of `frozenScopeMap`, overlaid on a base with
	/// `passScopeMap`, for each key whose scope `rootScopes` reach, and the keys outside `passScopeMap` that name a record. A
	/// key whose scope `rootScopes` do not reach keeps the base's record, which construction never reads.
	private static func observeOverlay(
		_ frozenScopeMap: FrozenScopeMap,
		of passScopeMap: [TypeDescription: Scope],
		rootScopes: [Scope],
		fulfillingKey: (SeamSignature.Hole) -> TypeDescription?,
		instantiables: [TypeDescription: Instantiable],
		internerSpace: ConstructionInternerSpace,
	) {
		guard let overlayOracle = ScopeTableObservation.overlayOracle else { return }
		let passTable = FrozenScopeMap(freezing: passScopeMap.lazy.map { (key: $0.key, scope: $0.value) }, interningIn: internerSpace, escapingTypeNames: frozenScopeMap.table.escapingTypeNames).table
		let reachedScopes = Set(FrozenScopeMap.scopesReached(from: rootScopes, passScopeMap: passScopeMap, fulfillingKey: fulfillingKey).map(ObjectIdentifier.init))
		let passKeys = passScopeMap.compactMap { reachedScopes.contains(ObjectIdentifier($0.value)) ? $0.key : nil }
		overlayOracle(ScopeTableObservation.Overlay(
			frozen: passTable.projectionByKey(passKeys),
			assembled: frozenScopeMap.table.projectionByKey(passKeys),
			keysOutsideThePass: Set(instantiables.keys.filter { passScopeMap[$0] == nil && frozenScopeMap.table.id(forKey: $0) != nil }),
		))
	}

	/// What `seamSignatures` computed: each seam's signature, the errors of the last pass of each component, and the
	/// seams those errors belong to, which keep the signature they had.
	private struct SeamSignatureComputation {
		let seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]
		let errors: [DependencyTreeGeneratorError]
		let failedSeams: Set<TypeDescription>
		/// The places that the seams' components left `nil` to settle, in type order.
		let placesLeftNil: [PlaceOfCallLeftNil]
		/// Whether a call of the seams’ trees gives a place `nil` that a type fulfills. A module that sees a library type of a
		/// module with a required place beneath a fulfiller’s own level is then settled again without (`PlacesLeftNil`).
		let leavesPlaceNil: Bool
		/// The proof of every type's access the computation read, which says what a parameter's access depends on.
		/// `nil` when the computation has no seam, which builds no proof.
		let proof: TypeAccessProof?
	}

	/// The strongly connected components of the graph in which a seam reaches another when its tree, built from
	/// `instantiables` without entering any seam of `seamTypes`, instantiates it, in reverse topological order: a
	/// component after every component it reaches (Tarjan's algorithm on an explicit stack), and the seams that reach
	/// themselves, which Tarjan's algorithm returns as a component of one seam like any other.
	/// - Parameter typesFillingPlaces: The types that fill the places of a type that is a seam of another module. A tree that
	///   calls it instantiates them too. Without them the module would miss a loop that leads through a module it doesn’t
	///   depend on, and that it sees only by the place that the loop comes back to.
	static func stronglyConnectedComponents(of seams: [Instantiable], in instantiables: [TypeDescription: Instantiable], among seamTypes: Set<TypeDescription>, typesFillingPlaces: (_ calledType: TypeDescription) -> [TypeDescription]) -> SeamComponents {
		var reachedSeamsBySeam = [TypeDescription: [TypeDescription]]()
		for seam in seams {
			var reachedSeams = Set<TypeDescription>()
			var visited: Set<TypeDescription> = [seam.concreteInstantiable]
			var typesToVisit = [seam.concreteInstantiable]
			while let type = typesToVisit.popLast() {
				guard let instantiable = instantiables[type] else { continue }
				let instantiatedTypes = instantiable.dependencies.compactMap { $0.isInstantiated ? $0.asInstantiatedType : nil }
				for instantiatedType in instantiatedTypes + typesFillingPlaces(instantiable.concreteInstantiable) {
					guard let instantiated = instantiables[instantiatedType] else { continue }
					if seamTypes.contains(instantiated.concreteInstantiable) {
						reachedSeams.insert(instantiated.concreteInstantiable)
					} else if visited.insert(instantiated.concreteInstantiable).inserted {
						typesToVisit.append(instantiated.concreteInstantiable)
					}
				}
			}
			reachedSeamsBySeam[seam.concreteInstantiable] = reachedSeams.sorted()
		}
		return SeamComponents(
			reachedSeamsBySeam: reachedSeamsBySeam,
			components: stronglyConnectedComponents(of: seams.map(\.concreteInstantiable), edges: { reachedSeamsBySeam[$0, default: []] }),
			seamsReachingThemselves: Set(reachedSeamsBySeam.compactMap { seamType, reachedSeams in reachedSeams.contains(seamType) ? seamType : nil }),
		)
	}

	/// A first pass whose confirming pass runs only for a test (`SeamSignatureObservation.confirmsSkippedPasses`): the root
	/// the skip left, which is put back after the confirming pass, and where to report what that pass found.
	private struct SkippedPass {
		let seamRoot: ScopeGenerator.SeamRoot?
		let confirm: (_ confirmed: StoredSeamSignature, _ threw: Bool) -> Void
	}

	/// The strongly connected components of the seam-reaches-seam graph (`stronglyConnectedComponents(of:in:among:)`).
	struct SeamComponents {
		/// The seams that each seam's tree calls, in type order.
		let reachedSeamsBySeam: [TypeDescription: [TypeDescription]]
		/// The components, in reverse topological order.
		let components: [Set<TypeDescription>]
		/// The seams whose trees instantiate themselves, directly or through types that are not seams: each a component of
		/// one seam, whose pass reads its own signature.
		let seamsReachingThemselves: Set<TypeDescription>
	}

	/// The strongly connected components of a graph, in reverse topological order: a component after every component it
	/// reaches. Tarjan's algorithm on an explicit stack, so that no walk recurses per node.
	static func stronglyConnectedComponents<Node: Hashable>(of nodes: [Node], edges: (Node) -> [Node]) -> [Set<Node>] {
		var index = 0
		var indices = [Node: Int]()
		var lowLinks = [Node: Int]()
		var onStack = Set<Node>()
		var stack = [Node]()
		var components = [Set<Node>]()
		for node in nodes where indices[node] == nil {
			// Each frame is a seam and the index of the next reached seam to visit.
			var frames: [(node: Node, nextReached: Int)] = [(node, 0)]
			indices[node] = index
			lowLinks[node] = index
			index += 1
			stack.append(node)
			onStack.insert(node)
			while let frame = frames.last {
				let reached = edges(frame.node)
				if frame.nextReached < reached.count {
					let reachedNode = reached[frame.nextReached]
					frames[frames.count - 1].nextReached += 1
					if indices[reachedNode] == nil {
						indices[reachedNode] = index
						lowLinks[reachedNode] = index
						index += 1
						stack.append(reachedNode)
						onStack.insert(reachedNode)
						frames.append((reachedNode, 0))
					} else if onStack.contains(reachedNode) {
						lowLinks[frame.node] = min(lowLinks[frame.node, default: 0], indices[reachedNode, default: 0])
					}
				} else {
					frames.removeLast()
					if let parent = frames.last {
						lowLinks[parent.node] = min(lowLinks[parent.node, default: 0], lowLinks[frame.node, default: 0])
					}
					if lowLinks[frame.node] == indices[frame.node] {
						var component = Set<Node>()
						while let member = stack.popLast() {
							onStack.remove(member)
							component.insert(member)
							if member == frame.node {
								break
							}
						}
						components.append(component)
					}
				}
			}
		}
		return components
	}

	/// `seams`, those of one component, each after the seams that its tree calls, but for the calls that close a loop.
	/// It grows with the component’s library types and the calls between them: each type is met once, and its calls are read once.
	private static func calledFirst(_ seams: [Instantiable], calling calledSeams: (TypeDescription) -> [TypeDescription]) -> [Instantiable] {
		guard seams.count > 1 else { return seams }
		let seamsByType = Dictionary(seams.map { ($0.concreteInstantiable, $0) }, uniquingKeysWith: { first, _ in first })
		var seamsCalledFirst = [Instantiable]()
		var visited = Set<TypeDescription>()
		for seam in seams where visited.insert(seam.concreteInstantiable).inserted {
			var frames = [(seam: seam, calledSeams: calledSeams(seam.concreteInstantiable)[...])]
			while var frame = frames.popLast() {
				guard let calledSeam = frame.calledSeams.popFirst() else {
					seamsCalledFirst.append(frame.seam)
					continue
				}
				frames.append(frame)
				if let seam = seamsByType[calledSeam], visited.insert(calledSeam).inserted {
					frames.append((seam, calledSeams(calledSeam)[...]))
				}
			}
		}
		return seamsCalledFirst
	}

	/// Whether a seam declared as `instantiable` builds a tree: it instantiates or renames a dependency. A seam that
	/// builds none passes nothing through either, so SafeDI generates no initializer for it, and its callers call its
	/// own, which both the seam's signature and the seam remedy of an error about that initializer read.
	static func buildsTree(_ instantiable: Instantiable) -> Bool {
		instantiable.dependencies.contains { dependency in
			switch dependency.source {
			case .instantiated, .aliased:
				true
			case .received, .forwarded:
				false
			}
		}
	}

	/// The parameters that pass a seam's own `@Received` and `@Forwarded` properties, in declaration order, each as
	/// visible as `proof` shows its type to be – the seam's own initializer, which takes it, among the members that
	/// prove it – and capped at the seam's type. One received only if available is a parameter received only if
	/// available, like a property the tree receives only if available; a required `@Received` and a `@Forwarded`
	/// property are not. Read from `dependencies` rather than through `forwardedReceivableProperties` or
	/// `propertiesToDeclare(in:)`: those are unordered sets that hold the by-value form of each wrapper beside it, while
	/// a parameter is one property in declaration order.
	private static func ownParameters(of seam: Instantiable, proof: TypeAccessProof) -> [SeamSignature.Parameter] {
		let typeLevel = parameterAccess(seam.effectiveTypeAccess)
		return seam.dependencies.compactMap { dependency in
			switch dependency.source {
			case let .received(onlyIfAvailable):
				ownParameter(dependency.property, of: seam, typeLevel: typeLevel, isOnlyIfAvailable: onlyIfAvailable, proof: proof)
			case .forwarded:
				ownParameter(dependency.property, of: seam, typeLevel: typeLevel, isOnlyIfAvailable: false, proof: proof)
			case .instantiated, .aliased:
				nil
			}
		}
	}

	static func ownParameter(_ property: Property, of seam: Instantiable, typeLevel: AccessLevel, isOnlyIfAvailable: Bool, proof: TypeAccessProof) -> SeamSignature.Parameter {
		let access = proof.access(ofParameterTyped: property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: [seam.moduleName])
		// Widening the seam's own initializer, which a remedy may offer, needs each of its other arguments' types to be as
		// visible.
		let otherInitializerArgumentsAccess = (seam.initializer?.arguments ?? [])
			.filter { $0.innerLabel != property.label }
			.map { proof.access(ofParameterTyped: $0.typeDescription, mentionedFrom: .declaration(seam), admittedModules: [seam.moduleName]).level }
			.min() ?? .public
		return SeamSignature.Parameter(property: property, isPassThrough: false, access: access.level, tierAccess: min(access.level, typeLevel), isOnlyIfAvailable: isOnlyIfAvailable, accessCause: access.cause, otherInitializerArgumentsAccess: otherInitializerArgumentsAccess)
	}

	/// The tiers of a seam's generated initializer, widest first: one at the seam type's effective access, as its
	/// enclosing types limit it, and one at each narrower tier access among `parameters`. Each narrower tier takes a
	/// parameter the next wider one omits, so no two take the same parameters; the seam's own initializer's level is
	/// no tier, since the narrowest tier calls it whatever its level.
	static func tiers(of seam: Instantiable, parameters: [SeamSignature.Parameter]) -> [AccessLevel] {
		let typeLevel = parameterAccess(seam.effectiveTypeAccess)
		return [typeLevel] + Set(parameters.map(\.tierAccess)).filter { $0 < typeLevel }.sorted(by: >)
	}

	/// The access a seam parameter takes from `initializerAccess`, the effective access of the initializer that
	/// declares its receive: `open` counts as `public`, since a generated initializer is never `open`; a declaration
	/// SafeDI could not read an initializer of, which the macro has already rejected, counts as `internal`; and so
	/// does a `fileprivate` or `private` initializer, or a seam's type at one of those levels, since generated code
	/// in another file cannot construct such a declaration, which the check of every construction reports at it, so
	/// no tier at those levels is ever generated.
	static func parameterAccess(_ initializerAccess: AccessLevel?) -> AccessLevel {
		switch initializerAccess {
		case .open, .public:
			.public
		case .package:
			.package
		case .internal, .fileprivate, .private, nil:
			.internal
		}
	}

	/// The concrete types among `instantiables` that are roots, whichever module declares them.
	static func roots(among instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		Set(instantiables.values.lazy.filter(\.isRoot).map(\.concreteInstantiable))
	}

	/// The types the trees rooted at `roots` reach among `instantiables`, each seam's included: a seam's signature is
	/// computed from the trees beneath the seams it reaches too.
	static func typesReachable(fromRoots roots: Set<TypeDescription>, in instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		var reachableTypeDescriptions = Set<TypeDescription>()
		var typeDescriptionsToVisit = Array(roots)
		var modulesTellingFulfillersApart = Set<String?>()
		while let reachableTypeDescription = typeDescriptionsToVisit.popLast() {
			guard reachableTypeDescriptions.insert(reachableTypeDescription).inserted,
			      let instantiable = instantiables[reachableTypeDescription]
			else { continue }
			for dependency in instantiable.dependencies where dependency.isInstantiated {
				typeDescriptionsToVisit.append(dependency.asInstantiatedType)
			}
			// One library type of a module is enough, since each names the same types.
			if let fulfillersToldApart = instantiable.fulfillersToldApart, modulesTellingFulfillersApart.insert(instantiable.moduleName).inserted {
				typeDescriptionsToVisit.append(contentsOf: fulfillersToldApart)
			}
		}
		return reachableTypeDescriptions
	}

	/// The types the trees rooted at `roots` build: those they reach without entering a seam of `calledSeams` that is no
	/// root, and those that fill the places of each such seam they reach. A stack of modules whose seams each call the next
	/// one's reads the types of one module here, not of every module beneath.
	/// - Parameter reachableTypeDescriptions: The types the trees reach through every seam (`typesReachable(fromRoots:in:)`),
	///   where a place whose fulfilling type is none of them is passed up, or `nil` where every place is filled.
	private static func typesBuilt(
		beneath roots: Set<TypeDescription>,
		calling calledSeams: [TypeDescription: ScopeGenerator.SeamRoot?],
		within reachableTypeDescriptions: Set<TypeDescription>? = nil,
		in instantiables: [TypeDescription: Instantiable],
	) -> Set<TypeDescription> {
		var builtTypes = Set<TypeDescription>()
		var typesToVisit = Array(roots)
		while let type = typesToVisit.popLast() {
			guard builtTypes.insert(type).inserted, let instantiable = instantiables[type] else { continue }
			let calledSeam = calledSeams[instantiable.concreteInstantiable] ?? nil
			for hole in calledSeam?.signature.holes ?? [] {
				if let fulfiller = fulfillingInstantiable(of: hole, in: instantiables), reachableTypeDescriptions?.isDisjoint(with: fulfiller.instantiableTypes) != true {
					typesToVisit.append(fulfiller.concreteInstantiable)
				}
			}
			// A root's own tree is built here, also where another tree calls the root.
			if calledSeam == nil || roots.contains(type) {
				for dependency in instantiable.dependencies where dependency.isInstantiated {
					typesToVisit.append(dependency.asInstantiatedType)
				}
			}
		}
		return builtTypes
	}

	/// The types that the tree of `seam` builds, with those that fill the places of the seams it calls, and those seams.
	private static func typesBuilt(beneath seam: Instantiable, calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], among typesOfComponent: Set<TypeDescription>, leavingOutTreesOf selfContainedTypes: Set<TypeDescription>, in instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		var visitedTypes = Set<TypeDescription>()
		var typesToVisit = seam.dependencies.filter(\.isInstantiated).map(\.asInstantiatedType)
		while let type = typesToVisit.popLast() {
			guard visitedTypes.insert(type).inserted, let instantiable = instantiables[type] else { continue }
			if let seamRoot = seamRoots[instantiable.concreteInstantiable] ?? nil {
				typesToVisit += seamRoot.signature.holes.compactMap { fulfillingInstantiable(of: $0, in: instantiables)?.concreteInstantiable }.filter(typesOfComponent.contains)
			} else if !selfContainedTypes.contains(instantiable.concreteInstantiable) {
				typesToVisit += instantiable.dependencies.filter(\.isInstantiated).map(\.asInstantiatedType)
			}
		}
		return visitedTypes
	}

	/// The types whose whole tree is built from nothing: each builds every dependency by value, of a type that does so too. Such
	/// a tree reads no label from above it, holds no place, calls no library type and makes no function, so no signature reads
	/// anything of it but its root. Settling takes these types for leaves, since each library type’s tree holds them again.
	private static func selfContainedTypes(in instantiables: [TypeDescription: Instantiable]) -> Set<TypeDescription> {
		var dependenciesLeft = [TypeDescription: Int]()
		var buildersOfType = [TypeDescription: [TypeDescription]]()
		var typesToVisit = [TypeDescription]()
		for (type, instantiable) in instantiables where type == instantiable.concreteInstantiable && !instantiable.generatesDependencyTree {
			let builtTypes = instantiable.dependencies.compactMap { dependency in
				dependency.isInstantiated && dependency.property.propertyType == .constant
					? productionInstantiable(fulfilling: dependency.asInstantiatedType, in: instantiables)?.concreteInstantiable
					: nil
			}
			guard builtTypes.count == instantiable.dependencies.count else { continue }
			if builtTypes.isEmpty {
				typesToVisit.append(type)
			} else {
				dependenciesLeft[type] = builtTypes.count
				for builtType in builtTypes {
					buildersOfType[builtType, default: []].append(type)
				}
			}
		}
		var selfContainedTypes = Set(typesToVisit)
		while let type = typesToVisit.popLast() {
			for builder in buildersOfType[type] ?? [] {
				dependenciesLeft[builder, default: 0] -= 1
				if dependenciesLeft[builder] == 0 {
					selfContainedTypes.insert(builder)
					typesToVisit.append(builder)
				}
			}
		}
		return selfContainedTypes
	}

	/// What the generated initializer of `seam`, a library type this module generates, hands the body of its tree.
	private static func rootBindings(of seam: Instantiable, seamRoot: ScopeGenerator.SeamRoot) -> TypeBody.RootBindings {
		let signature = seamRoot.signature
		var bindings = TypeBody.RootBindings()
		bindings.declaresValuesByDependencies = true
		bindings.values = ScopeGenerator.seamRootBodyDeclarations(of: seam, seamRoot: seamRoot).outerDeclarations
		bindings.origins = [TypeBody.ValueOrigin](repeating: .declaredByType, count: bindings.values.count)
		let calls = seamRoot.autoclosureCallByLabel(of: seam)
		for value in bindings.values where calls[value.label] != nil {
			bindings.callsByValue[value] = calls[value.label]
		}
		bindings.library = TypeBody.Library(
			of: seamRoot,
			type: seam.concreteInstantiable,
			positionByBuilder: Dictionary(signature.builders.enumerated().map { ($1.enumKey, Int32(signature.parameters.count + $0)) }, uniquingKeysWith: { first, _ in first }),
			labelsOfMemos: Set(signature.parameters.filter { $0.isDeferred && calls[$0.property.label] == nil }.map(\.property.label)),
		)
		return bindings
	}

	/// `roots`, frozen together from `scopeMap`, so that a type several of them build has one record.
	private func frozen(_ roots: [Scope], in scopeMap: [TypeDescription: Scope]) -> [ConstructionScope] {
		let frozenScopeMap = FrozenScopeMap(freezing: scopeMap.lazy.map { (key: $0.key, scope: $0.value) }, interningIn: internerSpace, escapingTypeNames: EscapingTypeNames(of: Set(scopeMap.values)))
		let (table, records) = frozenScopeMap.freezing(seamRoots: roots)
		return records.map { ConstructionScope(table: table, record: $0) }
	}

	/// `createSeamScopeMapping` for this module, whose own seams are those it generates. Each place it fills holds what
	/// stands above it on its other ways (`placeWays`).
	private func makeSeamScopeMap(
		reachableTypeDescriptions: Set<TypeDescription>,
		seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		placeWays: SeamPlaceWays,
		leavesNoPlaceNil: Bool,
		leavingNil placesLeftNil: PlacesLeftNilByType,
	) -> [TypeDescription: Scope] {
		var callsMade = SeamCallsMade()
		return Self.createSeamScopeMapping(
			in: typeDescriptionToFulfillingInstantiableMap,
			reachableTypeDescriptions: reachableTypeDescriptions,
			seamRoots: seamRoots,
			ownSeamTypes: generatedSeamTypes,
			callerModule: seams.currentModule,
			seams: seams,
			checkingModule: emittingModuleToCheck,
			builtInlineSeamComment: { self.builtInlineSeamComment(for: $0) },
			placeWays: placeWays,
			leavesNoPlaceNil: leavesNoPlaceNil,
			leavingNil: placesLeftNil,
			callsMade: &callsMade,
		)
	}

	/// The calls that the trees of one module make of library types, each kept as long as the called type’s signature stays what
	/// it is: its builders’ enums and what they reach grow with the called type’s places. A loop of library types is read once
	/// for each of them, and each reading calls all the others.
	private struct SeamCallsMade {
		/// The call of `seamType`, which `makeCall` makes where it isn’t kept.
		mutating func call(of seamType: TypeDescription, makeCall: () -> SeamCall) -> SeamCall {
			if let call = callBySeamType[seamType] {
				return call
			} else {
				let call = makeCall()
				callBySeamType[seamType] = call
				return call
			}
		}

		/// Lets go of the call of `seamType`, whose signature is found anew.
		mutating func forget(_ seamType: TypeDescription) {
			callBySeamType[seamType] = nil
		}

		private var callBySeamType = [TypeDescription: SeamCall]()
	}

	/// The scopes of the world in which every reach of a seam with a signature calls its generated initializer: each
	/// such seam's scope declares the parameters of the tier the caller's trees call as its dependencies and builds
	/// nothing, and every other scope builds its type as `createTypeDescriptionToScopeMapping` has it. Nothing is
	/// validated here: the validated scopes, which inline every seam, were checked first.
	/// - Parameters:
	///   - seamRoots: The signature of each seam, or `nil` for one built with its own initializer.
	///   - ownSeamTypes: The seams of the caller's module, whose narrowest tier its trees call; the tier called of any
	///     other seam is the narrowest its module can reach.
	///   - checkingModule: The caller, as its check of every construction knows it (`emittingModuleToCheck`), or
	///     `nil` where the caller runs no check: a caller SafeDI was not told the identity of, one every declaration
	///     of which is `public`, or another module, whose own run checks its constructions.
	///   - builtInlineSeamComment: The comment the generated code ends each construction of a scope's type with
	///     (`DependencyTreeGenerator.builtInlineSeamComment(for:)`).
	///   - placeWays: The ways to the places the calls fill, where each call holds one place per case of the seam's enums
	///     (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`), or `nil` where a call holds every place the seam's
	///     signature lists.
	///   - leavesNoPlaceNil: Whether no call leaves a place `nil` where filling it is an error (`SeamCall.leavesNoPlaceNil`).
	///   - placesLeftNil: The places that each call hands `nil` though a type fulfills them.
	///   - callsMade: The calls made before for the same caller, of seams whose signatures haven’t changed since.
	private static func createSeamScopeMapping(
		in instantiables: [TypeDescription: Instantiable],
		reachableTypeDescriptions: Set<TypeDescription>,
		seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		ownSeamTypes: Set<TypeDescription>,
		callerModule: ModuleIdentity,
		seams: SeamResolution,
		checkingModule: EmittingModule?,
		builtInlineSeamComment: (Instantiable) -> String?,
		placeWays: SeamPlaceWays?,
		selfContainedTypes: Set<TypeDescription> = [],
		leavesNoPlaceNil: Bool,
		leavingNil placesLeftNil: PlacesLeftNilByType = [:],
		makingRefusedFills: Bool = false,
		callsMade: inout SeamCallsMade,
	) -> [TypeDescription: Scope] {
		GenerationWork.record(reachableTypeDescriptions.count, by: .listingTypesBeneathLibraryTypes)
		var typeDescriptionToScopeMap = [TypeDescription: Scope]()
		var scopes = [Scope]()
		// Visited in type order: a type the map holds under several keys gets one scope whichever key is met first.
		for typeDescription in reachableTypeDescriptions.sortedBySpelling() {
			guard let instantiable = productionInstantiable(fulfilling: typeDescription, in: instantiables), typeDescriptionToScopeMap[instantiable.concreteInstantiable] == nil else { continue }
			let scope: Scope
			if instantiable.generatesDependencyTree, let seamRoot = seamRoots[instantiable.concreteInstantiable] ?? nil {
				let signature = seamRoot.signature
				let isOwnSeam = ownSeamTypes.contains(instantiable.concreteInstantiable)
				let requirement = AccessLevel.required(
					toConstructFrom: callerModule,
					declaredIn: (isOwnSeam ? callerModule : seams.foreignSeams[instantiable.concreteInstantiable]?.declaringModule) ?? ModuleIdentity(moduleName: nil, packageName: nil),
					isOwnFile: isOwnSeam,
				)
				// The narrowest tier the generated code can reach. The widest tier is at the seam type's access, so code that
				// can construct the type reaches a tier; code that cannot calls the widest, and the check of every
				// construction reports the type's declaration with its fix-it, never a generated initializer
				// (`Construction.isSeamLeaf`).
				let reachedTier = signature.tiers.last(where: { $0.satisfies(requirement) })
				let tier = reachedTier ?? signature.tiers[0]
				let leafInstantiable = Self.seamLeafInstantiable(
					of: instantiable,
					signature: signature,
					tier: tier,
					initializerAccess: AccessDeclaration(level: tier),
				)
				// Whether the check of every construction is certain to report the call it cannot reach a tier of: it reports
				// the seam's type or a type enclosing it, which every tier's access is capped at. The check asks the type's
				// own requirement, which is the call's: both are asked of the caller's module and the module that declares
				// the seam. The widest tier is at the type's effective access, the narrowest of its own level and its
				// enclosing types', each of which the check reads (`seamLeafAccessNeeds(of:)`), so a caller that reaches no
				// tier fails the check of one of them. No construction can be checked where the caller runs no check.
				// A module whose name SafeDI does not know assumes `package` access reaches another module's declarations
				// (`AccessRequirement.packageUnverified`) and builds another module's tree inline rather than calling a tier
				// or a public mock; from outside that package the generated code does not compile (row 4b's B4.10b,
				// M8.35b): a stated limit, never pinned.
				let unreachableTierIsReported = reachedTier == nil && checkingModule != nil
				var seamCall = callsMade.call(of: instantiable.concreteInstantiable) {
					let handed = signature.placesHandedToCallers(onePlacePerCase: placeWays != nil)
					return SeamCall(
						parameters: signature.parameters(ofTierAt: tier),
						holes: handed.holes.map { $0.atTier(tier) },
						builders: signature.builders.map { $0.atTier(tier) },
						scopeEnums: handed.scopeEnums,
						guardTypeName: signature.guardTypeName,
						comment: seams.foreignSeams[instantiable.concreteInstantiable]?.callComment ?? .noComment,
						unreachableTierIsReported: unreachableTierIsReported,
						omittedParameters: signature.parameters.filter { $0.tierAccess < tier },
						noTierParameters: signature.noTierParameters,
						typesDeclaredEscaping: signature.typesDeclaredEscaping,
						tier: tier,
						requirement: requirement,
						seamModuleName: instantiable.moduleName,
						callerModuleName: callerModule.moduleName,
						seamPackageName: instantiable.packageName,
						callerPackageName: callerModule.packageName,
					)
				}
				seamCall.reasonsLeftNil = placesLeftNil[instantiable.concreteInstantiable] ?? [:]
				seamCall.leavesNoPlaceNil = leavesNoPlaceNil
				seamCall.makesRefusedFills = makingRefusedFills
				scope = Scope(instantiable: leafInstantiable, builtInlineSeamComment: builtInlineSeamComment(leafInstantiable), seamCall: seamCall)
			} else {
				scope = Scope(instantiable: instantiable, builtInlineSeamComment: builtInlineSeamComment(instantiable))
			}
			scopes.append(scope)
			for instantiableType in instantiable.instantiableTypes {
				typeDescriptionToScopeMap[instantiableType] = scope
			}
		}
		var declarationsOnOtherWays = placeWays?.declarationsOnOtherWays()
		// Each scope once: the map holds a scope under every type it fulfills.
		for scope in scopes {
			if let seamCall = scope.seamCall {
				// A call fills each builder with the type that fulfills the hole in these declarations, or, when none does,
				// passes up the builder of the seam whose tree makes the call (a root's tree cannot: an error).
				let fulfillments = seamCall.holes.map { hole -> (type: TypeDescription, scope: Scope)? in
					guard seamCall.reasonsLeftNil[hole.fillCaseKey] == nil,
					      let fulfillingInstantiable = Self.fulfillingInstantiable(of: hole, in: instantiables),
					      let fulfillingScope = typeDescriptionToScopeMap[fulfillingInstantiable.concreteInstantiable]
					else { return nil }
					return (fulfillingInstantiable.concreteInstantiable, fulfillingScope)
				}
				let holes = SeamSignature.Hole.tellingLabelsOfTheirCases(seamCall.holes) { fulfillments[$0] != nil }
				scope.holeArguments = zip(holes, fulfillments).map { hole, fulfillment in
					if let fulfillment {
						.fill(declarationsOnOtherWays?.telling(hole, filledBy: fulfillment.type) ?? hole, fulfillment.scope)
					} else {
						.passUp(hole)
					}
				}
			} else if !selfContainedTypes.contains(scope.instantiable.concreteInstantiable) {
				Self.populatePropertiesToGenerate(of: scope, from: typeDescriptionToScopeMap, instantiables: instantiables, callerModule: callerModule)
			}
		}
		if !leavesNoPlaceNil {
			Self.leaveNilPlacesThatLeadToRequiredOnes(in: scopes, calling: seamRoots)
		}
		// Which labels each fill reads only if available, once every scope's tree is complete, for a place whose fields hold a
		// `LazilyInstantiated`: a fill takes such a wrapper optionally where the caller hands it
		// (`Scope.Fill.optionalLazilyInstantiatedLabels`). No other fill's parameters depend on it, so no other fill is walked.
		// The walk enters the fills of the seam calls inside the fulfilling type's tree, which receive from the fill's scope as
		// the fill's tree does.
		var receivedPropertiesCache = ReceivedPropertiesCache(walksSeamCallFills: true)
		for scope in scopes {
			for case let .fill(hole, fulfillingScope) in scope.holeArguments where hole.fieldsOfEveryWay.contains(where: { $0.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding != nil }) {
				let received = Self.collectReceivedProperties(from: fulfillingScope, cache: &receivedPropertiesCache)
				let requiredLabels = Set(received.received.subtracting(received.onlyIfAvailable).map(\.label))
				scope.fillLabelsReadOnlyIfAvailable[hole.site] = Set(received.received.map(\.label)).subtracting(requiredLabels)
			}
		}
		return typeDescriptionToScopeMap
	}

	/// Leaves each place `nil` that is built only if available, that SafeDI 2.4.6 never asked for, and whose fill leads to a
	/// required place that no type of the module fulfills (`PlacesLeftNil`). SafeDI 2.4.6 gave the outer place `nil`, so its
	/// caller was never asked for the required one, and an app that can’t fill it was built. A place built only if available
	/// needs none of this: a caller that can’t fill it hands `nil`. Nor does a module that leaves no place `nil`
	/// (`SeamCall.leavesNoPlaceNil`): there the caller is asked for the required place, and an app that can’t fill it gets the
	/// error.
	///
	/// Deliberate gap (items 143 and 149 of the 2.4.8 list): a caller that can fill the required place gets `nil` too, where one
	/// module builds both.
	private static func leaveNilPlacesThatLeadToRequiredOnes(in scopes: [Scope], calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) {
		let fillsPlaceBuiltOnlyIfAvailable = scopes.contains { scope in
			scope.holeArguments.contains { argument in
				if case let .fill(hole, _) = argument {
					hole.builtType.isOptional
				} else {
					false
				}
			}
		}
		guard fillsPlaceBuiltOnlyIfAvailable else { return }
		// Each required place with the scope that leads to it, and its `Hole` where that scope is a call.
		var requiredPlaces = [(scope: Int, hole: SeamSignature.Hole?, ownerType: TypeDescription, property: Property)]()
		for (index, scope) in scopes.enumerated() {
			for case let .passUp(hole) in scope.holeArguments where !hole.builtType.isOptional {
				requiredPlaces.append((index, hole, hole.ownerType, hole.property))
			}
			for case let .hole(property, _, _) in scope.propertiesToGenerate where !property.typeDescription.isOptional {
				requiredPlaces.append((index, nil, scope.instantiable.concreteInstantiable, property))
			}
		}
		GenerationWork.record(scopes.reduce(0) { $0 + $1.holeArguments.count + $1.propertiesToGenerate.count }, by: .findingPlacesLeftNil)
		guard !requiredPlaces.isEmpty else { return }
		var ways = WaysThroughScopes(scopes)
		var requiredPlaceByStep = [Int: (ownerType: TypeDescription, property: Property)]()
		for (scope, hole, ownerType, property) in requiredPlaces {
			requiredPlaceByStep[ways.addStep(outOf: scope, passingUp: hole.map { (scopes[scope].instantiable.concreteInstantiable, $0) })] = (ownerType, property)
		}
		var scopesLeavingPlacesNil = Set<Int>()
		for (step, requiredStep) in ways.stepsLeftNil(for: requiredPlaceByStep.keys.sorted(), calling: seamRoots) {
			guard let (_, hole) = ways.steps[step].place, let requiredPlace = requiredPlaceByStep[requiredStep] else { continue }
			let source = ways.steps[step].source
			scopesLeavingPlacesNil.insert(source)
			scopes[source].seamCall?.reasonsLeftNil[hole.fillCaseKey] = "what fulfills it leads to `\(requiredPlace.ownerType.asSource)`’s `\(requiredPlace.property.asSource)`, which no type SafeDI can see here fulfills."
		}
		for scope in scopesLeavingPlacesNil.map({ scopes[$0] }) {
			let reasonsLeftNil = scope.seamCall?.reasonsLeftNil ?? [:]
			scope.holeArguments = scope.holeArguments.map { argument in
				if case let .fill(filled, _) = argument, reasonsLeftNil[filled.fillCaseKey] != nil {
					.passUp(filled)
				} else {
					argument
				}
			}
			GenerationWork.record(scope.holeArguments.count, by: .findingPlacesLeftNil)
		}
	}

	/// Fills `scope.propertiesToGenerate` from `typeDescriptionToScopeMap`, as `createTypeDescriptionToScopeMapping`
	/// fills a validated scope's. A dependency whose type the map lacks is left out, as it is there.
	private static func populatePropertiesToGenerate(
		of scope: Scope,
		from typeDescriptionToScopeMap: [TypeDescription: Scope],
		instantiables: [TypeDescription: Instantiable],
		callerModule: ModuleIdentity,
	) {
		for dependency in scope.instantiable.dependencies {
			switch dependency.source {
			case let .instantiated(_, erasedToConcreteExistential):
				let instantiatedType = dependency.asInstantiatedType
				if productionInstantiable(fulfilling: instantiatedType, in: instantiables) != nil, let instantiatedScope = typeDescriptionToScopeMap[instantiatedType] {
					scope.propertiesToGenerate.append(.instantiated(
						dependency.property,
						instantiatedScope,
						erasedToConcreteExistential: erasedToConcreteExistential,
					))
				} else if dependency.isInstantiatedOnlyIfAvailable, callerModule.moduleName == nil || !Self.canBeHole(dependency) {
					// A seam whose module SafeDI does not know takes no builder (`holesInSeamsOfUnnamedModule`), and no
					// module that could declare the type reads this one, so the property is `nil`, as in a module without a seam.
					// So is one whose spelling can’t be a place, such as an array: only hand-written code could build it.
					scope.propertiesToGenerate.append(Self.unavailableDependency(dependency))
				} else if Self.canBeHole(dependency) {
					// No production declaration these declarations hold fulfills the type, which validation accepts only
					// in a seam's tree: the seam's generated initializer takes a builder for it.
					scope.propertiesToGenerate.append(.hole(
						dependency.property,
						erasedToConcreteExistential: erasedToConcreteExistential,
						declarationLocation: dependency.declarationLocation,
					))
				}
			case let .aliased(fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable):
				scope.propertiesToGenerate.append(Self.aliasedDependency(
					dependency,
					fulfilledBy: fulfillingProperty,
					erasedToConcreteExistential: erasedToConcreteExistential,
					onlyIfAvailable: onlyIfAvailable,
					declaredBy: scope.instantiable,
				))
			case .forwarded, .received:
				continue
			}
		}
	}

	/// The scope at the root of `seam`'s own tree, which builds the seam's dependencies from `typeDescriptionToScopeMap`,
	/// where every reach of a seam – the seam itself included – calls a generated initializer. It is not in the map:
	/// the map holds the scope that calls the seam.
	private static func seamRootScope(
		of seam: Instantiable,
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
		instantiables: [TypeDescription: Instantiable],
		callerModule: ModuleIdentity,
	) -> Scope {
		let rootScope = Scope(instantiable: seam)
		populatePropertiesToGenerate(
			of: rootScope,
			from: typeDescriptionToScopeMap,
			instantiables: instantiables,
			callerModule: callerModule,
		)
		return rootScope
	}

	/// What the scopes `rootScope` reaches say of a seam's tree, a seam call's fills among them, each a child of the call: a
	/// fill's tree, whose receives the facts fold through the fill's edge (`SeamTreeReads`), is read as any other. Where a
	/// place of the tree is an erased instantiator that does not forward the properties of the type it builds, the error of
	/// the first such place: of the scope the walk reaches first, the first in declaration order. The seam's signature reads
	/// the tree's facts (`seamRootFromFacts`): `seamRoot` reads of a generator only the holes and builders of its places, its own sites' and
	/// those its calls pass up, which the facts give such a tree (`ownHolesFromFacts`), the builders that close a cycle back
	/// to a place's owner included (`SeamSiteWalk`). Each scope is visited once, depth first, in a
	/// set that dies with the walk. No scope of a seam's tree calls another module's public mock: the seam pass's
	/// scopes (`createSeamScopeMapping`, `seamRootScope`) are plain or seam calls, and only a mock's scope map makes a scope
	/// of such a call (`createMockTypeDescriptionToScopeMapping(publicMockCalls:buildsHoles:)`).
	private static func treeReadFromFacts(of rootScope: Scope, declaredTypeNames: DeclaredTypeNames) -> Result<TreeReadFromFacts, ErasedInstantiatorForwardedPropertiesMismatchError> {
		var holdsOwnSites = false
		var visited: Set<ObjectIdentifier> = [ObjectIdentifier(rootScope)]
		// A scope's order is how many scopes the walk reached before it.
		var stack = [(scope: rootScope, order: 0, nextChild: 0)]
		/// The error of a place in the scope the walk reached first of those with one, whose places it meets in order.
		var firstMismatch: (order: Int, error: ErasedInstantiatorForwardedPropertiesMismatchError)?
		let (rootFills, rootPassesUp) = Self.fillsAndPassUps(of: rootScope)
		var passesUp = rootPassesUp
		// Each scope's children: what it generates, then the fills of its seam call, each walked as a child of the call.
		var fillsOfScope = [ObjectIdentifier(rootScope): rootFills]
		while let (scope, order, nextChild) = stack.last {
			let fills = fillsOfScope[ObjectIdentifier(scope)] ?? []
			guard nextChild < scope.propertiesToGenerate.count + fills.count else {
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].nextChild += 1
			let childScope: Scope
			if nextChild < scope.propertiesToGenerate.count {
				switch scope.propertiesToGenerate[nextChild] {
				case let .instantiated(property, instantiatedScope, _):
					if order < firstMismatch?.order ?? .max, let error = ErasedInstantiatorForwardedPropertiesMismatchError(
						property: property,
						declarationLocation: scope.instantiable.dependencies.first(where: { $0.property == property })?.declarationLocation,
						parent: scope.instantiable.concreteInstantiable,
						builtInstantiable: instantiatedScope.instantiable,
						declaringModuleNames: [],
						declaredTypeNames: declaredTypeNames,
					) {
						firstMismatch = (order, error)
					}
					childScope = instantiatedScope
				case .hole:
					holdsOwnSites = true
					continue
				case .aliased:
					continue
				}
			} else {
				childScope = fills[nextChild - scope.propertiesToGenerate.count]
			}
			guard visited.insert(ObjectIdentifier(childScope)).inserted else { continue }
			let (childFills, childPassesUp) = Self.fillsAndPassUps(of: childScope)
			passesUp = passesUp || childPassesUp
			fillsOfScope[ObjectIdentifier(childScope)] = childFills
			stack.append((childScope, visited.count - 1, 0))
		}
		if let firstMismatch {
			return .failure(firstMismatch.error)
		} else {
			return .success(TreeReadFromFacts(holdsOwnSites: holdsOwnSites, passesUp: passesUp))
		}
	}

	/// The fills `scope`'s seam call passes, each a child of the call, and whether it passes a hole up, whose
	/// place the seam's builders reach and the facts read (`ownHolesFromFacts`).
	private static func fillsAndPassUps(of scope: Scope) -> (fills: [Scope], passesUp: Bool) {
		var fills = [Scope]()
		var passesUp = false
		for argument in scope.holeArguments {
			switch argument {
			case let .fill(_, fillScope):
				fills.append(fillScope)
			case .passUp:
				passesUp = true
			}
		}
		return (fills, passesUp)
	}

	/// A seam's tree whose signature is read from its facts (`treeReadFromFacts(of:declaredTypeNames:)`).
	private struct TreeReadFromFacts {
		/// Whether the tree holds a hole site, whose holes the facts give (`ownHolesFromFacts`).
		let holdsOwnSites: Bool
		/// Whether a seam call of the tree passes a place up, whose hole the facts give (`ownHolesFromFacts`).
		let passesUp: Bool
		/// Whether the signature reads places from the facts: its own sites' or those its calls pass up.
		var readsPlaces: Bool {
			holdsOwnSites || passesUp
		}
	}

	/// The reads of a seam's parameters its tree makes, by label.
	struct ParameterReads {
		/// The labels the tree reads where no declaration inside it hides the label.
		var labelsRead = Set<String>()
		/// Of those, the labels read inside a `@Sendable` function, or handed to a nested seam that takes them `@Sendable`.
		var labelsReadInsideSendableFunction = Set<String>()
		/// Where the root reaches the site of a hole, the labels no site reads, of those a node binds or a fill binds from its
		/// site's struct: a site reads every other label (`ParameterReads(view:readsBeneathFills:)`). `nil` where the root
		/// reaches no site.
		var sitesReadEveryLabelExcept: Set<String>?

		/// Whether the tree reads the parameter labeled `label`.
		func reads(_ label: String) -> Bool {
			labelsRead.contains(label) || sitesReadEveryLabelExcept.map { !$0.contains(label) } == true
		}

		/// Whether the tree reads the parameter labeled `label` inside a `@Sendable` function.
		func readsInsideSendableFunction(_ label: String) -> Bool {
			labelsReadInsideSendableFunction.contains(label)
		}
	}

	/// The parameters of a library type's generated initializer but for its builders, with what the steps after them read
	/// (`seamParameters(of:reads:parameterReads:proof:instantiables:)`).
	private struct SeamParameters {
		let parameters: [SeamSignature.Parameter]
		let noTierParameters: [SeamSignature.Parameter]
		/// Every builder function the tree declares, which the holes' builders are named apart from.
		let builderFunctionNames: Set<String>
	}

	/// The parameters of `seam`'s generated initializer, read from `reads`, what its tree holds for them and its builder
	/// function names: the seam's own `@Received` and `@Forwarded` properties first, in declaration order, then the
	/// pass-throughs in label order – each form of a label the tree receives that no parameter provides, as
	/// `formsProvided(by:)` decides: a required non-optional wrapper provides every by-value form and the optional form of
	/// its kind, a by-value property its optional form, and an optional wrapper nothing but itself. Two parameters under one
	/// label are `parametersShareLabel`. `nil` when the signature would equal the seam's own initializer's.
	private static func seamParameters(of seam: Instantiable, reads: SeamTreeReads, parameterReads makeParameterReads: () -> ParameterReads, proof: TypeAccessProof, instantiables: [TypeDescription: Instantiable]) throws -> SeamParameters? {
		let ownParameters = ownParameters(of: seam, proof: proof)
		// The seam's own properties are parameters as declared, and provide forms as any parameter does.
		var ownLabels = Set<String>()
		var providedByOwnProperties = Set<Property>()
		for dependency in seam.dependencies {
			switch dependency.source {
			case .received, .forwarded:
				ownLabels.insert(dependency.property.label)
				providedByOwnProperties.formUnion(Self.formsProvided(by: dependency.property))
			case .instantiated, .aliased:
				continue
			}
		}
		// A property required only through an `onlyIfAvailable` alias of it (`requiredAliasFulfillingProperties`) is
		// not required of the caller: the alias binds `nil` where the caller holds nothing. The caller must still build
		// it first where it holds it, so the parameter carries `requiredThroughAlias`.
		let requiredProperties = reads.requiredReceivedProperties
		let treeReceivers = reads.receivers
		// Asked only for a by-value pass-through of a constant type, so a seam with none makes no parameter reads.
		lazy var parameterReads = makeParameterReads()
		let treeReceiversByLabel = Dictionary(grouping: treeReceivers, by: \.property.label)
		GenerationWork.record(treeReceivers.count, by: .matchingReceiversToParameters)
		func receivers(ofLabel label: String) -> [SeamReceiver] {
			let receivers = treeReceiversByLabel[label, default: []]
			GenerationWork.record(receivers.count, by: .matchingReceiversToParameters)
			return receivers
		}
		/// The receivers a parameter passes its value to: those of `forms`, the forms of `label`, by unwrapped type, and of the
		/// instance of a wrapper among them. A receive of the label with another type, which a label collision reports, proves
		/// nothing about the parameter's type.
		func receivers(of forms: [Property], ofLabel label: String) -> [SeamReceiver] {
			receivers(ofLabel: label).filter { receiver in
				forms.contains { form in
					form.asUnwrappedProperty == receiver.property.asUnwrappedProperty
						|| form.typeDescription.unwrapped.lazilyInstantiatedInstanceType == receiver.property.typeDescription.unwrapped
				}
			}
		}
		// Every label's collision is collected, so the seam reports each of its errors.
		var errors = [DependencyTreeGeneratorError]()
		func labelCollision(_ label: String, among collidingReceivers: [SeamReceiver]) -> DependencyTreeGeneratorError {
			var remedy = Self.labelCollisionRemedy(among: collidingReceivers.map(\.property), requiredProperties: requiredProperties)
			if case .declareProvidingForm = remedy,
			   let requiredForm = Self.requiredFormOfWrapperOnlySeamReceives(
			   	among: collidingReceivers.map { ($0.property, $0.declaringType) },
			   	seam: seam.concreteInstantiable,
			   	requiredProperties: requiredProperties,
			   	instantiables: instantiables,
			   )
			{
				remedy = .declareRequiredForm(requiredForm.typeDescription)
			}
			return .seam(.init(seam: seam, kind: .parameters(.parametersShareLabel(
				label: label,
				receivers: collidingReceivers.map(\.asErrorReceiver),
				remedy: remedy,
			))))
		}

		// The forms the tree receives, from the receives that leave the seam on some path. Every tree receiver is a
		// parameter candidate: a receive beneath a declaration of its label that does not provide it never reaches
		// here, since validation reports it as the inline hidden-label error from the seam's chain.
		// Each in its receivers' most explicit spelling, an alias's receive as its property spells it, so which of two
		// spellings `==` calls equal (`any P` and `P`) a parameter takes is decided by neither the walk's order nor the
		// set's (`ValueSpellings`).
		var receivedProperties = Set<Property>()
		for receiver in treeReceivers {
			receivedProperties.insertKeepingMostExplicitSpelling(receiver.aliasProperty.map { ValueSpellings.fulfillingProperty(receiver.property, spelledAsAlias: $0) } ?? receiver.property)
		}
		// In sorted order, so that the forms of each label are in the same order in every process, in the seam's module
		// and in each caller's. An `onlyIfAvailable` alias's fulfilling property is spelled non-optional (`ofType: X.self`)
		// and received only if available: it is the optional form, which the parameter its optional receives take provides,
		// and from which the alias is bound.
		var formsByLabel = [String: [Property]]()
		for receivedProperty in receivedProperties.sorted() {
			let property = requiredProperties.contains(receivedProperty) || receivedProperty.typeDescription.isOptional
				? receivedProperty
				: receivedProperty.asOptionalProperty
			guard !providedByOwnProperties.contains(property) else { continue }
			formsByLabel[property.label, default: []].append(property)
		}
		var passThroughs = [SeamSignature.Parameter]()
		var noTierParameters = [SeamSignature.Parameter]()
		for label in formsByLabel.keys.sorted() {
			let forms = formsByLabel[label, default: []]
			// A label the tree receives only through nested seam calls that omit it is a parameter on no tier: each call
			// passes `nil` for it, as no tier of this seam can pass it on, so a caller holding a value for it is told.
			let labelReceivers = receivers(ofLabel: label)
			// The forms of the label are one value, which every parameter of it spells one way.
			let valueSpellings = ValueSpellings(of: forms)
			if !ownLabels.contains(label), !labelReceivers.isEmpty, labelReceivers.allSatisfy(\.isNoTier), let form = forms.first {
				let unspelledProperty = form.typeDescription.isOptional ? form : form.asOptionalProperty
				let property = valueSpellings.spelling(ofValueOf: unspelledProperty)
				let access = proof.access(ofParameterTyped: property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName] + labelReceivers.map(\.moduleName)))
				// A parameter on no tier is taken by none, so its tier access records the level of the nested seam's tier that
				// omits it instead: what that seam would have to take it at, which a caller holding a value is told.
				// Of the nested calls that omit it, the one an error names is one at the widest tier, the first by seam type.
				let nestedSeamCall = labelReceivers.compactMap(\.nestedSeamCall).min { left, right in
					left.tier != right.tier ? left.tier > right.tier : left.seamType < right.seamType
				}
				noTierParameters.append(SeamSignature.Parameter(
					property: property,
					isPassThrough: true,
					access: access.level,
					tierAccess: labelReceivers.compactMap(\.noTierCallTier).max() ?? access.level,
					isOnlyIfAvailable: true,
					receivers: labelReceivers.map { $0.with(access: access.level).asSignatureReceiver },
					accessCause: access.cause,
					nestedSeamCall: nestedSeamCall,
				))
				continue
			}
			// A form the seam's own property of the label does not provide is a second parameter under the label, as is a form
			// beside which no one parameter takes the others.
			guard !ownLabels.contains(label), let providingForm = Self.providingForm(among: forms) else {
				errors.append(labelCollision(label, among: receivers(ofLabel: label)))
				continue
			}
			let unspelledParameterProperty: Property
			let isRequired: Bool
			var deferral = SeamSignature.Parameter.Deferral.none
			switch providingForm {
			case let .requiredWrapper(requiredWrapper):
				unspelledParameterProperty = requiredWrapper
				isRequired = true
			case let .value(value):
				// One by-value property and its optional form are one parameter: the unwrapped form where a receiver
				// requires a non-optional form, and otherwise the optional type, required where some receiver requires
				// it, since the property the caller's tree declares may be optional too (a forwarded `x: X?`).
				let takesUnwrappedForm = requiredProperties.contains(value)
				unspelledParameterProperty = takesUnwrappedForm ? value : Property(label: label, typeDescription: .optional(value.typeDescription))
				isRequired = takesUnwrappedForm || forms.contains(where: requiredProperties.contains)
				// A by-value pass-through the tree reads is deferred: the tree reads it where it would read the caller's value
				// inline, when a receiver is first built. An instantiator is a value whose instantiation is deferred already,
				// which the caller hands on as inline. It is `@Sendable` where a `@Sendable` function inside the tree reads it.
				if unspelledParameterProperty.asUnwrappedProperty.propertyType.isConstant, parameterReads.reads(label) {
					deferral = .deferred(isSendable: parameterReads.readsInsideSendableFunction(label))
				}
			case let .optionalWrapper(wrapper):
				unspelledParameterProperty = Property(label: label, typeDescription: .optional(wrapper.typeDescription))
				isRequired = requiredProperties.contains(unspelledParameterProperty)
			}
			let parameterProperty = valueSpellings.spelling(ofValueOf: unspelledParameterProperty)
			// The parameter is as visible as the narrowest type it names, as the declarations of the seam's module and of
			// its receivers' modules prove it; each receiver records that access, at which a seam that reaches this one
			// passes it on.
			let parameterReceivers = receivers(of: forms, ofLabel: label)
			let access = proof.access(ofParameterTyped: parameterProperty.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName] + parameterReceivers.map(\.moduleName)))
			// A requirement through an `onlyIfAvailable` alias that reaches the seam's root – no scope in the tree declares
			// its label – is satisfied by this parameter, the tree's nearest declaration of the label, where the parameter
			// provides a form the alias reads; otherwise the alias is `nil`, and nothing is required.
			let requiredThroughAlias = !isRequired && reads.requiredAliasFulfillingProperties.contains { requiredProperty in
				requiredProperty.label == label && ScopeGenerator.provides(parameterProperty, aFormReadBy: requiredProperty)
			}
			passThroughs.append(SeamSignature.Parameter(
				property: parameterProperty,
				isPassThrough: true,
				access: access.level,
				isOnlyIfAvailable: !isRequired,
				requiredThroughAlias: requiredThroughAlias,
				deferral: deferral,
				receivers: parameterReceivers.map { $0.with(access: access.level).asSignatureReceiver },
				accessCause: access.cause,
			))
		}
		passThroughs.sort { $0.property.label < $1.property.label }

		if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
		guard Self.buildsTree(seam) || !passThroughs.isEmpty || !noTierParameters.isEmpty else {
			return nil
		}
		// No tier is wider than the seam's type, so each parameter's access is capped there. The widest tier is at the
		// seam type's access, and each narrower tier at a narrower parameter access; the narrowest tier takes every
		// parameter and calls the seam's own initializer, which may be narrower than it: Swift checks a member's
		// signature against its access, never its body. A required parameter narrower than the seam's type is
		// omitted by the widest tier, which cannot pass `nil` for it: reported once, at the widest tier.
		let seamTypeAccess = parameterAccess(seam.effectiveTypeAccess)
		// A deferred parameter's autoclosure is named apart from every builder function the tree declares, which, being a
		// local function, is in scope throughout the initializer's body and would hide it, and from every other deferred
		// parameter's; the holes' builders are named apart from these names in turn.
		let builderFunctionNames = reads.builderFunctionNames(includingHoleSites: true)
		var takenInternalNames = builderFunctionNames
		let parameters = (ownParameters + passThroughs).map { parameter in
			var internalName = ScopeGenerator.functionName(toBuildPropertyNamed: parameter.property.label)
			if parameter.isDeferred {
				while !takenInternalNames.insert(internalName).inserted {
					internalName = "\(internalName)_".spelledAsJoinedIdentifier
				}
			}
			return SeamSignature.Parameter(property: parameter.property, isPassThrough: parameter.isPassThrough, access: parameter.access, tierAccess: min(parameter.access, seamTypeAccess), isOnlyIfAvailable: parameter.isOnlyIfAvailable, requiredThroughAlias: parameter.requiredThroughAlias, deferral: parameter.deferral, internalName: internalName, receivers: parameter.receivers, accessCause: parameter.accessCause, otherInitializerArgumentsAccess: parameter.otherInitializerArgumentsAccess)
		}
		return SeamParameters(parameters: parameters, noTierParameters: noTierParameters, builderFunctionNames: builderFunctionNames)
	}

	/// The root of `seam`: its signature, from its `parameters` and the holes and builders of its places, empty for a tree
	/// that holds none.
	/// - Parameter generatesPlainInitializers: Whether the seam's tiers have plain initializers, which a hand-written
	///   initializer callable with their labels would collide with: the module's `SeamResolution.generatesPlainDependencyTreeInitializers`.
	private static func seamRoot(
		of seam: Instantiable,
		reads: SeamTreeReads,
		parameters seamParameters: SeamParameters,
		shapedBuilders: ShapedBuilders,
		placesLeftNil: [PlaceLeftNil],
		instantiables: [TypeDescription: Instantiable],
		generatesPlainInitializers: Bool,
		declaredTypeNames: DeclaredTypeNames,
	) throws -> ScopeGenerator.SeamRoot {
		let parameters = seamParameters.parameters
		let seamTypeAccess = parameterAccess(seam.effectiveTypeAccess)
		// Asked only for a parameter that some tier omits, so a seam with none groups nothing.
		lazy var receiversByLabel = Dictionary(grouping: reads.receivers, by: \.property.label)
		// Every omission is collected, so the seam reports each of its errors.
		var errors = [DependencyTreeGeneratorError]()
		let holes = shapedBuilders.holes
		let tiers = Self.tiers(of: seam, parameters: parameters)
		for omitted in parameters where omitted.tierAccess < seamTypeAccess && !omitted.isOnlyIfAvailable {
			// A pass-through that reaches this seam only through a nested seam call the module reaches no tier of,
			// and that the check of every construction is certain to report, is no omission of this seam's: the check
			// reports the nested seam's type, whose widening makes a tier of that seam reachable, with its fix-it, and
			// this seam is rejected with it. A parameter some receiver of this seam's own tree needs, or one of a call
			// the check may pass, is reported here.
			let omittedReceivers = receiversByLabel[omitted.property.label, default: []]
			guard omittedReceivers.isEmpty || !omittedReceivers.allSatisfy(\.isFromReportedSeamCall) else { continue }
			// An omitted own `@Received` property is a required one: the loop leaves out one received only if available
			// (`ownParameters(of:)`), for which a wider tier passes `nil`.
			let ownParameter: DependencyTreeGeneratorError.SeamError.OwnParameter = switch seam.dependencies.first(where: { $0.property == omitted.property })?.source {
			case .forwarded:
				.forwarded
			case .received:
				.required
			case .instantiated, .aliased, nil:
				.none
			}
			errors.append(.seam(.init(
				seam: seam,
				kind: .parameters(.tierOmitsRequiredParameter(
					parameter: omitted.property,
					tier: seamTypeAccess,
					parameterLevel: omitted.tierAccess,
					receivers: omittedReceivers.map(\.asErrorReceiver),
					ownParameter: ownParameter,
					cause: omitted.accessCause,
				)),
			)))
		}
		// Every tier takes every builder, since a hole is required: a hole narrower than a tier is reported once per
		// declaration of its property, however many sites the tree builds it at, at the widest tier that omits it.
		var reportedHoleDeclarations = Set<OwnedHoleDeclaration>()
		for (hole, builder) in shapedBuilders.holesWithBuilders {
			guard let tier = tiers.first(where: { $0 > hole.tierAccess }),
			      reportedHoleDeclarations.insert(OwnedHoleDeclaration(owner: hole.ownerType, property: hole.property)).inserted
			else { continue }
			errors.append(.seam(.init(seam: seam, kind: .tierOmitsBuilder(hole: hole, builder: builder, tier: tier))))
		}
		// The places of one builder must forward one value, since the builder a person writes takes it: each place that forwards
		// another value than the first by location is reported, wherever the builder's places are, an inner seam's included.
		let enumsByKey = Dictionary(shapedBuilders.scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		for builder in shapedBuilders.builders {
			let reachedSites = SeamSignature.ScopeEnum.sitesReached(from: builder.enumKey, in: enumsByKey)
			errors += placesForwardingOtherValuesErrors(
				of: seam,
				places: holes.filter { reachedSites.contains($0.site) },
				holeType: builder.enumKey.holeType,
				isSendable: builder.enumKey.isSendable,
				instantiables: instantiables,
				declaredTypeNames: declaredTypeNames,
			)
		}
		// A builder can be narrower than every place it builds where an inner seam whose enum it holds is.
		for builder in shapedBuilders.builders {
			if let innerSeam = builder.narrowingInnerSeam, let tier = tiers.first(where: { $0 > builder.tierAccess }),
			   !shapedBuilders.holesWithBuilders.contains(where: { $0.hole.tierAccess < tier && $0.builder.label == builder.label })
			{
				errors.append(.seam(.init(seam: seam, kind: .tierOmitsBuilderHoldingInnerSeam(builder: builder, innerSeam: innerSeam, tier: tier))))
			}
		}
		// A hand-written initializer that a call with a tier's argument labels can reach – its labels hold the tier's in
		// order, and every other argument has a default value – is rejected whatever its types: because the labels match,
		// a call meant for one initializer can run the other instead, or the code can fail to compile. Beside a
		// non-optional generated parameter, a twin taking `Any`, an existential, a generic, a defaulted parameter or a
		// closure loses to the generated initializer; beside an optional parameter, the twin takes the call from a caller
		// holding the value. No comparison of types SafeDI can make tells a twin that takes a call from one that loses it.
		// A tier's readable labels are checked only where the seam's module generates the plain initializer that takes
		// them; a tier that takes no argument has one `init()` whatever the module sets. The check rejects a seam and
		// changes no signature, so another module's computation of the seam's signature, which does not know the setting
		// and skips the check, reaches the signature the seam's own module generates. It reads only the initializers of
		// the declaration SafeDI reads: a hand-written twin in an extension SafeDI does not read is a redeclaration the
		// compiler reports.
		for tier in tiers {
			let tierParameters = parameters.filter { $0.tierAccess >= tier }
			let labelsOfInitializers = [shapedBuilders.builders.map { $0.label(inTierAt: tier) }]
				+ (shapedBuilders.buildersBesideFulfillersLevels.map { [$0.compactMap { $0.labelByTier[tier] }] } ?? [])
			for builderLabels in labelsOfInitializers {
				let tierLabels = tierParameters.map(\.property.label) + builderLabels
				guard generatesPlainInitializers || tierLabels.isEmpty,
				      let handWrittenInitializer = seam.otherInitializers.first(where: { Self.initializer($0, isCallableWithLabels: tierLabels) })
				else { continue }
				errors.append(.seam(.init(
					seam: seam,
					kind: .parameters(.initializerCollides(parameters: tierParameters, builderLabels: builderLabels, handWrittenInitializer: handWrittenInitializer)),
				)))
			}
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
		var seamRoot = ScopeGenerator.SeamRoot(
			signature: SeamSignature(
				seamType: seam.concreteInstantiable,
				parameters: parameters,
				tiers: tiers,
				noTierParameters: seamParameters.noTierParameters,
				holes: SeamSignature.Hole.shortestWayFirst(among: holes),
				builders: shapedBuilders.builders,
				scopeEnums: shapedBuilders.scopeEnums,
				typesDeclaredEscaping: reads.typesDeclaredEscaping.intersection(parameters.map(\.property.typeDescription)),
			),
		)
		seamRoot.buildersBesideFulfillersLevels = shapedBuilders.buildersBesideFulfillersLevels
		seamRoot.plainKeysServedBySendableBuilder = shapedBuilders.plainKeysServedBySendableBuilder
		// An initializer that someone wrote in its place takes such calls already, so there it isn't written, and nothing is
		// reported.
		seamRoot.buildersBesidePlainTwins = shapedBuilders.buildersBesidePlainTwins.flatMap { builders in
			tiers.contains { tier in
				let tierLabels = parameters.filter { $0.tierAccess >= tier }.map(\.property.label) + builders.compactMap { $0.labelByTier[tier] }
				return seam.otherInitializers.contains { Self.initializer($0, isCallableWithLabels: tierLabels) }
			} ? nil : builders
		}
		seamRoot.placesLeftNil = placesLeftNil
		return seamRoot
	}

	/// Whether a call of `initializer` can pass exactly `labels`, in order: they match its arguments' labels in order,
	/// and every argument they leave out has a default value.
	static func initializer(_ initializer: Initializer, isCallableWithLabels labels: [String]) -> Bool {
		// `matches[labelCount]` is whether the arguments read so far can take the first `labelCount` labels.
		var matches = [true] + Array(repeating: false, count: labels.count)
		for argument in initializer.arguments {
			var nextMatches = Array(repeating: false, count: labels.count + 1)
			for labelCount in matches.indices where matches[labelCount] {
				if argument.hasDefaultValue {
					nextMatches[labelCount] = true
				}
				if labelCount < labels.count, labels[labelCount] == argument.label {
					nextMatches[labelCount + 1] = true
				}
			}
			matches = nextMatches
		}
		return matches[labels.count]
	}

	/// The declaration of a hole's property, by which a hole's errors are reported once however many sites it has.
	private struct OwnedHoleDeclaration: Hashable {
		let owner: TypeDescription
		let property: Property
	}

	/// What a collision of `forms`, the properties the receivers of one label declare, says to do. Forms of one
	/// by-value type – a wrapper's instance type, else the unwrapped type, so `Instantiator<User>` is another type
	/// than `User`, which no form of `User` provides – of one wrapper kind, and without a required optional by-value
	/// receive beside a wrapper, which the inlined validation accepts under no providing form (the wrapper's
	/// instance is non-optional), are received the same way or declared on the seam as the form that provides the
	/// others, spelled as the first receiver of that form spells it.
	static func labelCollisionRemedy(among forms: [Property], requiredProperties: Set<Property>) -> DependencyTreeGeneratorError.SeamError.LabelCollisionRemedy {
		func isWrapper(_ form: Property) -> Bool {
			form.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil
		}
		let valueTypes = Set(forms.map { $0.typeDescription.unwrapped.lazilyInstantiatedInstanceType ?? $0.typeDescription.unwrapped })
		guard valueTypes.count == 1 else { return .rename }
		let wrapperKinds = Set(forms.filter(isWrapper).map { String($0.typeDescription.unwrapped.asSource.prefix { $0 != "<" }) })
		guard wrapperKinds.count <= 1 else { return .receiveOneWrapperKind }
		let hasRequiredOptionalValue = forms.contains { !isWrapper($0) && $0.typeDescription.isOptional && requiredProperties.contains($0) }
		guard wrapperKinds.isEmpty || !hasRequiredOptionalValue else { return .receiveTheSameWay }
		let providingForm = forms.first(where: isWrapper) ?? forms[0]
		return .declareProvidingForm(providingForm.typeDescription.unwrapped)
	}

	/// The by-value form of one label that a type of a seam's tree requires, where every wrapper form of the label is the
	/// seam's own receive and no declaration `instantiables` holds outside the seam provides that wrapper: then
	/// `labelCollisionRemedy(among:requiredProperties:)`'s providing form, the wrapper, is one nothing proves a caller
	/// holds, while the tree's requirement of the value is a fact of the graph in hand. `nil` otherwise. Only the seam's
	/// own collision asks: a fill's collision keeps the providing form, since its caller is the module that fills it.
	static func requiredFormOfWrapperOnlySeamReceives(
		among receivers: [(property: Property, declaringType: TypeDescription)],
		seam: TypeDescription,
		requiredProperties: Set<Property>,
		instantiables: [TypeDescription: Instantiable],
	) -> Property? {
		let wrappers = receivers.filter { $0.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil }
		guard !wrappers.isEmpty,
		      wrappers.allSatisfy({ $0.declaringType == seam }),
		      let requiredForm = receivers.first(where: { receiver in
		      	receiver.property.typeDescription.lazilyInstantiatedInstanceType == nil
		      		&& !receiver.property.typeDescription.isOptional
		      		&& requiredProperties.contains(receiver.property)
		      })?.property
		else { return nil }
		let wrapperProperties = Set(wrappers.map(\.property.asUnwrappedProperty))
		// Whether any declaration outside the seam provides the wrapper; the answer, not an element, is what is used, so
		// the dictionary's order decides nothing.
		let wrapperProvidedOutsideSeam = instantiables.values.contains { instantiable in
			instantiable.concreteInstantiable != seam && instantiable.dependencies.contains { dependency in
				switch dependency.source {
				case .instantiated, .forwarded, .aliased:
					wrapperProperties.contains(dependency.property)
				case .received:
					false
				}
			}
		}
		return wrapperProvidedOutsideSeam ? nil : requiredForm
	}

	/// The one form that provides each of `forms`, the forms of one label a seam's tree receives from outside it that the
	/// seam's own properties do not provide, each received only if available spelled optional, or `nil` where no one
	/// parameter can take them all (`parametersShareLabel`). A required non-optional wrapper (a wrapper received only if
	/// available is optional) provides every by-value form of its instance and the optional form of its kind, and any
	/// other form beside it is a second parameter; one by-value type is one parameter with its optional form; an optional
	/// wrapper provides nothing but itself, so a by-value form or another kind beside it is a second parameter.
	static func providingForm(among forms: [Property]) -> ProvidingForm? {
		let wrappers = forms.filter { $0.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil }
		let unwrappedWrappers = Set(wrappers.map(\.asUnwrappedProperty))
		let unwrappedValues = Set(forms.filter { $0.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil }.map(\.asUnwrappedProperty))
		if let requiredWrapper = wrappers.filter({ !$0.typeDescription.isOptional }).sorted().first {
			guard unwrappedWrappers == [requiredWrapper],
			      unwrappedValues.allSatisfy({ $0.typeDescription == requiredWrapper.typeDescription.lazilyInstantiatedInstanceType })
			else { return nil }
			return .requiredWrapper(requiredWrapper)
		} else if unwrappedWrappers.isEmpty {
			guard unwrappedValues.count == 1, let value = unwrappedValues.first else { return nil }
			return .value(value)
		} else {
			guard unwrappedValues.isEmpty, unwrappedWrappers.count == 1, let wrapper = unwrappedWrappers.first else { return nil }
			return .optionalWrapper(wrapper)
		}
	}

	/// The form that provides every form of one label a seam's tree receives (`providingForm(among:)`), unwrapped.
	enum ProvidingForm {
		/// A non-optional `LazilyInstantiated` or `SendableLazilyInstantiated` some receiver requires.
		case requiredWrapper(Property)
		/// A by-value property.
		case value(Property)
		/// A wrapper every receiver of which receives it only if available.
		case optionalWrapper(Property)
	}

	/// The forms of `parameter`'s label that a seam parameter of that property provides to the seam's tree, which then
	/// add no parameter: a non-optional `LazilyInstantiated` or `SendableLazilyInstantiated` provides its optional form
	/// and the by-value forms of its instance, as a wrapper a type receives offers its instance to the types beneath
	/// it; a by-value property provides its optional form; an optional wrapper provides nothing but itself.
	static func formsProvided(by parameter: Property) -> Set<Property> {
		var forms: Set<Property> = [parameter]
		if !parameter.typeDescription.isOptional {
			forms.insert(parameter.asOptionalProperty)
		}
		if let instanceProperty = parameter.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
			forms.insert(instanceProperty)
			forms.insert(instanceProperty.asOptionalProperty)
		}
		return forms
	}

	/// The scope that calls `seam`'s generated initializer wherever a tree reaches it, which declares the whole
	/// signature: the parameters of `tier` – the seam's own `@Received` and `@Forwarded` properties as the seam declares
	/// them, and each pass-through as a `@Received` property, received only if available when the parameter is –
	/// which the tier's initializer takes, and every parameter the tier omits or no tier takes, as an only-if-available
	/// receive the call never passes but which orders the leaf among its siblings as the receivers built inline would.
	/// - Parameter initializerAccess: The access the leaf's initializer carries, the tier's level: the check of every
	///   construction reads only the seam's type for a leaf (`Construction.isSeamLeaf`).
	private static func seamLeafInstantiable(of seam: Instantiable, signature: SeamSignature, tier: AccessLevel, initializerAccess: AccessDeclaration) -> Instantiable {
		let parameters = signature.parameters(ofTierAt: tier)
		let ownDependencies = seam.dependencies.filter { dependency in
			switch dependency.source {
			case .received, .forwarded:
				true
			case .instantiated, .aliased:
				false
			}
		}
		var leaf = Instantiable(
			instantiableType: seam.concreteInstantiable,
			isRoot: false,
			generatesDependencyTree: true,
			initializer: Initializer(
				access: initializerAccess,
				// Spelled as a parsed initializer, and the generated tier, spell each parameter – a closure `@escaping` –
				// so a dependency matches it as it matches a hand-written initializer's argument. The dependencies keep
				// the property as declared. A generated call calls the initializer only generated code calls, under its
				// prefixed labels.
				arguments: parameters.map { parameter in
					Initializer.Argument(
						outerLabel: parameter.generatedOnlyArgumentLabel,
						innerLabel: parameter.property.label,
						typeDescription: parameter.property.asFunctionParamter.typeDescription,
						defaultValueExpression: nil,
					)
				},
			),
			additionalInstantiables: Array(seam.instantiableTypes.dropFirst()),
			// The leaf declares the whole signature: the tier's parameters as the tier takes them, and every parameter the
			// tier omits or no tier takes as an only-if-available receive, which the call never passes but which orders
			// the leaf among its siblings, and reaches the trees that call it, exactly as the receivers built inline would.
			dependencies: parameters.map { parameter in
				if let ownDependency = ownDependencies.first(where: { $0.property == parameter.property }) {
					ownDependency
				} else {
					Dependency(
						property: parameter.property,
						source: .received(onlyIfAvailable: parameter.isOnlyIfAvailable),
						declarationLocation: seam.declarationLocation,
					)
				}
			} + (signature.parameters.filter { $0.tierAccess < tier } + signature.noTierParameters).map { parameter in
				if let ownDependency = ownDependencies.first(where: { $0.property == parameter.property }), ownDependency.source == .received(onlyIfAvailable: true) {
					ownDependency
				} else {
					Dependency(
						property: parameter.property.typeDescription.isOptional ? parameter.property : parameter.property.asOptionalProperty,
						source: .received(onlyIfAvailable: true),
						declarationLocation: seam.declarationLocation,
					)
				}
			},
			declarationType: seam.declarationType,
			access: seam.access,
			enclosingTypeAccess: seam.enclosingTypeAccess,
			enclosingExtensionAccess: seam.enclosingExtensionAccess,
			mockAttributes: seam.mockAttributes,
			declarationLocation: seam.declarationLocation,
			moduleName: seam.moduleName,
			packageName: seam.packageName,
		)
		leaf.sourceFilePath = seam.sourceFilePath
		return leaf
	}
}

/// The test hooks of seam signature computation: test only.
public enum SeamSignatureObservation {
	/// Called, when set, for each seam whose first signature pass settled it without the pass that confirms it,
	/// after running that pass anyway as every second pass runs: the two must find the same signature. The tool generates
	/// from the first pass's either way.
	@TaskLocal public static var confirmsSkippedPasses: TaskLocalFunction<@Sendable (SkippedConfirmingPass) -> Void>?
	/// When set, how many tasks settle one level of a module's seam components, however few types they reach, or write a
	/// module's roots, at once, in place of the processor count, so that a test runs them on one task or on several whatever machine runs it.
	@TaskLocal public static var width: Int?
	/// When set, how many processors the settling of a module's seam components counts on in place of the machine's, so that
	/// a test sees how many tasks the tool splits a level over on a machine with that many.
	@TaskLocal public static var processorCount: Int?
	/// Called, when set, for each level of a module's seam components, in level order, with how many tasks settle it.
	@TaskLocal public static var observesLevels: TaskLocalFunction<@Sendable (SeamSignatureLevel) -> Void>?
}

/// One level of a module's seam components, as `seamSignatures` settles it.
public struct SeamSignatureLevel: Equatable, Sendable {
	/// How many components the level holds.
	public let componentCount: Int
	/// How many tasks settle them.
	public let taskCount: Int

	public init(componentCount: Int, taskCount: Int) {
		self.componentCount = componentCount
		self.taskCount = taskCount
	}
}

/// A seam's signature from the first pass that settled it, and the one the confirming pass the tool skipped finds.
public struct SkippedConfirmingPass: Sendable {
	/// What the first pass found, which the tool keeps.
	public let skipped: StoredSeamSignature
	/// What the confirming pass found: no signature when it threw (`confirmingPassThrew`).
	public let confirmed: StoredSeamSignature
	public let confirmingPassThrew: Bool
}
