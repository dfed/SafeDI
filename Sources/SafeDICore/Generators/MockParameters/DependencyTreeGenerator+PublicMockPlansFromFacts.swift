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
	/// The plan of the public mock of each of `types`, declared with `generateMock: .public` among this generator's
	/// declarations, as its module computes it, reduced to what a calling module reads.
	func publicMockPlans(ofOwnTypes types: [TypeDescription]) async -> PublicMockPlans {
		var plans = PublicMockPlans()
		for (type, result) in await ownPublicMockPlans(ofTypes: types).resultsByType {
			switch result {
			case let .success(plan):
				plans.add(plan: plan.map(StoredPublicMockPlan.init), of: type)
			case let .failure(error):
				plans.add(error: error, of: type)
			}
		}
		return plans
	}

	/// The plan of the public mock of each of `types`, declared with `generateMock: .public` among this generator's
	/// declarations, as its module computes it: each type's mock root is promoted as `generateMockCode` promotes it, and
	/// the plans are read from facts worked out once for all of the roots (`MockParameterFacts`), so a plan adds what the
	/// mock itself takes and no world. The mock scopes, the context and the facts of the records are made once too; nothing
	/// outlives the call.
	///
	/// A type has no plan where the callers' view (`callersViewPlans(ofOwnTypes:)`), which reads fewer declarations than the
	/// module's own run, holds an erased instantiator whose first generic argument is not the forwarded properties of the
	/// type it builds. The checks of the module's mock roots together (fills, `@Sendable` captures, cycle labels) are the
	/// declaring module's run's, which reports them.
	func ownPublicMockPlans(ofTypes types: [TypeDescription]) async -> OwnPublicMockPlans {
		var plans = OwnPublicMockPlans()
		var receivedPropertiesCache = ReceivedPropertiesCache()
		var foreignPublicMockPlans = PublicMockPlans()
		let mockScopes: MockScopes
		do {
			mockScopes = try await self.mockScopes(additionalMocksToGenerate: [], mockEmittingModule: emittingModuleToCheck, receivedPropertiesCache: &receivedPropertiesCache, foreignPublicMockPlans: &foreignPublicMockPlans)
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
				if promoted.scopeTreeChecks.holdsOwnHoleSite {
					plans.resultsByType[type] = try .success(publicMockPlanFromWorld(ofRoot: promoted, mockDefaults: mockScopes.flatParameterMockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts))
				} else {
					promotedRoots.append(promoted)
				}
			} catch {
				plans.resultsByType[type] = .failure(error)
			}
		}
		for plan in publicMockPlansFromFacts(ofRoots: promotedRoots, mockDefaults: mockScopes.flatParameterMockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts) {
			plans.resultsByType[plan.instantiable.concreteInstantiable] = .success(plan)
		}
		return plans
	}

	/// The plans of the public mocks `promotedRoots`, none of which takes a builder for a place, but those whose tree holds an
	/// erased instantiator that forwards other properties than its type does.
	private func publicMockPlansFromFacts(
		ofRoots promotedRoots: [PromotedMockRoot],
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) -> [OwnPublicMockPlan] {
		guard !promotedRoots.isEmpty else { return [] }
		let facts = MockParameterFacts(roots: promotedRoots.map(\.worldRoot), recordFacts: &recordFacts)
		let publicFacts = PublicMockParameterFacts(facts: facts, context: publicMockContext)
		let erasedInstantiatorErrors = facts.erasedInstantiatorForwardedPropertiesMismatches(declaredTypeNames: declaredTypeNames)
		var named = [(position: Int, instantiable: Instantiable, parameters: MockRootParameters, plan: PublicMockPlan)]()
		var labelsOfReceivers = Set<String>()
		for (position, promoted) in promotedRoots.enumerated() where erasedInstantiatorErrors.isEmpty || !facts.builtNodes(ofRoot: position).contains(where: { erasedInstantiatorErrors[$0.edge] != nil }) {
			let instantiable = promoted.instantiable
			let names = facts.names(ofRoot: position, instantiable: instantiable, spelledAs: promoted.allReceived, surfacedByPublicMockCalls: [])
			let parameters = PublicMockParameterFacts.parameters(of: instantiable, names: names, builders: nil, mockDefaults: mockDefaults)
			let plan = publicFacts.plan(ofRoot: position, instantiable: instantiable, names: names, parameters: parameters)
			labelsOfReceivers.formUnion(PublicMockParameterFacts.labelsATierOmits(of: plan))
			named.append((position, instantiable, parameters, plan))
		}
		let receivers = publicFacts.receivers(ofLabels: labelsOfReceivers)
		return named.map { publicFacts.ownPlan(ofRoot: $0.position, instantiable: $0.instantiable, plan: $0.plan, parameters: $0.parameters, receivers: receivers) }
	}

	/// The plan of the public mock `promoted`, which takes builders for the places of its tree, read from its world, or `nil`
	/// where its world does not name it.
	private func publicMockPlanFromWorld(
		ofRoot promoted: PromotedMockRoot,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) throws -> OwnPublicMockPlan? {
		let instantiable = promoted.instantiable
		var worldsBuiltWhole = 0
		guard case var .leftUnbuilt(named) = UnbuiltMockRoot.namedFromWorld(
			promoted,
			flatParameterMockDefaults: mockDefaults,
			declaredTypeNames: declaredTypeNames,
			scansForErasedInstantiators: true,
			foreignPublicMockTypes: Set(seams.foreignPublicMocks.keys),
			join: nil,
			answersPublicMockRoot: true,
			worldsBuiltWhole: &worldsBuiltWhole,
			recordFacts: &recordFacts,
		) else { return nil }
		// A root whose scopes hold a call omitting a parameter has its world asked which calls omit what, as the module's own
		// run asks it, so the plan's parameters on no tier name the omissions callers report.
		if promoted.scopeTreeChecks.holdsCallOmittingParameter {
			named.omittingPublicMockCalls = TierOmissionsFromFacts.publicMockTierOmissionsAndOmittingCalls(world: Self.world(of: promoted)).omittingCalls
		}
		let builders = try publicMockBuilders(of: instantiable, unbuilt: named, mockDefaults: mockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts)
		return Self.publicMockOfWorld(of: instantiable, unbuilt: named, builders: builders, mockDefaults: mockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts).ownPlan
	}
}
