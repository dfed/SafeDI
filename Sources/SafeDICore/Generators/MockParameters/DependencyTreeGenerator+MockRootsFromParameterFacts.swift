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

extension DependencyTreeGenerator {
	/// The module's mock roots, each named from facts worked out once for all of them, with what the module reports and
	/// stores of them.
	struct MockRootsFromParameterFacts {
		var roots = [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot, promoted: PromotedMockRoot)]()
		/// The first error of each root that has one, in the order of the roots.
		var errors = [DependencyTreeGeneratorError]()
		/// The plan of each of the module's own public mocks, which its module info carries.
		var ownPublicMockPlans = [TypeDescription: OwnPublicMockPlan]()
		/// The types another module declares a public mock of that the module's mocks build inline.
		let foreignPublicMockTypesBuiltInline: Set<TypeDescription>
		/// The values each mocked type's tree provides that a call of another module's public mock leaves out.
		var publicMockTierOmissionsByMockedType = [TypeDescription: [ScopeGenerator.PublicMockTierOmission]]()
	}

	/// The module's mock roots and what the bodies of its types bind for each (`MockTypeBodies`), or `nil` where the module
	/// holds something those bodies do not build: its mocks are then laid out from their node records, whose roots are named
	/// from their worlds.
	///
	/// No world is built for a root: its parameters, a public mock's findings and the plan its module stores are read from
	/// the facts of the module's declarations (`MockParameterFacts`), so what a root adds is what it writes itself.
	func mockRootsFromParameterFacts(
		_ promotedMockRoots: [(instantiable: Instantiable, promoted: PromotedMockRoot, isDeclaredInCurrentModule: Bool)],
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		closedWays: inout DependencyTreeGeneratorError.FillFinding.ClosedWays?,
		publicMockContext: PublicMockContext?,
		foreignPublicMockPlans: inout PublicMockPlans,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
		worldAnswersFold: inout TypeFactsWorldAnswersFold,
	) async throws -> (roots: MockRootsFromParameterFacts, bound: MockTypeBodies.BoundRoots)? {
		let places = publicMockContext == nil ? nil : PublicMockPlacesWorld(ofPublicMocksAmong: promotedMockRoots.map(\.promoted), recordFacts: &recordFacts)
		let facts = MockParameterFacts(roots: promotedMockRoots.map(\.promoted.worldRoot), startsByRoot: places?.startsByRoot ?? [:], recordFacts: &recordFacts)
		guard facts.graph.nodes.allSatisfy(MockTypeBodies.supports) else { return nil }
		let publicFacts = promotedMockRoots.contains { $0.instantiable.generateMock == .public } ? publicMockContext.map { PublicMockParameterFacts(facts: facts, context: $0) } : nil
		let unpassableCycleLabels = MockRootsOfUnpassableCycleLabels(worldRoots: promotedMockRoots.map(\.promoted.worldRoot), asks: promotedMockRoots.map(\.promoted.scopeTreeChecks.asksWorldForCycleLabels), declarations: facts.graph, recordFacts: &recordFacts)
		let erasedInstantiatorErrors = facts.erasedInstantiatorForwardedPropertiesMismatches(declaredTypeNames: declaredTypeNames)
		let haveFillFindings = facts.haveFillFindings(callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, declaredTypeNames: declaredTypeNames)

		// Each root's names, or its error, first, so that the receivers the public mocks' findings and plans name are listed
		// once for all of them.
		// No result stands for a root that one of its fills refuses: what is wrong with the fills of all of them is one error,
		// each part reported once (`fillErrors(ofMockRoots:besides:compilesGeneratedMocks:recordFacts:)`).
		var namedRoots = [Result<NamedMockRoot, DependencyTreeGeneratorError>?](repeating: nil, count: promotedMockRoots.count)
		var recordedFillFindings = [FillFindingsFromFacts.Recorded]()
		// The roots whose own worlds decline to judge their fills, which are judged together.
		var positionsToJudgeTogether = [Int]()
		var labelsOfReceivers = Set<String>()
		func nameRoot(at position: Int, mayHoldFillFindings: Bool) throws {
			let root = promotedMockRoots[position]
			do {
				let named = try namedMockRoot(root.promoted, at: position, facts: facts, publicFacts: publicFacts, places: places, mayHoldUnpassableCycleLabel: unpassableCycleLabels.mayHoldLabel[position], erasedInstantiatorErrors: erasedInstantiatorErrors, flatParameterMockDefaults: flatParameterMockDefaults, mayHoldFillFindings: mayHoldFillFindings, closedWays: &closedWays, recordFacts: &recordFacts, worldAnswersFold: &worldAnswersFold)
				// An internal mock takes one builder for the places of one hole type that its calls pass up, so what those places
				// forward is compared, as where a root is named from its own world.
				if let error = DependencyTreeGeneratorError.reportingAll(of: Self.passedUpPlacesForwardingOtherValuesErrors(of: root.instantiable, places: root.promoted.scopeTreeChecks.passedUpPlacesToCompare, instantiables: typeDescriptionToFulfillingInstantiableMap, declaredTypeNames: declaredTypeNames)) {
					throw error
				}
				if let publicMock = named.publicMock {
					labelsOfReceivers.formUnion(publicMock.omittedParameters.map(\.property.label))
					if root.isDeclaredInCurrentModule {
						labelsOfReceivers.formUnion(PublicMockParameterFacts.labelsATierOmits(of: publicMock.plan))
					}
				}
				namedRoots[position] = .success(named)
			} catch let refused as RefusedForFills {
				if let recorded = refused.recorded {
					recordedFillFindings.append(recorded)
				} else {
					positionsToJudgeTogether.append(position)
				}
			} catch let error as DependencyTreeGeneratorError {
				namedRoots[position] = .failure(error)
			}
		}
		for position in promotedMockRoots.indices {
			// Once the module's trees throw, nothing reads its mocks.
			try Task.checkCancellation()
			try nameRoot(at: position, mayHoldFillFindings: haveFillFindings[position])
		}
		let judgedTogether = fillJudgement(ofMockRoots: positionsToJudgeTogether.map { (instantiable: promotedMockRoots[$0].instantiable, scope: promotedMockRoots[$0].promoted.worldRoot) }, compilesGeneratedMocks: compilesGeneratedMocks, recordFacts: &recordFacts)
		if let recorded = judgedTogether.recorded {
			recordedFillFindings.append(recorded)
		}
		for index in judgedTogether.positionsOfRootsWithoutFindings {
			try nameRoot(at: positionsToJudgeTogether[index], mayHoldFillFindings: false)
		}
		let receivers = publicFacts?.receivers(ofLabels: labelsOfReceivers)

		let callersPlans = await callersViewPlans(ofOwnTypes: promotedMockRoots.map(\.instantiable).filter { $0.generateMock == .public }.map(\.concreteInstantiable), foreignPublicMockPlans: &foreignPublicMockPlans)

		// Made once, where a plan first differs from its callers' view, for the parameters of every public mock.
		var receiversOfParameters: PublicMockReceivers?
		let foreignPublicMocks = seams.foreignPublicMocks
		var roots = MockRootsFromParameterFacts(
			foreignPublicMockTypesBuiltInline: foreignPublicMocks.isEmpty ? [] : Set(facts.graph.nodes.lazy.map(\.scope.instantiable.concreteInstantiable).filter { foreignPublicMocks[$0] != nil }),
		)
		for (position, (root, namedRoot)) in zip(promotedMockRoots, namedRoots).enumerated() {
			guard let namedRoot else { continue }
			let instantiable = root.instantiable
			do {
				let named = try namedRoot.get()
				if let publicMock = named.publicMock, let publicFacts, let receivers {
					var findings = publicMock.enclosingTypeFindings ?? publicFacts.findings(ofRoot: position, instantiable: instantiable, omittedParameters: publicMock.omittedParameters, receivers: receivers)
					if findings.isEmpty, let callersPlans, let finding = try callersViewFinding(
						of: instantiable,
						ownPlan: publicMock.plan,
						callersPlans: callersPlans,
						typesReceiving: { labels in
							let receivers: PublicMockReceivers
							if let receiversOfParameters {
								receivers = receiversOfParameters
							} else {
								// A root with an error publishes no parameters; the error is reported where the root is written.
								var labelsOfParameters = Set<String>()
								for case let .success(named) in namedRoots {
									labelsOfParameters.formUnion(named.publicMock?.plan.parameters.map(\.name) ?? [])
								}
								receivers = publicFacts.receivers(ofLabels: labelsOfParameters)
							}
							receiversOfParameters = receivers
							return labels.sorted().flatMap { label in
								receivers.receivers(ofRoot: position, instantiable: instantiable, label: label).filter { $0.dependency.property.label == label }.map(\.declaringType)
							}
						},
					) {
						findings.append(finding)
					}
					guard findings.isEmpty else {
						roots.errors.append(.publicMockCannotBeGenerated(findings))
						continue
					}
					if root.isDeclaredInCurrentModule {
						roots.ownPublicMockPlans[instantiable.concreteInstantiable] = publicFacts.ownPlan(ofRoot: position, instantiable: instantiable, plan: publicMock.plan, parameters: publicMock.parameters, receivers: receivers)
					}
				}
				if facts.rootsThatMayOmitProvidedValues.contains(position) {
					// Which value a call would be handed depends on the route to it, so the root's own world is asked.
					roots.publicMockTierOmissionsByMockedType[instantiable.concreteInstantiable] = TierOmissionsFromFacts.publicMockTierOmissionsAndOmittingCalls(world: UnbuiltMockRoot.worldBuiltWhole(of: root.promoted.worldRoot, recordFacts: &recordFacts)).omissions
				}
				roots.roots.append((instantiable: instantiable, unbuilt: named.unbuilt, promoted: root.promoted))
			} catch let error as DependencyTreeGeneratorError {
				roots.errors.append(error)
			}
		}
		roots.errors += fillErrors(ofMockRoots: [], besides: recordedFillFindings, compilesGeneratedMocks: compilesGeneratedMocks, recordFacts: &recordFacts)
		// The bodies number the places their loops enter in type order, whatever order the roots were promoted in.
		let rootsInTypeOrder = roots.roots.map { (instantiable: $0.instantiable, unbuilt: $0.unbuilt) }.sorted { $0.instantiable.concreteInstantiable < $1.instantiable.concreteInstantiable }
		return MockTypeBodies.BoundRoots(rootsInTypeOrder).map { (roots: roots, bound: $0) }
	}

	/// Reports what the fills of `promoted`'s calls cannot do, judged from its own world: whether an argument of a call's
	/// caller answers a fill's read depends on the route to the call. Asked only of a root the module's declarations find
	/// something of (`MockParameterFacts.haveFillFindings(callerModule:compilesGeneratedMocks:declaredTypeNames:)`). A world
	/// that declines to judge its fills leaves them to one world of every such root, since a finding there is one of a route
	/// from at least one of them, and all of them are reported as one error.
	private func validateFills(ofMockRoot promoted: PromotedMockRoot, closedWays: inout DependencyTreeGeneratorError.FillFinding.ClosedWays?, recordFacts: inout TypeFactsRecordFacts.ByRecord) throws {
		let world = UnbuiltMockRoot.worldBuiltWhole(of: promoted.worldRoot, recordFacts: &recordFacts)
		switch FillFindingsFromFacts.report(in: world, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, declaredTypeNames: declaredTypeNames) {
		case let .findings(recorded?):
			throw RefusedForFills(recorded: recorded.namingShortestWays(readFrom: &closedWays))
		case .findings(nil):
			break
		case .declined:
			throw RefusedForFills(recorded: nil)
		}
	}

	/// What the fills of a mock root's calls cannot do, which every such root of the module reports together.
	private struct RefusedForFills: Error {
		/// The findings, or `nil` where the root's own world declines to judge its fills.
		let recorded: FillFindingsFromFacts.Recorded?
	}

	/// A mock root named from the facts, and what a public mock's findings and plan are read from.
	private struct NamedMockRoot {
		let unbuilt: UnbuiltMockRoot
		let publicMock: PublicMock?

		struct PublicMock {
			let parameters: MockRootParameters
			let enclosingTypeFindings: [PublicMockFinding]?
			let omittedParameters: [PublicMockParameterFacts.OmittedParameter]
			let plan: PublicMockPlan
		}
	}

	/// Throws the error of the first of `nodes`, the nodes a mock's tree builds in order, that `errors` holds one for by its `Edge.key`.
	static func validateErasedInstantiators(
		amongNodes nodes: @autoclosure () -> [MockParameterFacts.BuiltNode],
		errors: [Int64: ErasedInstantiatorForwardedPropertiesMismatchError],
	) throws {
		guard !errors.isEmpty, let error = nodes().lazy.compactMap({ errors[$0.edge.key] }).first else { return }
		throw error
	}

	/// The root `promoted`, the one at `position` of the roots of `facts`, named from them, or the first error of its tree.
	private func namedMockRoot(
		_ promoted: PromotedMockRoot,
		at position: Int,
		facts: MockParameterFacts,
		publicFacts: PublicMockParameterFacts?,
		places: PublicMockPlacesWorld?,
		mayHoldUnpassableCycleLabel: Bool,
		erasedInstantiatorErrors: [Int64: ErasedInstantiatorForwardedPropertiesMismatchError],
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		mayHoldFillFindings: Bool,
		closedWays: inout DependencyTreeGeneratorError.FillFinding.ClosedWays?,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
		worldAnswersFold: inout TypeFactsWorldAnswersFold,
	) throws -> NamedMockRoot {
		let instantiable = promoted.instantiable
		if mayHoldUnpassableCycleLabel, let unpassableCycleLabels = Self.worldAnswersCountingQuestions(of: promoted, boundProperties: promoted.allReceived, instancesReadThroughWrapperParameters: [], fold: &worldAnswersFold, leavesSendableCaptureToTree: true, comparesWithFold: false)?.unpassableCycleLabels {
			try Self.validateCycleLabelsArePassable(unpassableCycleLabels)
		}
		try Self.validateErasedInstantiators(amongNodes: facts.builtNodes(ofRoot: position), errors: erasedInstantiatorErrors)
		// Before a public mock's builders, which are read as if every fill could be made: a fill that builds again what the
		// called library is building leaves a place those builders cannot name.
		if mayHoldFillFindings {
			try validateFills(ofMockRoot: promoted, closedWays: &closedWays, recordFacts: &recordFacts)
		}
		let isPublicMock = instantiable.generateMock == .public
		let names = facts.names(ofRoot: position, instantiable: instantiable, spelledAs: promoted.allReceived, surfacedByPublicMockCalls: isPublicMock ? [] : promoted.surfacedByPublicMockCalls)
		var unbuilt = UnbuiltMockRoot(
			instantiable,
			worldRoot: MockWorldRoot(scope: promoted.worldRoot, receivesPassedNil: promoted.receivesPassedNil),
			names: names,
			rootLevelNodes: facts.rootLevelNodes[position],
			children: facts.rootChildren[position],
			receiverModulesByLabel: isPublicMock ? publicFacts?.receiverModulesByLabel(ofRoot: position) : nil,
			flatParameterMockDefaults: flatParameterMockDefaults,
		)
		guard isPublicMock, let publicFacts else { return NamedMockRoot(unbuilt: unbuilt, publicMock: nil) }
		let builders = try publicMockBuilders(of: instantiable, atRoot: position, names: names, publicFacts: publicFacts, places: places, mockDefaults: flatParameterMockDefaults)
		if let builders {
			unbuilt = unbuilt.takingBuilders(builders, of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults)
		}
		let parameters = PublicMockParameterFacts.parameters(of: instantiable, names: names, builders: builders, mockDefaults: flatParameterMockDefaults)
		return NamedMockRoot(
			unbuilt: unbuilt,
			publicMock: NamedMockRoot.PublicMock(
				parameters: parameters,
				enclosingTypeFindings: publicFacts.enclosingTypeFindings(of: instantiable),
				omittedParameters: publicFacts.omittedRequiredParameters(ofRoot: position, instantiable: instantiable, parameters: parameters),
				plan: publicFacts.plan(ofRoot: position, instantiable: instantiable, names: names, parameters: parameters),
			),
		)
	}

	/// The builders the public mock of `instantiable`, the root at `index` of the roots of `publicFacts`, takes for the
	/// places of its own tree, or `nil` where it holds none.
	func publicMockBuilders(
		of instantiable: Instantiable,
		atRoot index: Int,
		names: MockParameterFacts.RootNames,
		publicFacts: PublicMockParameterFacts,
		places: PublicMockPlacesWorld?,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
	) throws -> ShapedBuilders? {
		guard let places, let tree = places.treesByRoot[index] else { return nil }
		return try publicMockBuilders(
			of: instantiable,
			names: names,
			childrenInBuildOrder: MockLowering.LevelNode.childrenInBuildOrder(of: publicFacts.facts.rootLevelNodes[index]),
			tree: tree,
			in: places,
			mockDefaults: mockDefaults,
			publicMockContext: publicFacts.context,
			namesMemberBindings: false,
			planParameters: { builders in
				let parameters = PublicMockParameterFacts.parameters(of: instantiable, names: names, builders: builders, mockDefaults: mockDefaults)
				return publicFacts.plan(ofRoot: index, instantiable: instantiable, names: names, parameters: parameters).parameters
			},
		)
	}
}

