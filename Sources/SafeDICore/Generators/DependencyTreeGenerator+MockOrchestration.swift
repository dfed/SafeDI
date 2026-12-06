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
	/// Generates mock code for all `@Instantiable` types. A mock keeps its local functions inlinable, where a seam’s tree
	/// does not (`LocalFunctionInlining`).
	/// - Parameter publicMockContext: The context the module's public mocks share (`makePublicMockContext()`), or `nil`
	///   when the module declares no public mock.
	func generateMockCode(
		mockConditionalCompilation: String?,
		currentModuleSourceFilePaths: Set<String>?,
		additionalMocksToGenerate: Set<String>,
		storesPublicMockPlans: Bool,
		publicMockContext: PublicMockContext?,
	) async throws -> MockGenerationResult {
		// Which builders spell their type's `mockAttributes` is a fact of the whole module, read by every mock's lowering.
		let builderAttributesByType = MockBuilderIsolation.builderAttributes(among: typeDescriptionToFulfillingInstantiableMap, additionalMocksToGenerate: additionalMocksToGenerate).builderAttributesByType
		guard !builderAttributesByType.isEmpty else {
			return try await generateMockCodeChoosingRecords(
				mockConditionalCompilation: mockConditionalCompilation,
				currentModuleSourceFilePaths: currentModuleSourceFilePaths,
				additionalMocksToGenerate: additionalMocksToGenerate,
				storesPublicMockPlans: storesPublicMockPlans,
				publicMockContext: publicMockContext,
			)
		}
		return try await bindingBuilderAttributes(builderAttributesByType) {
			try await generateMockCodeChoosingRecords(
				mockConditionalCompilation: mockConditionalCompilation,
				currentModuleSourceFilePaths: currentModuleSourceFilePaths,
				additionalMocksToGenerate: additionalMocksToGenerate,
				storesPublicMockPlans: storesPublicMockPlans,
				publicMockContext: publicMockContext,
			)
		}
	}

	/// Runs `body` with `builderAttributesByType` bound for the mocks' lowering (`MockBuilderIsolation`). The async
	/// `withValue` call stays out of line and unoptimized: Swift 6.2.4's release builds abort in `swift_task_dealloc`
	/// ("freed pointer was not the last allocation") where it is inlined into a frame beside the nested async `withValue`
	/// calls `generateMockCodeChoosingRecords` makes, as the graph fuzzer's long run's and fold checks' bindings do.
	@inline(never) @_optimize(none)
	private func bindingBuilderAttributes<Result>(_ builderAttributesByType: [TypeDescription: String], _ body: () async throws -> Result) async rethrows -> Result {
		try await MockBuilderIsolation.$builderAttributesByType.withValue(builderAttributesByType) {
			try await body()
		}
	}

	/// `generateMockCode(mockConditionalCompilation:currentModuleSourceFilePaths:additionalMocksToGenerate:storesPublicMockPlans:publicMockContext:)`
	/// with the module's isolated builders set, kept out of line so that its nested async `withValue` calls are never inlined
	/// into one frame with `bindingBuilderAttributes(_:_:)`'s (Swift 6.2.4, "freed pointer was not the last allocation").
	@inline(never)
	private func generateMockCodeChoosingRecords(
		mockConditionalCompilation: String?,
		currentModuleSourceFilePaths: Set<String>?,
		additionalMocksToGenerate: Set<String>,
		storesPublicMockPlans: Bool,
		publicMockContext: PublicMockContext?,
	) async throws -> MockGenerationResult {
		// The roots of the mock roots' worlds are recorded where a test observes node records or the mock worlds' sharing, or
		// mocks are laid out from them (`NodeRecordsObservation.laysOutMockRoots`), which a run lays out alike whether or not a
		// test observes it, and the tree names comparison reads the same roots (`MockTreeNamesObservation`).
		// safedi-mock-gate: the guard below takes the node-record path whenever NodeRecordsObservation.laysOutMockRoots is on.
		guard NodeRecordsObservation.observer != nil || MockWorldsTableObservation.observer != nil || MockWorldsRowsObservation.observer != nil || MockWorldSharingObservation.observer != nil || NodeRecordsObservation.laysOutMockRoots || MockTreeNamesObservation.observer != nil else {
			return try await generateMockCode(
				mockConditionalCompilation: mockConditionalCompilation,
				currentModuleSourceFilePaths: currentModuleSourceFilePaths,
				additionalMocksToGenerate: additionalMocksToGenerate,
				storesPublicMockPlans: storesPublicMockPlans,
				publicMockContext: publicMockContext,
				worldRootRecording: nil,
				promotionRecording: nil,
			)
		}
		// The root of each mock root's world, by mocked type: handed on through a task local, so that a run that neither
		// observes node records or the mock worlds' sharing nor lays mocks out from them threads nothing through the mock
		// roots' construction.
		let worldRootRecording = AsyncStream.makeStream(of: (mockedType: TypeDescription, worldRoot: MockWorldRoot).self)
		// What each mock root's promotion decides before its tree is built, which the tree names comparison reads.
		let promotionRecording = AsyncStream.makeStream(of: MockRootPromotion.self)
		return try await NodeRecordsObservation.$recordsMockWorldRoot.withValue(TaskLocalFunction { worldRootRecording.continuation.yield(($0, $1)) }) {
			try await MockTreeNamesObservation.$recordsMockRootPromotion.withValue(TaskLocalFunction { promotionRecording.continuation.yield($0) }) {
				try await generateMockCode(
					mockConditionalCompilation: mockConditionalCompilation,
					currentModuleSourceFilePaths: currentModuleSourceFilePaths,
					additionalMocksToGenerate: additionalMocksToGenerate,
					storesPublicMockPlans: storesPublicMockPlans,
					publicMockContext: publicMockContext,
					worldRootRecording: worldRootRecording,
					promotionRecording: promotionRecording,
				)
			}
		}
	}

	/// - Parameter worldRootRecording: Where the root of each mock root's world arrives, by mocked type, where a test
	///   observes node records.
	/// - Parameter promotionRecording: Where what each mock root's promotion decides arrives, where a test compares tree
	///   names.
	private func generateMockCode(
		mockConditionalCompilation: String?,
		currentModuleSourceFilePaths: Set<String>?,
		additionalMocksToGenerate: Set<String>,
		storesPublicMockPlans: Bool,
		publicMockContext: PublicMockContext?,
		worldRootRecording: (stream: AsyncStream<(mockedType: TypeDescription, worldRoot: MockWorldRoot)>, continuation: AsyncStream<(mockedType: TypeDescription, worldRoot: MockWorldRoot)>.Continuation)?,
		promotionRecording: (stream: AsyncStream<MockRootPromotion>, continuation: AsyncStream<MockRootPromotion>.Continuation)?,
	) async throws -> MockGenerationResult {
		var receivedPropertiesCache = ReceivedPropertiesCache()
		// The plans of the public mocks of other modules this module's mock trees call, computed once each.
		var foreignPublicMockPlans = PublicMockPlans()
		let mockScopes = try await mockScopes(
			additionalMocksToGenerate: additionalMocksToGenerate,
			publicMockRootsDeclaredIn: currentModuleSourceFilePaths,
			mockEmittingModule: emittingModuleToCheck,
			receivedPropertiesCache: &receivedPropertiesCache,
			foreignPublicMockPlans: &foreignPublicMockPlans,
		)
		let typeDescriptionToScopeMap = mockScopes.typeDescriptionToScopeMap
		let flatParameterMockDefaults = mockScopes.flatParameterMockDefaults
		// The mock scopes the plans of the module's own public mocks are built from, as each module that calls one computes
		// it, once built (`publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:)`).
		var ownPublicMockPlanScopes: MockScopes?

		// Create mock-root ScopeGenerators using the production Scope tree.
		var seen = Set<TypeDescription>()
		var childrenRequiringEachOtherValidation = ChildrenRequiringEachOtherValidation()
		var promotedTreesValidation = PromotedTreesValidation()
		var recordsWithValidatedDeclarations = Set<ObjectIdentifier>()
		var mockRoots = [(instantiable: Instantiable, scopeGenerator: ScopeGenerator)]()
		// Where node records lay mock roots out, the internal mock roots that need no generator tree, each with its
		// promotion, from which its tree is built after all where its records refuse it (`UnbuiltMockRoot`). A root whose
		// scopes hold a call the module's checks of calls could report keeps its tree (`MockRootTreeChecks.callsThatNeedTree`).
		let leavesTreesUnbuilt = NodeRecordsObservation.laysOutMockRoots && MockRootTreeSkipObservation.leavesTreesUnbuilt
		let foreignPublicMockTypes = Set(seams.foreignPublicMocks.keys)
		var unbuiltMockRoots = [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot, promoted: PromotedMockRoot)]()
		// The types with another module's public mock that the worlds of those roots build inline, which the check of
		// hand-written mocks named like such a mock reads beside the types the built trees reach.
		var foreignPublicMockTypesUnbuiltRootsBuildInline = Set<TypeDescription>()
		// The imports each mock root's file takes for the types its tree builds and the `Sendable` configuration types its
		// tree reads, by mocked type: folded over its world as soon as the mock root is accepted where node records lay it
		// out, and read from its tree otherwise (`MockRootTreeFacts`).
		var treeFactsByMockedType = [TypeDescription: MockRootTreeFacts]()
		// A root left with no tree folds them over its world, whatever the switch says, but where the module shares its mock
		// worlds: there its `Sendable` configuration types are folded with every other world's once the roots are accepted
		// (`TypeFactsSendableConfigurations.typeNames(ofWorldsRootedAt:folds:)`), and its imports are read once
		// the pre-pass has decided its world, from the shared graph where it is clean
		// (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:rowsVisited:)`) and folded over its world otherwise.
		var foldedFactsOfUnbuiltRoots = [TypeDescription: MockRootTreeFacts.Folded]()
		let foldsMockRootWorlds = NodeRecordsObservation.laysOutMockRoots
		// The imports and `Sendable` configuration types of a root whose tree is built, by its world, folded over it where
		// `foldsWorld`: a root that keeps its tree, and one built after its records refuse it, which reads only its imports
		// of them and reads them from its tree.
		let treeFactsOfWorld = { (worldRoot: ConstructionScope, instantiable: Instantiable, foldsWorld: Bool) in MockRootTreeFacts(worldRoot: worldRoot, of: instantiable, foldsWorld: foldsWorld) }
		// Each mock root that keeps its tree whose world names it, by mocked type, which the pre-pass names it with
		// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`): only where it runs.
		var treeMockRootsNamedFromWorld = [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)]()
		// Each world the pre-pass built whole to name a root that keeps its tree, named or refused, which the root's walk lays it
		// out from (`MockWorldRoot.worldBuiltWhole`), so the world is built once for both: one world per such root, held from
		// its naming to the end of this function.
		var worldsBuiltWholeOfTreeRoots = [TypeDescription: TypeFactsGraph]()
		// The roots that keep their trees and whose records refuse them, which build no world and are lowered by their
		// walks alone (`MockRootTreeChecks.buildsNoWorld`).
		var typesBuildingNoWorld = Set<TypeDescription>()
		// Why each mock root keeps its tree, by mocked type, only where a test compares the roots' names with those read from
		// per-type facts (`MockRootNamesFromFactsObservation`).
		let recordsTreeRootRefusals = MockRootNamesFromFactsObservation.observer != nil
		var treeRootRefusals = [TypeDescription: UnbuiltMockRoot.Refusal]()
		let keepsTreeWorldRoots = NodeRecordsObservation.sharesMockWorlds
		// Which checks of each mock root's tree can find anything in it, by mocked type (`MockRootTreeChecks`).
		var treeChecksByMockedType = [TypeDescription: MockRootTreeChecks]()
		// What each mock root's world finds of the values the tiers of the public mocks it calls omit
		// (`TierOmissionsFromFacts.publicMockTierOmissions(world:)`), in a module that calls another module's public mock.
		var publicMockTierOmissionsByMockedType = [TypeDescription: [ScopeGenerator.PublicMockTierOmission]]()
		// What each mock root's world answers of its tree's checks, where a test compares them with the tree.
		var worldAnswersByMockedType = [TypeDescription: MockRootWorldAnswers]()
		// What each declaration the mock roots' worlds reach shows of the questions their scopes ask their worlds, folded
		// once for the module (`TypeFactsWorldAnswersFold`).
		var worldAnswersFold = TypeFactsWorldAnswersFold()
		// The public mocks the module's own files declare, whose plans its module info carries.
		var ownPublicMockTypes = Set<TypeDescription>()
		// The plan of each of the module's own public mocks left unbuilt, read from its world, which its module stores
		// whether or not its records refuse it after.
		var ownPublicMockPlansOfWorlds = [TypeDescription: OwnPublicMockPlan]()
		// One memo for the mock roots, shared between them as `sharingBetweenMockRoots` says.
		var constructionMemo = ConstructionMemo(sharing: ConstructionMemo.sharingBetweenMockRoots)
		var mockRootErrors = [DependencyTreeGeneratorError]()
		// Skip types where generateMock is not enabled (unless explicitly listed
		// in additionalMocksToGenerate), duplicates, and types not in the scope map.
		// Types from dependent modules are skipped unless they appear in
		// additionalMocksToGenerate. When generateMock is true and a hand-written
		// mock exists, the generated mock calls through to the hand-written one
		// (which must have a different name specified by customMockName).
		var mockRootCandidates = typeDescriptionToFulfillingInstantiableMap.values
			.sorted(by: { $0.concreteInstantiable < $1.concreteInstantiable })
			.filter { instantiable in
				(instantiable.generatesMock || additionalMocksToGenerate.contains(instantiable.concreteInstantiable.asSource))
					&& seen.insert(instantiable.concreteInstantiable).inserted
			}
		// The memo oracle builds the mock roots in reverse order too; `mockRoots` is put back in type order below.
		if ConstructionMemoOracle.buildsMockRootsInReverseOrder {
			mockRootCandidates.reverse()
		}
		// The types whose `mock()` this run writes, where a test observes the homes their mocks would call (`MockHome`).
		let typesMockedByThisRun: Set<TypeDescription>? = MockHomeObservation.observer.map { _ in
			Set(mockRootCandidates.compactMap { instantiable in
				let isDeclaredInCurrentModule = currentModuleSourceFilePaths.map { currentModuleSourceFilePaths in
					instantiable.sourceFilePath.map(currentModuleSourceFilePaths.contains) ?? false
				} ?? true
				guard additionalMocksToGenerate.contains(instantiable.concreteInstantiable.asSource) || isDeclaredInCurrentModule else { return nil }
				return instantiable.concreteInstantiable
			})
		}
		// Every mock root promoted, in the order of the candidates, which the roots are named and built in after the module's
		// mock worlds' graphs are made from them.
		var promotedMockRoots = [(instantiable: Instantiable, promoted: PromotedMockRoot, isDeclaredInCurrentModule: Bool)]()
		for instantiable in mockRootCandidates {
			let isAdditionalMock = additionalMocksToGenerate.contains(instantiable.concreteInstantiable.asSource)
			// A public mock's tree is built from the scopes with holes.
			let rootMockScopes = mockScopes.forMockRoot(instantiable)
			guard let scope = rootMockScopes.typeDescriptionToScopeMap[instantiable.concreteInstantiable], let rootRecord = rootMockScopes.frozenScopeMap.record(of: scope) else { continue }
			let instantiable = mockRootInstantiable(for: instantiable, scope: scope)
			// Without module scoping, every type belongs to the current module.
			let isDeclaredInCurrentModule = currentModuleSourceFilePaths.map { currentModuleSourceFilePaths in
				instantiable.sourceFilePath.map(currentModuleSourceFilePaths.contains) ?? false
			} ?? true
			guard isAdditionalMock || isDeclaredInCurrentModule else { continue }

			// Each mock root reports the first error it finds, and the errors of every mock root are reported.
			do {
				let promoted = try await promoteMockRoot(
					for: instantiable,
					scope: scope,
					rootRecord: rootRecord,
					// A `generateMock: true` type declared in this module gets its mock whether
					// or not it is listed; any other type reaching here is generated only
					// because it is listed, so removing it from the list is also a fix.
					generatedMockReason: instantiable.generatesMock && isDeclaredInCurrentModule ? .generateMock : .additionalMocksToGenerate,
					mockScopes: rootMockScopes,
					publicMockContext: publicMockContext,
					emittingModule: emittingModuleToCheck,
					receivedPropertiesCache: &receivedPropertiesCache,
					childrenRequiringEachOtherValidation: &childrenRequiringEachOtherValidation,
					promotedTreesValidation: &promotedTreesValidation,
					recordsWithValidatedDeclarations: &recordsWithValidatedDeclarations,
				)
				promotedMockRoots.append((instantiable: instantiable, promoted: promoted, isDeclaredInCurrentModule: isDeclaredInCurrentModule))
			} catch let error as DependencyTreeGeneratorError {
				mockRootErrors.append(error)
			}
		}
		// Where the module shares its mock worlds, the worlds' table and shared graph, with each world's top graph, are built
		// from every promoted root's world root before any root is named, with the columns folded once over the shared graph
		// (`MockWorldsGraph`); and each world's join with them finds whether any world holds an erased instantiator whose
		// first generic argument is not the forwarded properties of the type it builds. Where one does, every root is named
		// as it is without sharing, so the tree that reports the mismatch is built exactly where it is then, and the module's
		// first error is the same.
		// Its call parts (`MockWorldsGraph.callParts`) are made here, in this serial phase, before any root is named, and the
		// graph is read only from then on.
		// Every mock graph this serial phase builds (the shared graph with each world's top graph, and each world built
		// whole to name a root or make a call part) reads and makes its records' facts in one store, so a record that every
		// world reaches, such as a call each root makes of another module's public mock and its fills, has its facts made
		// once for the module. It holds every record it reached, with its facts, until it is frozen after the roots are
		// named, for the lowering to read (`ScopeGenerator.MockContext.moduleRecordFacts`).
		var moduleRecordFacts = TypeFactsRecordFacts.ByRecord()
		var graphsMakingCallParts = await MockWorldsGraph(worlds: promotedMockRoots.map { (mockedType: $0.instantiable.concreteInstantiable, root: $0.promoted.worldRoot) }, declaredTypeNames: declaredTypeNames, recordFacts: &moduleRecordFacts)
		await graphsMakingCallParts?.makeCallParts(callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, recordFacts: &moduleRecordFacts)
		// Changed only in this serial phase, where a root named before the rounds makes its world's top graph, and read only
		// from then on.
		var graphsNamingRoots = graphsMakingCallParts
		graphsMakingCallParts = nil
		let scansWorldsForErasedInstantiators = graphsNamingRoots?.holdsErasedInstantiatorForwardingOtherProperties ?? true
		// Where a test compares the worlds' joined answers with the worlds built whole, before any root is named, so that an
		// error a root's tree reports does not end the run before the comparison.
		if let observer = MockWorldColumnsObservation.comparesWorldBuiltWhole, let graphsNamingRoots {
			var comparedRoots = [TypeDescription: MockWorldColumnsObservation.ComparedRoot]()
			for (instantiable, promoted, _) in promotedMockRoots {
				comparedRoots[instantiable.concreteInstantiable] = MockWorldColumnsObservation.ComparedRoot(instantiable: instantiable, received: promoted.allReceived)
			}
			observer(MockWorldsSharedGraph.$standsInForTests.withValue(true) { MockWorldColumnsObservation.report(of: graphsNamingRoots, comparedRoots: comparedRoots, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks) })
		}
		// How many worlds the roots' naming built whole, which the sharing report counts.
		var worldsBuiltWholeForNames = 0
		// Each root's candidacy to take no rows, from its type's declaration in the rows graph, decided once for the module.
		let candidacies = MockWorldsCandidacies(graphs: graphsNamingRoots)
		// The roots whose worlds the pre-pass can decide clean before they are named are named from their top graphs, but the
		// candidates, made from the rows graph.
		var topGraphNaming = MockWorldsTopGraphNaming(graphs: graphsNamingRoots, candidacies: candidacies, scansForErasedInstantiators: scansWorldsForErasedInstantiators)
		// The roots that read their world's join while they are named have their worlds' top graphs made here, in one batch,
		// a task per world, rather than one after another in the loop below, decided as the loop decides its reads
		// (`UnbuiltMockRoot.readsJoinWhileNamed(treeChecks:scansForErasedInstantiators:namesFromTopGraphs:)`). A root that
		// asks its world for no fills reads its join only where the module scans for erased instantiators, whatever its
		// checks, so its world is not asked its answers here; the loop asks them once, as it did.
		if graphsNamingRoots != nil {
			var askingTypes = [TypeDescription]()
			for (instantiable, promoted, _) in promotedMockRoots {
				let treeChecks = leavesTreesUnbuilt && promoted.scopeTreeChecks.asksWorldForFills ? UnbuiltMockRoot.treeChecksLeavingTreeUnbuilt(promoted, worldAnswers: nil) : nil
				if UnbuiltMockRoot.readsJoinWhileNamed(treeChecks: treeChecks, scansForErasedInstantiators: scansWorldsForErasedInstantiators, namesFromTopGraphs: topGraphNaming != nil) {
					askingTypes.append(instantiable.concreteInstantiable)
				}
			}
			await graphsNamingRoots?.makeTopGraphs(ofMockedTypes: askingTypes)
		}
		for (instantiable, promoted, isDeclaredInCurrentModule) in promotedMockRoots {
			do {
				if let observer = MockHomeObservation.observer, let typesMockedByThisRun {
					for call in MockHome.calls(of: instantiable, inWorld: UnbuiltMockRoot.worldBuiltWhole(of: promoted.worldRoot, recordFacts: &moduleRecordFacts), mockedTypes: typesMockedByThisRun) {
						observer(MockHomeReport(
							caller: instantiable.concreteInstantiable.asSource,
							calledType: call.calledType.asSource,
							isInsideSendableFunction: call.isInsideSendableFunction,
							outcome: call.refusal?.rawValue ?? MockHomeReport.callsHome,
						))
					}
				}
				if leavesTreesUnbuilt {
					// A root whose calls that fill builders are left to its world reads no other answer of it here
					// (`MockRootTreeChecks.leavingFilledCallsToWorld()`), so no world is built to answer: the one it is named from
					// answers for its fills.
					// A root whose checks keep its tree whatever its world answers builds no world to answer them
					// (`MockRootTreeChecks.keepsTreeWhateverWorldAnswers`). Either asks its world only for its labels.
					let asksWorldOnlyForCycleLabels = promoted.scopeTreeChecks.asksWorldForFills || promoted.scopeTreeChecks.keepsTreeWhateverWorldAnswers
					let worldAnswers = Self.worldAnswersCountingQuestions(of: promoted, boundProperties: promoted.allReceived, instancesReadThroughWrapperParameters: [], fold: &worldAnswersFold, leavesSendableCaptureToTree: asksWorldOnlyForCycleLabels,
					                                                      // Such a root hands the fold none of its wrapper parameters, so its clearance of the `Sendable` question
					                                                      // is compared where the root's tree is built, if it is.
					                                                      comparesWithFold: !asksWorldOnlyForCycleLabels)
					// The labels the world's facts find no one parameter can pass are reported before anything else of the root,
					// whatever it is made from.
					if let unpassableCycleLabels = worldAnswers?.unpassableCycleLabels {
						try Self.validateCycleLabelsArePassable(unpassableCycleLabels)
					}
					// An internal mock's root whose calls that fill builders are left to its world asks the module's fold its
					// `Sendable` captures, which the fold answers once per declaration for the module, its fills' trees included
					// (`TypeFactsWorldAnswersFold`): where the fold clears them, the world it is named from is not built whole
					// for that question (`MockWorldJoin.filledCallsNeedNoTree(answeredByCall:callParts:capturesClearedByFold:)`).
					// A public mock's wrapper parameters, which the fold is not handed here, leave the question to its world.
					var capturesClearedByFold = false
					if promoted.scopeTreeChecks.asksWorldForFills, instantiable.generateMock != .public {
						capturesClearedByFold = worldAnswersFold.clearance(ofMockRootRootedAt: promoted.worldRoot, handed: DeclarationsAnsweringReads.MockRoot(boundLabels: Set(promoted.allReceived.map(\.label)), wrapperParameters: [])).clearsSendableCapture
					}
					switch await UnbuiltMockRoot.leavingTreeUnbuilt(
						promoted,
						worldAnswers: asksWorldOnlyForCycleLabels ? nil : worldAnswers,
						filledCalls: (answeredByCall: graphsNamingRoots?.filledCallsFindingNothing ?? [:], callParts: graphsNamingRoots?.callParts ?? MockWorldsCallParts(), capturesClearedByFold: capturesClearedByFold, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks),
						flatParameterMockDefaults: flatParameterMockDefaults,
						declaredTypeNames: declaredTypeNames,
						scansForErasedInstantiators: scansWorldsForErasedInstantiators,
						foreignPublicMockTypes: foreignPublicMockTypes,
						graphs: &graphsNamingRoots,
						topGraphNaming: &topGraphNaming,
						worldsBuiltWhole: &worldsBuiltWholeForNames,
						recordFacts: &moduleRecordFacts,
					) {
					case var .leftUnbuilt(unbuilt):
						// A root whose scopes hold a call omitting a parameter has its world asked what the call omits, and which
						// calls omit what, in one pass, as a root that keeps its tree has below.
						if promoted.scopeTreeChecks.holdsCallOmittingParameter {
							let judged = TierOmissionsFromFacts.publicMockTierOmissionsAndOmittingCalls(world: Self.world(of: promoted))
							publicMockTierOmissionsByMockedType[instantiable.concreteInstantiable] = judged.omissions
							unbuilt.omittingPublicMockCalls = judged.omittingCalls
						}
						// A public mock left unbuilt that holds hole sites of its own takes the builders its facts shape for them, and
						// keeps its tree, which shapes them, where its facts do not read them.
						var holesDecline: PublicMockHolesDecline?
						if promoted.scopeTreeChecks.holdsOwnHoleSite, let publicMockContext {
							switch try publicMockBuilders(of: instantiable, unbuilt: unbuilt, mockDefaults: flatParameterMockDefaults, publicMockContext: publicMockContext, recordFacts: &moduleRecordFacts) {
							case let .read(builders):
								unbuilt = unbuilt.takingBuilders(builders, of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults)
							case let .declined(decline):
								holesDecline = decline
							}
						}
						if let holesDecline {
							TreeFallbackObservation.record(.mockPublicMockHolesDeclined(holesDecline), root: instantiable.concreteInstantiable.asSource)
							MockRootTreeSkipObservation.observer?(MockRootTreeSkipReport(root: instantiable.concreteInstantiable.asSource, outcome: UnbuiltMockRoot.Refusal.publicMockHoles.rawValue))
							if recordsTreeRootRefusals {
								treeRootRefusals[instantiable.concreteInstantiable] = .publicMockHoles
							}
							break
						}
						// A public mock takes a value its tree receives lazily as the wrapper, whose instance a type that receives the
						// value by value reads (`ScopeGenerator.instancesReadThroughPublicMockWrapperParameters(of:receivedProperties:)`):
						// the world was asked for its captures before those wrappers were known, so it is asked again with them, and a
						// root whose world then finds one keeps its tree, whose walk reports it.
						guard !Self.publicMockWorldFindsCaptureOfWrapperParameter(of: unbuilt, promoted: promoted, flatParameterMockDefaults: flatParameterMockDefaults, worldAnswersFold: &worldAnswersFold) else {
							MockRootTreeSkipObservation.observer?(MockRootTreeSkipReport(root: instantiable.concreteInstantiable.asSource, outcome: UnbuiltMockRoot.Refusal.treeCheck.rawValue))
							if recordsTreeRootRefusals {
								treeRootRefusals[instantiable.concreteInstantiable] = .treeCheck
							}
							break
						}
						// A public mock left unbuilt reads its findings and the plan its module stores from its world, as a root that
						// keeps its tree reads them from its tree below.
						if instantiable.generateMock == .public, let publicMockContext {
							let ofWorld = Self.publicMockOfWorld(of: instantiable, unbuilt: unbuilt, builders: unbuilt.inputs.mockBuilders, mockDefaults: flatParameterMockDefaults, publicMockContext: publicMockContext, recordFacts: &moduleRecordFacts)
							var findings = ofWorld.findings
							if findings.isEmpty, let finding = try await callersViewFinding(
								of: instantiable,
								publicMockContext: publicMockContext,
								ownPlanScopes: &ownPublicMockPlanScopes,
								foreignPublicMockPlans: &foreignPublicMockPlans,
								recordFacts: &moduleRecordFacts,
							) {
								findings.append(finding)
							}
							guard findings.isEmpty else {
								mockRootErrors.append(.publicMockCannotBeGenerated(findings))
								continue
							}
							if isDeclaredInCurrentModule {
								ownPublicMockTypes.insert(instantiable.concreteInstantiable)
								ownPublicMockPlansOfWorlds[instantiable.concreteInstantiable] = ofWorld.ownPlan
							}
						}
						if !keepsTreeWorldRoots {
							foldedFactsOfUnbuiltRoots[instantiable.concreteInstantiable] = MockRootTreeFacts.Folded(worldRoot: promoted.worldRoot, of: instantiable)
						}
						foreignPublicMockTypesUnbuiltRootsBuildInline.formUnion(unbuilt.foreignPublicMockTypesBuiltInline)
						unbuiltMockRoots.append((instantiable: instantiable, unbuilt: unbuilt, promoted: promoted))
						continue
					case let .keepsTree(refusal, _):
						TreeFallbackObservation.record(.mockKeepsTree(refusal), root: instantiable.concreteInstantiable.asSource)
						MockRootTreeSkipObservation.observer?(MockRootTreeSkipReport(root: instantiable.concreteInstantiable.asSource, outcome: refusal.rawValue))
						if recordsTreeRootRefusals {
							treeRootRefusals[instantiable.concreteInstantiable] = refusal
						}
					}
				}
				// Where the module shares its mock worlds, a root that keeps its tree is named from its world built whole below,
				// so that world is built here, once, and its tree's checks read it rather than build it again.
				// A root whose records refuse it builds no world at all (`MockRootTreeChecks.buildsNoWorld`).
				let buildsNoWorld = promoted.scopeTreeChecks.buildsNoWorld
				if buildsNoWorld {
					typesBuildingNoWorld.insert(instantiable.concreteInstantiable)
				}
				let worldOfTreeRoot = NodeRecordsObservation.sharesMockWorlds && !buildsNoWorld ? UnbuiltMockRoot.worldBuiltWhole(of: promoted.worldRoot, recordFacts: &moduleRecordFacts) : nil
				let mockRootTree = try await buildMockRootTree(of: promoted, receivedPropertiesCache: &receivedPropertiesCache, constructionMemo: &constructionMemo, worldAnswersFold: &worldAnswersFold, worldBuiltWhole: worldOfTreeRoot, filledCalls: (answeredByCall: graphsNamingRoots?.filledCallsFindingNothing ?? [:], callParts: graphsNamingRoots?.callParts ?? MockWorldsCallParts(), callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks))
				let mockRoot = mockRootTree.generator
				if instantiable.generateMock == .public, let publicMockContext {
					var findings = await mockRoot.publicMockFindings(of: instantiable, context: publicMockContext, mockDefaults: flatParameterMockDefaults)
					let treeFindings = findings
					if findings.isEmpty, let finding = try await callersViewFinding(
						of: instantiable,
						publicMockContext: publicMockContext,
						ownPlanScopes: &ownPublicMockPlanScopes,
						foreignPublicMockPlans: &foreignPublicMockPlans,
						recordFacts: &moduleRecordFacts,
					) {
						findings.append(finding)
					}
					guard findings.isEmpty else {
						// Where a test compares them, the findings beside those the root's world answers with no tree: the root is
						// lowered with no report of its own.
						MockTreeNamesObservation.observer?(MockTreeNamesObservation.findingsReport(
							of: instantiable,
							treeFindings: treeFindings,
							flatParameterMockDefaults: flatParameterMockDefaults,
							worldRoot: promoted.worldRoot,
							received: promoted.allReceived,
							context: publicMockContext,
						))
						mockRootErrors.append(.publicMockCannotBeGenerated(findings))
						continue
					}
					if isDeclaredInCurrentModule {
						ownPublicMockTypes.insert(instantiable.concreteInstantiable)
					}
				}
				treeFactsByMockedType[instantiable.concreteInstantiable] = treeFactsOfWorld(mockRootTree.worldRoot, instantiable, foldsMockRootWorlds)
				mockRoots.append((instantiable: instantiable, scopeGenerator: mockRoot))
				// A root that keeps its tree reads its world's join only where some world holds an erased instantiator that
				// forwards other properties, which no other reader asks.
				let join = UnbuiltMockRoot.readsJoinWhileNamed(treeChecks: nil, scansForErasedInstantiators: scansWorldsForErasedInstantiators, namesFromTopGraphs: topGraphNaming != nil) ? await graphsNamingRoots?.makingJoin(ofMockedType: instantiable.concreteInstantiable) : nil
				if NodeRecordsObservation.sharesMockWorlds, !buildsNoWorld {
					switch UnbuiltMockRoot.namedFromWorld(promoted, flatParameterMockDefaults: flatParameterMockDefaults, declaredTypeNames: declaredTypeNames, scansForErasedInstantiators: scansWorldsForErasedInstantiators, foreignPublicMockTypes: foreignPublicMockTypes, join: join, worldsBuiltWhole: &worldsBuiltWholeForNames, recordFacts: &moduleRecordFacts) {
					case let .leftUnbuilt(named):
						treeMockRootsNamedFromWorld[instantiable.concreteInstantiable] = (instantiable: instantiable, named: named)
						if case let .worldBuiltWhole(world) = named.namedFrom {
							worldsBuiltWholeOfTreeRoots[instantiable.concreteInstantiable] = world
						}
					case let .keepsTree(_, worldBuiltWhole):
						worldsBuiltWholeOfTreeRoots[instantiable.concreteInstantiable] = worldBuiltWhole
					}
				}
				if !seams.foreignPublicMocks.isEmpty {
					// Only a root whose scopes hold a call omitting a parameter has its world asked what the call omits.
					publicMockTierOmissionsByMockedType[instantiable.concreteInstantiable] = promoted.scopeTreeChecks.holdsCallOmittingParameter
						? TierOmissionsFromFacts.publicMockTierOmissions(world: worldOfTreeRoot ?? Self.world(of: promoted))
						: []
				}
				treeChecksByMockedType[instantiable.concreteInstantiable] = mockRootTree.treeChecks
				worldAnswersByMockedType[instantiable.concreteInstantiable] = mockRootTree.worldAnswers
			} catch let error as DependencyTreeGeneratorError {
				mockRootErrors.append(error)
			}
		}
		// The graphs with the top graphs the roots' naming made, read only from here on.
		// Held in one place, so that it dies where the mock roots’ text is written (below).
		var mockWorldsGraphs = graphsNamingRoots
		graphsNamingRoots = nil
		if ConstructionMemoOracle.buildsMockRootsInReverseOrder {
			mockRoots.reverse()
		}
		// The roots are named, so the serial phase builds no more mock graphs: the store takes no more facts.
		let frozenModuleRecordFacts = moduleRecordFacts.frozen()
		// The memo and the cache are read again only to build the trees of roots left unbuilt whose records refuse them.
		// Without such a root they are released here, before the checks and the lowering: held to the end of this
		// function, the memo kept every mock root's construction log alive through the lowering, which raised the peak
		// memory of a module with many mock roots by a fifth.
		if unbuiltMockRoots.isEmpty {
			constructionMemo = ConstructionMemo()
			receivedPropertiesCache = ReceivedPropertiesCache()
		}
		// A call of another module's public mock that would pass `nil` for a value the tree holds is rejected before any
		// code is generated, root by root in type order, and reported in source order, as is a hand-written method named
		// `mock` this module sees for such a type that its mocks reach, which would make every call ambiguous. A root left
		// unbuilt is in none of these walks: its world judged what its calls omit (`MockRootTreeChecks.holdsCallOmittingParameter`),
		// its records list its calls under another mock condition
		// (`MockRootTreeChecks.callsUnderOtherMockCondition`), and the types with such a mock that it calls or builds inline are
		// read from its world (`UnbuiltMockRoot.foreignPublicMockTypesBuiltInline`).
		if !seams.foreignPublicMocks.isEmpty {
			var reachedTypes = Set<TypeDescription>()
			for (_, mockRoot) in mockRoots {
				await reachedTypes.formUnion(mockRoot.concreteTypesOfTree())
			}
			for type in reachedTypes.intersection(seams.foreignPublicMocks.keys).union(foreignPublicMockTypesUnbuiltRootsBuildInline).sorted() {
				let handWrittenMockLocations = mockScopes.handWrittenMockLocationsByConcreteType[type, default: []]
				if !handWrittenMockLocations.isEmpty {
					mockRootErrors.append(.handWrittenMockSharesPublicMockName(type, declaringModuleName: seams.foreignPublicMocks[type]?.declaringModule.moduleName, declaredAt: Array(handWrittenMockLocations)))
				}
			}
			var callsUnderOtherMockCondition = [ScopeGenerator.PublicMockCallUnderOtherMockCondition]()
			var omissions = [ScopeGenerator.PublicMockTierOmission]()
			for (instantiable, mockRoot) in mockRoots {
				await callsUnderOtherMockCondition += mockRoot.publicMockCallsUnderOtherMockCondition(ofTreeRootedAt: instantiable)
				omissions += publicMockTierOmissionsByMockedType[instantiable.concreteInstantiable] ?? []
			}
			// A root left unbuilt lists its own from its records (`MockRootTreeChecks.callsUnderOtherMockCondition`), and its
			// omissions from its world.
			for (instantiable, _, promoted) in unbuiltMockRoots {
				callsUnderOtherMockCondition += promoted.scopeTreeChecks.callsUnderOtherMockCondition
				omissions += publicMockTierOmissionsByMockedType[instantiable.concreteInstantiable] ?? []
			}
			if !callsUnderOtherMockCondition.isEmpty {
				mockRootErrors.append(.publicMockUnderOtherMockCondition(callsUnderOtherMockCondition))
			}
			if !omissions.isEmpty {
				mockRootErrors.append(.publicMockTierOmitsProvidedValue(omissions))
			}
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: mockRootErrors) {
			throw error
		}
		// From here on, the module's mock roots are handled together. These passes gate emitting the module's
		// mocks and read nothing a single root's report needs, so
		// `requirements(of:)` deliberately does not run them. A check that
		// decides whether one root can be generated belongs in `promoteMockRoot`, which that method and the loop above
		// share.

		// A mock fills another module's public mock's holes as a tree fills a seam's, and the public mock hands each hole's
		// builder the same scope values at every level of a cycle, as a seam does, so its fills are judged as
		// `generatedCode(of:)` judges a seam's. The check judges each fill against the access the calling module
		// has, which `query needs` has no module to read, so the query does not run it.
		// Each check walks only the trees of the roots whose scopes say it can find something there (`MockRootTreeChecks`).
		func mockRootsNeedingTree(for check: MockRootTreeCheck) -> [(instantiable: Instantiable, scopeGenerator: ScopeGenerator)] {
			mockRoots.filter { treeChecksByMockedType[$0.instantiable.concreteInstantiable]?.needsTree(check) ?? true }
		}
		if let observer = MockRootTreeChecksObservation.comparesTree {
			await Self.compareTreeChecks(of: mockRoots, treeChecksByMockedType: treeChecksByMockedType, worldAnswersByMockedType: worldAnswersByMockedType, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, handingTo: observer.function)
		}
		// Each mock root's fill findings, from its tree and from its world, before the check below throws any.
		if let observer = FillFindingsObservation.boundObserver {
			for (instantiable, mockRoot) in mockRoots {
				guard let world = worldAnswersByMockedType[instantiable.concreteInstantiable]?.worldComparedForFillFindings else { continue }
				FillFindingsObservation.observe(root: "mock of \(instantiable.concreteInstantiable.asSource)", tree: mockRoot, world: world, callerModule: seams.currentModule, compilesGeneratedMocks: compilesGeneratedMocks, comparesFindings: true, handingTo: observer.function)
			}
		}
		try Self.validateFills(
			inTreesRootedAt: mockRootsNeedingTree(for: .fills).map(\.scopeGenerator),
			callerModule: seams.currentModule,
			compilesGeneratedMocks: compilesGeneratedMocks,
		)
		try await validateSendableBuildersCaptureNoNonSendableWrapper(inTreesRootedAt: mockRootsNeedingTree(for: .sendableCaptures))

		// Compute the global cycle edges across all mock-reachable types. Per-tree
		// cycle detection (`isPropertyCycle`) breaks at a different edge depending
		// on which root is being walked — fine for breaking infinite tree descent
		// but not for `SafeDIMockConfiguration` struct shape, which must agree
		// across every root's view of a given type. The SCC-derived feedback arc
		// set guarantees the same back-edges are filtered everywhere.
		let cycleEdges = Self.computeCycleEdges(in: typeDescriptionToScopeMap)

		// A type with a hand-written mock configures every property with the defaults the mock declares, whether
		// the property is built with the mock or with `init`: the struct is shared, so it cannot hold both. A
		// property built with `init` beneath a cycle edge, which no override reaches, passes the struct's default
		// for each of them too.
		// The mock's arguments are matched to the dependencies of the entry under the concrete type, which a
		// `mockOnly` declaration's mock is merged into, so a dependency's argument never counts as a default.
		let handWrittenMockDefaultParameters = typeDescriptionToFulfillingInstantiableMap.values
			.reduce(into: [TypeDescription: [ScopeGenerator.DefaultParameter]]()) { result, instantiable in
				guard let mockInitializer = instantiable.mockInitializer else { return }
				result[instantiable.concreteInstantiable] = ScopeGenerator.DefaultParameter.defaultParameters(
					of: mockInitializer,
					dependencies: (typeDescriptionToFulfillingInstantiableMap[instantiable.concreteInstantiable] ?? instantiable).dependencies,
				)
			}

		// Each root is lowered in one task, at most `BoundedConcurrency.mockRootWidth` roots at once, from its finished
		// generator tree (`ScopeGenerator.lowerMockRoot(context:)`), which records the configurations its tree reads.
		//
		// The sendable configuration types are unioned across every root before any root is lowered: a struct is shared
		// across every root that references the type, so the annotation has to agree, and each root's lowering reads the
		// union. Each is read as `MockRootTreeFacts` says.
		//
		// Where the module shares its mock worlds, the roots left unbuilt fold their `Sendable` configuration types together,
		// each declaration they reach once per context for the module, from their worlds' roots alone, with no top graph and
		// no world folded whole; where the module has too few mock roots to share, each folds its world.
		var sendableConfigurationTypeNames = Set<String>()
		var sendableConfigurationFolds = TypeFactsSendableConfigurations.ModuleFolds()
		// One root left unbuilt's `Sendable` configuration names, its world folded whole: where the module has too few mock
		// roots to share and the root's facts were not folded with it, and for the oracle below.
		let sendableConfigurationTypeNamesFoldedWhole = { (instantiable: Instantiable, promoted: PromotedMockRoot) in
			MockRootTreeFacts.Folded.sendableConfigurationTypeNames(ofWorldRoot: promoted.worldRoot, of: instantiable)
		}
		if let mockWorldsGraphs {
			var isActorByMockedType = [TypeDescription: Bool]()
			for (instantiable, _, _) in unbuiltMockRoots {
				isActorByMockedType[instantiable.concreteInstantiable] = instantiable.declarationType == .actorType
			}
			let unbuiltWorlds = mockWorldsGraphs.worlds.compactMap { world in
				isActorByMockedType[world.mockedType].map { (root: world.root, mockedTypeIsActor: $0) }
			}
			sendableConfigurationTypeNames = TypeFactsSendableConfigurations.typeNames(ofWorldsRootedAt: unbuiltWorlds, folds: &sendableConfigurationFolds)
		} else {
			for (instantiable, _, promoted) in unbuiltMockRoots {
				sendableConfigurationTypeNames.formUnion(foldedFactsOfUnbuiltRoots[instantiable.concreteInstantiable]?.sendableConfigurationTypeNames ?? sendableConfigurationTypeNamesFoldedWhole(instantiable, promoted))
			}
		}
		let sendableConfigurationTypeNamesOfUnbuiltRoots = sendableConfigurationTypeNames
		for (instantiable, mockRoot) in mockRoots {
			sendableConfigurationTypeNames.formUnion(treeFactsByMockedType[instantiable.concreteInstantiable]?.sendableConfigurationTypeNames(of: instantiable, tree: mockRoot) ?? [])
		}
		sendableConfigurationTypeNames = Self.sendableConfigurationTypeNames(sendableConfigurationTypeNames, closedOverConfigurationsNestedIn: typeDescriptionToScopeMap, cycleEdges: cycleEdges)
		// Where a test compares the roots' names with those read from facts, the oracle of the module's names from facts: the
		// union of the folds of each root left unbuilt's world whole, as the module read them before; and, for each root left
		// unbuilt, the lowering's actor scan answered from its top graph and the shared graph's bits against its world whole.
		var sendableConfigurations = MockRootNamesFromFactsReport.SendableConfigurations(
			fromFacts: sendableConfigurationTypeNamesOfUnbuiltRoots,
			foldedWhole: recordsTreeRootRefusals ? GenerationWork.$observer.withValue(nil) {
				unbuiltMockRoots.reduce(into: Set<String>()) { typeNames, root in
					typeNames.formUnion(sendableConfigurationTypeNamesFoldedWhole(root.instantiable, root.promoted))
				}
			} : [],
			folds: sendableConfigurationFolds,
		)
		// The module's actor fold of every world's declarations, which answers each clean world's
		// (`MockWorldsSharing.CleanWorld.readsSendableFieldBeneathActor`).
		var mockWorldsActorScan = mockWorldsGraphs.map { TypeFactsActorFold(worldsRootedAt: $0.worlds.map(\.root), sendableConfigurationTypeNames: sendableConfigurationTypeNames) }
		if recordsTreeRootRefusals, let mockWorldsGraphs, let actorScan = mockWorldsActorScan {
			var unbuiltByType = [TypeDescription: UnbuiltMockRoot]()
			for (instantiable, unbuilt, _) in unbuiltMockRoots {
				unbuiltByType[instantiable.concreteInstantiable] = unbuilt
			}
			sendableConfigurations.actorScanDeclarationsVisited = actorScan.declarationsVisited
			let unbuiltWorlds = mockWorldsGraphs.worlds.compactMap { world in
				unbuiltByType[world.mockedType].map { (mockedType: world.mockedType, unbuilt: $0, root: world.root) }
			}
			for (mockedType, unbuilt, root) in unbuiltWorlds {
				let fromFacts = actorScan.readsSendableFieldBeneathActor(ofWorldRootedAt: root)
				if fromFacts {
					sendableConfigurations.rootsReadingSendableFieldBeneathActor.append(mockedType.asSource)
				}
				sendableConfigurations.actorScanDifferences += [MockRootNamesFromFactsReport.actorScanDifference(
					wholeWorld: TypeFactsActorFold.readsSendableFieldBeneathActor(inWorldBuiltWhole: unbuilt.worldBuiltWhole(reading: frozenModuleRecordFacts), sendableConfigurationTypeNames: sendableConfigurationTypeNames),
					fromFacts: fromFacts,
					ofMockedType: mockedType.asSource,
				)].compactMap(\.self)
			}
		}
		let mockDeclarationLocations = mockDeclarationLocationsOfTypesWithHandWrittenMocks()

		let foreignPublicMocks = seams.foreignPublicMocks
		let mockContext = ScopeGenerator.MockContext(
			mockConditionalCompilation: mockConditionalCompilation,
			flatParameterMockDefaults: flatParameterMockDefaults,
			cycleEdges: cycleEdges,
			handWrittenMockDefaultParameters: handWrittenMockDefaultParameters,
			sendableConfigurationTypeNames: sendableConfigurationTypeNames,
			publicMockContext: publicMockContext,
			foreignPublicMocks: foreignPublicMocks,
			foreignPublicMockTypesCalled: Set(foreignPublicMocks.keys.filter { typeDescriptionToScopeMap[$0]?.publicMockCall != nil }),
			publicMockCallParts: mockWorldsGraphs?.callParts ?? MockWorldsCallParts(),
			moduleRecordFacts: frozenModuleRecordFacts,
		)
		// Each root left unbuilt is laid out from its node records with no tree; where they refuse it, its tree is built after
		// all, in type order, and it is lowered with the others. Its promotion passed, and the build's own checks do not
		// reach such a root (it holds no erased instantiator, no check of its tree is needed, and it is no public mock), so
		// the build throws nothing the loop above would have collected; anything it threw would still fail the run.
		// The rows of the mock worlds' shared graph are made only where a test observes them or turns sharing on (the
		// pre-pass below), and are compared with the records of each world built whole, which each root's lowering hands over, a root left unbuilt alike.
		let rowsObserver = MockWorldsRowsObservation.observer
		// The sharing report is made where a test observes it and the pre-pass ran.
		let sharingObserver = MockWorldSharingObservation.observer
		// The mock worlds' pre-pass, before any root is lowered, where a test turns sharing on and the module has two mock
		// roots or more: each root left unbuilt is named once here, and its lowering reads those names; a root that keeps
		// its tree is named here where its world names it, and its lowering reads its tree's names.
		// Whether a type is declared in the module's own files (`EmittingModule.isOwnFile`), where an extension of this
		// run's may declare its home; a run that names no emitting module reads every file as its own.
		let isOwnFile = emittingModule?.isOwnFile
		let isDeclaredInModule: (Instantiable) -> Bool = { instantiable in
			guard let isOwnFile else { return true }
			return instantiable.sourceFilePath.map(isOwnFile) ?? false
		}
		var sharing = await Self.mockWorldsSharing(
			graphs: mockWorldsGraphs,
			unbuiltMockRoots: unbuiltMockRoots.filter { $0.instantiable.generateMock != .public }.map { (instantiable: $0.instantiable, unbuilt: $0.unbuilt) },
			treeMockRootsNamedFromWorld: treeMockRootsNamedFromWorld,
			// Each root left unbuilt's candidacy to take no rows, from facts that exist before any root is named.
			candidaciesBeforeNames: candidacies.map { candidacies in
				Dictionary(unbuiltMockRoots.compactMap { root in candidacies.beforeNames(of: root.promoted).map { (root.instantiable.concreteInstantiable, $0) } }, uniquingKeysWith: { first, _ in first })
			},
			// Where a test observes the layout, each root's candidacy from its world's top graph, which the layout's oracle
			// compares with the rows graph's.
			candidaciesFromTopGraphs: MockWorldsLayoutObservation.observer == nil ? nil : candidacies.map { candidacies in
				// Only under `MockWorldsLayoutObservation`: it seeds every world into a copy of the rounds, no work of generation's,
				// and stands in for the top graph of each world no one made one for.
				MockWorldsSharedGraph.$standsInForTests.withValue(true) {
					let builtWholeReasons = mockWorldsGraphs?.shared.builtWholeReasonsSeedingEveryWorld() ?? []
					return Dictionary(unbuiltMockRoots.compactMap { root in candidacies.fromTopGraph(of: root.promoted, builtWholeReasons: builtWholeReasons).map { (root.instantiable.concreteInstantiable, $0) } }, uniquingKeysWith: { first, _ in first })
				}
			},
			treeRootRefusals: treeRootRefusals,
			// What promotion binds of each root left unbuilt, which the names from its top graph are spelled by, only where a test
			// compares those names with today's.
			promotedReceivedByType: recordsTreeRootRefusals ? Dictionary(unbuiltMockRoots.map { ($0.instantiable.concreteInstantiable, $0.promoted.allReceived) }, uniquingKeysWith: { first, _ in first }) : [:],
			flatParameterMockDefaults: flatParameterMockDefaults,
			cycleEdges: mockContext.cycleEdges,
			sendableConfigurationTypeNames: mockContext.sendableConfigurationTypeNames,
			actorScan: mockWorldsActorScan,
			sendableConfigurations: sendableConfigurations,
			isDeclaredInModule: isDeclaredInModule,
		)
		// The roots that keep their trees and were named from their worlds are read only by the pre-pass, which keeps what it
		// reads of them; each holds the graph it was named from.
		treeMockRootsNamedFromWorld = [:]
		// Which of the module's rows its types' extensions build once, and which each world keeps local, where a test observes
		// it: a fact of the rows, before any world is lowered.
		if let homesObserver = MockBuilderHomesObservation.observer, let sharing {
			homesObserver(sharing.homesReport(isDeclaredInModule: isDeclaredInModule))
		}
		// The module's pass of rows, before any root is lowered, which each clean world's lowering reads in place of laying
		// its rows out.
		// Where a test turns homes on, the mocks call the homes of the rows the pre-pass decided homed (`MockHomes`).
		var prelaidRows = sharing.flatMap { sharing in
			let inputs = sharing.prelaidRowInputs()
			return TypeKeyBody.modulePassOfRows(inputs).map { prelaid in
				var prelaid = prelaid
				if MockBuilderHomesObservation.writesHomes {
					prelaid.homes = MockHomes(table: MockHomes.Table(decisions: sharing.homes(isDeclaredInModule: isDeclaredInModule), inputs: inputs, calleesByRow: sharing.rows.rows.map(\.callees)), prelaid: prelaid)
				}
				return prelaid
			}
		}
		// Which worlds took rows, with the oracle's differences, where a test observes it.
		if let layoutObserver = MockWorldsLayoutObservation.observer, let sharing {
			layoutObserver(MockWorldsSharedGraph.$standsInForTests.withValue(true) { GenerationWork.$observer.withValue(nil) { sharing.layoutReport(isDeclaredInModule: isDeclaredInModule, homes: prelaidRows?.homes) } })
		}
		let worldsBuiltWhole = AsyncStream.makeStream(of: (mockedType: TypeDescription, builtWhole: MockWorldBuiltWhole, isOracles: Bool).self)
		let builtWholeContinuation = worldsBuiltWhole.continuation
		let recordsWorldBuiltWhole: TaskLocalFunction<@Sendable (TypeDescription, MockWorldBuiltWhole) -> Void>? = if rowsObserver == nil, sharingObserver == nil || sharing == nil {
			nil
		} else {
			TaskLocalFunction { builtWholeContinuation.yield(($0, $1, false)) }
		}
		// Where a test observes the records, the rows or the sharing, a root whose world the pre-pass decides clean is lowered
		// from its world built whole too, as the oracle of its clean lowering, which hands the observers that world, tagged
		// so that the worlds the lowering itself builds whole are counted apart.
		var cleanLoweringOracle: CleanLoweringOracle? = if NodeRecordsObservation.observer == nil, recordsWorldBuiltWhole == nil {
			nil
		} else {
			await CleanLoweringOracle(recordsWorldBuiltWhole: recordsWorldBuiltWhole == nil ? nil : TaskLocalFunction { builtWholeContinuation.yield(($0, $1, true)) }, everyWorldLaidOut: MockWorldsSharing.everyWorldLaidOut(of: sharing, graphs: mockWorldsGraphs, actorScan: mockWorldsActorScan))
		}
		// A root made before its names is lowered as the root the layout named where its world was laid out, and else, its
		// world left out of the rows, with no names, as one call of its own type's home, or else from its tree.
		unbuiltMockRoots = unbuiltMockRoots.map { ($0.instantiable, sharing?.rootNamedInLayout(ofMockedType: $0.instantiable.concreteInstantiable) ?? $0.unbuilt, $0.promoted) }
		// The roots of the first worlds of the module's shared call parts are lowered first, and the functions their calls'
		// fills spell are stored with the parts (`SpelledFillRecording`), so every other root that makes a call reads them
		// and a call many roots make spells each fill once for the module. Both batches keep the roots' order.
		let spellingMockedTypes = mockWorldsGraphs?.mockedTypesSpellingCallParts ?? []
		// The pre-pass's state is handed in rather than captured, so that no closure holds it past the lowerings.
		// Where no test reads the pre-pass after the roots are lowered, each world's top graph is handed to its root's
		// lowering (`MockWorldsSharing.takingWorlds()`), which drops it once the root is lowered and its own imports read,
		// so that the module never holds every world's top graph while the last roots are lowered. The oracle of a clean
		// lowering reads the world its root is handed, and the oracle of the files' imports what each root read of it.
		let handedOutWorlds: MockWorldsHandedOut? = if rowsObserver == nil, sharingObserver == nil {
			sharing?.takingWorlds()
		} else {
			nil
		}
		if handedOutWorlds != nil {
			// The graphs the roots were named from share the top graphs made before the rounds, which they read no more.
			mockWorldsGraphs?.droppingTopGraphs()
			// A root the pre-pass holds the complete names of is lowered from those names, so the top graph it was named from
			// is released here, rather than held by every root until the last is lowered.
			for index in unbuiltMockRoots.indices where unbuiltMockRoots[index].instantiable.generateMock != .public && sharing?.names(ofMockedType: unbuiltMockRoots[index].instantiable.concreteInstantiable) != nil {
				unbuiltMockRoots[index].unbuilt.releasingTopGraph()
			}
		}
		let lowerings = { (roots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)], context: ScopeGenerator.MockContext, sharing: MockWorldsSharing?, prelaidRows: PrelaidRows?, cleanLoweringOracle: CleanLoweringOracle?) in
			try await MockWorldsRowsObservation.$recordsWorldBuiltWhole.withValue(recordsWorldBuiltWhole) {
				try await BoundedConcurrency.map(roots, width: BoundedConcurrency.mockRootWidth) { instantiableAndUnbuilt, _ in
					let (instantiable, unbuilt) = instantiableAndUnbuilt
					// A public mock is in no pre-pass: it is named from its world built whole, which lays it out.
					let sharing = instantiable.generateMock == .public ? nil : sharing
					let names = unbuilt.isNamed ? sharing?.names(ofMockedType: instantiable.concreteInstantiable) ?? unbuilt.completeNames(of: instantiable, cycleEdges: context.cycleEdges, sendableConfigurationTypeNames: context.sendableConfigurationTypeNames) : nil
					// The root's own world, which only this task holds from here and drops when it returns.
					let index = handedOutWorlds == nil ? nil : sharing?.worldIndex(ofMockedType: instantiable.concreteInstantiable)
					let handedOut: MockWorldsSharedGraph.World? = if let handedOutWorlds, let index {
						await handedOutWorlds.taking(world: index)
					} else {
						nil
					}
					let lowering = try Self.lowering(of: unbuilt, of: instantiable, names: names, nameRoot: { sharing?.namingLater?.named(ofRootLeftOutOfRows: instantiable, root: unbuilt) }, cleanWorld: { sharing?.cleanWorld(ofMockedType: instantiable.concreteInstantiable, homes: prelaidRows?.homes, handedOut: handedOut) }, ownHomeCallWorld: unbuilt.isNamed ? nil : sharing?.ownHomeCallWorld(ofMockedType: instantiable.concreteInstantiable, homes: prelaidRows?.homes), prelaidRows: prelaidRows, context: context, oracle: cleanLoweringOracle)
					// What the world's own declarations need imported, read here where the imports read its top graph after
					// (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:ownImportsOfTopGraph:rowsVisited:)`).
					let ownImportsOfTopGraph: MockWorldsSharing.OwnImportsOfTopGraph? = if let handedOut, let index, lowering.result != nil, sharing?.reasonWorldIsBuiltWhole(ofWorld: index) == nil {
						MockWorldsSharing.ownImportsOfTopGraph(of: handedOut)
					} else {
						nil
					}
					return HandedOutWorldLowering(lowering: lowering, ownImportsOfTopGraph: ownImportsOfTopGraph)
				}
			}
		}
		var rootsToLower = unbuiltMockRoots.map { (instantiable: $0.instantiable, unbuilt: $0.unbuilt) }
		let (spelledFills, spelledFillsContinuation) = AsyncStream.makeStream(of: SpelledFillRecording.Spelling.self)
		var spellingLowerings = try await SpelledFillRecording.$continuation.withValue(spelledFillsContinuation) {
			try await lowerings(rootsToLower.filter { spellingMockedTypes.contains($0.instantiable.concreteInstantiable) }, mockContext, sharing, prelaidRows, cleanLoweringOracle)
		}
		spelledFillsContinuation.finish()
		// The context every root lowered from here on reads, holding the functions the first roots spelled.
		var lowerContext = mockContext
		for await spelling in spelledFills {
			lowerContext.publicMockCallParts.store(spelling)
		}
		var otherLowerings = try await lowerings(rootsToLower.filter { !spellingMockedTypes.contains($0.instantiable.concreteInstantiable) }, lowerContext, sharing, prelaidRows, cleanLoweringOracle)
		var spellingLoweringsLeft = spellingLowerings[...]
		var otherLoweringsLeft = otherLowerings[...]
		let handedOutLowerings = rootsToLower.compactMap { root in
			spellingMockedTypes.contains(root.instantiable.concreteInstantiable) ? spellingLoweringsLeft.popFirst() : otherLoweringsLeft.popFirst()
		}
		var unbuiltLowerings = handedOutLowerings.map(\.lowering)
		// What each world's own declarations need imported, read by its root's lowering while it held its world, in the
		// order of the roots.
		let ownImportsOfTopGraphs = handedOutLowerings.map(\.ownImportsOfTopGraph)
		// Each lowering before they were joined holds its root's clean configurations, whose fallback holds the root, and with
		// it the graph the root was named from, until the module's configuration step clears the joined copy below: the batches,
		// and the slices that still refer to them, are released here.
		rootsToLower = []
		spellingLowerings = []
		otherLowerings = []
		spellingLoweringsLeft = []
		otherLoweringsLeft = []
		// The module's one set of configuration records, which the pre-pass made with the rows and no entry: once every root
		// is lowered, each root laid out from its clean world takes the entries its walk names, serially and in mocked type
		// order, so no entry is made twice in the module, and the module expands them once, over every root, below. It is
		// held until then; each clean root holds its walk's items until then, the records of its own nodes and a position
		// per frontier variant, where it held every record of its tree before.
		var moduleConfigurations = sharing?.configurations
		var cleanConfigurationSurfaces = [TypeDescription: MockWorldConfigurationSurface]()
		if var configurations = moduleConfigurations {
			let settled = MockWorldsRowsObservation.$recordsWorldBuiltWhole.withValue(recordsWorldBuiltWhole) {
				Self.settlingCleanConfigurations(
					of: unbuiltLowerings,
					mockedTypes: unbuiltMockRoots.map(\.instantiable.concreteInstantiable),
					configurations: &configurations,
					handWrittenMockDefaultParameters: mockContext.handWrittenMockDefaultParameters,
				)
			}
			unbuiltLowerings = settled.lowerings
			cleanConfigurationSurfaces = settled.surfaces
			moduleConfigurations = configurations
		}
		// Each root laid out with no tree reads what its file imports here, while the pre-pass that answers a clean world's
		// imports and the graph each root was named from are held: where a root's world the pre-pass decides clean, from the
		// shared graph (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:rowsVisited:)`), where a public
		// mock is laid out from its world built whole, from that world's declarations (`MockLowering.Result.fulfillersOfWorldBuiltWhole`),
		// and folded over its world otherwise, counted in `worldsWalkedForImports`.
		var worldsWalkedForImports = 0
		var sharedDeclarationsVisitedForImports = 0
		var laidOutLoweredRoots = [(root: GeneratedRoot, lowered: MockLowering.LoweredRoot)]()
		var laidOutRootsForImportsReport = [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot, lowered: MockLowering.Result, ownImportsOfTopGraph: MockWorldsSharing.OwnImportsOfTopGraph?)]()
		for (((instantiable, unbuilt, _), lowering), ownImportsOfTopGraph) in zip(zip(unbuiltMockRoots, unbuiltLowerings), ownImportsOfTopGraphs) {
			guard let lowered = lowering.result else { continue }
			let fulfillersOfWorld: Set<FulfillerImports.Fulfiller>
			if let folded = foldedFactsOfUnbuiltRoots[instantiable.concreteInstantiable] {
				fulfillersOfWorld = folded.fulfillers
			} else if let fromWorldBuiltWhole = lowered.fulfillersOfWorldBuiltWhole {
				fulfillersOfWorld = fromWorldBuiltWhole
			} else if let fromSharedGraph = sharing?.imports(ofCleanMockedType: instantiable.concreteInstantiable, calledHomeRows: lowered.calledHomeRows, homes: prelaidRows?.homes, rowsDeclaration: unbuilt.rowsDeclaration, ownImportsOfTopGraph: ownImportsOfTopGraph, rowsVisited: &sharedDeclarationsVisitedForImports) {
				fulfillersOfWorld = fromSharedGraph
			} else {
				worldsWalkedForImports += 1
				fulfillersOfWorld = TypeFactsImports(root: unbuilt.worldRoot.scope, buildingMock: true).fulfillers
			}
			laidOutLoweredRoots.append((
				root: GeneratedRoot(
					typeDescription: instantiable.concreteInstantiable,
					sourceFilePath: instantiable.sourceFilePath,
					code: "",
					fulfillers: fulfillersOfWorld.union(unbuilt.fulfillersOfMockOutsideTree(of: instantiable, mockDefaults: flatParameterMockDefaults)),
				),
				lowered: MockLowering.LoweredRoot(
					mockedType: instantiable.concreteInstantiable,
					lowered: lowered,
					emittedMergedCode: "",
					mockedTypeFulfiller: typeDescriptionToFulfillingInstantiableMap[instantiable.concreteInstantiable].flatMap(FulfillerImports.Fulfiller.init(instantiable:)),
				),
			))
			if MockFileImportsObservation.observer != nil {
				laidOutRootsForImportsReport.append((instantiable: instantiable, unbuilt: unbuilt, lowered: lowered, ownImportsOfTopGraph: ownImportsOfTopGraph))
			}
		}
		// Each home a mock calls, and each home a home calls, is declared once, in its type's extension: in the file of the
		// type's own mock where this run mocks the type, else in the file of the mocked type that hosts it
		// (`MockHomes.declarationsByHost(callers:selfHostedTypes:)`), chosen by source order so that no rename moves it. Every
		// mock root's type hosts its own: those that keep their trees and those laid out with none.
		let homes = prelaidRows?.homes
		let homeCallers = zip(unbuiltMockRoots, unbuiltLowerings)
			.compactMap { root, lowering in lowering.result.map { (instantiable: root.instantiable, calledHomeRows: $0.calledHomeRows) } }
			.sorted { Dependency.DeclarationLocation.precedesInSourceOrder($0.instantiable.declarationLocation, $1.instantiable.declarationLocation) }
			.map { (host: $0.instantiable.concreteInstantiable, calledRows: $0.calledHomeRows) }
		let selfHostedTypes = (mockRoots.map(\.instantiable.concreteInstantiable) + unbuiltMockRoots.map(\.instantiable.concreteInstantiable)).sorted { first, second in
			Dependency.DeclarationLocation.precedesInSourceOrder(typeDescriptionToFulfillingInstantiableMap[first]?.declarationLocation, typeDescriptionToFulfillingInstantiableMap[second]?.declarationLocation)
		}
		let homeTextsByHost = homes.map { $0.declarationsByHost(callers: homeCallers, selfHostedTypes: selfHostedTypes) } ?? [:]
		// What a host's file imports for the homes it writes, read from the pre-pass before its state is released.
		var importsOfHostedRowsByHost = [TypeDescription: Set<FulfillerImports.Fulfiller>]()
		if let sharing, let homes {
			for (host, homeTexts) in homeTextsByHost {
				importsOfHostedRowsByHost[host] = sharing.importsOfHostedRows(homeTexts.map(\.rows), homes: homes)
			}
		}
		// The roots left unbuilt are lowered and their files' imports read, so each world's top graph and the graph each root
		// was named from are read no more: released here, before the roots whose records were refused build their trees and
		// every tree root is lowered, where a module of tree roots peaks. A test that observes the rows, the sharing or the
		// files' imports reads the pre-pass after the trees are lowered, so it keeps it until then.
		let unbuiltMockRootLowerings = zip(unbuiltMockRoots, unbuiltLowerings).map { root, lowering in (mockedType: root.instantiable.concreteInstantiable, lowering: lowering) }
		let rootsAfterLowering = unbuiltMockRoots.map { (instantiable: $0.instantiable, promoted: $0.promoted) }
		unbuiltMockRoots = []
		if rowsObserver == nil, sharingObserver == nil, MockFileImportsObservation.observer == nil {
			sharing = nil
			prelaidRows = nil
			mockWorldsGraphs = nil
			mockWorldsActorScan = nil
			cleanLoweringOracle = nil
			topGraphNaming = nil
		}
		var laidOutUnbuiltMockRoots = [(instantiable: Instantiable, lowered: MockLowering.Result)]()
		// Where a test observes node records, each root laid out with no tree is also lowered from its tree by the walk, once
		// the module's mocks are generated, and the two whole texts are compared, as a production root's laid-out code is
		// compared with its tree's.
		var comparedLaidOutRoots = [(instantiable: Instantiable, promoted: PromotedMockRoot, laidOut: MockLowering.Result)]()
		for ((instantiable, promoted), lowering) in zip(rootsAfterLowering, unbuiltLowerings) {
			if let lowered = lowering.result {
				laidOutUnbuiltMockRoots.append((instantiable: instantiable, lowered: lowered))
				// A root that calls homes is compared too: its report carries the claims and the homes that put its walk's local
				// functions back (`NodeRecordsHomesToRestore`).
				// It owes that comparison: no root left unbuilt is exempt.
				NodeRecordsOracleObservation.report(.taken(root: instantiable.concreteInstantiable.asSource, path: .mockUnbuilt, exemption: nil))
				if NodeRecordsObservation.observer != nil {
					comparedLaidOutRoots.append((instantiable: instantiable, promoted: promoted, laidOut: lowered))
				}
				MockRootTreeSkipObservation.observer?(MockRootTreeSkipReport(root: instantiable.concreteInstantiable.asSource, outcome: MockRootTreeSkipReport.leftUnbuilt))
			} else {
				let mockRootTree = try await buildMockRootTree(of: promoted, receivedPropertiesCache: &receivedPropertiesCache, constructionMemo: &constructionMemo, worldAnswersFold: &worldAnswersFold)
				mockRoots.append((instantiable: instantiable, scopeGenerator: mockRootTree.generator))
				// The tree built after the records refuse the root imports what its tree builds, which its file spells: with no
				// facts it would import only what lies outside the tree. Its `Sendable` configuration types were read from its
				// world before it was lowered, so no fold over its world is made for them.
				treeFactsByMockedType[instantiable.concreteInstantiable] = treeFactsOfWorld(mockRootTree.worldRoot, instantiable, false)
				TreeFallbackObservation.record(.mockBuiltAfterRecordsRefused(lowering.refusal), root: instantiable.concreteInstantiable.asSource)
				MockRootTreeSkipObservation.observer?(MockRootTreeSkipReport(root: instantiable.concreteInstantiable.asSource, outcome: MockRootTreeSkipReport.builtAfterRecordsRefused))
			}
		}
		// Every tree this run builds is built: the memo and the cache are read again only where a test compares a root laid out
		// with no tree with its tree, below. Released here, before the roots are lowered, as where no root was left unbuilt above.
		if comparedLaidOutRoots.isEmpty {
			constructionMemo = ConstructionMemo()
			receivedPropertiesCache = ReceivedPropertiesCache()
		}
		mockRoots.sort { $0.instantiable.concreteInstantiable < $1.instantiable.concreteInstantiable }
		let fulfillingInstantiables = typeDescriptionToFulfillingInstantiableMap
		var recordedWorldRoots = [TypeDescription: MockWorldRoot]()
		if let worldRootRecording {
			worldRootRecording.continuation.finish()
			for await (mockedType, worldRoot) in worldRootRecording.stream {
				recordedWorldRoots[mockedType] = worldRoot
				// A root that keeps its tree is laid out from the world the pre-pass built whole to name it, where it built one.
				recordedWorldRoots[mockedType]?.worldBuiltWhole = worldsBuiltWholeOfTreeRoots[mockedType]
			}
		}
		// The mock roots in the order their lowerings are joined, type order, those laid out with no tree among the others.
		let mockedTypesInLoweringOrder = (mockRoots.map(\.instantiable.concreteInstantiable) + laidOutUnbuiltMockRoots.map(\.instantiable.concreteInstantiable)).sorted()
		// Where a test observes the mock worlds' sharing, it is decided once here, from the worlds in the order their roots
		// are lowered, before any lowering starts.
		if let observer = MockWorldsTableObservation.observer {
			let worlds = mockedTypesInLoweringOrder.compactMap { mockedType in
				recordedWorldRoots[mockedType].map { (mockedType: mockedType, root: $0.scope) }
			}
			let table = MockWorldsTable(worlds: worlds)
			var recordFacts = TypeFactsRecordFacts.ByRecord(reading: frozenModuleRecordFacts)
			let shared = await MockWorldsSharedGraph(everyWorldOf: table, recordFacts: &recordFacts)
			// The oracle: each world's facts taken from the shared graph against the world built whole, and the shared graph
			// against the one its worlds make added one per round.
			let worldsBuiltWhole = worlds.map { UnbuiltMockRoot.worldBuiltWhole(of: $0.root, recordFacts: &recordFacts) }
			// The rounds in the table's order and in its reverse, whose parents answer as one round's: no world added later
			// changes what a world added before answers of its parents.
			let rounds = await MockWorldsSharedGraph(addingOneWorldPerRoundOf: table, recordFacts: &recordFacts)
			let reversedRounds = await MockWorldsSharedGraph(addingOneWorldPerRoundOf: table, isReversed: true, recordFacts: &recordFacts)
			var differences = shared.differences(fromWorldsBuiltWhole: worldsBuiltWhole) + shared.differences(fromWorldsAddedInRounds: rounds)
			differences += shared.parentDifferences(fromWorldsAddedInRounds: rounds)
			differences += shared.parentDifferences(fromWorldsAddedInRounds: reversedRounds)
			observer(table.report(shared: shared, differences: differences))
		}
		// A root that builds no world is lowered by its walk with no records (`MockRootTreeChecks.buildsNoWorld`).
		let worldRoots = recordedWorldRoots.filter { !typesBuildingNoWorld.contains($0.key) }
		var recordedPromotions = [TypeDescription: MockRootPromotion]()
		if let promotionRecording {
			promotionRecording.continuation.finish()
			for await promotion in promotionRecording.stream {
				recordedPromotions[promotion.mockedType] = promotion
			}
		}
		let promotions = recordedPromotions
		let treeFacts = treeFactsByMockedType
		let lowerTreeRoots = { (roots: [(instantiable: Instantiable, scopeGenerator: ScopeGenerator)], context: ScopeGenerator.MockContext) in
			try await BoundedConcurrency.map(roots, width: BoundedConcurrency.mockRootWidth) { instantiableAndMockRoot, _ in
				let (instantiable, mockRoot) = instantiableAndMockRoot
				let facts = treeFacts[instantiable.concreteInstantiable]
				await facts?.compareFulfillersWithWalk(of: instantiable, tree: mockRoot)
				let treeFulfillers = facts?.fulfillers ?? []
				async let fulfillersOutsideTree = mockRoot.fulfillersOfMockOutsideTree(mockDefaults: flatParameterMockDefaults)
				let lowered = try await mockRoot.lowerMockRoot(context: context, worldRoot: worldRoots[instantiable.concreteInstantiable], promotion: promotions[instantiable.concreteInstantiable])
				return await (
					root: GeneratedRoot(
						typeDescription: instantiable.concreteInstantiable,
						sourceFilePath: instantiable.sourceFilePath,
						code: "",
						fulfillers: treeFulfillers.union(fulfillersOutsideTree),
					),
					lowered: MockLowering.LoweredRoot(
						mockedType: instantiable.concreteInstantiable,
						lowered: lowered,
						emittedMergedCode: "",
						mockedTypeFulfiller: fulfillingInstantiables[instantiable.concreteInstantiable].flatMap(FulfillerImports.Fulfiller.init(instantiable:)),
					),
				)
			}
		}
		// A tree root of a shared call's first world spells its fills' functions for the others, as a root left unbuilt does.
		let loweredTreeRoots = try await MockWorldsRowsObservation.$recordsWorldBuiltWhole.withValue(recordsWorldBuiltWhole) {
			let (treeSpelledFills, treeSpelledFillsContinuation) = AsyncStream.makeStream(of: SpelledFillRecording.Spelling.self)
			let spellingTreeLowerings = try await SpelledFillRecording.$continuation.withValue(treeSpelledFillsContinuation) {
				try await lowerTreeRoots(mockRoots.filter { spellingMockedTypes.contains($0.instantiable.concreteInstantiable) }, lowerContext)
			}
			treeSpelledFillsContinuation.finish()
			for await spelling in treeSpelledFills {
				lowerContext.publicMockCallParts.store(spelling)
			}
			let otherTreeLowerings = try await lowerTreeRoots(mockRoots.filter { !spellingMockedTypes.contains($0.instantiable.concreteInstantiable) }, lowerContext)
			var spellingTreeLoweringsLeft = spellingTreeLowerings[...]
			var otherTreeLoweringsLeft = otherTreeLowerings[...]
			return mockRoots.compactMap { root in
				spellingMockedTypes.contains(root.instantiable.concreteInstantiable) ? spellingTreeLoweringsLeft.popFirst() : otherTreeLoweringsLeft.popFirst()
			}
		}
		// Every tree is lowered: only a public mock of this module reads its tree again, for the plan its module stores. The
		// others are released now, before the configurations and the files are written, where the module's mocks peak.
		let treesReadAgain = mockRoots.filter { storesPublicMockPlans && ownPublicMockTypes.contains($0.instantiable.concreteInstantiable) }
		Self.releaseInBackground(mockRoots.filter { !(storesPublicMockPlans && ownPublicMockTypes.contains($0.instantiable.concreteInstantiable)) }.map(\.scopeGenerator))
		mockRoots = treesReadAgain
		// Where a test observes the rows, they are made once the roots are lowered, with each world's names, in the order
		// the roots are lowered, and compared with each world built whole.
		worldsBuiltWhole.continuation.finish()
		var builtWholeByType = [TypeDescription: MockWorldBuiltWhole]()
		// The mocked types whose worlds a lowering built whole, the oracle of a clean lowering aside.
		var typesBuiltWholeByLowering = Set<TypeDescription>()
		for await (mockedType, builtWhole, isOracles) in worldsBuiltWhole.stream {
			builtWholeByType[mockedType] = builtWhole
			if !isOracles {
				typesBuiltWholeByLowering.insert(mockedType)
			}
		}
		if let rowsObserver {
			// The pre-pass's rows where it ran, made before any root was lowered; otherwise made here.
			let rows: MockWorldsRows
			let mockedTypes: [TypeDescription]
			var differences = [String]()
			if let sharing {
				rows = sharing.rows
				mockedTypes = sharing.worlds.map(\.mockedType)
				// The rows the pre-pass made from each root's names, before any root was lowered, are the rows made after the
				// roots are lowered from the names and bindings each world built whole read, row by row; a world whose records
				// built whole are refused hands over none, and keeps the pre-pass's. Only the worlds the pre-pass laid out take rows
				// (`MockWorldsSharing.isLaidOut`), as there.
				var rowsAfterLowering = MockWorldsRows.Builder(
					shared: sharing.shared,
					namesByWorld: sharing.worlds.map { world in world.names.map { builtWholeByType[world.mockedType]?.world.mockRootNames ?? $0.names } },
					rootBindingsByWorld: sharing.worlds.map { world in
						builtWholeByType[world.mockedType].map { NodeRecords.mockRootBindings(outerDeclarations: $0.outerDeclarations, in: $0.world) } ?? world.names?.rootBindings ?? []
					},
				)
				rowsAfterLowering.addWorlds(sharing.isLaidOut.indices.filter { sharing.isLaidOut[$0] })
				differences += rows.differences(fromRowsAfterLowering: rowsAfterLowering.finished(), mockedTypes: mockedTypes.map(\.asSource))
			} else {
				let worlds = mockedTypesInLoweringOrder.compactMap { mockedType in
					recordedWorldRoots[mockedType].map { (mockedType: mockedType, root: $0.scope) }
				}
				mockedTypes = worlds.map(\.mockedType)
				var rowsRecordFacts = TypeFactsRecordFacts.ByRecord(reading: frozenModuleRecordFacts)
				rows = await MockWorldsRows(
					shared: MockWorldsSharedGraph(everyWorldOf: MockWorldsTable(worlds: worlds), recordFacts: &rowsRecordFacts),
					namesByWorld: mockedTypes.map { builtWholeByType[$0]?.records == nil ? nil : builtWholeByType[$0]?.world.mockRootNames },
					rootBindingsByWorld: mockedTypes.map { mockedType in
						builtWholeByType[mockedType].map { NodeRecords.mockRootBindings(outerDeclarations: $0.outerDeclarations, in: $0.world) } ?? []
					},
				)
			}
			let builtWhole = mockedTypes.map { builtWholeByType[$0] }
			differences += rows.differences(fromWorldsBuiltWhole: builtWhole)
			rowsObserver(rows.report(mockedTypes: mockedTypes.map(\.asSource), differences: differences))
		}

		// The roots laid out with no tree, their imports read before the pre-pass was released, join the others in type order.
		var loweredRoots = (consume loweredTreeRoots + consume laidOutLoweredRoots).sorted { $0.root.typeDescription < $1.root.typeDescription }
		// Where the pre-pass ran, the configuration records of every root in mocked type order, once for the module: each
		// root laid out from its clean world expands the entries its walk took, each entry at most once in the module, and
		// every other root keeps its own records (`MockWorldsConfigurationRecords.configurationRecordsInRootOrder(of:)`).
		// Only the clean roots are passed, in the same order: another root's records expand no entry, and copying them,
		// while every root's code is held, would raise the module's peak for a list equal to the one the root holds.
		var configurationEntriesExpandedCount = 0
		if let moduleConfigurations {
			let cleanRoots = loweredRoots.indices.compactMap { index in
				cleanConfigurationSurfaces[loweredRoots[index].lowered.mockedType].map { (index: index, items: $0.items) }
			}
			let (recordsByCleanRoot, expandedEntryCount) = moduleConfigurations.configurationRecordsInRootOrder(of: cleanRoots.map(\.items))
			configurationEntriesExpandedCount = expandedEntryCount
			for (cleanRoot, records) in zip(cleanRoots, recordsByCleanRoot) {
				loweredRoots[cleanRoot.index].lowered.replaceConfigurations(with: records)
			}
		}

		// Where a test observes the sharing, each world is judged clean or built whole once the roots are lowered, and a
		// clean world's records are made and compared with the world built whole.
		if let sharingObserver, let sharing {
			sharingObserver(try MockWorldsSharedGraph.$standsInForTests.withValue(true) { try sharing.report(
				worldsBuiltWhole: sharing.worlds.map { builtWholeByType[$0.mockedType] },
				lowerings: unbuiltMockRootLowerings,
				typesBuiltWholeByLowering: typesBuiltWholeByLowering,
				handWrittenMockDefaultParameters: mockContext.handWrittenMockDefaultParameters,
				moduleConfigurationEntryCount: moduleConfigurations?.entries.count ?? 0,
				configurationEntriesExpandedCount: configurationEntriesExpandedCount,
				worldsWalkedForImports: worldsWalkedForImports,
				sharedDeclarationsVisitedForImports: sharedDeclarationsVisitedForImports,
				worldsBuiltWholeForNames: worldsBuiltWholeForNames,
				topGraphNaming: topGraphNaming,
			) })
		}

		// The second whole-module gate, not run by `requirements(of:)`: a type whose constructions read its configuration
		// two ways is rejected, read from the records of every root's lowering. It runs after the roots are lowered, so
		// that an error lowering a root is reported first.
		let conflicts = MockLowering.configurationsBuiltTwoWays(
			of: loweredRoots.map { (mockedType: $0.lowered.mockedType, lowered: $0.lowered.lowered) },
			mockDeclarationLocations: mockDeclarationLocations,
		)
		if !conflicts.isEmpty {
			throw DependencyTreeGeneratorError.configurationBuiltTwoWays(conflicts)
		}

		let sharingForImportsReport = MockFileImportsObservation.observer == nil ? nil : sharing
		// Every root is lowered and its imports read, so the pre-pass's state (the shared graph and its rows, the pre-laid rows
		// and the module's configuration records), where a test's observer kept it past the trees, is read no more: released here, before the configurations and the files are
		// written, where the module's mock generation peaks, rather than when `generateMockCode` returns.
		sharing = nil
		prelaidRows = nil
		moduleConfigurations = nil
		mockWorldsGraphs = nil
		mockWorldsActorScan = nil
		cleanLoweringOracle = nil
		topGraphNaming = nil
		// The plain form of the types the roots laid out from node records enter the places of their cycles with is declared
		// once for the module, at file scope in the module's mock configuration file, which no rename of a type or a file
		// moves, whether or not a root kept its tree: each member a root's calls use, with a bit word for every 64 slots the
		// most of any root enters.
		let enteredPlacesUses = loweredRoots.compactMap(\.lowered.lowered.moduleEnteredPlacesUse)
		let enteredPlacesDeclaration = enteredPlacesUses.isEmpty ? nil : MockEnteredSlot.mockEnteredPlacesDeclaration(
			form: .plain,
			entersNearest: enteredPlacesUses.contains(where: \.entersNearest),
			passes: enteredPlacesUses.contains(where: \.passes),
			leavesOut: enteredPlacesUses.contains(where: \.leavesOut),
			readsFieldBeforeNearest: enteredPlacesUses.contains(where: \.readsFieldBeforeNearest),
			slotCount: enteredPlacesUses.map(\.slotCount).max() ?? 0,
		).dropLast().joined(separator: "\n")
		if let claimsObserver = MockHomeClaimsObservation.observer {
			var claimsByType = [TypeDescription: MockHomeClaims]()
			for root in laidOutUnbuiltMockRoots {
				claimsByType[root.instantiable.concreteInstantiable] = root.lowered.homeClaims
			}
			claimsObserver(claimsByType)
		}
		// The roots' code is read no more but from `loweredRoots`, which hands each root's to its file below.
		laidOutUnbuiltMockRoots = []
		let (rootedConfigurationCodes, mockConfigurationCode, mockConfigurationFulfillers) = MockLowering.configurationCode(
			of: loweredRoots.map(\.lowered),
			moduleDeclarations: enteredPlacesDeclaration.map { [$0] } ?? [],
			mockConditionalCompilation: mockConditionalCompilation,
			sendableConfigurationTypeNames: sendableConfigurationTypeNames,
			publicMockContext: publicMockContext,
		)
		// The extensions that declare each host's homes, as its file writes them.
		func homeExtensions(_ homeTexts: [(type: TypeDescription, text: String, rows: [Int32])]) -> [String] {
			Dictionary(grouping: homeTexts, by: \.type).sorted(by: { $0.key < $1.key }).map { homedType, texts in
				["extension \(homedType.asSource) {", texts.map(\.text).joined(separator: "\n\n"), "}"].joined(separator: "\n")
			}
		}
		// Each root's code is moved out of `loweredRoots` and its configuration and homes appended to it in place, so that at
		// the module's peak no root's code is held twice, as a merged copy would be beside the code it copies.
		let generatedRoots = zip(loweredRoots.indices, rootedConfigurationCodes).map { index, rootedConfigurationCode in
			let root = loweredRoots[index].root
			var code = loweredRoots[index].lowered.takeCode()
			if let rootedConfigurationCode {
				code += "\n\n"
				code += rootedConfigurationCode
			}
			if let homeTexts = homeTextsByHost[root.typeDescription] {
				let extensionText = homeExtensions(homeTexts).joined(separator: "\n\n")
				if let mockConditionalCompilation {
					code += "\n\n#if \(mockConditionalCompilation)\n\(extensionText)\n#endif"
				} else {
					code += "\n\n\(extensionText)"
				}
			}
			// A host's file imports what the homes it writes spell, which no caller's file imports for them.
			var fulfillers = root.fulfillers
			if let hostedImports = importsOfHostedRowsByHost[root.typeDescription] {
				fulfillers.formUnion(hostedImports)
			}
			return GeneratedRoot(typeDescription: root.typeDescription, sourceFilePath: root.sourceFilePath, code: code, fulfillers: fulfillers)
		}
		MockWorldsSharedGraph.$standsInForTests.withValue(true) {
			MockFileImportsObservation.report(sharing: sharingForImportsReport, homes: homes, laidOutRoots: laidOutRootsForImportsReport, homeTextsByHost: homeTextsByHost, generatedRoots: generatedRoots, mockDefaults: flatParameterMockDefaults)
		}

		// The plan of each of the module's own public mocks, as a module that calls the mock reads it, made from the mock
		// root this run built once every check has passed, so that no module above builds the mock's tree to compute it
		// (`computePublicMockPlans(of:into:modulesReadByRunOfModule:)`).
		var storedPublicMockPlans = [StoredPublicMockPlan]()
		if storesPublicMockPlans, let publicMockContext {
			// In mocked type order, the roots left unbuilt among the others.
			var ownPlans = ownPublicMockPlansOfWorlds
			for (instantiable, mockRoot) in mockRoots where ownPublicMockTypes.contains(instantiable.concreteInstantiable) && ownPlans[instantiable.concreteInstantiable] == nil {
				ownPlans[instantiable.concreteInstantiable] = await Self.ownPublicMockPlan(of: instantiable, mockRoot: mockRoot, mockDefaults: flatParameterMockDefaults, publicMockContext: publicMockContext)
			}
			for (_, ownPlan) in ownPlans.sorted(by: { $0.key < $1.key }) {
				storedPublicMockPlans.append(StoredPublicMockPlan(ownPlan))
			}
		}

		// Built after every other report and with no observer, so that the comparison changes nothing a test observes. The work
		// of building and lowering the trees a test compares is no run's, so the tests that count a run's work count none of
		// it: each is a whole world per root, which the root laid out with no tree never builds.
		let homeDeclarations = comparedLaidOutRoots.contains { !$0.laidOut.calledHomeRows.isEmpty } ? homeTextsByHost.sorted { $0.key < $1.key }.flatMap { homeExtensions($0.value) } : []
		try await GenerationWork.$observer.withValue(nil) {
			for (instantiable, promoted, laidOut) in comparedLaidOutRoots {
				let scopeGenerator = try await buildMockRootTree(of: promoted, receivedPropertiesCache: &receivedPropertiesCache, constructionMemo: &constructionMemo, worldAnswersFold: &worldAnswersFold).generator
				let walked = try await NodeRecordsObservation.$laysOutMockRoots.withValue(false) {
					try await NodeRecordsObservation.$observer.withValue(nil) {
						try await scopeGenerator.lowerMockRoot(context: mockContext, promotion: promotions[instantiable.concreteInstantiable])
					}
				}
				Self.reportMockTextDifferences(of: instantiable.concreteInstantiable.asSource, walked: walked.code, laidOut: ScopeGenerator.codeDeclaringEnteredPlacesInMock(laidOut.code, use: laidOut.moduleEnteredPlacesUse), homesToRestore: laidOut.calledHomeRows.isEmpty ? nil : NodeRecordsHomesToRestore(claims: laidOut.homeClaims, homeDeclarations: homeDeclarations))
			}
		}

		// Freeing the mock roots' trees keeps a core busy for a while on a large module, and nothing generated waits for it.
		Self.releaseInBackground(mockRoots.map(\.scopeGenerator))
		mockRoots = []
		return MockGenerationResult(
			generatedRoots: generatedRoots,
			mockConfigurationCode: mockConfigurationCode,
			mockConfigurationFulfillers: mockConfigurationFulfillers,
			storedPublicMockPlans: storedPublicMockPlans,
		)
	}

	/// Releases `scopeGenerators` on a task of its own, so that freeing their trees delays no caller.
	private static func releaseInBackground(_ scopeGenerators: consuming [ScopeGenerator]) {
		Task.detached(priority: .background) { [scopeGenerators] in
			withExtendedLifetime(scopeGenerators) {}
		}
	}

	/// Which declarations a mention in each module of a view can name, the view being `viewer`'s, over `instantiables` and
	/// `plainTypeDeclarations`; every one when the run is not told what each module reads, or knows no viewer.
	static func moduleReach(
		viewedFrom viewer: ModuleIdentity?,
		instantiables: [TypeDescription: Instantiable],
		plainTypeDeclarations: [PlainTypeDeclaration],
		modulesReadByRunOfModule: (@Sendable (_ moduleName: String) -> TypeAccessProof.ModuleReach.ModulesRead)?,
	) -> TypeAccessProof.ModuleReach {
		guard let viewer, let modulesReadByRunOfModule else { return .unknown }
		return TypeAccessProof.ModuleReach(viewer: viewer, instantiables: instantiables.values, plainTypeDeclarations: plainTypeDeclarations, modulesReadByRunOfModule: modulesReadByRunOfModule)
	}

	/// The one proof of every type's access over the module's declarations, as this run's module mentions them, which a
	/// call that needs it makes once and hands to each reader: the public mock context, and the signatures of the seams
	/// this module generates. It is built the first time a reader asks for it, so a run whose module generates no seam
	/// and declares no public mock builds none.
	func ownAccessProof() -> OwnAccessProof {
		OwnAccessProof(
			instantiables: typeDescriptionToFulfillingInstantiableMap,
			plainTypeDeclarations: plainTypeDeclarations,
			emittingModule: emittingModule,
			runModuleName: seams.currentModule.moduleName,
		)
	}

	/// The proof of every type's access over a run's own declarations, built once, when first read (`ownAccessProof()`).
	/// A local of the call that makes it, never stored on the generator, and read only on the generator's actor.
	final class OwnAccessProof {
		init(instantiables: [TypeDescription: Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], emittingModule: EmittingModule?, runModuleName: String?) {
			self.instantiables = instantiables
			self.plainTypeDeclarations = plainTypeDeclarations
			self.emittingModule = emittingModule
			self.runModuleName = runModuleName
		}

		/// The proof, over the declarations the module sees, with the module's own files and the modules each module
		/// reads as the run's module tells them.
		private(set) lazy var proof: TypeAccessProof = {
			GenerationLayerObservation.record(.accessProof(ofModule: runModuleName, inCallersView: false), inRunOf: runModuleName)
			return TypeAccessProof(
				instantiables: instantiables,
				plainTypeDeclarations: plainTypeDeclarations,
				isOwnFile: emittingModule?.isOwnFile,
				reach: DependencyTreeGenerator.moduleReach(viewedFrom: emittingModule?.identity, instantiables: instantiables, plainTypeDeclarations: plainTypeDeclarations, modulesReadByRunOfModule: emittingModule?.modulesReadByRunOfModule),
			)
		}()

		private let instantiables: [TypeDescription: Instantiable]
		private let plainTypeDeclarations: [PlainTypeDeclaration]
		private let emittingModule: EmittingModule?
		private let runModuleName: String?
	}

	/// The context every public mock of the module shares: the proof of every type's access over the module's
	/// declarations (`ownAccessProof()`), the module of each type, and the names of the module-level configurations; and
	/// the comment the `public` declarations this module generates carry, naming the types they name that it reads no
	/// declaration of, or `nil` when the run writes none (`SeamResolution.carriesUnreadTypeComment`). Made once by each
	/// call that needs it.
	func makePublicMockContext(proof: TypeAccessProof) -> PublicMockContext {
		let moduleName = emittingModule?.identity.moduleName
		var moduleNameByType = [TypeDescription: String]()
		for instantiable in typeDescriptionToFulfillingInstantiableMap.values {
			if let moduleName = instantiable.moduleName {
				moduleNameByType[instantiable.concreteInstantiable] = moduleName
			}
		}
		return PublicMockContext(
			proof: proof,
			unreadTypeComment: unreadTypeComment(proof: proof),
			moduleNameByType: moduleNameByType,
			moduleName: moduleName,
			configurationTypeNameByType: PublicMockContext.configurationTypeNames(
				of: typeDescriptionToFulfillingInstantiableMap.values.map(\.concreteInstantiable),
				moduleName: moduleName,
			),
			extendedTypeAccessNeedsByType: typeDescriptionToFulfillingInstantiableMap.values.reduce(into: [TypeDescription: [AccessNeed]]()) { needsByType, instantiable in
				guard instantiable.generateMock == .public else { return }
				let needs = Self.extendedTypeAccessNeeds(of: instantiable, in: extendedTypeDeclarations)
				if !needs.isEmpty {
					needsByType[instantiable.concreteInstantiable] = needs
				}
			},
		)
	}

	/// The comment the `public` declarations this module generates carry, naming the types they name that it reads no
	/// declaration of, or `nil` when the run writes none (`SeamResolution.carriesUnreadTypeComment`): the part of the public
	/// mock context (`makePublicMockContext(proof:)`) the initializers of the module's seams read.
	func unreadTypeComment(proof: TypeAccessProof) -> UnreadTypeComment? {
		seams.carriesUnreadTypeComment ? UnreadTypeComment(proof: proof, mentioningModule: .generatedCode(ofModuleNamed: emittingModule?.identity.moduleName, isRunsOwnModule: true)) : nil
	}

	/// Whether a public mock is a mock root of this run (`generateMockCode`): one declared in `sourceFilePaths`, the module's
	/// own files, or named in `listed`; where the run names no files, any public mock. A module that only sees other
	/// modules' public mocks has none, and needs neither their scopes with holes nor their context.
	func generatesPublicMockRoot(declaredIn sourceFilePaths: Set<String>?, listed: Set<String>) -> Bool {
		typeDescriptionToFulfillingInstantiableMap.values.contains { instantiable in
			guard instantiable.generateMock == .public else { return false }
			guard let sourceFilePaths else { return true }
			return listed.contains(instantiable.concreteInstantiable.asSource)
				|| instantiable.sourceFilePath.map(sourceFilePaths.contains) ?? false
		}
	}

	/// What every mock root is built from: the scope of each type a mock can build, and what completes a mock
	/// root's tree.
	struct MockScopes {
		/// These scopes, with the tree of a public mock built from `publicMockTypeDescriptionToScopeMap`.
		func forMockRoot(_ instantiable: Instantiable) -> MockScopes {
			guard instantiable.generateMock == .public, let publicMockTypeDescriptionToScopeMap, let frozenPublicMockScopeMap, let publicMockReceivedCycleFacts, let publicMockPromotionFacts else { return self }
			var mockScopes = self
			mockScopes.typeDescriptionToScopeMap = publicMockTypeDescriptionToScopeMap
			mockScopes.frozenScopeMap = frozenPublicMockScopeMap
			mockScopes.promotionFacts = publicMockPromotionFacts
			mockScopes.receivedCycleFacts = publicMockReceivedCycleFacts
			return mockScopes
		}

		/// The `@Instantiated(erasedToConcreteExistential: true)` properties that erase a concrete type to each
		/// type, in any module, keyed by the property's type and, for a lazily instantiated property, by the
		/// type of its instance.
		let erasureDeclarations: [TypeDescription: Set<ErasureDeclaration>]
		/// The concrete type a mock builds an erased type from: the one concrete type `erasureDeclarations`
		/// erase to it.
		let erasedToConcreteTypeMap: [TypeDescription: TypeDescription]
		var typeDescriptionToScopeMap: [TypeDescription: Scope]
		/// The scopes a public mock's tree is built from: `typeDescriptionToScopeMap`'s, but with a hole wherever an
		/// `@Instantiated` property's type has no declaration (`createMockTypeDescriptionToScopeMapping`). `nil` when the
		/// module declares no public mock.
		var publicMockTypeDescriptionToScopeMap: [TypeDescription: Scope]?
		/// `typeDescriptionToScopeMap`, frozen, which every mock root's tree is built from.
		var frozenScopeMap: FrozenScopeMap
		/// `publicMockTypeDescriptionToScopeMap`, frozen.
		let frozenPublicMockScopeMap: FrozenScopeMap?
		/// What promotion reads of `frozenScopeMap`'s records, folded once for the map, in the serial phase, before any mock
		/// root is promoted.
		var promotionFacts: PromotionRecordFacts
		/// What promotion's records path reads of `frozenPublicMockScopeMap`'s records, likewise.
		let publicMockPromotionFacts: PromotionRecordFacts?
		/// The facts of `typeDescriptionToScopeMap`'s scopes the fold of received properties reads, folded once for every
		/// mock root's promotion.
		var receivedCycleFacts: FulfillmentFold.ReceivedCycleFacts
		/// The facts of `publicMockTypeDescriptionToScopeMap`'s scopes, folded once.
		let publicMockReceivedCycleFacts: FulfillmentFold.ReceivedCycleFacts?
		/// The hand-written mock a flat parameter of `mock()` of each type defaults to
		/// (`flatParameterMockDefaults(in:emittingModule:)`).
		var flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]
		/// Where each concrete type's hand-written methods named `mock` are declared.
		let handWrittenMockLocationsByConcreteType: [TypeDescription: Set<Dependency.DeclarationLocation?>]
	}

	/// An `@Instantiated(erasedToConcreteExistential: true)` property, with the concrete type it erases.
	struct ErasureDeclaration: Hashable {
		let concreteType: TypeDescription
		let declaration: TypeRequirements.Erasure.Declaration
	}

	/// Builds the mock scope map and validates it, and collects what every mock root is built with.
	/// - Parameters:
	///   - additionalMocksToGenerate: The names of the types whose mocks are generated because they are listed.
	///   - mockEmittingModule: The module the mocks compile in, whose access to each hand-written mock decides which
	///     flat parameters default to one, or `nil` when no access needs checking (`emittingModuleToCheck`).
	///   - foreignPublicMockPlans: The plans of the public mocks of other modules the call has computed, which this adds to.
	///   - publicMockRootsDeclaredIn: The files of the module whose mocks are generated, whose public mocks, with those listed,
	///     are the mock roots built from the scopes with holes; `nil` for every public mock the map holds.
	///   - laterMockRootTypeNames: The names of the types whose mock roots later calls build from these scopes besides
	///     those `additionalMocksToGenerate` names and those that generate a mock, as `query needs` builds one for each
	///     type it is asked about: the module decides the cycle walks of the records their mock roots reach too.
	func mockScopes(
		additionalMocksToGenerate: Set<String>,
		laterMockRootTypeNames: Set<String> = [],
		publicMockRootsDeclaredIn publicMockRootSourceFilePaths: Set<String>? = nil,
		mockEmittingModule: EmittingModule?,
		receivedPropertiesCache: inout ReceivedPropertiesCache,
		foreignPublicMockPlans: inout PublicMockPlans,
	) async throws -> MockScopes {
		GenerationLayerObservation.record(.mockScopes(ofModule: seams.currentModule.moduleName), inRunOf: seams.currentModule.moduleName)
		// Build a map of erased wrapper types → concrete fulfilling types.
		// This lets mocks construct types like AnyUserService(DefaultUserService())
		// even when the erased type isn't directly @Instantiable.
		let erasureDeclarations = typeDescriptionToFulfillingInstantiableMap.values
			.reduce(into: [TypeDescription: Set<ErasureDeclaration>]()) { partialResult, instantiable in
				for dependency in instantiable.dependencies {
					if case let .instantiated(fulfillingTypeDescription, erasedToConcreteExistential) = dependency.source,
					   erasedToConcreteExistential,
					   let concreteType = fulfillingTypeDescription?.asInstantiatedType
					{
						let erasureDeclaration = ErasureDeclaration(
							concreteType: concreteType,
							declaration: TypeRequirements.Erasure.Declaration(
								declaringType: instantiable.concreteInstantiable,
								property: dependency.property,
								sourceFilePath: instantiable.sourceFilePath,
							),
						)
						partialResult[dependency.property.typeDescription, default: []].insert(erasureDeclaration)
						// A lazily instantiated dependency is also received by value, with the type of its instance.
						if let instanceProperty = dependency.property.asLazilyInstantiatedInstanceProperty {
							partialResult[instanceProperty.typeDescription, default: []].insert(erasureDeclaration)
						}
					}
				}
			}
		// An erased type that declarations erase different concrete types to is left out: nothing
		// says which one a mock should build, so a received property of that type stays a
		// required mock parameter.
		let erasedToConcreteTypeMap = erasureDeclarations.compactMapValues { erasureDeclarations in
			let concreteTypes = Set(erasureDeclarations.map(\.concreteType))
			return concreteTypes.count == 1 ? concreteTypes.first : nil
		}

		// Build mock scope mapping — like production but includes all types and
		// promotes received dependencies as instantiated children. A type another module generates a public mock for,
		// whose tree this module cannot build, is a leaf that calls that mock, so the map is built again with those.
		var typeDescriptionToScopeMap = createMockTypeDescriptionToScopeMapping(publicMockCalls: [:])
		// Every type built inline, the types whose public mocks the trees call among them, with this module's fills.
		let inlineTypeDescriptionToScopeMap = typeDescriptionToScopeMap
		var publicMockCalls = try await publicMockCalls(in: typeDescriptionToScopeMap, foreignPublicMockPlans: &foreignPublicMockPlans)
		// The scopes with holes serve only the public mocks that are mock roots here (`MockScopes.forMockRoot(_:)`): where the
		// run names the module's own files, a public mock declared in them or listed, and otherwise every public mock. A
		// module that only sees other modules' public mocks builds no second map, which was a whole module's freeze and
		// promotion fold for nothing.
		let generatesPublicMock = generatesPublicMockRoot(declaredIn: publicMockRootSourceFilePaths, listed: additionalMocksToGenerate.union(laterMockRootTypeNames))
		// Each kind of mock fills the same places and takes a builder for what a fill instantiates that nothing fulfills: a
		// public mock through a hole of its own tree, an internal mock as a seam's internal mock does
		// (`ScopeGenerator.seamMockBuilders`).
		if !publicMockCalls.isEmpty {
			typeDescriptionToScopeMap = createMockTypeDescriptionToScopeMapping(publicMockCalls: publicMockCalls)
			let fills = holesFilled(byCallsOf: publicMockCalls, in: typeDescriptionToScopeMap)
			// A fill whose tree instantiates a type no declaration fulfills, spelled as no hole can be, is production's error
			// where a mock's tree reaches the call, in a build that compiles the generated mocks: the mocks are under the
			// module's mock condition, so a build that leaves it inactive never compiles the place the mock cannot fill, as
			// `validateHandWrittenMocksTakeOnlyFulfilledParameters` is checked only there.
			if compilesGeneratedMocks {
				try validateFillsInstantiateOnlyWhatCanBeFulfilled(fills.typesNoDeclarationCanFulfillByCalledType, additionalMocksToGenerate: additionalMocksToGenerate)
			}
			// A call that fills a builder declares no dependency for it, so the map is built again with the fills.
			if !fills.filledHoles.isEmpty {
				for (calledType, holes) in fills.filledHoles {
					publicMockCalls[calledType]?.filledHoles = holes
					publicMockCalls[calledType]?.filledPlaceFieldRuns = PublicMockCall.FilledPlaceFieldRuns(of: holes, interningIn: internerSpace)
				}
				typeDescriptionToScopeMap = createMockTypeDescriptionToScopeMapping(publicMockCalls: publicMockCalls)
			}
		}

		// The scopes of the types the mock-root loop below generates a mock for because they are listed.
		let additionalMockRootScopes = scopes(ofTypesNamed: additionalMocksToGenerate, in: typeDescriptionToScopeMap)
		// The renames of the declarations the walk below reads are checked before it reads them, as production checks the
		// renames of its trees before it builds scopes. Each mock root's tree, promoted dependencies included, is checked
		// again where the root is created.
		try Self.validateRenamesAreSpelledAsTheMacroAccepts(
			inTreesRootedAt: validatedRootInstantiables.sorted().compactMap { typeDescriptionToScopeMap[$0] }
				+ typeDescriptionToScopeMap.values.filter(\.instantiable.generatesMock)
				+ Array(additionalMockRootScopes),
			typeDescriptionToScopeMap: typeDescriptionToScopeMap,
		)
		// A call of another module's public mock whose places this module fills is judged for cycles as production judges a
		// call of that type's seam: over the trees built inline with the fills, from the mock roots and from each called type's
		// root, so that a calling mock reports the cycle its production tree reports.
		try validateCyclesOfCallsWithPlaces(
			publicMockCalls: publicMockCalls,
			inlineTypeDescriptionToScopeMap: inlineTypeDescriptionToScopeMap,
			additionalMocksToGenerate: additionalMocksToGenerate,
		)
		// Validate mock scopes for cycles. Mock-only types (generateMock: true without
		// isRoot) bypass root validation but can still have partially-lazy cycles.
		// Uses cyclesOnly to skip unfulfillable property checks — mock-only types
		// have unfulfillable received properties by design (they become mock parameters).
		// `collectReceivedProperties` gives a scope the same complete result however it is
		// reached, every scope it caches is in `typeDescriptionToScopeMap`, which outlives
		// this method in the result, and only complete results outlive a walk, so the caller's
		// one cache serves this validation and every mock root.
		try validatePropertiesAreFulfillable(
			typeDescriptionToScopeMap: typeDescriptionToScopeMap,
			additionalMockRootScopes: additionalMockRootScopes,
			receivedPropertiesCache: &receivedPropertiesCache,
			cyclesOnly: true,
		)

		// Locate the hand-written methods named `mock` (no `customMockName`) for
		// each concrete type. Several map entries can carry the same method
		// (merged and unmerged mockOnly slots), so locations are deduplicated.
		let handWrittenMockLocationsByConcreteType: [TypeDescription: Set<Dependency.DeclarationLocation?>] = typeDescriptionToFulfillingInstantiableMap.values
			.reduce(into: [TypeDescription: Set<Dependency.DeclarationLocation?>]()) { result, instantiable in
				guard instantiable.mockInitializer != nil,
				      instantiable.customMockName == nil
				else { return }
				result[instantiable.concreteInstantiable, default: []].insert(instantiable.mockDeclarationLocation)
			}

		let publicMockTypeDescriptionToScopeMap = generatesPublicMock
			? createMockTypeDescriptionToScopeMapping(publicMockCalls: publicMockCalls, buildsHoles: true)
			: nil
		let frozenScopeMap = FrozenScopeMap(freezing: typeDescriptionToScopeMap.lazy.map { (key: $0.key, scope: $0.value) }, interningIn: internerSpace)
		let frozenPublicMockScopeMap = publicMockTypeDescriptionToScopeMap.map { map in FrozenScopeMap(freezing: map.lazy.map { (key: $0.key, scope: $0.value) }, interningIn: internerSpace) }
		// Promotion reads each map's facts, folded once here, before any mock root is promoted, with the cycle walks of the
		// records the mock roots these scopes serve reach.
		let mockRootTypeNames = additionalMocksToGenerate.union(laterMockRootTypeNames)
		let promotionFacts = promotionRecordFacts(
			of: frozenScopeMap,
			in: typeDescriptionToScopeMap,
			erasedToConcreteTypeMap: erasedToConcreteTypeMap,
			emittingModule: mockEmittingModule,
			receivedPropertiesCache: receivedPropertiesCache,
			mockRootRecords: mockRootRecords(in: frozenScopeMap, of: typeDescriptionToScopeMap, typesNamed: mockRootTypeNames),
		)
		var publicMockPromotionFacts: PromotionRecordFacts?
		if let frozenPublicMockScopeMap, let publicMockTypeDescriptionToScopeMap {
			publicMockPromotionFacts = promotionRecordFacts(
				of: frozenPublicMockScopeMap,
				in: publicMockTypeDescriptionToScopeMap,
				erasedToConcreteTypeMap: erasedToConcreteTypeMap,
				emittingModule: mockEmittingModule,
				receivedPropertiesCache: receivedPropertiesCache,
				mockRootRecords: mockRootRecords(in: frozenPublicMockScopeMap, of: publicMockTypeDescriptionToScopeMap, typesNamed: mockRootTypeNames),
			)
		}
		return MockScopes(
			erasureDeclarations: erasureDeclarations,
			erasedToConcreteTypeMap: erasedToConcreteTypeMap,
			typeDescriptionToScopeMap: typeDescriptionToScopeMap,
			publicMockTypeDescriptionToScopeMap: publicMockTypeDescriptionToScopeMap,
			frozenScopeMap: frozenScopeMap,
			frozenPublicMockScopeMap: frozenPublicMockScopeMap,
			promotionFacts: promotionFacts,
			publicMockPromotionFacts: publicMockPromotionFacts,
			receivedCycleFacts: Self.receivedCycleFacts(of: typeDescriptionToScopeMap),
			publicMockReceivedCycleFacts: publicMockTypeDescriptionToScopeMap.map(Self.receivedCycleFacts(of:)),
			flatParameterMockDefaults: flatParameterMockDefaults(in: typeDescriptionToScopeMap, emittingModule: mockEmittingModule),
			handWrittenMockLocationsByConcreteType: handWrittenMockLocationsByConcreteType,
		)
	}

	/// Whether `unbuilt`, a public mock's root left unbuilt from `promoted`, whose scopes asked its world for its `Sendable`
	/// captures (`MockRootTreeChecks.asksWorldForSendableCaptures`), takes a wrapper whose instance its tree reads by value
	/// (`ScopeGenerator.instancesReadThroughPublicMockWrapperParameters(of:receivedProperties:)`), and its world, asked again
	/// with those wrappers, finds a capture. The tree declares such a wrapper above its root, where a `@Sendable` function
	/// that reads its instance captures it, as the tree's own build does once it knows them
	/// (`promoteMockRootScope`).
	static func publicMockWorldFindsCaptureOfWrapperParameter(of unbuilt: UnbuiltMockRoot, promoted: PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], worldAnswersFold: inout TypeFactsWorldAnswersFold) -> Bool {
		guard promoted.instantiable.generateMock == .public, promoted.scopeTreeChecks.asksWorldForSendableCaptures else { return false }
		let parameters = ScopeGenerator.mockRootParameters(instantiable: promoted.instantiable, mockDefaults: flatParameterMockDefaults, treeNames: unbuilt.treeNames.names, inputs: unbuilt.inputs)
		let instances = ScopeGenerator.instancesReadThroughPublicMockWrapperParameters(of: parameters, receivedProperties: unbuilt.inputs.receivedProperties)
		guard !instances.isEmpty else { return false }
		return worldAnswersCountingQuestions(of: promoted, boundProperties: promoted.allReceived, instancesReadThroughWrapperParameters: instances, fold: &worldAnswersFold)?.findsSendableCapture == true
	}

	/// `worldAnswers(of:boundProperties:instancesReadThroughWrapperParameters:fold:)`, counting each question the root's
	/// scopes leave to its world (`GenerationWork.Step.askingMockRootWorld`).
	static func worldAnswersCountingQuestions(of promoted: PromotedMockRoot, boundProperties: Set<Property>, instancesReadThroughWrapperParameters: Set<Property>, fold: inout TypeFactsWorldAnswersFold, worldBuiltWhole: TypeFactsGraph? = nil, leavesSendableCaptureToTree: Bool = false, comparesWithFold: Bool = true, filledCalls: FilledCallsJudging? = nil) -> MockRootWorldAnswers? {
		let checks = promoted.scopeTreeChecks
		GenerationWork.record((checks.asksWorldForSendableCaptures && !leavesSendableCaptureToTree ? 1 : 0) + (checks.asksWorldForCycleLabels ? 1 : 0) + (checks.asksWorldForFillFindings && filledCalls != nil ? 1 : 0), by: .askingMockRootWorld)
		return worldAnswers(of: promoted, boundProperties: boundProperties, instancesReadThroughWrapperParameters: instancesReadThroughWrapperParameters, fold: &fold, worldBuiltWhole: worldBuiltWhole, leavesSendableCaptureToTree: leavesSendableCaptureToTree, comparesWithFold: comparesWithFold, filledCalls: filledCalls)
	}

	/// The facts the fold of received properties reads of `typeDescriptionToScopeMap`'s scopes, folded once for every mock
	/// root's promotion.
	private static func receivedCycleFacts(of typeDescriptionToScopeMap: [TypeDescription: Scope]) -> FulfillmentFold.ReceivedCycleFacts {
		let facts = FulfillmentFold.ReceivedCycleFacts(folding: typeDescriptionToScopeMap.values)
		GenerationWork.record(facts.foldedScopes.count, by: .foldingReceivedCycleFacts)
		return facts
	}

	/// The record in `frozenScopeMap`, frozen from `typeDescriptionToScopeMap`, of each mock root its scopes can serve: of
	/// each type that generates a mock, as `generateMockCode` and the plans of public mocks find their roots, and of each
	/// type `typeNames` names, as a listed mock's root and `query needs`' are found. Order decides nothing: the records seed
	/// a set (`recordsMockRootCycleWalksReach(from:table:facts:erasedToConcreteTypeMap:)`).
	private func mockRootRecords(in frozenScopeMap: FrozenScopeMap, of typeDescriptionToScopeMap: [TypeDescription: Scope], typesNamed typeNames: Set<String>) -> [ScopeRecord] {
		var records = [ScopeRecord]()
		for instantiable in typeDescriptionToFulfillingInstantiableMap.values where instantiable.generatesMock || typeNames.contains(instantiable.concreteInstantiable.asSource) {
			if let scope = typeDescriptionToScopeMap[instantiable.concreteInstantiable], let record = frozenScopeMap.record(of: scope) {
				records.append(record)
			}
		}
		for (type, scope) in typeDescriptionToScopeMap where type == scope.instantiable.concreteInstantiable && typeNames.contains(type.asSource) {
			if let record = frozenScopeMap.record(of: scope) {
				records.append(record)
			}
		}
		return records
	}

	/// The scopes in `typeDescriptionToScopeMap` of the types named `typeNames`, as `additionalMocksToGenerate` names them.
	private func scopes(ofTypesNamed typeNames: Set<String>, in typeDescriptionToScopeMap: [TypeDescription: Scope]) -> Set<Scope> {
		typeNames.isEmpty ? [] : Set(
			typeDescriptionToFulfillingInstantiableMap.values.compactMap { instantiable in
				typeNames.contains(instantiable.concreteInstantiable.asSource)
					? typeDescriptionToScopeMap[instantiable.concreteInstantiable]
					: nil
			},
		)
	}

	/// Validates the tree of the type named `typeName` as `mockScopes` validates a listed type's, once `mockScopes` has
	/// built and validated the map for another listed type: only what listing `typeName` adds is checked, in the order
	/// `mockScopes` checks it – its renames, then its tree's cycles – since every other tree has passed. The query builds
	/// its generators with no seams, so no mock tree calls another module's public mock, and the checks `mockScopes` runs
	/// on such calls have nothing to check.
	func validateListedMockRoot(
		named typeName: String,
		mockScopes: MockScopes,
		receivedPropertiesCache: inout ReceivedPropertiesCache,
	) throws {
		let listedScopes = scopes(ofTypesNamed: [typeName], in: mockScopes.typeDescriptionToScopeMap)
		try Self.validateRenamesAreSpelledAsTheMacroAccepts(inTreesRootedAt: Array(listedScopes), typeDescriptionToScopeMap: mockScopes.typeDescriptionToScopeMap)
		try validatePropertiesAreFulfillable(
			onRootScopes: [],
			additionalMockRootScopes: listedScopes
				.sorted { $0.instantiable.concreteInstantiable < $1.instantiable.concreteInstantiable }
				.map { scope in ValidatedRootScope(scope: scope, boundProperties: Self.collectReceivedProperties(from: scope, cache: &receivedPropertiesCache).received, isMock: !scope.instantiable.isRoot) },
			typeDescriptionToScopeMap: mockScopes.typeDescriptionToScopeMap,
			cyclesOnly: true,
		)
	}

	/// The hand-written mock a flat parameter of `mock()` – a `@Forwarded` property of the mocked type, or a received
	/// dependency the mock cannot build – defaults to, by the parameter's type: the one a mock tree builds a property of
	/// the type with, the scope map's hand-written mock for the type (the type's own, or a `mockOnly` declaration's that
	/// holds the slot), when it takes no required argument and `emittingModule` can call it, which is the check of every
	/// construction of a mock (`inaccessibleConstructions`), asked rather than reported. Another module's public mock that
	/// a tree calls in place of building the type is not hand-written, so no parameter defaults to it.
	/// - Parameters:
	///   - typeDescriptionToScopeMap: The mock scope map.
	///   - emittingModule: The module the mock compiles in, or `nil` when no construction needs checking.
	func flatParameterMockDefaults(in typeDescriptionToScopeMap: [TypeDescription: Scope], emittingModule: EmittingModule?) -> [TypeDescription: ScopeGenerator.FlatParameterMockDefault] {
		var flatParameterMockDefaults = [TypeDescription: ScopeGenerator.FlatParameterMockDefault]()
		// Each type's default is decided by its own scope, so the order of the map decides nothing.
		for (type, scope) in typeDescriptionToScopeMap {
			let instantiable = scope.instantiable
			guard scope.publicMockCall == nil,
			      let mockInitializer = instantiable.mockInitializer,
			      mockInitializer.arguments.allSatisfy(\.hasDefaultValue),
			      instantiable.mockReturnTypeIsCompatible(withPropertyType: type),
			      canConstructWithMockMethod(instantiable, from: emittingModule)
			else { continue }
			flatParameterMockDefaults[type] = ScopeGenerator.FlatParameterMockDefault(
				concreteType: instantiable.concreteInstantiable,
				methodName: instantiable.customMockName ?? InstantiableVisitor.mockMethodName,
				mockFilePath: instantiable.mockDeclarationLocation?.filePath,
				fulfillers: FulfillerImports.Fulfiller
					.fulfillers(building: instantiable, forPropertyOfType: type, callingHandWrittenMock: true)
					.filter { $0.moduleName != emittingModule?.identity.moduleName },
			)
		}
		return flatParameterMockDefaults
	}

	/// Whether `emittingModule` can construct `instantiable` with its hand-written mock method, as
	/// `inaccessibleConstructions` judges every construction: always, when no construction needs checking.
	private func canConstructWithMockMethod(_ instantiable: Instantiable, from emittingModule: EmittingModule?) -> Bool {
		guard let emittingModule else { return true }
		return Self.inaccessibleConstructions(
			[Construction(instantiable: instantiable, usesMockMethod: true, referenceLocation: nil, isSeamLeaf: false, extendedTypes: extendedTypeDeclarations)],
			from: emittingModule,
			extendedTypes: extendedTypeDeclarations,
		).isEmpty
	}

	/// The instantiable a mock root is built from: the entry of `scope`'s concrete type, declaring only the
	/// dependencies the scope builds.
	func mockRootInstantiable(for instantiable: Instantiable, scope: Scope) -> Instantiable {
		// Canonicalize: slot-specific merges can produce different entries
		// for the same concreteInstantiable (e.g., the ServiceProtocol key
		// has a protocol-returning mock but the MyService key does not).
		// Always use the concrete-type key entry so mock root generation
		// uses the correct mock info for the concrete type.
		// The mock root declares the dependencies its scope builds, which leaves out those its hand-written
		// mock is not passed (see `createMockTypeDescriptionToScopeMapping`).
		(typeDescriptionToFulfillingInstantiableMap[instantiable.concreteInstantiable] ?? instantiable)
			.keepingDependencies { !scope.dependenciesLeftOut.contains($0) }
	}

	/// Why the project generates `mock()` for a type, which decides the fix a diagnostic about a hand-written
	/// method named `mock` offers.
	enum GeneratedMockReason {
		/// The type sets `generateMock: true`.
		case generateMock
		/// A `#SafeDIConfiguration` lists the type in `additionalMocksToGenerate`.
		case additionalMocksToGenerate
	}

	/// The mock root of `instantiable`, the instantiable `mockRootInstantiable(for:scope:)` returned for `scope`, promoted
	/// once the type is known to be one a mock can be generated for: everything decided of the root before its generator
	/// tree is built, which `buildMockRootTree(of:receivedPropertiesCache:constructionMemo:worldAnswersFold:worldBuiltWhole:)`
	/// builds where the root's world cannot name it. Every check that decides whether one mock root can be generated belongs
	/// here, so that `generateMockCode`, `requirements(of:)` and the plans of public mocks
	/// (`publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:recordFacts:)`) run the same ones; a
	/// pass that needs every mock root at once goes after `generateMockCode`'s loop instead.
	/// - Parameters:
	///   - generatedMockReason: Why the project generates `mock()` for the type, or `nil` when it does not, so that a
	///     hand-written method named `mock` is the type's mock rather than a collision.
	///   - emittingModule: The module the mock's code compiles in, whose access to each type the mock constructs is
	///     checked, or `nil` when no module emits the mock: `requirements(of:)`
	///     reports what a type needs, not what keeps one module from compiling its mock, so it checks no access. This is
	///     the one check of a single mock root that the callers do not share; the access that decides which flat
	///     parameters default is asked of `mockScopes` instead, by every caller.
	///   - rootRecord: The record of `scope` in `mockScopes.frozenScopeMap`.
	///   - checksConstructions: See `promoteMockRootScope`.
	///   - promotedTreesValidation: See `promoteMockRootScope`.
	///   - recordsWithValidatedDeclarations: See `promoteMockRootScope`.
	func promoteMockRoot(
		for instantiable: Instantiable,
		scope: Scope,
		rootRecord: ScopeRecord,
		generatedMockReason: GeneratedMockReason?,
		mockScopes: MockScopes,
		publicMockContext: PublicMockContext?,
		emittingModule: EmittingModule?,
		checksConstructions: Bool = true,
		receivedPropertiesCache: inout ReceivedPropertiesCache,
		childrenRequiringEachOtherValidation: inout ChildrenRequiringEachOtherValidation,
		promotedTreesValidation: inout PromotedTreesValidation,
		recordsWithValidatedDeclarations: inout Set<ObjectIdentifier>,
	) async throws -> PromotedMockRoot {
		try validateNoHandWrittenMockSharesGeneratedMockName(of: instantiable, generatedMockReason: generatedMockReason, mockScopes: mockScopes)
		return try await promoteMockRootScope(
			for: instantiable,
			scope: scope,
			rootRecord: rootRecord,
			typeDescriptionToScopeMap: mockScopes.typeDescriptionToScopeMap,
			receivedCycleFacts: mockScopes.receivedCycleFacts,
			frozenScopeMap: mockScopes.frozenScopeMap,
			promotionFacts: mockScopes.promotionFacts,
			flatParameterMockDefaults: mockScopes.flatParameterMockDefaults,
			erasedToConcreteTypeMap: mockScopes.erasedToConcreteTypeMap,
			publicMockContext: publicMockContext,
			emittingModule: emittingModule,
			checksConstructions: checksConstructions,
			receivedPropertiesCache: &receivedPropertiesCache,
			childrenRequiringEachOtherValidation: &childrenRequiringEachOtherValidation,
			promotedTreesValidation: &promotedTreesValidation,
			recordsWithValidatedDeclarations: &recordsWithValidatedDeclarations,
		)
	}

	/// Rejects a hand-written method also named `mock` beside the `mock()` generated for `instantiable` for
	/// `generatedMockReason`.
	private func validateNoHandWrittenMockSharesGeneratedMockName(of instantiable: Instantiable, generatedMockReason: GeneratedMockReason?, mockScopes: MockScopes) throws {
		// A hand-written method also named `mock` can be confused with the
		// generated `mock()`: identical signatures redeclare, overlapping ones
		// make calls ambiguous or silently pick the generated method, and a
		// mockOnly extension's mock defaults every parameter, so even a
		// generated `mock(safeDIOverrides:)` leaves `Type.mock()` ambiguous.
		// The macro rejects the pair within one declaration; this extends the
		// rule across declarations and modules.
		// A method named `mock` collides only with a generated `mock()`.
		if let generatedMockReason {
			let handWrittenMockLocations = mockScopes.handWrittenMockLocationsByConcreteType[instantiable.concreteInstantiable, default: []]
			guard handWrittenMockLocations.isEmpty else {
				throw DependencyTreeGeneratorError.handWrittenMockSharesGeneratedMockName(
					instantiable.concreteInstantiable,
					declaredAt: Array(handWrittenMockLocations),
					isGeneratedForAdditionalMocksToGenerate: generatedMockReason == .additionalMocksToGenerate,
				)
			}
		}
	}

	/// Hands `observer` each of `mockRoots` with the checks its scopes said need its tree, and those of the others that find
	/// something in its tree, which must be none (`MockRootTreeChecksObservation`). Only a test sets the observer.
	private static func compareTreeChecks(
		of mockRoots: [(instantiable: Instantiable, scopeGenerator: ScopeGenerator)],
		treeChecksByMockedType: [TypeDescription: MockRootTreeChecks],
		worldAnswersByMockedType: [TypeDescription: MockRootWorldAnswers],
		callerModule: ModuleIdentity,
		compilesGeneratedMocks: Bool,
		handingTo observer: @Sendable (MockRootTreeChecksComparison) -> Void,
	) async {
		for (instantiable, mockRoot) in mockRoots {
			let needingTree = treeChecksByMockedType[instantiable.concreteInstantiable]?.needingTree ?? Set(MockRootTreeCheck.allCases)
			// The capture walk runs for every root, which the world's capture check is compared with.
			let capturesWrapper = await !mockRoot.nonSendableWrapperCaptures(ofTreeRootedAt: instantiable).isEmpty
			let worldAnswers = worldAnswersByMockedType[instantiable.concreteInstantiable]
			// Where the world judged the root's fills (`MockRootTreeChecks.asksWorldForFillFindings`), the check of fills finds
			// something only where the tree's fills have a finding; elsewhere wherever the tree holds a fill or a place.
			let fillCheckFindsSomething = if worldAnswers?.findsFillFinding != nil {
				!fillFindings(inTreesRootedAt: [mockRoot], callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks).isEmpty
			} else {
				mockRoot.treeHoldsFillOrPlace
			}
			let findings: [(check: MockRootTreeCheck, findsSomething: Bool)] = [
				(.fills, fillCheckFindsSomething),
				(.sendableCaptures, capturesWrapper),
			]
			let findingInTreeWithoutNeed = Set(findings.filter { $0.findsSomething && !needingTree.contains($0.check) }.map(\.check))
			observer(MockRootTreeChecksComparison(
				root: instantiable.concreteInstantiable.asSource,
				needingTree: needingTree,
				findingInTreeWithoutNeed: findingInTreeWithoutNeed,
				sendableCaptureFinding: (world: worldAnswers?.findsSendableCapture, tree: capturesWrapper),
			))
		}
	}

	/// Where each type with a hand-written mock declares it, by the type's concrete type.
	private func mockDeclarationLocationsOfTypesWithHandWrittenMocks() -> [TypeDescription: Set<Dependency.DeclarationLocation?>] {
		var mockDeclarationLocations = [TypeDescription: Set<Dependency.DeclarationLocation?>]()
		for instantiable in typeDescriptionToFulfillingInstantiableMap.values where instantiable.mockInitializer != nil {
			mockDeclarationLocations[instantiable.concreteInstantiable, default: []].insert(instantiable.mockDeclarationLocation)
		}
		return mockDeclarationLocations
	}

	/// Computes the set of `(parent, child)` type-reference edges that, when removed,
	/// makes the global type graph acyclic. Walks the graph with a DFS, starting from
	/// each node in alphabetical order; any edge into a node already on the active DFS
	/// stack is recorded as a back-edge. Determinism comes from sorted iteration over
	/// both roots and successors. The DFS keeps its own stack, since a chain of types
	/// can be as long as the module has types.
	/// `typeNames`, with every type whose configuration the configuration of one of them nests, and so on down: a type
	/// whose configuration takes the `Sendable` form holds the configuration of each child it builds along an edge the
	/// configurations keep (`cycleEdges` leaves the others out), and a configuration of that form is `Sendable` only where
	/// each it holds is. The folds find a type built inside a `@Sendable` function or an actor's argument at each place
	/// they reach, but a place that closes a cycle there builds no children of its own, so the types its configuration
	/// nests can be built only outside: an actor in a ring of instantiators has its ring's first type closed on inside its
	/// argument, whose configuration holds the actor's, built outside it.
	///
	/// Cost: one pass over the module's mock scopes and their instantiated children, and one walk down from the names,
	/// following each edge once. Memory: the edges, until it returns.
	private static func sendableConfigurationTypeNames(
		_ typeNames: Set<String>,
		closedOverConfigurationsNestedIn scopeMap: [TypeDescription: Scope],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
	) -> Set<String> {
		guard !typeNames.isEmpty else { return typeNames }
		var nestedTypeNamesByTypeName = [String: [String]]()
		var constructions = ScopeGenerator.MockConstructions()
		for scope in Set(scopeMap.values) {
			let parent = scope.instantiable.concreteInstantiable.asSource
			for case let .instantiated(childProperty, childScope, _) in scope.propertiesToGenerate {
				let child = childScope.instantiable.concreteInstantiable.asSource
				// Only a type with a configuration struct is a field of the struct above it: one with a child of its own,
				// a cycle-closing one included, or default-valued construction parameters (`sendableConfigurationTypeNames(ofMockRootOf:)`).
				let hasConfigurationStruct = childScope.propertiesToGenerate.contains(where: {
					if case .instantiated = $0 {
						true
					} else {
						false
					}
				}) || !constructions.construction(
					of: childScope.instantiable,
					useMockInitializer: childScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: childProperty.typeDescription.asInstantiatedType),
					builderTypesDeclaredEscaping: [],
				).defaultParameters.isEmpty
				if hasConfigurationStruct, !cycleEdges.contains(ScopeGenerator.CycleEdge(parent: parent, child: child)) {
					nestedTypeNamesByTypeName[parent, default: []].append(child)
				}
			}
		}
		var closed = typeNames
		var pending = Array(typeNames)
		while let typeName = pending.popLast() {
			for nested in nestedTypeNamesByTypeName[typeName] ?? [] where closed.insert(nested).inserted {
				pending.append(nested)
			}
		}
		return closed
	}

	private static func computeCycleEdges(
		in scopeMap: [TypeDescription: Scope],
	) -> Set<ScopeGenerator.CycleEdge> {
		var adjacency = [TypeDescription: [TypeDescription]]()
		for scope in Set(scopeMap.values) {
			let parent = scope.instantiable.concreteInstantiable
			for property in scope.propertiesToGenerate {
				if case let .instantiated(_, childScope, _) = property {
					adjacency[parent, default: []].append(childScope.instantiable.concreteInstantiable)
				}
			}
		}
		for key in adjacency.keys {
			adjacency[key]?.sort { $0.asSource < $1.asSource }
		}

		let allNodes = Set(adjacency.keys)
			.union(adjacency.values.flatMap(\.self))
			.sorted { $0.asSource < $1.asSource }

		var visited = Set<TypeDescription>()
		var onStack = Set<TypeDescription>()
		var edges = Set<ScopeGenerator.CycleEdge>()

		for startNode in allNodes where !visited.contains(startNode) {
			visited.insert(startNode)
			onStack.insert(startNode)
			// Each node on the DFS stack, with its neighbors and the index of the next one to look at.
			var path = [(node: startNode, neighbors: adjacency[startNode] ?? [], nextNeighborIndex: 0)]
			while let (node, neighbors, neighborIndex) = path.last {
				if neighborIndex < neighbors.count {
					path[path.count - 1].nextNeighborIndex += 1
					let neighbor = neighbors[neighborIndex]
					if onStack.contains(neighbor) {
						edges.insert(ScopeGenerator.CycleEdge(
							parent: node.asSource,
							child: neighbor.asSource,
						))
					} else if visited.insert(neighbor).inserted {
						onStack.insert(neighbor)
						path.append((node: neighbor, neighbors: adjacency[neighbor] ?? [], nextNeighborIndex: 0))
					}
				} else {
					onStack.remove(node)
					path.removeLast()
				}
			}
		}
		return edges
	}

	/// Builds a scope mapping for mock generation. Similar to `createTypeDescriptionToScopeMapping`
	/// but includes ALL types (not just reachable from roots). Received dependencies are NOT
	/// promoted here — they're promoted at the root level in `promoteMockRootScope`.
	///
	/// A type that a mock builds by calling its hand-written mock is built from what that method is passed.
	/// The dependencies it is not passed are left out of the mock tree: nothing reads them, so a mock that
	/// built one would declare a value it never uses. One of them is still built when a dependency the method
	/// is passed receives it, which is known only once the scopes exist, so the scopes are built again until
	/// no type's tree receives a dependency the type left out.
	/// - Parameter publicMockCalls: The types whose public mock, which another module generated, the map's mock trees
	///   call, each a leaf scope (see `Scope.publicMockCall`).
	///   - buildsHoles: Whether an `@Instantiated` property no declaration fulfills is a hole (`Scope.PropertyToGenerate.hole`),
	///     a site a public mock's builder builds, rather than left out for `mock()` to take as a parameter.
	private func createMockTypeDescriptionToScopeMapping(publicMockCalls: [TypeDescription: PublicMockCall], buildsHoles: Bool = false) -> [TypeDescription: Scope] {
		var dependenciesBuiltForOtherDependencies = [TypeDescription: Set<Dependency>]()
		var typeDescriptionToScopeMap: [TypeDescription: Scope]
		var foundDependencyToBuild: Bool
		repeat {
			typeDescriptionToScopeMap = createMockTypeDescriptionToScopeMapping(
				dependenciesBuiltForOtherDependencies: dependenciesBuiltForOtherDependencies,
				publicMockCalls: publicMockCalls,
				buildsHoles: buildsHoles,
			)
			var receivedPropertiesCache = ReceivedPropertiesCache()
			foundDependencyToBuild = false
			// Each match only joins a set, so neither the order of the scopes nor a scope mapped from
			// several types changes the outcome.
			for scope in typeDescriptionToScopeMap.values where !scope.dependenciesLeftOut.isEmpty {
				let receivedLabels = Set(Self.collectReceivedProperties(from: scope, cache: &receivedPropertiesCache).received.map(\.label))
				for dependency in scope.dependenciesLeftOut where receivedLabels.contains(dependency.property.label) {
					switch dependency.source {
					case .instantiated, .aliased:
						dependenciesBuiltForOtherDependencies[scope.instantiable.concreteInstantiable, default: []].insert(dependency)
						foundDependencyToBuild = true
					case .received, .forwarded:
						// The type does not provide this dependency, so its tree receives it from an ancestor either way.
						continue
					}
				}
			}
		} while foundDependencyToBuild
		return typeDescriptionToScopeMap
	}

	/// - Parameter dependenciesBuiltForOtherDependencies: For each concrete type, the dependencies its
	///   hand-written mock is not passed that a mock builds all the same.
	private func createMockTypeDescriptionToScopeMapping(
		dependenciesBuiltForOtherDependencies: [TypeDescription: Set<Dependency>],
		publicMockCalls: [TypeDescription: PublicMockCall],
		buildsHoles: Bool,
	) -> [TypeDescription: Scope] {
		// Create scopes for all types. Process non-mockOnly types first so they
		// claim additional-type slots. mockOnly types then overwrite slots whose
		// existing scope lacks a compatible hand-written mock.
		// Multiple map entries can share a concreteInstantiable but have different
		// instantiableTypes (e.g., a mockOnly with extra fulfillingAdditionalTypes).
		// Reuse the same scope for all entries sharing a concreteInstantiable so
		// every instantiableType is mapped.
		var visitedConcreteTypeToScope = [TypeDescription: Scope]()
		// Each entry's order, spelled once: spelled inside a comparison, every type was spelled again for every pair compared.
		struct OrderedEntry {
			let instantiable: Instantiable
			let hasHandWrittenMock: Bool
			let hasMock: Bool
			let spellingWithoutAny: String
			let spelling: String
		}
		let typeDescriptionToCompleteScopeMap: [TypeDescription: Scope] = typeDescriptionToFulfillingInstantiableMap.values
			.map { instantiable in
				let hasHandWrittenMock = instantiable.mockInitializer != nil
				return OrderedEntry(
					instantiable: instantiable,
					hasHandWrittenMock: hasHandWrittenMock,
					hasMock: instantiable.generatesMock || hasHandWrittenMock,
					spellingWithoutAny: instantiable.concreteInstantiable.withoutAny.asSource,
					spelling: instantiable.concreteInstantiable.asSource,
				)
			}
			.sorted { lhs, rhs in
				// Non-mockOnly before mockOnly (production claims slots first).
				if lhs.instantiable.mockOnly != rhs.instantiable.mockOnly {
					!lhs.instantiable.mockOnly
				} else if lhs.hasHandWrittenMock != rhs.hasHandWrittenMock {
					// Within the same mockOnly tier, prefer entries with mock info
					// so scope-reuse creates scopes from mock-capable entries.
					// Hand-written mocks (mockInitializer) before generateMock,
					// since hand-written mocks take priority.
					lhs.hasHandWrittenMock
				} else if lhs.hasMock != rhs.hasMock {
					lhs.hasMock
				} else if lhs.spellingWithoutAny != rhs.spellingWithoutAny {
					// Stable tiebreaker: sort by concrete type name so scope-reuse
					// selects the same entry across runs, as `TypeDescription.<` orders them.
					lhs.spellingWithoutAny < rhs.spellingWithoutAny
				} else {
					lhs.spelling < rhs.spelling
				}
			}
			.map(\.instantiable)
			.reduce(into: [TypeDescription: Scope]()) { partialResult, instantiable in
				let scope = visitedConcreteTypeToScope[instantiable.concreteInstantiable] ?? publicMockCalls[instantiable.concreteInstantiable].map { publicMockCall in
					let leafInstantiable = Self.publicMockLeafInstantiable(of: instantiable, calling: publicMockCall, takesBuildersFromOwnEnums: buildsHoles)
					return Scope(instantiable: leafInstantiable, publicMockCall: publicMockCall)
				} ?? Scope(instantiable: instantiable)
				visitedConcreteTypeToScope[instantiable.concreteInstantiable] = scope
				for instantiableType in instantiable.instantiableTypes {
					guard let existingScope = partialResult[instantiableType] else {
						// When a mockOnly entry adds a new slot and the reused scope
						// lacks mock metadata, use a scope built from the mockOnly's
						// instantiable so the slot retains the hand-written mock info.
						// Only when the mock return type is compatible with this slot.
						if instantiable.mockOnly,
						   instantiable.mockInitializer != nil,
						   instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiableType),
						   scope.instantiable.mockInitializer == nil
						{
							partialResult[instantiableType] = Scope(instantiable: instantiable)
						} else {
							partialResult[instantiableType] = scope
						}
						continue
					}
					// A mockOnly hand-written mock overwrites a scope that lacks
					// its own hand-written mock. generateMock (which wraps init)
					// does not count — hand-written mocks take priority.
					// Check compatibility against both the concrete type and the
					// slot type — extension mocks can validly return a protocol
					// from fulfillingAdditionalTypes. Also verify the incoming
					// mockOnly's mock is usable for this slot (its return type
					// must match the slot type or its own concrete type).
					if instantiable.mockOnly,
					   instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiableType),
					   !existingScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: existingScope.instantiable.concreteInstantiable),
					   !existingScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiableType)
					{
						partialResult[instantiableType] = scope
					}
				}
			}

		// A property is built with its type's hand-written mock when that method returns a type the property
		// accepts, so a type whose mock returns one of the additional types it fulfills is built with the mock
		// for properties of that type and with `init` for the others. Each kind of property gets a scope that
		// declares what builds it.
		var scopesBuiltByHandWrittenMock = [ObjectIdentifier: Scope]()
		let typeDescriptionToScopeMap = typeDescriptionToCompleteScopeMap.reduce(into: [TypeDescription: Scope]()) { partialResult, entry in
			let (instantiableType, scope) = entry
			let instantiable = scope.instantiable
			// A leaf that calls a public mock declares the mock's whole signature, which the call passes in part.
			guard scope.publicMockCall == nil,
			      let mockInitializer = instantiable.mockInitializer,
			      instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiableType)
			else {
				partialResult[instantiableType] = scope
				return
			}
			if let scopeBuiltByHandWrittenMock = scopesBuiltByHandWrittenMock[ObjectIdentifier(scope)] {
				partialResult[instantiableType] = scopeBuiltByHandWrittenMock
			} else {
				let dependenciesToBuild = dependenciesBuiltForOtherDependencies[instantiable.concreteInstantiable, default: []]
				let dependenciesLeftOut = instantiable.dependenciesNotPassed(to: mockInitializer).filter { !dependenciesToBuild.contains($0) }
				let scopeBuiltByHandWrittenMock = if dependenciesLeftOut.isEmpty {
					scope
				} else {
					Scope(
						instantiable: instantiable.keepingDependencies { !dependenciesLeftOut.contains($0) },
						dependenciesLeftOut: dependenciesLeftOut,
					)
				}
				scopesBuiltByHandWrittenMock[ObjectIdentifier(scope)] = scopeBuiltByHandWrittenMock
				partialResult[instantiableType] = scopeBuiltByHandWrittenMock
			}
		}

		// Populate propertiesToGenerate on each scope.
		for scope in Set(typeDescriptionToScopeMap.values) {
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case let .instantiated(_, erasedToConcreteExistential):
					if let instantiatedScope = Self.mockScope(
						instantiating: dependency.property,
						as: dependency.asInstantiatedType,
						in: typeDescriptionToScopeMap,
					) {
						scope.propertiesToGenerate.append(.instantiated(
							dependency.property,
							instantiatedScope,
							erasedToConcreteExistential: erasedToConcreteExistential,
						))
					} else if dependency.isInstantiatedOnlyIfAvailable, !buildsHoles || !Self.canBeHole(dependency) {
						// No declaration the module sees fulfills the type, fake included: an internal mock binds the property
						// where production binds `nil`, from an override that defaults to `nil`. A public mock's is a hole
						// (below), whose builder defaults to one that returns `nil`, but for a type spelled as no hole can be.
						scope.propertiesToGenerate.append(Self.unavailableDependency(dependency))
					} else if buildsHoles, Self.canBeHole(dependency) {
						// No declaration the module sees fulfills the type, fake included: a public mock takes a builder for
						// it, which this site calls with the values in scope here.
						scope.propertiesToGenerate.append(.hole(
							dependency.property,
							erasedToConcreteExistential: erasedToConcreteExistential,
							declarationLocation: dependency.declarationLocation,
						))
					}
				case .received:
					// Received dependencies are NOT promoted on individual scopes.
					// They bubble up through receivedProperties to the mock root,
					// where they're promoted as root-level children.
					continue
				case let .aliased(fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable):
					scope.propertiesToGenerate.append(Self.aliasedDependency(
						dependency,
						fulfilledBy: fulfillingProperty,
						erasedToConcreteExistential: erasedToConcreteExistential,
						onlyIfAvailable: onlyIfAvailable,
						declaredBy: scope.instantiable,
					))
				case .forwarded:
					continue
				}
			}
			// A leaf fills each place it can with a function that builds the place's property as the type that fulfills it,
			// and passes every other place up.
			if let publicMockCall = scope.publicMockCall {
				let filledSites = Set(publicMockCall.filledHoles.map(\.site))
				scope.holeArguments = publicMockCall.holes.map { hole in
					if filledSites.contains(hole.site), let fulfillingScope = Self.fulfillingMockScope(of: hole, in: typeDescriptionToScopeMap) {
						.fill(hole, fulfillingScope)
					} else {
						.passUp(hole)
					}
				}
			}
		}
		// What each fill reads, once every scope's tree is complete: a fill's parameters take the forms it reads.
		var receivedPropertiesCache = ReceivedPropertiesCache()
		for scope in Set(typeDescriptionToScopeMap.values) where scope.publicMockCall != nil {
			for case let .fill(hole, fulfillingScope) in scope.holeArguments {
				scope.fillReceivedProperties[hole.site] = Self.collectReceivedProperties(from: fulfillingScope, cache: &receivedPropertiesCache).received
			}
		}
		return typeDescriptionToScopeMap
	}

	/// The scope a mock builds `hole`'s property with, in `typeDescriptionToScopeMap`, a mock scope map: the one the mock's
	/// tree built inline would build it with (`mockScope(instantiating:as:in:)`), so a hand-written mock, or a `mockOnly`
	/// fake that alone fulfills the hole, builds it. `nil` when no declaration the module sees fulfills the hole.
	private static func fulfillingMockScope(of hole: SeamSignature.Hole, in typeDescriptionToScopeMap: [TypeDescription: Scope]) -> Scope? {
		mockScope(instantiating: hole.property, as: hole.instantiatedType, in: typeDescriptionToScopeMap)
	}

	/// The scope in `typeDescriptionToScopeMap`, a mock scope map, that a mock builds the `@Instantiated` `property` with.
	///
	/// A property whose declaration names another type with `fulfilledByType:` is built as the type it names, as
	/// production builds it, not as another type that fulfills the property's type – unless the property's type's entry
	/// is a `mockOnly` declaration of another type, such as a fake of a protocol, which replaces whatever builds the
	/// protocol in production. A `mockOnly` extension of a type that also has a production declaration is merged into
	/// that declaration (`resolveSafeDIFulfilledTypes`), so it is that type's mock, and it is not used for a property the
	/// app builds as the named type. The property's type's entry also stands when the named type itself holds it, since
	/// that entry is built with the type's hand-written mock when the mock returns the property's type (a type whose mock
	/// returns one of its additional types). A `mockOnly` declaration of the named type is found under the named type,
	/// where it merges or replaces. When the module sees no declaration of the named type, which a module that inverts
	/// the dependency cannot, the property's type's entry stands, so the mock still builds the property rather than
	/// taking it as a parameter; with no such entry either, there is no scope: the mock takes the property as a
	/// parameter, or a public mock a builder.
	/// - Parameters:
	///   - property: The property, as its owner declares it.
	///   - instantiatedType: The type the property is built as: the dependency's `asInstantiatedType`, which is the type
	///     `fulfilledByType:` names, or the property's own instantiated type.
	///   - typeDescriptionToScopeMap: A mock scope map.
	private static func mockScope(
		instantiating property: Property,
		as instantiatedType: TypeDescription,
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
	) -> Scope? {
		let propertyInstantiatedType = property.typeDescription.asInstantiatedType
		let propertyTypeScope = typeDescriptionToScopeMap[propertyInstantiatedType]
		guard instantiatedType != propertyInstantiatedType else {
			return propertyTypeScope
		}
		if let propertyTypeScope,
		   propertyTypeScope.instantiable.mockOnly || propertyTypeScope.instantiable.concreteInstantiable == instantiatedType
		{
			return propertyTypeScope
		} else {
			return typeDescriptionToScopeMap[instantiatedType] ?? propertyTypeScope
		}
	}

	/// The places of the calls in `publicMockCalls` that this module fills, by called type, decided over
	/// `typeDescriptionToScopeMap`, in which every call passes every builder up. A module fills a place where the same tree
	/// built for production fills it: where a declaration it sees fulfills the place, as the mock's tree built inline would
	/// build it (`fulfillingMockScope(of:in:)`: a hand-written mock or a `mockOnly` fake included), and the fill builds that
	/// tree as the inline mock would, hand-written mock methods included. A construction in it this module cannot reach is
	/// an access error, which the mock root whose tree reaches the call reports, in a build that compiles the generated
	/// mocks: production's, but where the fill calls a hand-written mock method that production does not call; a build
	/// that does not compile them passes such a place up. What the fill receives beside the values the place's scope
	/// struct carries is received from the calling mock's tree, as production's fill receives it from the caller's: a
	/// value the tree provides is handed to the fill, one nothing provides is a parameter of `mock()`, and one the called
	/// mock's tree binds where the fill cannot read it is the error production reports (`validateFills`). Every other
	/// place is passed up: the calling mock takes it, through a case of its own enum or as a parameter its caller passes.
	/// A place a route reaches without a value its fill reads is filled there with the caller's, as on every other route.
	///
	/// A type a fill's tree instantiates that no declaration the module sees fulfills is a place of a public mock's own tree,
	/// which is built with holes, and an internal mock's fill binds it from a builder `mock()` takes
	/// (`ScopeGenerator.seamMockBuilders`), as a seam's internal mock binds its hole, where its spelling can be a hole
	/// (`canBeHole`). Where a spelling cannot be one, which only hand-written code builds, the place is not filled, and the
	/// type is among `typesNoDeclarationCanFulfillByCalledType`, which production reports
	/// (`validateFillsInstantiateOnlyWhatCanBeFulfilled`).
	///
	/// Gates then pass a hole type of a called type up whole, every place of it, where the twin fills it: a re-entered called
	/// type whose fill reads a lazy value beside its place's fields; one whose fill below its root reads by value a value the
	/// module holds lazily, while a fill that builds it again reads none of it; and places of one hole type whose fills read
	/// different lazy values (`holeTypesTheFillGatesPassUp(of:in:lazilyHeldValues:)`). Contract rule 7 lists the difference
	/// (`seam-and-mock-contract.md`).
	private func holesFilled(
		byCallsOf publicMockCalls: [TypeDescription: PublicMockCall],
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
	) -> (filledHoles: [TypeDescription: [SeamSignature.Hole]], typesNoDeclarationCanFulfillByCalledType: [TypeDescription: Set<TypeDescription>]) {
		guard let emittingModule = emittingModuleToCheck else { return ([:], [:]) }
		var fills = [GatedFill]()
		var receivedPropertiesCache = ReceivedPropertiesCache()
		var typesNoDeclarationCanFulfillByCalledType = [TypeDescription: Set<TypeDescription>]()
		for calledType in publicMockCalls.keys.sorted() {
			guard let publicMockCall = publicMockCalls[calledType] else { continue }
			for hole in publicMockCall.holes {
				guard let fulfillingScope = Self.fulfillingMockScope(of: hole, in: typeDescriptionToScopeMap) else { continue }
				// A fill whose tree constructs a type this module cannot reach, such as an `internal` type of another module, is
				// filled, as its production twin fills it, and the mock root whose tree reaches the call reports the access error
				// of each construction the fill makes (`promoteMockRootScope`, which walks the fills of the calls in its
				// tree): the twin's, but for a hand-written mock method the fill calls where the twin calls the initializer
				// (`constructions(inTreeRootedAt:…)`). The generated mocks are under the module's mock condition, so a build that
				// leaves it inactive, which never compiles the fill, passes the place up and reports nothing, as
				// `validateFillsInstantiateOnlyWhatCanBeFulfilled` is checked only where the mocks compile. An `if` rather than
				// `||`, whose autoclosure Swift 6.2 rejects for capturing the scope ("sending 'fulfillingScope' risks causing data
				// races").
				let isFilled = if compilesGeneratedMocks {
					true
				} else {
					Self.inaccessibleConstructions(
						Self.constructions(
							inTreeRootedAt: fulfillingScope,
							rootIsConstructedWithMockMethod: fulfillingScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: hole.property.typeDescription.asInstantiatedType),
							rootReferenceLocation: nil,
							isMock: true,
							emittingModule: emittingModule,
							extendedTypes: extendedTypeDeclarations,
							leavingOut: Set(publicMockCalls.keys),
						),
						from: emittingModule,
						extendedTypes: extendedTypeDeclarations,
					).isEmpty
				}
				guard isFilled else { continue }
				let typesNoDeclarationCanFulfill = Self.typesThatCannotBeHoles(inTreeRootedAt: fulfillingScope)
				guard typesNoDeclarationCanFulfill.isEmpty else {
					typesNoDeclarationCanFulfillByCalledType[calledType, default: []].formUnion(typesNoDeclarationCanFulfill)
					continue
				}
				// A route on which no level binds a value the fill reads hands the fill the caller's, as production's root
				// dispatcher does (`PublicMockLevelFunctions`), so the place is filled on every route.
				fills.append(GatedFill(calledType: calledType, hole: hole, fulfillingScope: fulfillingScope, cache: &receivedPropertiesCache))
			}
		}
		// Each value a declaration of the module's mock trees holds in a `LazilyInstantiated` or `SendableLazilyInstantiated`,
		// by its label and instance type, whatever the declaration: one the module instantiates, or one a type receives whose
		// tree's root lives in a module that depends on this one.
		var lazilyHeldValues = Set<Property>()
		for scope in typeDescriptionToScopeMap.values {
			lazilyHeldValues.formUnion(scope.instantiable.dependencies.compactMap(\.property.asLazilyInstantiatedInstanceProperty))
		}
		let holeTypesPassedUp = Self.holeTypesTheFillGatesPassUp(of: fills, in: publicMockCalls, lazilyHeldValues: lazilyHeldValues)
		var filledHoles = [TypeDescription: [SeamSignature.Hole]]()
		for fill in fills where !holeTypesPassedUp.contains(fill.key) {
			filledHoles[fill.calledType, default: []].append(fill.hole)
		}
		return (filledHoles, typesNoDeclarationCanFulfillByCalledType)
	}

	/// A place `holesFilled(byCallsOf:in:)` would fill, with what its fill's tree reads and calls.
	private struct GatedFill {
		init(calledType: TypeDescription, hole: SeamSignature.Hole, fulfillingScope: Scope, cache: inout ReceivedPropertiesCache) {
			self.calledType = calledType
			self.hole = hole
			// A field is read by value, only if available, and as a lazily instantiated property's instance too.
			var fieldForms = Set<Property>()
			for field in hole.fields {
				for form in [field.property] + [field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding].compactMap(\.self) {
					fieldForms.insert(form)
					fieldForms.insert(form.asOptionalProperty)
				}
			}
			received = DependencyTreeGenerator.collectReceivedProperties(from: fulfillingScope, cache: &cache).received
			receivedBesideFields = received.subtracting(fieldForms)
			var calledTypes = Set<TypeDescription>()
			var visitedScopes = Set<ObjectIdentifier>()
			// A stack of its own, since a tree can be as deep as the module has types.
			var scopesToVisit = [fulfillingScope]
			while let scope = scopesToVisit.popLast() {
				guard visitedScopes.insert(ObjectIdentifier(scope)).inserted else { continue }
				if let publicMockCall = scope.publicMockCall {
					calledTypes.insert(publicMockCall.type)
				}
				for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
					scopesToVisit.append(childScope)
				}
			}
			calledTypesInTree = calledTypes
		}

		let calledType: TypeDescription
		let hole: SeamSignature.Hole
		/// Everything the fill's tree receives.
		let received: Set<Property>
		/// What the fill's tree receives beside the values the place's scope struct carries.
		let receivedBesideFields: Set<Property>
		/// The types whose public mocks the fill's tree calls.
		let calledTypesInTree: Set<TypeDescription>

		var key: HoleTypeOfCall {
			HoleTypeOfCall(calledType: calledType, holeType: hole.holeType)
		}

		/// The values the fill reads, beside the place's fields, held in a `LazilyInstantiated` or
		/// `SendableLazilyInstantiated`.
		var lazyValuesReadBesideFields: Set<Property> {
			receivedBesideFields.filter { $0.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil }
		}
	}

	/// A hole type of a called type, which a gate passes up whole.
	private struct HoleTypeOfCall: Hashable {
		let calledType: TypeDescription
		let holeType: SeamSignature.HoleType
	}

	/// The hole types of the called types that the calling mock passes up whole, every place of them, where its production
	/// twin fills them, the difference contract rule 7 lists (`seam-and-mock-contract.md`, `public-mock-builders.md`). The
	/// twin fills these places, but the calling mock cannot hand each route's fill the lazy value the twin hands it, so it
	/// takes the builder, as it did before its fills read the caller's values:
	/// - **Re-entry.** A called type is re-entered when the tree of a fill of one of its places calls its public mock again,
	///   or calls a public mock whose builders reach its places, itself or through the fills of the calls it makes, as where
	///   its fill calls a second called type whose own fill calls the first. A hole type of a re-entered called type is
	///   passed up when a fill of one of its places reads, beside the place's fields, a `LazilyInstantiated` or
	///   `SendableLazilyInstantiated` value: the called mock binds the value by value, so no level of the re-entered call
	///   holds the wrapper the twin hands that fill.
	/// - **A value held lazily that a fill building the called type again does not read.** A hole type of a re-entered
	///   called type is passed up when a fill of one of its places below the called type's root reads, beside the place's
	///   fields, by value or only if available, a value that a declaration of the module's mock trees holds in a
	///   `LazilyInstantiated` or `SendableLazilyInstantiated` (`lazilyHeldValues`, by label and instance type), and a fill of
	///   the called type that builds it again reads no form of that label. The levels below the root take the value from
	///   the re-entered call's root level function, and the fill that builds the called type again holds only its caller's
	///   wrapper, which it would hand that function. The gate decides for the whole module, as the others do, since it does
	///   not see the callers, so it also passes up places whose caller holds the value by value while another declaration
	///   holds it lazily, and places of a called type built again only through another called type's fill, which compile
	///   filled where the fill below the root reads the value by value, the stated cost of one rule, as before calling mocks
	///   filled their places.
	/// - **Places that disagree.** A hole type of a called type is passed up when two of its places' fills read different
	///   `LazilyInstantiated` or `SendableLazilyInstantiated` values beside their fields, as where one place is beneath a
	///   level that declares the value again and the called mock's by-value copy reaches the other: one fill serves every
	///   place of a hole type, and no level that holds only the copy can hand it the wrapper. The gate also passes up some
	///   places whose fills would build what inline builds, as a calling mock passed them up before its fills read the
	///   caller's values, the stated cost of one rule: where the called mock holds no copy of the value, so each route hands
	///   its fill the wrapper inline reads, and where the places hold the hole type in two builder forms, one of them an
	///   `ErasedInstantiator`.
	/// - Then, as a fill never passes a place up, a fill whose tree calls a public mock that now passes a builder up is not
	///   filled either, until none is: its hole type is passed up too.
	/// A hole type is never passed up in part, so no builder is half filled. Every other place is filled as before: a fill
	/// that reads only its place's fields, or values by value that no declaration holds lazily or that every fill building
	/// its called type again reads too, whether or not its called type is re-entered.
	private static func holeTypesTheFillGatesPassUp(of fills: [GatedFill], in publicMockCalls: [TypeDescription: PublicMockCall], lazilyHeldValues: Set<Property>) -> Set<HoleTypeOfCall> {
		var calledTypesByCalledType = [TypeDescription: Set<TypeDescription>]()
		for fill in fills {
			calledTypesByCalledType[fill.calledType, default: []].formUnion(fill.calledTypesInTree)
		}
		var passedUp = Set<HoleTypeOfCall>()
		for calledType in calledTypesByCalledType.keys {
			let sites = Set(publicMockCalls[calledType]?.holes.map(\.site) ?? [])
			/// Whether a tree that calls `calledTypesInTree` builds `calledType` again: one of them, those their fills call, and
			/// so on, is `calledType`, or a called type whose builders reach its places.
			func buildsCalledTypeAgain(_ calledTypesInTree: Set<TypeDescription>) -> Bool {
				var reachedCalledTypes = Set<TypeDescription>()
				var calledTypesToVisit = Array(calledTypesInTree)
				while let reachedCalledType = calledTypesToVisit.popLast() {
					guard reachedCalledTypes.insert(reachedCalledType).inserted else { continue }
					calledTypesToVisit.append(contentsOf: calledTypesByCalledType[reachedCalledType] ?? [])
				}
				return reachedCalledTypes.contains { reachedCalledType in
					reachedCalledType == calledType || publicMockCalls[reachedCalledType]?.holes.contains { sites.contains($0.site) } == true
				}
			}
			let fillsBuildingCalledTypeAgain = fills.filter { $0.calledType == calledType && buildsCalledTypeAgain($0.calledTypesInTree) }
			for fill in fills where fill.calledType == calledType && !fillsBuildingCalledTypeAgain.isEmpty {
				let readsLazyValue = !fill.lazyValuesReadBesideFields.isEmpty
				// A place below the called type's root, whose level takes the value from the root level function: its site path
				// holds the property of a level between.
				let readsLazilyHeldValueAFillBuildingCalledTypeAgainDoesNot = fill.hole.sitePath.count > 1 && fill.receivedBesideFields.contains { value in
					lazilyHeldValues.contains(value.asUnwrappedProperty) && fillsBuildingCalledTypeAgain.contains { !$0.received.contains { $0.label == value.label } }
				}
				if readsLazyValue || readsLazilyHeldValueAFillBuildingCalledTypeAgainDoesNot {
					passedUp.insert(fill.key)
				}
			}
		}
		var lazyValuesReadBesideFieldsByKey = [HoleTypeOfCall: Set<Property>]()
		for fill in fills {
			if let other = lazyValuesReadBesideFieldsByKey.updateValue(fill.lazyValuesReadBesideFields, forKey: fill.key), other != fill.lazyValuesReadBesideFields {
				passedUp.insert(fill.key)
			}
		}
		// The builders each call passes up with every fill filled, which a fill that calls the mock receives already.
		let builderPropertiesPassedUpByEveryFill = builderPropertiesPassedUp(by: fills, in: publicMockCalls)
		while !passedUp.isEmpty {
			let builderProperties = builderPropertiesPassedUp(by: fills.filter { !passedUp.contains($0.key) }, in: publicMockCalls).subtracting(builderPropertiesPassedUpByEveryFill)
			var passesUpMore = false
			for fill in fills where !fill.received.isDisjoint(with: builderProperties) && passedUp.insert(fill.key).inserted {
				passesUpMore = true
			}
			guard passesUpMore else { break }
		}
		return passedUp
	}

	/// The properties under which a fill's tree receives the builders the calls of `publicMockCalls` pass up when the places
	/// of `fills` are filled.
	private static func builderPropertiesPassedUp(by fills: [GatedFill], in publicMockCalls: [TypeDescription: PublicMockCall]) -> Set<Property> {
		var filledHolesByCalledType = [TypeDescription: [SeamSignature.Hole]]()
		for fill in fills {
			filledHolesByCalledType[fill.calledType, default: []].append(fill.hole)
		}
		var builderProperties = Set<Property>()
		for var publicMockCall in publicMockCalls.values {
			publicMockCall.filledHoles = filledHolesByCalledType[publicMockCall.type, default: []]
			let passedUpLabels = Set(publicMockCall.passedUpBuilders.map(\.label))
			for parameter in publicMockCall.passedParameters {
				if let builder = parameter.builder, passedUpLabels.contains(builder.label) {
					builderProperties.insert(parameter.dependency.property)
				}
			}
		}
		return builderProperties
	}

	/// The types the scopes of the mock tree rooted at `scope`, in a map built without holes, instantiate as properties no
	/// scope builds whose spelling cannot be a hole (`canBeHole`): types no declaration the module sees fulfills, which only
	/// hand-written code could build.
	private static func typesThatCannotBeHoles(inTreeRootedAt scope: Scope) -> Set<TypeDescription> {
		var typesThatCannotBeHoles = Set<TypeDescription>()
		var visitedScopes = Set<ObjectIdentifier>()
		// A stack of its own, since a tree can be as deep as the module has types.
		var scopesToVisit = [scope]
		while let visitedScope = scopesToVisit.popLast() {
			guard visitedScopes.insert(ObjectIdentifier(visitedScope)).inserted else { continue }
			var builtProperties = Set<Property>()
			for case let .instantiated(property, childScope, _) in visitedScope.propertiesToGenerate {
				builtProperties.insert(property)
				scopesToVisit.append(childScope)
			}
			for dependency in visitedScope.instantiable.dependencies where dependency.isInstantiated && !builtProperties.contains(dependency.property) && !canBeHole(dependency) {
				typesThatCannotBeHoles.insert(dependency.asInstantiatedType)
			}
		}
		return typesThatCannotBeHoles
	}

	/// Reports, as production reports a type its trees reach that no declaration fulfills (`noInstantiableFoundErrors(of:)`),
	/// each type a fill of a call of another module's public mock instantiates that no declaration can fulfill
	/// (`holesFilled(byCallsOf:in:)`), where a mock's tree reaches the call: the tree of a type that generates a mock, or that
	/// the module lists in `additionalMocksToGenerate`, the dependencies each receives included, which the mock root builds.
	private func validateFillsInstantiateOnlyWhatCanBeFulfilled(_ typesNoDeclarationCanFulfillByCalledType: [TypeDescription: Set<TypeDescription>], additionalMocksToGenerate: Set<String>) throws {
		guard !typesNoDeclarationCanFulfillByCalledType.isEmpty else { return }
		var typesToVisit = typeDescriptionToFulfillingInstantiableMap.values
			.filter { $0.generatesMock || additionalMocksToGenerate.contains($0.concreteInstantiable.asSource) }
			.map(\.concreteInstantiable)
		var reachedTypes = Set<TypeDescription>()
		var typesNoDeclarationCanFulfill = Set<TypeDescription>()
		while let typeDescription = typesToVisit.popLast() {
			guard reachedTypes.insert(typeDescription).inserted else { continue }
			typesNoDeclarationCanFulfill.formUnion(typesNoDeclarationCanFulfillByCalledType[typeDescription, default: []])
			for dependency in typeDescriptionToFulfillingInstantiableMap[typeDescription]?.dependencies ?? [] {
				switch dependency.source {
				case .instantiated, .received:
					typesToVisit.append(dependency.asInstantiatedType)
				case .aliased, .forwarded:
					continue
				}
			}
		}
		guard !typesNoDeclarationCanFulfill.isEmpty else { return }
		throw noInstantiableFoundErrors(of: typesNoDeclarationCanFulfill)
	}
}

