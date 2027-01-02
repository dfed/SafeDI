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

/// Plans of public mocks, each computed by a generator over the declarations of the module that generates the mock, as
/// that module computes it: each type's plan, `nil` when its module could not generate it, or the error computing it
/// threw. A value of the call that computes them, which keeps each plan once and hands them on to the generators of other
/// modules it makes. A plan is found by the module that declares the type as well as by the type: two modules this run
/// reads can each see a type of one name, declared in modules of their own.
struct PublicMockPlans: Sendable {
	/// Whether the plan of the public mock of `type`, which `declaringModule` declares, was computed.
	func hasPlan(of type: TypeDescription, declaredBy declaringModule: ModuleIdentity) -> Bool {
		plansByMock[Mock(type: type, declaringModule: declaringModule)] != nil
	}

	/// The plan of the public mock of `type`, which `declaringModule` declares, or `nil` when none was computed or the
	/// module could not generate it; throws what computing it threw.
	func plan(of type: TypeDescription, declaredBy declaringModule: ModuleIdentity) throws -> StoredPublicMockPlan? {
		try plansByMock[Mock(type: type, declaringModule: declaringModule)]?.get()
	}

	mutating func add(_ plan: Result<StoredPublicMockPlan?, any Error>, of type: TypeDescription, declaredBy declaringModule: ModuleIdentity) {
		plansByMock[Mock(type: type, declaringModule: declaringModule)] = plan
	}

	/// The plans that the file of the module declaring `foreignPublicMock` holds, by mocked type, decoded once: which of them
	/// this run needs is found from the plans it has read.
	mutating func plansInFile(ofModuleOf foreignPublicMock: SeamResolution.ForeignPublicMock, _ storedPlans: StoredPublicMockPlans) throws -> [TypeDescription: StoredPublicMockPlan.InFile] {
		if let decoded = plansInFileByModule[foreignPublicMock.declaringModule] {
			return decoded
		} else {
			let decoded = try Dictionary(storedPlans.read().map { ($0.mockedType, $0) }) { first, _ in first }
			plansInFileByModule[foreignPublicMock.declaringModule] = decoded
			return decoded
		}
	}

	/// What the module that declares `foreignPublicMock` sees, resolved once for all the generators that these plans are
	/// handed to: each module of a chain asks it of every module beneath it.
	mutating func declarationsVisible(toModuleOf foreignPublicMock: SeamResolution.ForeignPublicMock) throws -> SeamResolution.VisibleDeclarations {
		if let resolved = visibleDeclarationsByModule[foreignPublicMock.declaringModule] {
			return resolved
		} else {
			let resolved = try foreignPublicMock.visibleDeclarations()
			visibleDeclarationsByModule[foreignPublicMock.declaringModule] = resolved
			return resolved
		}
	}

	/// Whether the module that declares `foreignPublicMock` surely sees the declaration `instantiable`, as `declarationsVisible(toModuleOf:)`
	/// would say: its run read the module that declares it, and can name it, so that nothing it reads besides takes the type's name.
	/// What this can't tell, only the resolved declarations do, for which a run that read a projection of that module starts over.
	mutating func surelySees(_ instantiable: Instantiable, moduleOf foreignPublicMock: SeamResolution.ForeignPublicMock) -> Bool {
		// The level of a type that an extension makes instantiable isn't known here, and a type told apart has another name there.
		guard let moduleName = instantiable.moduleName, !instantiable.declarationType.isExtension, instantiable.declaredName == nil else { return false }
		let levelNeeded: AccessRequirement = moduleName == foreignPublicMock.declaringModule.moduleName ? .internal : .public
		guard AccessLevel.effective(ofTypeDeclaredBy: instantiable).satisfies(levelNeeded) else { return false }
		let moduleNamesRead = moduleNamesReadByModule[foreignPublicMock.declaringModule] ?? foreignPublicMock.moduleNamesRead()
		moduleNamesReadByModule[foreignPublicMock.declaringModule] = moduleNamesRead
		return moduleNamesRead.contains(moduleName)
	}

	private struct Mock: Hashable {
		let type: TypeDescription
		let declaringModule: ModuleIdentity
	}

	private var plansByMock = [Mock: Result<StoredPublicMockPlan?, any Error>]()
	private var visibleDeclarationsByModule = [ModuleIdentity: SeamResolution.VisibleDeclarations]()
	private var moduleNamesReadByModule = [ModuleIdentity: Set<String>]()
	private var plansInFileByModule = [ModuleIdentity: [TypeDescription: StoredPublicMockPlan.InFile]]()
}