extension UnbuiltMockRoot {
	/// The root of `instantiable`, named from the facts of the module's mock roots, as the bodies of its types build it.
	/// - Parameters:
	///   - rootLevelNodes: What the mocked type builds itself, in build order.
	///   - children: The same nodes that have a property, each with the loop of builders it is on.
	///   - receiverModulesByLabel: For a public mock, the modules of the types that receive each label.
	init(
		_ instantiable: Instantiable,
		worldRoot: MockWorldRoot,
		names: MockParameterFacts.RootNames,
		rootLevelNodes: [MockLowering.LevelNode],
		children: [MockParameterFacts.RootChild],
		receiverModulesByLabel: ScopeGenerator.ReceiverModules?,
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
	) {
		self = Self(
			worldRoot: worldRoot,
			namedFrom: nil,
			treeNames: names.treeNames,
			inputs: names.inputs,
			childrenInBuildOrder: children.map(\.property),
			loopsOfChildren: children.map(\.loop),
			inlinePositionsOfChildren: children.map(\.inlinePosition),
			signature: ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: names.treeNames, inputs: names.inputs),
			rootLevelNodes: rootLevelNodes,
			loopMembersBoundNowhere: [],
			foreignPublicMockTypesBuiltInline: [],
			rowsDeclaration: nil,
			receiverModulesByLabel: receiverModulesByLabel,
		)
	}
}

extension MockLowering.LevelNode {
	/// The properties a mocked type that builds `nodes` builds or renames itself, in the order it does.
	fileprivate static func childrenInBuildOrder(of nodes: [Self]) -> [Property] {
		nodes.compactMap { node in
			switch node {
			case let .property(property, isUnavailableDependency: false), let .alias(property):
				property
			case .property(_, isUnavailableDependency: true), .other:
				nil
			}
		}
	}
}