extension DependencyTreeGenerator {
	/// Reports to the test that observes node records how the whole mock of `mockedType` laid out from its records,
	/// `laidOut`, differs from the mock its walk writes, `walked`, as texts (`textDifferences(tree:nodeRecords:)`): nothing
	/// where they are equal. The test approves a difference only where the mock proof finds the two texts EQUAL
	/// (`NodeRecordsChecks.outcomeJudgingMockText`). The comparison itself is reported to the oracle's observer whatever it finds
	/// (`NodeRecordsOracleObservation`), so a test can tell a mock compared and equal from one never compared.
	/// Where `laidOut` calls homes, `homesToRestore` puts them back, which only a test does: the texts are reported whether
	/// or not they are equal, since a root that calls homes never writes the walk's text.
	static func reportMockTextDifferences(of mockedType: String, walked: String, laidOut: String, homesToRestore: NodeRecordsHomesToRestore? = nil) {
		NodeRecordsOracleObservation.report(.compared(root: mockedType, against: .walk))
		let differences = textDifferences(tree: walked, nodeRecords: laidOut)
		guard !differences.isEmpty || homesToRestore != nil else { return }
		var report = NodeRecordsReport(root: mockedType, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: differences, recordCount: 0, treePlaceCount: 0, treeForcers: [])
		report.isMockRoot = true
		report.comparesWholeMockText = true
		report.comparedTexts = NodeRecordsComparedTexts(tree: walked, nodeRecords: laidOut)
		report.homesToRestore = homesToRestore
		NodeRecordsObservation.observer?(report)
	}
}
