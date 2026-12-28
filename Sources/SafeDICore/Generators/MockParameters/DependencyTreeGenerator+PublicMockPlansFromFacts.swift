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

/// The plan of each public mock of a generator's own types, or the error computing it threw, or `nil` where the
/// generator's declarations give it none.
struct OwnPublicMockPlans: Sendable {
	/// The plan of `type`'s public mock; throws what computing it threw.
	func plan(of type: TypeDescription) throws -> OwnPublicMockPlan? {
		try resultsByType[type]?.get()
	}

	fileprivate(set) var resultsByType = [TypeDescription: Result<OwnPublicMockPlan?, any Error>]()
}

extension DependencyTreeGenerator {
	/// Adds to `plans` the plan of the public mock of each of `types`, declared with `generateMock: .public` among this
	/// generator's declarations by the module `declaringModule`, as that module computes it, reduced to what a calling
	/// module reads: each the plan or the error computing it threw.
	/// - Parameters:
	///   - asStored: Whether each plan is read as the module's file would hold it (`ForeignPublicMock.readsComputedPlansAsStored`).
	///   - plans: The plans the calling generator holds, which this reads and adds those it computes of other modules to: a
	///     plan depends on what its own module sees, never on the module that asks for it, and starting with none would
	///     compute the mocks of every module beneath this one again for each module above it.
	func computePublicMockPlans(ofOwnTypes types: [TypeDescription], declaredBy declaringModule: ModuleIdentity, asStored: Bool, into plans: inout PublicMockPlans) async {
		for (type, result) in await ownPublicMockPlans(ofTypes: types, foreignPublicMockPlans: &plans).resultsByType {
			plans.add(result.map { $0.map { asStored ? StoredPublicMockPlan($0).asItsModulesFileHoldsIt() : StoredPublicMockPlan($0) } }, of: type, declaredBy: declaringModule)
		}
	}

	/// The plan of the public mock of each of `types`, declared with `generateMock: .public` among this generator's
	/// declarations, as its module computes it: each type's mock root is promoted as `generateMockCode` promotes it, and
	/// the plans are read from facts worked out once for all of the roots (`MockParameterFacts`), so a plan adds what the
	/// mock itself takes and no world. The mock scopes, the context and the facts of the records are made once too; nothing
	/// outlives the call.
	///
	/// A type has no plan where the callers' view (`callersViewPlans(ofOwnTypes:foreignPublicMockPlans:)`), which reads fewer declarations than the
	/// module's own run, holds an erased instantiator whose first generic argument is not the forwarded properties of the
	/// type it builds. The checks of the module's mock roots together (fills, `@Sendable` captures, cycle labels) are the
	/// declaring module's run's, which reports them.
	/// - Parameter foreignPublicMockPlans: The plans of the public mocks of other modules the caller has computed, which this
	///   reads and adds to.
	func ownPublicMockPlans(ofTypes types: [TypeDescription], foreignPublicMockPlans: inout PublicMockPlans) async -> OwnPublicMockPlans {
		var plans = OwnPublicMockPlans()
		var receivedPropertiesCache = ReceivedPropertiesCache()
		let mockScopes: MockScopes
		do {
			mockScopes = try await self.mockScopes(additionalMocksToGenerate: [], servesPublicMockRootsAlone: true, mockEmittingModule: emittingModuleToCheck, receivedPropertiesCache: &receivedPropertiesCache, foreignPublicMockPlans: &foreignPublicMockPlans)
		} catch {
			for type in types {
				plans.resultsByType[type] = .failure(error)
			}
			return plans
		}
		let publicMockContext = makePublicMockContext(proof: ownAccessProof().proof)
		// The facts of the records, made once for this generator's run, as `generateMockCode` makes a module's once for all its
		// mock roots (`moduleRecordFacts`): each is keyed by its record, which the mock scopes hold.
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		GenerationWork.record(1, by: .makingRecordFactsStoreOfARun)
		var childrenRequiringEachOtherValidation = ChildrenRequiringEachOtherValidation()
		var promotedTreesValidation = PromotedTreesValidation()
		var recordsWithValidatedDeclarations = Set<ObjectIdentifier>()
		var promotedRoots = [PromotedMockRoot]()
		for type in types {
			plans.resultsByType[type] = .success(nil)
			guard let declaredInstantiable = typeDescriptionToFulfillingInstantiableMap[type], declaredInstantiable.generateMock == .public else { continue }
			let rootMockScopes = mockScopes.forMockRoot(declaredInstantiable)
			guard let scope = rootMockScopes.typeDescriptionToScopeMap[declaredInstantiable.concreteInstantiable], let rootRecord = rootMockScopes.frozenScopeMap.record(of: scope) else { continue }
			do {
				let promoted = try await promoteMockRoot(
					for: mockRootInstantiable(for: declaredInstantiable, scope: scope),
					scope: scope,
					rootRecord: rootRecord,
					generatedMockReason: .generateMock,
					mockScopes: rootMockScopes,
					publicMockContext: publicMockContext,
					// The mock promotes what the declaring module can construct, as that module's own run decided it, so the plan
					// is of the mock that run generates. That run checked its constructions.
					emittingModule: emittingModuleToCheck,
					checksConstructions: false,
					receivedPropertiesCache: &receivedPropertiesCache,
					childrenRequiringEachOtherValidation: &childrenRequiringEachOtherValidation,
					promotedTreesValidation: &promotedTreesValidation,
					recordsWithValidatedDeclarations: &recordsWithValidatedDeclarations,
				)
				promotedRoots.append(promoted)
			} catch {
				plans.resultsByType[type] = .failure(error)
			}
		}
		addPlans(ofRoots: promotedRoots, mockDefaults: mockScopes.flatParameterMockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts, to: &plans)
		return plans
	}