extension DependencyTreeGenerator {
	/// The types the trees of the `.public` mocks of the module named `moduleName` build: each such type's tree, and the tree
	/// of each dependency it receives that its mock can build, every type on them included.
	static func typesReached(
		byPublicMocksOf moduleName: String?,
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
		receivedPropertiesCache: inout ReceivedPropertiesCache,
	) -> Set<TypeDescription> {
		var reached = Set<TypeDescription>()
		var visitedScopes = Set<ObjectIdentifier>()
		var scopesToVisit = [Scope]()
		for (type, scope) in typeDescriptionToScopeMap where scope.instantiable.concreteInstantiable == type && scope.instantiable.generateMock == .public && scope.instantiable.moduleName == moduleName {
			scopesToVisit.append(scope)
			let receivedProperties = collectReceivedProperties(from: scope, cache: &receivedPropertiesCache)
			for property in receivedProperties.received {
				guard let receivedScope = typeDescriptionToScopeMap[property.typeDescription.asInstantiatedType], mockCanBuild(property, from: receivedScope) else { continue }
				scopesToVisit.append(receivedScope)
			}
		}
		while let scope = scopesToVisit.popLast() {
			guard visitedScopes.insert(ObjectIdentifier(scope)).inserted else { continue }
			reached.insert(scope.instantiable.concreteInstantiable)
			for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
				scopesToVisit.append(childScope)
			}
		}
		return reached
	}

	/// The public mock another module generated for each type this module's mock trees reach but cannot build: a type
	/// declared with `generateMock: .public` in a module SafeDI knows, whose tree, as this module would build it inline
	/// – the public mocks of other types in it called, as they are wherever they cannot be built – constructs a
	/// declaration this module cannot reach. A tree this module can build is built inline, as before public mocks. Beside
	/// the calls, the types that only the called mocks build, of which this module's mock scopes need nothing.
	/// - Parameters:
	///   - mockRootTypeNames: The names of the types listed as mock roots besides those that generate a mock.
	///   - buildsMockHere: Whether a mock of a type may be built from the scopes, or a type of the module be in one's tree.
	///   - foreignPublicMockPlans: The plans of the public mocks of other modules the caller has computed, to which this adds
	///     the plans it computes: one call of each module's generator computes every plan that module is asked for.
	func publicMockCalls(
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
		mockRootTypeNames: Set<String>,
		buildsMockHere: (Instantiable) -> Bool,
		foreignPublicMockPlans: inout PublicMockPlans,
	) async throws -> (publicMockCalls: [TypeDescription: PublicMockCall], typesOnlyCalledMocksBuild: Set<TypeDescription>) {
		guard !seams.foreignPublicMocks.isEmpty, let emittingModule = emittingModuleToCheck else { return ([:], []) }
		let foreignPublicMockTypes = Set(seams.foreignPublicMocks.keys)
		var receivedPropertiesCache = ReceivedPropertiesCache()
		let typesReachedByOwnPublicMocks = Self.typesReached(
			byPublicMocksOf: emittingModule.identity.moduleName,
			in: typeDescriptionToScopeMap,
			receivedPropertiesCache: &receivedPropertiesCache,
		)
		// The types whose trees construct a declaration this module cannot reach, in type order, each with the public mock
		// that is called instead.
		var calledTypes = [(type: TypeDescription, foreignPublicMock: SeamResolution.ForeignPublicMock)]()
		// Those of them that no other module builds inline either, since what constructs the type itself is `internal`.
		var typesEveryOtherModuleCalls = Set<TypeDescription>()
		// The types a tree's constructions leave out: every one of them but the tree's own, one set for all of the trees.
		var typesLeftOut = foreignPublicMockTypes
		for type in foreignPublicMockTypes.sorted() {
			guard let foreignPublicMock = seams.foreignPublicMocks[type],
			      let scope = typeDescriptionToScopeMap[type],
			      scope.instantiable.concreteInstantiable == type
			else { continue }
			// What building the type inline constructs: its tree, with its hand-written mock where the mock would build it
			// with one (its own `customMockName` method, or a `mockOnly` mock this module sees), and the tree of each
			// dependency its tree requires that the mock would build beside it. Other modules' public mock types are left
			// out: each is built inline where it can be and called where it cannot.
			typesLeftOut.remove(type)
			defer { typesLeftOut.insert(type) }
			var constructions = Self.constructions(
				inTreeRootedAt: scope,
				rootIsConstructedWithMockMethod: scope.instantiable.mockInitializer != nil,
				rootReferenceLocation: nil,
				isMock: true,
				emittingModule: emittingModule,
				extendedTypes: extendedTypeDeclarations,
				leavingOut: typesLeftOut,
			)
			let receivedProperties = Self.collectReceivedProperties(from: scope, cache: &receivedPropertiesCache)
			for property in receivedProperties.received.subtracting(receivedProperties.onlyIfAvailable).sorted() {
				guard let receivedScope = typeDescriptionToScopeMap[property.typeDescription.asInstantiatedType],
				      !foreignPublicMockTypes.contains(receivedScope.instantiable.concreteInstantiable),
				      Self.mockCanBuild(property, from: receivedScope)
				else { continue }
				constructions += Self.constructions(
					inTreeRootedAt: receivedScope,
					rootIsConstructedWithMockMethod: receivedScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType),
					rootReferenceLocation: nil,
					isMock: true,
					emittingModule: emittingModule,
					extendedTypes: extendedTypeDeclarations,
					leavingOut: typesLeftOut,
				)
			}
			// A type the module can build is still called where a `.public` mock of the module reaches it and its tree holds a
			// place its own module cannot fill: the `.public` mock takes the builder of that place's hole type as a struct with a
			// member for each place its calls hold, and none for a place it builds inline, so only a call honors the builder a
			// caller passes. Its values are those of the tree built inline.
			// Only where each such place's fill receives from the type's tree nothing that the tree declares – only what the
			// type's caller hands the tree: a fill that receives a value the tree declares could read one the call cannot hand
			// it – declared outside a `@Sendable` function that builds the place, say – where the tree built inline hands it
			// every value, so such a type stays built inline, and the `.public` mock fills the place itself, as it fills every
			// place it builds inline.
			// Nor where the declaring module generates the mock under a condition this module's mocks do not compile under,
			// which no call of the mock compiles in (`PublicMockCall.mockConditionsAgree`): the type stays built inline there too.
			let isCalledToHonorPublicMocksBuilders: Bool
			if typesReachedByOwnPublicMocks.contains(type),
			   PublicMockCall.mockConditionsAgree(declaringModuleMockCondition: foreignPublicMock.declaringModuleMockCondition, callerModuleMockCondition: seams.currentModuleMockCondition),
			   // A tree of types that the declaring module surely sees fills no place.
			   !constructions.allSatisfy({ foreignPublicMockPlans.surelySees($0.instantiable, moduleOf: foreignPublicMock) })
			{
				// Resolved only for a type a `.public` mock reaches, whose tree may hold a type its module doesn't see.
				let instantiables = try foreignPublicMockPlans.declarationsVisible(toModuleOf: foreignPublicMock).instantiables
				let receivedFromTheCaller = Self.collectReceivedProperties(from: scope, cache: &receivedPropertiesCache).received
				var fillsAPlace = false
				var fillReceivesFromTheTree = false
				for construction in constructions where instantiables[construction.instantiable.concreteInstantiable] == nil {
					fillsAPlace = true
					if let fillScope = typeDescriptionToScopeMap[construction.instantiable.concreteInstantiable],
					   !Self.collectReceivedProperties(from: fillScope, cache: &receivedPropertiesCache).received.isSubset(of: receivedFromTheCaller)
					{
						fillReceivesFromTheTree = true
					}
				}
				isCalledToHonorPublicMocksBuilders = fillsAPlace && !fillReceivesFromTheTree
			} else {
				isCalledToHonorPublicMocksBuilders = false
			}
			guard isCalledToHonorPublicMocksBuilders || !Self.inaccessibleConstructions(constructions, from: emittingModule, extendedTypes: extendedTypeDeclarations).isEmpty else { continue }
			calledTypes.append((type, foreignPublicMock))
			if constructions.contains(where: { $0.instantiable.concreteInstantiable == type && !$0.accessNeeds.allSatisfy { $0.level.satisfies(.package) } }) {
				typesEveryOtherModuleCalls.insert(type)
			}
		}
		// A mock that only another module's public mock calls is in that mock's plan already, so its own plan is not read from its
		// module's file. A plan that no file holds is worked out all the same: asked for with the others of its module, it takes
		// one run of that module's generator for all the mocks that call into the module.
		let typesWithPlanInFile = calledTypes.filter { $0.foreignPublicMock.storedPlans?.compilesGeneratedMocks == compilesGeneratedMocks }.map(\.type)
		var typesOnlyCalledMocksBuild = Set(typesWithPlanInFile)
		if !typesOnlyCalledMocksBuild.isEmpty {
			let foreignPublicMockByCalledType = Dictionary(calledTypes.map { ($0.type, $0.foreignPublicMock) }) { first, _ in first }
			var walk = CalledPublicMockWalk(calledTypes: Set(foreignPublicMockByCalledType.keys), typesEveryOtherModuleCalls: typesEveryOtherModuleCalls, scopeByType: typeDescriptionToScopeMap, seams: seams)
			walk.findTypesCalled(byMockRootsNamed: mockRootTypeNames, buildsMockHere: buildsMockHere)
			// A plan says what its mock leaves open, which this module builds. The walk can't find it where the called mock builds
			// it beneath a type of a module that this one doesn't list. Each plan is read once, and says so once.
			var typesFound = walk.takeTypesFound()
			while !typesFound.isEmpty {
				typesOnlyCalledMocksBuild.subtract(typesFound)
				let callsFound = typesFound.sorted().compactMap { type in foreignPublicMockByCalledType[type].map { (type: type, foreignPublicMock: $0) } }
				try await computePublicMockPlans(of: callsFound, into: &foreignPublicMockPlans, modulesReadByRunOfModule: emittingModule.modulesReadByRunOfModule)
				for (type, foreignPublicMock) in callsFound {
					// A plan that its module can't compute reports its error below, in type order.
					guard case let .success(plan?) = Result(catching: { try foreignPublicMockPlans.plan(of: type, declaredBy: foreignPublicMock.declaringModule) }) else { continue }
					for typeLeftOpen in plan.typesLeftOpen {
						walk.build(typeDescriptionToScopeMap[typeLeftOpen])
					}
				}
				walk.goOn()
				typesFound = walk.takeTypesFound()
			}
			calledTypes.removeAll { typesOnlyCalledMocksBuild.contains($0.type) }
		}
		try await computePublicMockPlans(of: calledTypes, into: &foreignPublicMockPlans, modulesReadByRunOfModule: emittingModule.modulesReadByRunOfModule)
		var publicMockCalls = [TypeDescription: PublicMockCall]()
		// The first type in type order whose plan its module cannot compute reports its error.
		for (type, foreignPublicMock) in calledTypes {
			guard let plan = try foreignPublicMockPlans.plan(of: type, declaredBy: foreignPublicMock.declaringModule) else { continue }
			// The leaf's dependencies are declared where this run reads the mocked type's declaration.
			let declarationLocation = typeDescriptionToScopeMap[type]?.instantiable.declarationLocation
			let requirement = AccessLevel.required(toConstructFrom: emittingModule.identity, declaredIn: foreignPublicMock.declaringModule, isOwnFile: false)
			// The narrowest tier the module reaches: every module reaches the `public` one.
			let tier = plan.tiers.last { $0.satisfies(requirement) } ?? .public
			let tierParameters = plan.parameters(ofTier: tier)
			let passedParameters: [PublicMockCall.PassedParameter] = tierParameters.compactMap { parameter in
				switch parameter.role {
				case let .forwarded(property):
					PublicMockCall.PassedParameter(name: parameter.name, type: parameter.type, dependency: Dependency(property: property, source: .forwarded, declarationLocation: declarationLocation), isBuiltWhenNil: false, builder: nil)
				case let .received(property, isRequired):
					// A required parameter the declaring module named apart from another of its label – a dependency it cannot
					// build – has no default to leave it to, so the leaf receives it under the parameter's name, which the
					// calling mock then takes it by.
					PublicMockCall.PassedParameter(
						name: parameter.name,
						type: parameter.type,
						dependency: Dependency(
							property: isRequired && parameter.name != property.label ? Property(label: parameter.name, typeDescription: property.typeDescription) : property,
							source: .received(onlyIfAvailable: !isRequired),
							declarationLocation: declarationLocation,
						),
						isBuiltWhenNil: parameter.isBuiltWhenNil,
						builtWrapper: parameter.builtWrapper,
						builder: parameter.builder,
					)
				case .constructionDefault, .overrides, .optionalBuilder:
					nil
				}
			}
			// A builder's `Builder` type, which a calling internal mock that passes its places up takes, is a function too.
			let typesDeclaredEscaping = Set(plan.typesDeclaredEscaping).intersection(tierParameters.map(\.type)).union(tierParameters.compactMap { $0.builder?.readableParameterType.nameDeclaredEscaping })
			publicMockCalls[type] = PublicMockCall(
				type: type,
				tier: tier,
				passedParameters: passedParameters,
				// Every parameter a narrower tier takes is a received dependency or a default-valued parameter: a narrower
				// required one keeps the public tier from being generated.
				omittedParameters: plan.parameters.filter { parameter in
					guard parameter.access < tier, case .received = parameter.role else { return false }
					return true
				} + plan.noTierParameters,
				takesOverrides: tierParameters.contains { parameter in
					if case .overrides = parameter.role {
						true
					} else {
						false
					}
				},
				guardTypeName: plan.guardTypeName,
				comment: foreignPublicMock.callComment,
				declaringModule: foreignPublicMock.declaringModule,
				callerModule: emittingModule.identity,
				requirement: requirement,
				declaringModuleMockCondition: foreignPublicMock.declaringModuleMockCondition,
				callerModuleMockCondition: seams.currentModuleMockCondition,
				receiversByLabel: plan.receiversByLabel,
				typesDeclaredEscaping: typesDeclaredEscaping,
				calledBuilders: CalledBuilders(
					holes: plan.holes.map { $0.atTier(tier) },
					builders: plan.builders.map { $0.atTier(tier) },
					scopeEnums: plan.scopeEnums,
				),
				leafMockOverrideClosureParameterTypes: NodeRecords.publicMockCallOverrideClosureParameterTypes(of: Self.publicMockLeafMockArguments(of: passedParameters), typesDeclaredEscaping: typesDeclaredEscaping),
			)
		}
		return (publicMockCalls, typesOnlyCalledMocksBuild)
	}

	/// Finds those of `calledTypes` whose public mocks this module's mocks call themselves, rather than another module's public
	/// mock that they call: what the trees of the mocks built here reach before they reach a call, and, of the tree of a call,
	/// what it receives, which the mock that calls it can build, and what fills its places, which its own module does not see. The
	/// called mock's module may build a type beneath inline and leave open what only that type's module sees, so the walk goes
	/// on within calls only to a type of the called mock's own module, which it builds inline, and to one that every other module
	/// calls (`typesEveryOtherModuleCalls`). And those in a loop that leads through several modules (`typesInLoopsThroughModules(in:)`),
	/// and what the plans of the calls found leave open, which the caller hands to `build(_:)`. Each scope is visited once built
	/// here and once in a call at most.
	private struct CalledPublicMockWalk {
		init(calledTypes: Set<TypeDescription>, typesEveryOtherModuleCalls: Set<TypeDescription>, scopeByType: [TypeDescription: Scope], seams: SeamResolution) {
			self.calledTypes = calledTypes
			self.typesEveryOtherModuleCalls = typesEveryOtherModuleCalls
			self.scopeByType = scopeByType
			self.seams = seams
		}

		/// Walks from the mocks that this module builds.
		mutating func findTypesCalled(byMockRootsNamed mockRootTypeNames: Set<String>, buildsMockHere: (Instantiable) -> Bool) {
			for scope in Set(scopeByType.values) {
				GenerationWork.record(1 + scope.propertiesToGenerate.count, by: .findingPublicMocksCalled)
				// A type listed as a mock root is built inline there, whoever else calls its public mock.
				if mockRootTypeNames.contains(scope.instantiable.concreteInstantiable.asSource) {
					build(scope)
					scopesBuiltHere.append(scope)
				} else if buildsMockHere(scope.instantiable) {
					scopesBuiltHere.append(scope)
				}
				// A received value of the type that a child is erased to is built as the child, which the receive doesn’t name.
				for case let .instantiated(_, childScope, true) in scope.propertiesToGenerate {
					build(childScope)
				}
			}
			goOn()
			if !typesCalled.isSuperset(of: calledTypes) {
				let typesInLoops = DependencyTreeGenerator.typesInLoopsThroughModules(in: scopeByType).intersection(calledTypes).subtracting(typesCalled)
				typesCalled.formUnion(typesInLoops)
				typesFound.formUnion(typesInLoops)
			}
		}

		/// Has `scope` built by a mock of this module, which calls its type's public mock where it is one of `calledTypes`.
		mutating func build(_ scope: Scope?) {
			guard let scope else { return }
			let type = scope.instantiable.concreteInstantiable
			if calledTypes.contains(type) {
				if typesCalled.insert(type).inserted {
					typesFound.insert(type)
				}
				scopesInCalls.append(scope)
			} else {
				scopesBuiltHere.append(scope)
			}
		}

		/// Visits what is built and called so far, and what that leads to.
		mutating func goOn() {
			while !scopesBuiltHere.isEmpty || !scopesInCalls.isEmpty {
				if let scope = scopesBuiltHere.popLast(), visitedScopesBuiltHere.insert(ObjectIdentifier(scope)).inserted {
					GenerationWork.record(1 + scope.instantiable.dependencies.count + scope.propertiesToGenerate.count, by: .findingPublicMocksCalled)
					buildWhatIsReceived(by: scope)
					for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
						build(childScope)
					}
				}
				if let scope = scopesInCalls.popLast(), visitedScopesInCalls.insert(ObjectIdentifier(scope)).inserted {
					GenerationWork.record(1 + scope.instantiable.dependencies.count + scope.propertiesToGenerate.count, by: .findingPublicMocksCalled)
					buildWhatIsReceived(by: scope)
					for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
						if !calledTypes.contains(childScope.instantiable.concreteInstantiable),
						   let moduleName = scope.instantiable.moduleName,
						   childScope.instantiable.moduleName == moduleName
						{
							// The called mock builds a type of its own module inline, and what it sees beneath is what the type's module sees.
							scopesInCalls.append(childScope)
						} else if typesEveryOtherModuleCalls.contains(childScope.instantiable.concreteInstantiable),
						          let moduleName = scope.instantiable.moduleName,
						          let childModuleName = childScope.instantiable.moduleName,
						          seams.declaration(of: childScope.instantiable.concreteInstantiable, inModuleNamed: childModuleName, isSeenByModuleNamed: moduleName, keeping: &moduleNamesSeen)
						{
							scopesInCalls.append(childScope)
						} else {
							build(childScope)
							// Where the called mock builds the child inline, it leaves open what its module does not see beneath.
							scopesBuiltHere.append(childScope)
						}
					}
				}
			}
		}

		/// Those of `calledTypes` found since the last time this was asked.
		mutating func takeTypesFound() -> Set<TypeDescription> {
			defer { typesFound = [] }
			return typesFound
		}

		private mutating func buildWhatIsReceived(by scope: Scope) {
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated:
					continue
				case .received, .forwarded:
					build(scopeByType[dependency.property.typeDescription.asInstantiatedType])
				case let .aliased(fulfillingProperty, _, _):
					build(scopeByType[dependency.property.typeDescription.asInstantiatedType])
					build(scopeByType[fulfillingProperty.typeDescription.asInstantiatedType])
				}
			}
		}

		private let calledTypes: Set<TypeDescription>
		private let typesEveryOtherModuleCalls: Set<TypeDescription>
		private let scopeByType: [TypeDescription: Scope]
		private let seams: SeamResolution
		private var typesCalled = Set<TypeDescription>()
		private var typesFound = Set<TypeDescription>()
		// A tree can be as deep as the module has types, so the scopes still to visit are kept in lists of their own.
		private var scopesBuiltHere = [Scope]()
		private var scopesInCalls = [Scope]()
		private var visitedScopesBuiltHere = Set<ObjectIdentifier>()
		private var visitedScopesInCalls = Set<ObjectIdentifier>()
		private var moduleNamesSeen = [String: Set<String>]()
	}

	/// The types whose trees lead back to themselves through a type of another module, by what each instantiates and what a
	/// mock builds for each that receives it. Only a fill of a place closes such a loop, since no module sees the ones above
	/// it, and what the errors and the values of that fill read of its other ways is told by the plan of each public mock in
	/// the loop (`SeamPlaceWays`), not by the plan of the one that calls it alone.
	private static func typesInLoopsThroughModules(in typeDescriptionToScopeMap: [TypeDescription: Scope]) -> Set<TypeDescription> {
		var scopes = [Scope]()
		var positionByScope = [ObjectIdentifier: Int]()
		for scope in typeDescriptionToScopeMap.values where positionByScope[ObjectIdentifier(scope)] == nil {
			positionByScope[ObjectIdentifier(scope)] = scopes.count
			scopes.append(scope)
		}
		let positionsLedToByPosition = scopes.map { scope in
			GenerationWork.record(1 + scope.instantiable.dependencies.count + scope.propertiesToGenerate.count, by: .findingPublicMocksCalled)
			var positions = Set<Int>()
			for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
				if let position = positionByScope[ObjectIdentifier(childScope)] {
					positions.insert(position)
				}
			}
			for dependency in scope.instantiable.dependencies where !dependency.source.isInstantiated {
				if let receivedScope = typeDescriptionToScopeMap[dependency.property.typeDescription.asInstantiatedType], let position = positionByScope[ObjectIdentifier(receivedScope)] {
					positions.insert(position)
				}
			}
			return positions
		}
		let loopByPosition = ScopeGenerator.stronglyConnectedComponents(of: positionsLedToByPosition)
		let instantiablesByLoop = Dictionary(grouping: scopes.indices) { loopByPosition[$0] }.mapValues { $0.map { scopes[$0].instantiable } }
		return instantiablesByLoop.values.reduce(into: Set<TypeDescription>()) { types, instantiables in
			guard Set(instantiables.map(\.moduleName)).count > 1 else { return }
			types.formUnion(instantiables.map(\.concreteInstantiable))
		}
	}

	/// Computes the plan of the public mock each module of `calledTypes` generated for each of its types `plans` lacks,
	/// as that module computed it, from the declarations it sees: one call of a generator over each module's declarations
	/// builds that module's mock world once, for all of its types. A module SafeDI knows no name of has no plan.
	/// Under module info a module's file carries the plans its own run computed (`ForeignPublicMock.storedPlans`), as it
	/// carries a seam's signature (`computeForeignSeamRoots()`), and those are read rather than computed; the SwiftPM
	/// plugin's target graph reads no module info, so it computes.
	/// - Parameter modulesReadByRunOfModule: See `EmittingModule.init`.
	private func computePublicMockPlans(
		of calledTypes: [(type: TypeDescription, foreignPublicMock: SeamResolution.ForeignPublicMock)],
		into plans: inout PublicMockPlans,
		modulesReadByRunOfModule: (@Sendable (_ moduleName: String) -> TypeAccessProof.ModuleReach.ModulesRead)?,
	) async throws {
		// The module's generator is made from the public mock of the first of its types, in type order.
		var typesByModuleName = [String: (foreignPublicMock: SeamResolution.ForeignPublicMock, types: [TypeDescription])]()
		for (type, foreignPublicMock) in calledTypes {
			guard let moduleName = foreignPublicMock.declaringModule.moduleName else { continue }
			typesByModuleName[moduleName, default: (foreignPublicMock, [])].types.append(type)
		}
		for (moduleName, calls) in typesByModuleName.sorted(by: { $0.key < $1.key }) {
			let foreignPublicMock = calls.foreignPublicMock
			// Asked here rather than before the loop: a module earlier in it can have computed the plans of this one.
			let typesWithoutPlan = calls.types.filter { !plans.hasPlan(of: $0, declaredBy: foreignPublicMock.declaringModule) }
			guard !typesWithoutPlan.isEmpty else { continue }
			// The plans the module's own run computed, which its module info carries, are read rather than computed again:
			// computing one builds the module's mock world, and each plan beneath it in turn. A plan depends on whether its
			// run compiles the mocks it generates, so a run that differs from the module's in that computes it.
			let storedPlansByType: [TypeDescription: StoredPublicMockPlan.InFile] = if let storedPlans = foreignPublicMock.storedPlans, storedPlans.compilesGeneratedMocks == compilesGeneratedMocks {
				try plans.plansInFile(ofModuleOf: foreignPublicMock, storedPlans)
			} else {
				[:]
			}
			for type in typesWithoutPlan {
				guard let storedPlan = storedPlansByType[type] else { continue }
				plans.add(.success(StoredPublicMockPlan(storedPlan)), of: type, declaredBy: foreignPublicMock.declaringModule)
			}
			let typesToCompute = typesWithoutPlan.filter { storedPlansByType[$0] == nil }
			guard !typesToCompute.isEmpty else { continue }
			// Resolved only for a module whose public mock a plan needs, once per module.
			let visible = try plans.declarationsVisible(toModuleOf: foreignPublicMock)
			let generator = DependencyTreeGenerator(
				importStatements: [],
				mockImportStatements: [],
				typeDescriptionToFulfillingInstantiableMap: visible.instantiables,
				compilesGeneratedMocks: compilesGeneratedMocks,
				// The declaring module's files are not this run's own: its declarations record its name.
				emittingModule: EmittingModule(
					identity: foreignPublicMock.declaringModule,
					isOwnFile: { _ in false },
					isReadableFile: { _ in false },
					additionalMocksToGenerateLocation: nil,
					modulesReadByRunOfModule: modulesReadByRunOfModule,
				),
				// The public mocks of the modules the declaring module sees, which its mock trees call in turn.
				seams: SeamResolution(
					currentModule: foreignPublicMock.declaringModule,
					currentModuleMockCondition: foreignPublicMock.declaringModuleMockCondition,
					generatedSeams: [],
					foreignSeams: [:],
					// Read from that module's view of the modules it depends on.
					foreignPublicMocks: seams.foreignDeclarations(seenByModuleNamed: moduleName).publicMocks.filter { entry in
						entry.value.declaringModule.moduleName != moduleName && visible.instantiables[entry.key] != nil
					},
					// The views of every module, so that the plans this one computes in turn read what each of those modules
					// saw, never what this module's filter left: under module info a public mock two modules beneath this one
					// is not among the public mocks this module sees.
					foreignDeclarationsSeenByModule: seams.foreignDeclarationsSeenByModule,
					moduleNamesSeenByModule: seams.moduleNamesSeenByModule,
				),
				plainTypeDeclarations: visible.plainTypeDeclarations,
			)
			// The generator computes for this run, or for the run this generator computes for in turn.
			let run = GenerationLayerObservation.runOfOtherModulesGenerator ?? GenerationLayerObservation.Run(moduleName: seams.currentModule.moduleName)
			await GenerationLayerObservation.$runOfOtherModulesGenerator.withValue(run) {
				await generator.computePublicMockPlans(ofOwnTypes: typesToCompute, declaredBy: foreignPublicMock.declaringModule, into: &plans)
			}
		}
	}

	/// The plans of the public mocks of `types`, this run's own, as the modules that call them compute them, or `nil` where
	/// those modules see every declaration this run sees (`SeamResolution.callersVisibleInstantiables`). One generator over
	/// the callers' declarations computes them all.
	/// - Parameter foreignPublicMockPlans: The plans of the public mocks of other modules the caller has computed, which this
	///   reads and adds to: a plan depends on what its own module sees, never on the view that asks for it.
	func callersViewPlans(ofOwnTypes types: [TypeDescription], foreignPublicMockPlans: inout PublicMockPlans) async -> OwnPublicMockPlans? {
		guard !types.isEmpty, let callersVisibleInstantiables = seams.callersVisibleInstantiables else { return nil }
		return await DependencyTreeGenerator(
			importStatements: [],
			mockImportStatements: [],
			typeDescriptionToFulfillingInstantiableMap: callersVisibleInstantiables,
			compilesGeneratedMocks: compilesGeneratedMocks,
			emittingModule: emittingModule,
			seams: seams,
			plainTypeDeclarations: seams.callersVisiblePlainTypeDeclarations,
		).ownPublicMockPlans(ofTypes: types, foreignPublicMockPlans: &foreignPublicMockPlans)
	}

	/// The finding that the modules calling the public mock of `instantiable` compute another signature for it, when
	/// the declarations they see differ from this run's (`SeamResolution.callersVisibleInstantiables`), as a seam's
	/// callers' view is checked: a mock whose guard – which hashes what every call depends on – they compute otherwise is
	/// reported, naming a declaration they cannot see, in a seam's three tiers: the earliest by source location of those
	/// that declare a receiver of a parameter the callers would not take as such, else of those that fulfill such a
	/// parameter's type, else of those the mock's tree reaches. `nil` when the callers compute the same guard, or see every
	/// declaration the tree reaches.
	/// - Parameters:
	///   - ownPlan: The plan this run computed of the mock.
	///   - callersPlans: The plans the callers compute (`callersViewPlans(ofOwnTypes:foreignPublicMockPlans:)`).
	///   - typesReceiving: The types of the mock's tree that receive one of the given labels, asked only where the plans
	///     differ.
	func callersViewFinding(
		of instantiable: Instantiable,
		ownPlan: PublicMockPlan,
		callersPlans: OwnPublicMockPlans,
		typesReceiving: (_ labels: Set<String>) -> [TypeDescription],
	) throws -> PublicMockFinding? {
		guard let callersVisibleInstantiables = seams.callersVisibleInstantiables else { return nil }
		let type = instantiable.concreteInstantiable
		// A computation over the callers' view that fails reports its own error, as the callers' generation would, but for a
		// mock the callers' view binds a site of apart from its label (`requireNoHoleSiteBoundApart(of:labelsBoundApart:in:)`):
		// the site is a hole only there, so the callers have no plan of it, and the module reports the declaration they cannot
		// see, as for a plan that differs.
		let callersPlan: PublicMockPlan?
		do {
			callersPlan = try callersPlans.plan(of: type)?.plan
		} catch DependencyTreeGeneratorError.publicMockCannotBeGenerated {
			callersPlan = nil
		}
		guard callersPlan?.guardTypeName != ownPlan.guardTypeName else { return nil }
		struct ParameterShape: Hashable {
			let name: String
			let type: String
			let access: AccessLevel
			let defaultKind: PublicMockParameter.DefaultKind
			init(_ parameter: PublicMockParameter) {
				name = parameter.name
				type = parameter.type.withoutAny.asSource
				access = parameter.access
				defaultKind = parameter.defaultKind
			}
		}
		let callersShapes = Set((callersPlan?.parameters ?? []).map(ParameterShape.init))
		let differingParameters = ownPlan.parameters.filter { !callersShapes.contains(ParameterShape($0)) }
		let unseenTypes = Set(typeDescriptionToFulfillingInstantiableMap.values.map(\.concreteInstantiable))
			.subtracting(callersVisibleInstantiables.values.map(\.concreteInstantiable))
		func earliest(_ types: some Sequence<TypeDescription>) -> TypeDescription? {
			types
				.filter(unseenTypes.contains)
				.compactMap { typeDescriptionToFulfillingInstantiableMap[$0] }
				.min { Dependency.DeclarationLocation.precedesInSourceOrder($0.declarationLocation, $1.declarationLocation) }?
				.concreteInstantiable
		}
		let receivingTypes = typesReceiving(Set(differingParameters.map(\.name)))
		let fulfillingTypes = differingParameters.compactMap { typeDescriptionToFulfillingInstantiableMap[$0.type.unwrapped.asInstantiatedType]?.concreteInstantiable }
		// A type the tree reaches is built as the declaration that fulfills it, which can be another type: a protocol's
		// fulfiller, which builds a place of this mock's tree or of a public mock it calls.
		let reachedTypes = Self.typesReachable(fromRoots: [type], in: typeDescriptionToFulfillingInstantiableMap)
			.compactMap { typeDescriptionToFulfillingInstantiableMap[$0]?.concreteInstantiable }
		return if let declaration = earliest(receivingTypes) ?? earliest(fulfillingTypes) ?? earliest(reachedTypes) {
			PublicMockFinding.callersCannotSee(declaration, of: instantiable)
		} else {
			// Without a plain declaration that proves a parameter, the callers count its type as one SafeDI reads no
			// declaration of.
			Self.earliestUnseenPlainDeclaration(provingAnyOf: differingParameters.map(\.accessCause)).map {
				PublicMockFinding.callersCannotSeePlainDeclaration($0, of: instantiable)
			}
		}
	}

	/// The instantiable of the leaf scope through which a mock tree calls `publicMockCall`: `instantiable`, declaring
	/// the whole signature as its dependencies – the parameters of the tier the call reaches as the dependencies they
	/// stand for, and each parameter that tier omits as a receive only if available – and built by a mock method that
	/// takes the tier's parameters. One dependency per label: a required parameter the declaring module named apart is
	/// declared under its name (`publicMockCalls(in:)`), and a second form of a label that has a default is left to it.
	/// - Parameter takesBuildersFromOwnEnums: Whether the leaf is in a public mock's tree, which hands each place it does not
	///   fill up in a case of its own enums (`Scope.builderCallArguments`), so it receives no builder; an internal mock's
	///   receives each builder that the called mock reads a place from that the call does not fill, which the mock takes as a
	///   parameter (`PublicMockCall.receivedBuilders`).
	static func publicMockLeafInstantiable(of instantiable: Instantiable, calling publicMockCall: PublicMockCall, takesBuildersFromOwnEnums: Bool) -> Instantiable {
		var dependencies = [Dependency]()
		var labels = Set<String>()
		let passedUpBuilderLabels = takesBuildersFromOwnEnums ? [] : Set(publicMockCall.receivedBuilders.map(\.label))
		for parameter in publicMockCall.passedParameters where labels.insert(parameter.dependency.property.label).inserted {
			// A builder the call fills is passed its fill or dispatcher, so the leaf
			// receives nothing for it.
			if parameter.builder.map({ passedUpBuilderLabels.contains($0.label) }) ?? true {
				dependencies.append(parameter.dependency)
			}
		}
		let arguments = publicMockLeafMockArguments(of: publicMockCall.passedParameters)
		for parameter in publicMockCall.omittedParameters {
			guard case let .received(property, _) = parameter.role, labels.insert(property.label).inserted else { continue }
			dependencies.append(Dependency(
				property: property.typeDescription.isOptional ? property : property.asOptionalProperty,
				source: .received(onlyIfAvailable: true),
				declarationLocation: instantiable.declarationLocation,
			))
		}
		var leaf = Instantiable(
			instantiableType: instantiable.concreteInstantiable,
			isRoot: false,
			initializer: instantiable.initializer,
			additionalInstantiables: Array(instantiable.instantiableTypes.dropFirst()),
			dependencies: dependencies,
			declarationType: instantiable.declarationType,
			access: instantiable.access,
			enclosingTypeAccess: instantiable.enclosingTypeAccess,
			enclosingExtensionAccess: instantiable.enclosingExtensionAccess,
			mockInitializer: Initializer(access: AccessDeclaration(level: publicMockCall.tier), arguments: arguments),
			mockReturnType: instantiable.concreteInstantiable,
			// The tiers are declared in an extension of the type in the declaring module's generated file.
			mockDeclarationAccess: AccessDeclaration(level: .internal, isExtension: true),
			mockDeclarationModuleName: publicMockCall.declaringModule.moduleName,
			mockDeclarationPackageName: publicMockCall.declaringModule.packageName,
			declarationLocation: instantiable.declarationLocation,
			moduleName: instantiable.moduleName,
			packageName: instantiable.packageName,
		)
		leaf.sourceFilePath = instantiable.sourceFilePath
		return leaf
	}

	/// The arguments of the mock method of the leaf through which a mock tree calls a public mock that takes
	/// `passedParameters` (`publicMockLeafInstantiable(of:calling:takesBuildersFromOwnEnums:)`): one per label, the first
	/// parameter of each.
	static func publicMockLeafMockArguments(of passedParameters: [PublicMockCall.PassedParameter]) -> [Initializer.Argument] {
		var arguments = [Initializer.Argument]()
		var labels = Set<String>()
		for parameter in passedParameters where labels.insert(parameter.dependency.property.label).inserted {
			arguments.append(Initializer.Argument(outerLabel: parameter.name, innerLabel: parameter.dependency.property.label, typeDescription: parameter.type))
		}
		return arguments
	}

	/// An error for each declaration that keeps one of `constructions` from compiling in `emittingModule`.
	/// - Parameters:
	///   - extendedTypes: The declarations the module reads, among which the declaration of a type an extension
	///     extends bounds the types declared in or by that extension.
	///   - mockRoot: The type whose mock makes the constructions, which the error names, or `nil` for production
	///     code.
	static func inaccessibleConstructions(
		_ constructions: [Construction],
		from emittingModule: EmittingModule,
		extendedTypes: ExtendedTypeDeclarations,
		mockRoot: DependencyTreeGeneratorError.InaccessibleConstruction.MockRoot? = nil,
	) -> [DependencyTreeGeneratorError.InaccessibleConstruction] {
		var inaccessibleConstructions = [DependencyTreeGeneratorError.InaccessibleConstruction]()
		for construction in constructions {
			let instantiable = construction.instantiable
			let accessNeeds = construction.accessNeeds
			// Nearly every construction is of `public` declarations, which need nothing more.
			guard !accessNeeds.allSatisfy({ $0.level.satisfies(.public) }) else { continue }
			for accessNeed in accessNeeds {
				let declaringModule = emittingModule.declaringModule(of: accessNeed, constructing: instantiable)
				let requirement = emittingModule.requirement(of: accessNeed, constructing: instantiable)
				guard !accessNeed.level.satisfies(requirement) else { continue }
				inaccessibleConstructions.append(DependencyTreeGeneratorError.InaccessibleConstruction(
					constructedType: instantiable.concreteInstantiable,
					constructedTypeDeclaredName: instantiable.declaredName,
					accessNeed: accessNeed,
					requirement: requirement,
					emittingModule: emittingModule.identity,
					declaringModule: declaringModule,
					readableDeclarationLocation: accessNeed.access.declarationStartLocation.flatMap { declarationStartLocation in
						emittingModule.isReadableFile(declarationStartLocation.filePath) ? declarationStartLocation : nil
					},
					referenceLocation: construction.referenceLocation,
					constructedTypeDeclarationLocation: instantiable.declarationLocation,
					seamRemedy: construction.seamCandidateOnPaths.candidate.flatMap { candidate in
						Self.seamRemedy(offeredBy: candidate, toWiden: accessNeed, declaredIn: declaringModule, extendedTypes: extendedTypes)
					},
					inlineSeam: construction.inlineSeam,
					publicMockCandidate: construction.publicMockCandidate,
					mockRoot: mockRoot,
				))
			}
		}
		return inaccessibleConstructions
	}

	/// The comment on a production construction of `instantiable` when it is a seam that every tree of this run builds
	/// inline because SafeDI does not know which module declares it – one neither this module generates nor another
	/// module's run generated the initializer of (`SeamResolution.foreignSeams`) – so the initializer SafeDI generates
	/// for the seam is called only by hand-written code; `nil` otherwise. A mock builds every seam's tree inline whether
	/// or not SafeDI knows the seam's module, so the cause the comment gives would be wrong there, and a mock's
	/// constructions carry none.
	func builtInlineSeamComment(for instantiable: Instantiable) -> String? {
		Self.builtInlineSeamComment(for: instantiable, seams: seams)
	}

	/// See `builtInlineSeamComment(for:)`.
	static func builtInlineSeamComment(for instantiable: Instantiable, seams: SeamResolution) -> String? {
		guard instantiable.generatesDependencyTree,
		      seams.foreignSeams[instantiable.concreteInstantiable] == nil,
		      !seams.generatedSeams.contains(instantiable.concreteInstantiable)
		else { return nil }
		guard !seams.seamsBuiltInline.contains(instantiable.concreteInstantiable) else {
			return "// Built inline, not with the initializer SafeDI generates for `\(instantiable.concreteInstantiable.asSource)`, so that no builder keeps a forwarded value alive that nothing here reads."
		}
		return "// Built inline: SafeDI does not know which module declares `\(instantiable.concreteInstantiable.asSource)`, so this tree cannot call the initializer SafeDI generates for it."
	}
}