	/// Adds to `plans` the plan of each of the public mocks `promotedRoots`, or the error its builders throw, but for those
	/// whose tree holds an erased instantiator that forwards other properties than its type does.
	private func addPlans(
		ofRoots promotedRoots: [PromotedMockRoot],
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
		to plans: inout OwnPublicMockPlans,
	) {
		guard !promotedRoots.isEmpty else { return }
		let places = PublicMockPlacesWorld(ofPublicMocksAmong: promotedRoots, recordFacts: &recordFacts)
		let facts = MockParameterFacts(roots: promotedRoots.map(\.worldRoot), startsByRoot: places?.startsByRoot ?? [:], recordFacts: &recordFacts)
		let publicFacts = PublicMockParameterFacts(facts: facts, context: publicMockContext)
		let erasedInstantiatorErrors = facts.erasedInstantiatorForwardedPropertiesMismatches(declaredTypeNames: declaredTypeNames)
		var named = [(position: Int, instantiable: Instantiable, parameters: MockRootParameters, plan: PublicMockPlan)]()
		var labelsOfReceivers = Set<String>()
		for (position, promoted) in promotedRoots.enumerated() where erasedInstantiatorErrors.isEmpty || !facts.builtNodes(ofRoot: position).contains(where: { erasedInstantiatorErrors[$0.edge.key] != nil }) {
			let instantiable = promoted.instantiable
			let names = facts.names(ofRoot: position, instantiable: instantiable, spelledAs: promoted.allReceived, surfacedByPublicMockCalls: [])
			do {
				let builders = try publicMockBuilders(of: instantiable, atRoot: position, names: names, publicFacts: publicFacts, places: places, mockDefaults: mockDefaults)
				let parameters = PublicMockParameterFacts.parameters(of: instantiable, names: names, builders: builders, mockDefaults: mockDefaults)
				let plan = publicFacts.plan(ofRoot: position, instantiable: instantiable, names: names, parameters: parameters)
				labelsOfReceivers.formUnion(PublicMockParameterFacts.labelsATierOmits(of: plan))
				named.append((position, instantiable, parameters, plan))
			} catch {
				plans.resultsByType[instantiable.concreteInstantiable] = .failure(error)
			}
		}
		let receivers = publicFacts.receivers(ofLabels: labelsOfReceivers)
		for mock in named {
			plans.resultsByType[mock.instantiable.concreteInstantiable] = .success(publicFacts.ownPlan(ofRoot: mock.position, instantiable: mock.instantiable, plan: mock.plan, parameters: mock.parameters, receivers: receivers))
		}
	}
}
