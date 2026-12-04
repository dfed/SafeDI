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
	/// Creates a mock-root ScopeGenerator using the production Scope tree.
	/// Unsatisfied received dependencies are promoted as root-level children
	/// on a NEW Scope (the shared Scope is never mutated).
	/// - Parameter cache: The results of `collectReceivedProperties` for scopes of `typeDescriptionToScopeMap`,
	///   shared across mock roots. The mock root's own scope never enters it: nothing instantiates the mock
	///   root, so only its children's results are collected.
	/// - Parameter childrenRequiringEachOtherValidation: The scopes whose children are already known not to
	///   require one another; see `validateChildrenDoNotRequireEachOther`.
	/// - Parameter promotedTreesValidation: The records of `frozenScopeMap` whose trees are already known to hide no
	///   received dependency, with what each tree reads from above, shared across mock roots: a record's tree is judged
	///   within itself the same way whichever mock root's promoted tree reaches it.
	/// - Parameter rootRecord: The record of `scope` in `frozenScopeMap`.
	/// - Parameter promotionFacts: What promotion reads of `frozenScopeMap`'s records, folded once for the map.
	/// - Parameter recordsWithValidatedDeclarations: The records of `frozenScopeMap` whose trees' declarations are already
	///   known to pass section D's checks, shared across mock roots: a record's tree is the same whichever mock root builds
	///   it, so a tree validated once is not walked again.
	/// - Parameter publicMockContext: The context the module's public mocks share (`makePublicMockContext()`), which a public
	///   mock's root reads, or `nil` when the module declares no public mock.
	/// - Parameter emittingModule: The module the mock's code compiles in, whose access to each type the mock constructs
	///   is checked, or `nil` to check none. It also decides which dependencies the mock promotes: one the calls in its
	///   tree build when passed `nil` is promoted only where the module can construct it.
	/// - Parameter receivedCycleFacts: The facts of `typeDescriptionToScopeMap`'s scopes the fold of received properties
	///   reads, folded once for every mock root (`MockScopes.receivedCycleFacts`).
	/// - Parameter checksConstructions: Whether an inaccessible construction is an error. A module that computes the plan
	///   of another module's public mock passes `false` with that module: the declaring module's own run checked its
	///   constructions, and the plan must promote what that run promoted.
	func createMockRootScopeGenerator(
		for instantiable: Instantiable,
		scope: Scope,
		rootRecord: ScopeRecord,
		typeDescriptionToScopeMap: [TypeDescription: Scope],
		receivedCycleFacts: FulfillmentFold.ReceivedCycleFacts,
		frozenScopeMap: FrozenScopeMap,
		promotionFacts: PromotionRecordFacts,
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		erasedToConcreteTypeMap: [TypeDescription: TypeDescription],
		publicMockContext: PublicMockContext?,
		emittingModule: EmittingModule?,
		checksConstructions: Bool = true,
		receivedPropertiesCache cache: inout ReceivedPropertiesCache,
		childrenRequiringEachOtherValidation: inout ChildrenRequiringEachOtherValidation,
		promotedTreesValidation: inout PromotedTreesValidation,
		recordsWithValidatedDeclarations: inout Set<ObjectIdentifier>,
		constructionMemo: inout ConstructionMemo,
	) async throws -> MockRootTree {
		let promoted = try await promoteMockRootScope(
			for: instantiable,
			scope: scope,
			rootRecord: rootRecord,
			typeDescriptionToScopeMap: typeDescriptionToScopeMap,
			receivedCycleFacts: receivedCycleFacts,
			frozenScopeMap: frozenScopeMap,
			promotionFacts: promotionFacts,
			flatParameterMockDefaults: flatParameterMockDefaults,
			erasedToConcreteTypeMap: erasedToConcreteTypeMap,
			publicMockContext: publicMockContext,
			emittingModule: emittingModule,
			checksConstructions: checksConstructions,
			receivedPropertiesCache: &cache,
			childrenRequiringEachOtherValidation: &childrenRequiringEachOtherValidation,
			promotedTreesValidation: &promotedTreesValidation,
			recordsWithValidatedDeclarations: &recordsWithValidatedDeclarations,
		)
		// One root's world is asked here, so the fold is its alone.
		var worldAnswersFold = TypeFactsWorldAnswersFold()
		return try await buildMockRootTree(of: promoted, receivedPropertiesCache: &cache, constructionMemo: &constructionMemo, worldAnswersFold: &worldAnswersFold, foldsCaptures: false)
	}

	/// The first half of `createMockRootScopeGenerator`: everything it decides and validates of the mock root before its
	/// generator tree is built, which `buildMockRootTree(of:receivedPropertiesCache:constructionMemo:worldAnswersFold:)` builds from it. The
	/// parameters are `createMockRootScopeGenerator`'s.
	func promoteMockRootScope(
		for instantiable: Instantiable,
		scope: Scope,
		rootRecord: ScopeRecord,
		typeDescriptionToScopeMap: [TypeDescription: Scope],
		receivedCycleFacts: FulfillmentFold.ReceivedCycleFacts,
		frozenScopeMap: FrozenScopeMap,
		promotionFacts: PromotionRecordFacts,
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		erasedToConcreteTypeMap: [TypeDescription: TypeDescription],
		publicMockContext: PublicMockContext?,
		emittingModule: EmittingModule?,
		checksConstructions: Bool = true,
		receivedPropertiesCache cache: inout ReceivedPropertiesCache,
		childrenRequiringEachOtherValidation: inout ChildrenRequiringEachOtherValidation,
		promotedTreesValidation: inout PromotedTreesValidation,
		recordsWithValidatedDeclarations: inout Set<ObjectIdentifier>,
	) async throws -> PromotedMockRoot {
		// What the mock promotes, in what spelling and order, and what its tree receives: the plan of its records
		// (`promoteMockRoot(_:rootRecord:rows:)`), from what the map's records and the facts folded once for the map say.
		let rows = ScopeRecordPromotionRows(table: frozenScopeMap.table, erasedToConcreteTypeMap: erasedToConcreteTypeMap, facts: promotionFacts, checksConstructions: emittingModule != nil)
		let plan = Self.promoteMockRoot(instantiable, rootRecord: rootRecord, rows: rows)
		let allReceived = plan.allReceived
		let surfacedByPublicMockCalls = plan.surfacedByPublicMockCalls
		let promotedProperties = Set(plan.promoted.map(\.property))
		// The scope of each promoted child: the map's scope of its type, whose record the plan promotes.
		let promotedScopes = plan.promoted.compactMap { promotedChild in
			Self.scopeToPromote(for: promotedChild.property, in: typeDescriptionToScopeMap, erasedToConcreteTypeMap: erasedToConcreteTypeMap)
				.map { (promotedChild: promotedChild, scope: $0.scope) }
		}
		let mockRootScope = Scope(plan: plan, mockedTypeScope: scope, promotedScopes: promotedScopes)
		// No check has run: a test compares the plan with the promotion the Scope path decides, which runs only there, for
		// every mock root, whether or not a check later rejects it, and runs the Scope path's checks of sections D, F and H,
		// which the plan's checks below are compared with as each runs.
		var scopeCheckOutcomes: MockRootPromotionCheckOutcomes?
		func compareCheck(_ checks: KeyPath<MockRootPromotionCheckOutcomes, String?>, named name: String, records: String) {
			if let comparesChecks = MockRootPromotionObservation.comparesChecks, let scopes = scopeCheckOutcomes?[keyPath: checks] {
				comparesChecks(MockRootPromotionCheckComparison(mockedType: instantiable.concreteInstantiable.asSource, checks: name, scopes: scopes, records: records))
			}
		}
		func compareCheckOfScopes(named name: String, scopes: String, records: String) {
			MockRootPromotionObservation.comparesChecks?(MockRootPromotionCheckComparison(mockedType: instantiable.concreteInstantiable.asSource, checks: name, scopes: scopes, records: records))
		}
		if let comparesRecords = MockRootPromotionObservation.comparesRecords {
			// No step finds anything yet, so none throws.
			try PromotionCheckSteps.stubbed.run(on: plan)
			if MockRootPromotionObservation.comparesChecks != nil {
				// Each outcome is read in place: a closure that captures the root's `Scope` cannot be handed on.
				let declarations: String
				do {
					try scopePathValidateDeclarations(inMockTreeRootedAt: mockRootScope)
					declarations = MockRootPromotionCheckOutcomes.passes
				} catch {
					declarations = "\(error)"
				}
				let promotedTrees: String
				do {
					promotedTrees = try MockRootPromotionCheckOutcomes.text(of: Self.scopePathReceivesPassedNil(
						of: instantiable,
						scope: scope,
						mockRootScope: mockRootScope,
						allReceived: allReceived,
						promotedProperties: promotedProperties,
					))
				} catch {
					promotedTrees = "\(error)"
				}
				var constructions: String?
				if checksConstructions, let emittingModule {
					do {
						try scopePathValidateConstructions(of: instantiable, inMockTreeRootedAt: mockRootScope, emittingModule: emittingModule)
						constructions = MockRootPromotionCheckOutcomes.passes
					} catch {
						constructions = "\(error)"
					}
				}
				scopeCheckOutcomes = MockRootPromotionCheckOutcomes(declarations: declarations, promotedTrees: promotedTrees, constructions: constructions)
			}
			comparesRecords(MockRootPromotionComparison(
				mockedType: instantiable.concreteInstantiable.asSource,
				scopes: scopePathPromotionText(
					of: instantiable,
					scope: scope,
					typeDescriptionToScopeMap: typeDescriptionToScopeMap,
					erasedToConcreteTypeMap: erasedToConcreteTypeMap,
					emittingModule: emittingModule,
					receivedPropertiesCache: cache,
				),
				records: plan.text,
			))
		}
		// Which of the checks of the mock root's tree can find anything in it, read from its plan and its records, which are
		// complete, where node records may leave the root with no tree or a test compares the two; every check otherwise.
		let scopeTreeChecks = MockRootTreeChecks(
			plan: plan,
			rows: rows,
			mockRootScope: mockRootScope,
			readsScopes: NodeRecordsObservation.laysOutMockRoots || MockRootTreeChecksObservation.comparesTree != nil,
			isPublicMock: instantiable.generateMock == .public,
		)

		// The mock's tree builds the type of each record the plan reaches. Each constant or lazily instantiated
		// `@Instantiated` dependency it builds, at any depth – beneath the mocked type's own children, beneath a promoted
		// dependency, inside an instantiator – must build a type without `@Forwarded` properties, as production requires of
		// the trees its roots reach (`createTypeDescriptionToScopeMapping`), and its labels, renames and hand-written mocks
		// are checked as production checks them (`validateDeclarations(inMockTreeOf:rows:compilesGeneratedMocks:recordsWithValidatedDeclarations:)`).
		do {
			try Self.validateDeclarations(inMockTreeOf: plan, rows: rows, compilesGeneratedMocks: compilesGeneratedMocks, recordsWithValidatedDeclarations: &recordsWithValidatedDeclarations)
		} catch {
			compareCheck(\.declarations, named: "declarations", records: "\(error)")
			throw error
		}
		compareCheck(\.declarations, named: "declarations", records: MockRootPromotionCheckOutcomes.passes)

		// Validate the promoted mock scope for cycles before generating code.
		// This catches cycles that only become visible after @Received dependencies
		// are promoted to the mock root (e.g., B @Receives Instantiator<A> where A
		// instantiates B — the promotion creates a cycle in the mock root scope).
		try validateMockRootForCycles(of: plan, rows: rows, mockRootScope: mockRootScope)
		// Promotion can also make the mock root's children require one another
		// (e.g., C @Receives B while B's subtree @Receives C — each must be built
		// first), which no ancestor stack shows. Detecting that is cheap; production's
		// walk, which follows received dependencies between scopes, then reports the
		// cycle. Running that walk on every mock root instead would add a
		// received-dependency walk for every node of every mock tree.
		// The mock root's children are its own, each built as the plan builds it, then the promoted ones, in the plan's
		// order, as `Scope(plan:mockedTypeScope:promotedScopes:)` lists them.
		var mockRootChildren = [(property: Property, record: ScopeRecord)]()
		for (propertyToGenerate, builtProperty) in zip(rows.propertiesToGenerate(of: plan.rootRecord), plan.ownChildProperties) {
			if case let .instantiated(_, childID, _, _) = propertyToGenerate {
				mockRootChildren.append((property: builtProperty, record: frozenScopeMap.table[childID]))
			}
		}
		for promotedChild in plan.promoted {
			mockRootChildren.append((property: promotedChild.property, record: promotedChild.record))
		}
		let mockRootChildrenRequiringEachOther = Self.childrenRequiringEachOther(of: plan.rootRecord, children: mockRootChildren, rows: rows)
		if MockRootPromotionObservation.comparesChecks != nil {
			var scopeCache = cache
			compareCheckOfScopes(
				named: "children requiring each other",
				scopes: Self.childrenRequiringEachOther(in: mockRootScope, cache: &scopeCache).map { "\($0.error)" } ?? MockRootPromotionCheckOutcomes.passes,
				records: mockRootChildrenRequiringEachOther.map { "\($0.error)" } ?? MockRootPromotionCheckOutcomes.passes,
			)
		}
		try validatePropertiesAreFulfillable(
			onRootScopes: mockRootChildrenRequiringEachOther != nil
				? [ValidatedRootScope(scope: mockRootScope, boundProperties: allReceived, isMock: !instantiable.isRoot)]
				: [],
			typeDescriptionToScopeMap: typeDescriptionToScopeMap,
			cyclesOnly: true,
			receivedCycleFacts: receivedCycleFacts,
		)
		// That walk does not follow a received `Instantiator` to the scope it builds, and
		// promoted scopes' trees are walked by no cycle validation (below, each is walked for
		// hidden received dependencies alone), so report what it leaves: children, here or
		// anywhere in the mock tree, that require one another, in the order
		// `validateChildrenDoNotRequireEachOther` checks them. The mock root's own children
		// were checked above, so only their trees are left.
		if let mockRootChildrenRequiringEachOther {
			throw mockRootChildrenRequiringEachOther.error
		} else {
			if MockRootPromotionObservation.comparesChecks != nil {
				var mockRootChildScopes = [Scope]()
				for case let .instantiated(_, childScope, _) in mockRootScope.propertiesToGenerate {
					mockRootChildScopes.append(childScope)
				}
				var scopeCache = cache
				var scopeValidation = ChildrenRequiringEachOtherValidation()
				var recordValidation = childrenRequiringEachOtherValidation
				let scopes: String
				do {
					try Self.validateChildrenDoNotRequireEachOther(inTreesRootedAt: mockRootChildScopes, cache: &scopeCache, validation: &scopeValidation)
					scopes = MockRootPromotionCheckOutcomes.passes
				} catch {
					scopes = "\(error)"
				}
				let records: String
				do {
					// Walked whole, as the scopes are, and uncounted, where a test compares the two.
					recordValidation.validatedRecords = []
					try GenerationWork.$observer.withValue(nil) {
						try Self.validateChildrenDoNotRequireEachOther(inTreesRootedAt: mockRootChildren.map(\.record), rows: rows, validation: &recordValidation)
					}
					records = MockRootPromotionCheckOutcomes.passes
				} catch {
					records = "\(error)"
				}
				compareCheckOfScopes(named: "children’s trees", scopes: scopes, records: records)
			}
			try Self.validateChildrenDoNotRequireEachOther(
				inTreesRootedAt: mockRootChildren.map(\.record),
				rows: rows,
				validation: &childrenRequiringEachOtherValidation,
			)
		}

		// A forwarded parameter keeps its label, so a promoted dependency's tree must not read it under a receive of its label
		// in another form, and every receive of a label the mock binds in several forms must be fulfillable by one
		// declaration (`receivesPassedNil(inMockTreeOf:rows:)`), which also says which receives only if available the mock
		// passes `nil`.
		let receivesPassedNil: MockReceivesPassedNil
		do {
			receivesPassedNil = try Self.receivesPassedNil(inMockTreeOf: plan, rows: rows)
		} catch {
			compareCheck(\.promotedTrees, named: "promoted trees", records: "\(error)")
			throw error
		}
		compareCheck(\.promotedTrees, named: "promoted trees", records: MockRootPromotionCheckOutcomes.text(of: receivesPassedNil))

		// A promoted dependency stands for one the mocked type receives from above it, so in production its tree is built
		// above the mocked type, wherever the dependency is built. A receive in that tree that a closer declaration in it
		// hides is rejected there, so the mock rejects it too, as it rejects one in the mocked type's own tree: the
		// validation of an additional mock's tree, run from the promoted dependency as from that mock's type, which
		// declares nothing above it, so that the mocked type's own declarations hide nothing in it, and whose tree's
		// received properties the mock binds. Each promoted scope's tree that passes is validated once; one that fails
		// is walked again by every mock root that promotes it, so that each reports the error whatever order the mock
		// roots are created in.
		// The trees are the plan's promoted records', each with what the facts folded for the map say it receives. The fold
		// of their records (`promotedTreesMayHideReceive(roots:rows:validatedRecords:readsFromAboveFold:)`) stops at the
		// records whose trees a validation passed, and only where it finds a judgement that may fail are the trees walked.
		var promotedRecordsToValidate = [ScopeRecord]()
		var promotedScopesToValidate = [ValidatedRootScope]()
		var promotedRecordIdentifiersToValidate = Set<ObjectIdentifier>()
		for (promotedChild, promotedScope) in promotedScopes
			where !promotedTreesValidation.validatedRecords.contains(ObjectIdentifier(promotedChild.record))
			&& promotedRecordIdentifiersToValidate.insert(ObjectIdentifier(promotedChild.record)).inserted
		{
			promotedRecordsToValidate.append(promotedChild.record)
			promotedScopesToValidate.append(ValidatedRootScope(
				scope: promotedScope,
				boundProperties: rows.receivedProperties(of: promotedChild.record).received,
				isMock: true,
			))
		}
		if !promotedRecordsToValidate.isEmpty {
			let (mayFail, reachedRecords) = Self.promotedTreesMayHideReceive(
				roots: promotedRecordsToValidate,
				rows: rows,
				validatedRecords: promotedTreesValidation.validatedRecords,
				readsFromAboveFold: &promotedTreesValidation.readsFromAboveFold,
			)
			// Where a test holds the fold to its one-way error, the trees are walked whatever it answers.
			let comparison = ValidationWalkObservation.foldComparison
			if mayFail || comparison != nil {
				do {
					try validatePropertiesAreFulfillable(
						onRootScopes: [],
						additionalMockRootScopes: promotedScopesToValidate,
						typeDescriptionToScopeMap: typeDescriptionToScopeMap,
						cyclesOnly: true,
						receivedCycleFacts: receivedCycleFacts,
					)
				} catch {
					comparison?(FulfillmentFoldComparison(routeThatMayFail: mayFail ? Self.promotedTreeMayHideReceive : nil, walkRejected: true))
					throw error
				}
				comparison?(FulfillmentFoldComparison(routeThatMayFail: mayFail ? Self.promotedTreeMayHideReceive : nil, walkRejected: false))
			}
			for record in reachedRecords {
				promotedTreesValidation.validatedRecords.insert(ObjectIdentifier(record))
			}
		}

		// `mock()` defaults a flat parameter only to a hand-written mock this module can call
		// (`flatParameterMockDefaults(in:emittingModule:)`), so the defaults construct nothing that is checked here.
		if checksConstructions, let emittingModule {
			do {
				try Self.validateConstructions(inMockTreeOf: plan, rows: rows, emittingModule: emittingModule, extendedTypes: extendedTypeDeclarations, compilesGeneratedMocks: compilesGeneratedMocks)
			} catch {
				compareCheck(\.constructions, named: "constructions", records: "\(error)")
				throw error
			}
			compareCheck(\.constructions, named: "constructions", records: MockRootPromotionCheckOutcomes.passes)
		}

		// Build the final ScopeGenerator once. The mock root binds every received
		// property it does not promote — as a `mock()` parameter or a `SafeDIOverrides`
		// entry — so each is receivable throughout the tree.
		let (mockRootTable, mockRootRecord) = Self.freezingMockRoot(of: plan, in: frozenScopeMap)
		if let comparesChecks = MockRootPromotionObservation.comparesChecks {
			let (scopeTable, scopeRecord) = MockRootPlan(mockRootScope: mockRootScope, frozenScopeMap: frozenScopeMap).freezingRoot()
			comparesChecks(MockRootPromotionCheckComparison(
				mockedType: instantiable.concreteInstantiable.asSource,
				checks: "freeze",
				scopes: MockRootPromotionCheckOutcomes.text(ofMockRoot: scopeRecord, in: scopeTable),
				records: MockRootPromotionCheckOutcomes.text(ofMockRoot: mockRootRecord, in: mockRootTable),
			))
		}
		// The root of the mock root's world, which node records are made of
		// (`ScopeGenerator.nodeRecordsMockStatements(of:worldRoot:worldBuiltWhole:mockRootHoles:bindsOnlyNodesBesideNames:sitesOfBindingsBeforeNodes:rootBindings:sendableConfigurationTypeNames:rootNames:outerDeclarations:levelNamesTaken:renamesAbove:handWrittenMockDefaultParameters:publicMockCallParts:declaresEnteredPlacesInModule:)`), where a test observes them.
		let worldRoot = ConstructionScope(table: mockRootTable, record: mockRootRecord)
		NodeRecordsObservation.recordsMockWorldRoot?(instantiable.concreteInstantiable, MockWorldRoot(scope: worldRoot, receivesPassedNil: receivesPassedNil))
		return PromotedMockRoot(
			instantiable: instantiable,
			mockRootScope: mockRootScope,
			frozenScopeMap: frozenScopeMap,
			flatParameterMockDefaults: flatParameterMockDefaults,
			publicMockContext: publicMockContext,
			scopeTreeChecks: scopeTreeChecks,
			mockRootTable: mockRootTable,
			mockRootRecord: mockRootRecord,
			allReceived: allReceived,
			receivesPassedNil: receivesPassedNil,
			surfacedByPublicMockCalls: surfacedByPublicMockCalls,
		)
	}

	/// The promotion of the mock root of `instantiable` as the Scope path decides it, from the mocked type's scope, as
	/// text (`MockRootPromotionComparison.text`): what promotion decided before it read the plan of its records
	/// (`promoteMockRoot(_:rootRecord:rows:)`). Only the test oracle that compares the two calls it
	/// (`MockRootPromotionObservation.comparesRecords`); generation never runs it. It reads a copy of the cache, which it
	/// counts nothing in, so that a run the oracle watches reads and counts what one it does not watch reads and counts.
	/// The parameters are `promoteMockRootScope`'s.
	private func scopePathPromotionText(
		of instantiable: Instantiable,
		scope: Scope,
		typeDescriptionToScopeMap: [TypeDescription: Scope],
		erasedToConcreteTypeMap: [TypeDescription: TypeDescription],
		emittingModule: EmittingModule?,
		receivedPropertiesCache: ReceivedPropertiesCache,
	) -> String {
		var cache = receivedPropertiesCache
		cache.observer = nil
		// Recursively collect all transitive received properties from the scope tree
		// and any promoted scopes' subtrees. Results are cached per Scope identity
		// (via ObjectIdentifier) so each scope outside a cycle is visited at most once.
		let initialReceivedProperties = Self.collectReceivedProperties(
			from: scope,
			cache: &cache,
		)
		let initialReceived = initialReceivedProperties.received
		let initialOnlyIfAvailable = initialReceivedProperties.onlyIfAvailable
		// What the calls of other modules' public mocks in the tree and in the promoted scopes' trees pass, and, of that,
		// how many calls pass each the called mock builds when passed `nil`.
		var passedByPublicMockCalls = initialReceivedProperties.passedByPublicMockCalls
		var builtWhenNilByPublicMockCalls = initialReceivedProperties.builtWhenNilByPublicMockCalls
		// A promoted scope is built beside the mocked type's own children, so a call in its tree is passed what the mocked
		// type declares, as a call in the mocked type's own tree is, whose walk above leaves it out. The walk of a promoted
		// scope's tree does not, so its results leave it out here: otherwise the mock would build a second instance of
		// what the mocked type creates for the call, or a public mock would take it as a parameter.
		let mockRootDeclarations = ScopeDeclarations(scope: scope)

		// Worklist: promoted scopes may introduce additional transitive received properties.
		// Only required properties are walked: a property received only if available becomes
		// an optional mock parameter with no default construction, so its transitive
		// dependencies don't need promoting. A property is required when any receiver in the
		// root's tree or in a promoted scope's tree requires it, even if others receive it
		// only if available.
		var allReceived = initialReceived
		var allOnlyIfAvailable = initialOnlyIfAvailable
		var allRequired = initialReceived.subtracting(initialOnlyIfAvailable)
		var visitedScopes = Set<ObjectIdentifier>()
		var worklist = Array(allRequired)

		// A forwarded property is a bare mock parameter: the mock is passed it, so it neither promotes it nor walks the
		// tree of its type. `collectReceivedProperties` subtracts the mock root's forwarded properties only from the trees
		// of the mock root's own children, so the tree of a promoted scope can still receive one; the worklist and the
		// promotion below skip it instead. A forwarded lazily instantiated property also provides the by-value property
		// that reads its instance.
		let forwardedProperties = instantiable.forwardedReceivableProperties
		func isForwarded(_ property: Property) -> Bool {
			// A forwarded `x: X` fulfills an `x: X?` too.
			forwardedProperties.contains(property) || forwardedProperties.contains(property.asUnwrappedProperty)
		}

		// The mocked type's own aliases are bound at the mock root, beside the dependencies it promotes, so a receive in a
		// promoted tree that one of them provides, as a scope provides a property to the scopes beneath it, reads that
		// alias: its exact property, or the unwrapped form of an optional receive. The mock promotes nothing for such a
		// receive, which would build a node and an override nothing reads, nor walks the tree of its type.
		var mockedTypeAliasProperties = Set<Property>()
		for case let .aliased(aliasProperty, _, _, _, _) in scope.propertiesToGenerate {
			mockedTypeAliasProperties.insert(aliasProperty)
		}
		func isProvidedByMockedTypeAlias(_ property: Property) -> Bool {
			!mockedTypeAliasProperties.isEmpty
				&& ScopeGenerator.provides(property, declaredProperties: mockedTypeAliasProperties, forwardedProperties: [])
		}

		func scopeToPromote(for receivedProperty: Property) -> (scope: Scope, erasedToConcreteExistential: Bool)? {
			Self.scopeToPromote(for: receivedProperty, in: typeDescriptionToScopeMap, erasedToConcreteTypeMap: erasedToConcreteTypeMap)
		}

		// The scope the mock builds for each required property, which `inOrderTheMockTreeFirstReceives` walks too.
		var scopesBuiltForRequiredProperties = [Property: Scope]()
		repeat {
			while let property = worklist.popLast() {
				guard !isForwarded(property),
				      !isProvidedByMockedTypeAlias(property),
				      let promotedScope = scopeToPromote(for: property)?.scope
				else { continue }
				scopesBuiltForRequiredProperties[property] = promotedScope
				guard visitedScopes.insert(ObjectIdentifier(promotedScope)).inserted else { continue }

				let scopeReceivedProperties = Self.collectReceivedProperties(
					from: promotedScope,
					cache: &cache,
				)
				let scopeReceived = scopeReceivedProperties.received
				let scopeOnlyIfAvailable = scopeReceivedProperties.onlyIfAvailable
				allReceived.formUnionKeepingMostExplicitSpelling(scopeReceived)
				allOnlyIfAvailable.formUnion(scopeOnlyIfAvailable)
				for newProperty in scopeReceived.subtracting(scopeOnlyIfAvailable) where allRequired.insert(newProperty).inserted {
					worklist.append(newProperty)
				}
				passedByPublicMockCalls.formUnion(scopeReceivedProperties.passedByPublicMockCalls.filter { !mockRootDeclarations.providesWhatPublicMockCallPasses($0) })
				builtWhenNilByPublicMockCalls.formUnion(scopeReceivedProperties.builtWhenNilByPublicMockCalls.filter { !mockRootDeclarations.providesWhatPublicMockCallBuildsWhenNil($0) })
			}
			// A dependency the public mock another module generated builds when its call passes `nil` is built once here
			// and passed to every call – each call an `Instantiator` makes included – and every receiver that receives it
			// only if available, as the inline mock promotes it, where this module can build it (M8.8b): its whole tree,
			// with the fills of the public mock calls in it where the build compiles the generated mocks, as the mock root's
			// own access check walks them, so a promotion never brings in an error the called mock's module would not have.
			// One this module cannot build is each called mock's to build.
			for property in builtWhenNilByPublicMockCalls.sorted() where !allRequired.contains(property) {
				guard !isForwarded(property), let promotedScope = scopeToPromote(for: property)?.scope else { continue }
				if let emittingModule {
					let constructions = Self.constructions(
						inTreeRootedAt: promotedScope,
						rootIsConstructedWithMockMethod: promotedScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType),
						rootReferenceLocation: nil,
						isMock: true,
						emittingModule: emittingModule,
						extendedTypes: extendedTypeDeclarations,
						walksFillsOfPublicMockCalls: compilesGeneratedMocks,
					)
					guard Self.inaccessibleConstructions(constructions, from: emittingModule, extendedTypes: extendedTypeDeclarations).isEmpty else { continue }
				}
				allReceived.insertKeepingMostExplicitSpelling(property)
				allRequired.insert(property)
				worklist.append(property)
			}
		} while !worklist.isEmpty
		// A mock takes what the calls of other modules' public mocks in its tree pass and nothing else in its tree receives,
		// as a receive only if available, which it passes on: a public mock as a parameter that defaults to `nil`, and an
		// internal one as an override that does, as it takes its own tree's receive only if available.
		// A wrapper promoted for them stands for its instance too.
		let surfacedByPublicMockCalls = passedByPublicMockCalls.subtracting(allReceived).subtracting(allReceived.compactMap(\.asLazilyInstantiatedInstanceProperty))
		allReceived.formUnion(surfacedByPublicMockCalls)
		allOnlyIfAvailable.formUnion(surfacedByPublicMockCalls)
		allOnlyIfAvailable.subtract(allRequired)

		// Promote all received properties that have scopes.
		// onlyIfAvailable dependencies are NOT promoted — they become optional
		// mock parameters with no default. Nor are forwarded properties.
		let mockRootScope = Scope(instantiable: instantiable)
		// A property the tree creates is the instance of a `LazilyInstantiated` of its label that the tree receives, as in
		// production: the mocked type's own `x: X` and an `x: LazilyInstantiated<X>` its tree receives are one instance. The
		// mock builds that child as the `LazilyInstantiated`, whose instance it passes the mocked type. A forwarded `x: X`
		// comes from outside the tree, so it is never the instance of one.
		let lazilyInstantiatedPropertiesReceived = allReceived.lazy
			.map(\.asUnwrappedProperty)
			.filter { $0.typeDescription.lazilyInstantiatedInstanceType != nil }
		mockRootScope.propertiesToGenerate = scope.propertiesToGenerate.map { propertyToGenerate in
			guard case let .instantiated(property, childScope, erasedToConcreteExistential) = propertyToGenerate,
			      let lazilyInstantiatedProperty = lazilyInstantiatedPropertiesReceived
			      	.filter({ $0.asLazilyInstantiatedInstanceProperty == property })
			      	.min(by: { $0.precedesInMockOrder($1) })
			else { return propertyToGenerate }
			return .instantiated(lazilyInstantiatedProperty, childScope, erasedToConcreteExistential: erasedToConcreteExistential)
		}

		// A dependency the tree receives both as `LazilyInstantiated` and by value is one dependency. It is
		// promoted once, as the lazily instantiated property, whenever any receiver requires it or its instance,
		// optional or not; receivers of its instance, and of the optional instance, read it from that property.
		// The same holds for a lazily instantiated property the mock root declares itself, which needs no promotion.
		// A receive of the instance, or of the optional instance, that a forwarded property fulfills does not count:
		// the forwarded value comes from outside the tree. A required `x: LazilyInstantiated<X>?` beside no required
		// instance is promoted below as it is, as any optional form is when nothing requires its non-optional form.
		// A required wrapper provides its instance, so where the tree requires one wrapper kind, a requirement of the
		// instance promotes no wrapper of the other kind: a receive of that kind only if available is then not promoted,
		// as production passes it no value of that wrapper's own (`MockReceivesPassedNil`, where the required wrapper pins it).
		var requiredWrappersByInstanceProperty = [Property: Set<Property>]()
		for requiredProperty in allRequired where !requiredProperty.typeDescription.isOptional {
			guard let instanceProperty = requiredProperty.asLazilyInstantiatedInstanceProperty else { continue }
			requiredWrappersByInstanceProperty[instanceProperty, default: []].insert(requiredProperty)
		}
		var lazilyInstantiatedPropertiesToPromote = Set<Property>()
		var instancePropertiesOfLazilyInstantiatedProperties = Set(mockRootScope.propertiesToGenerate.compactMap(\.lazilyInstantiatedInstanceProperty))
		for receivedProperty in allReceived {
			guard let instanceProperty = receivedProperty.asLazilyInstantiatedInstanceProperty else { continue }
			let lazilyInstantiatedProperty = receivedProperty.asUnwrappedProperty
			let optionalInstanceProperty = Property(label: instanceProperty.label, typeDescription: .optional(instanceProperty.typeDescription))
			let otherKindIsRequired = requiredWrappersByInstanceProperty[instanceProperty]?.contains { $0 != lazilyInstantiatedProperty } == true
			guard allRequired.contains(lazilyInstantiatedProperty)
				|| (!otherKindIsRequired && allRequired.contains(instanceProperty) && !isForwarded(instanceProperty))
				|| (!otherKindIsRequired && allRequired.contains(optionalInstanceProperty) && !isForwarded(optionalInstanceProperty)),
				scopeToPromote(for: lazilyInstantiatedProperty) != nil
			else { continue }
			lazilyInstantiatedPropertiesToPromote.insert(lazilyInstantiatedProperty)
			instancePropertiesOfLazilyInstantiatedProperties.insert(instanceProperty)
		}

		// Each form of a dependency the tree receives under one label is promoted on its own: `x: X`,
		// `x: Instantiator<X>` and `x: ErasedInstantiator<(), AnyX>` are each built, under a name of its own, for
		// the receivers of that form. Only an optional form is not promoted beside its non-optional form: the
		// mock binds what it builds to a non-optional value, which a receive of the optional form is handed too.
		// Nor is the instance of a promoted lazily instantiated property, optional or not.
		let propertiesToPromote = allReceived.union(lazilyInstantiatedPropertiesToPromote).filter { receivedProperty in
			(lazilyInstantiatedPropertiesToPromote.contains(receivedProperty) || !allOnlyIfAvailable.contains(receivedProperty))
				&& !isForwarded(receivedProperty)
				&& !isProvidedByMockedTypeAlias(receivedProperty)
				&& !instancePropertiesOfLazilyInstantiatedProperties.contains(receivedProperty.asUnwrappedProperty)
		}
		// A promoted dependency the mocked type receives takes its spelling, in the override and the binding, and any other
		// the most explicit of its receivers' spellings in the tree, as `ScopeGenerator.mockRootParameters` spells the rest.
		let mockedTypeSpellings = ScopeGenerator.MockedTypeSpellings(of: instantiable, treeReceivedProperties: allReceived)
		var promotedPropertiesToGenerate = [Scope.PropertyToGenerate]()
		for receivedProperty in propertiesToPromote.sorted()
			where receivedProperty.asUnwrappedProperty == receivedProperty || !propertiesToPromote.contains(receivedProperty.asUnwrappedProperty)
		{
			guard let (receivedScope, erasedToConcreteExistential) = scopeToPromote(for: receivedProperty) else {
				continue
			}
			promotedPropertiesToGenerate.append(.instantiated(
				mockedTypeSpellings.spelling(of: receivedProperty),
				receivedScope,
				erasedToConcreteExistential: erasedToConcreteExistential,
			))
		}
		// The mock declares and validates the promoted children in the order its tree first receives them, after its
		// own children, so which promoted sibling is passed `nil` when two receive each other only if available, the
		// order of their overrides, and which error the mock root reports depend on where properties are declared,
		// never on their labels or type names.
		mockRootScope.propertiesToGenerate += Self.inOrderTheMockTreeFirstReceives(
			promotedPropertiesToGenerate,
			walkingFrom: scope,
			scopesBuiltForRequiredProperties: scopesBuiltForRequiredProperties,
		)
		var promoted = [(property: Property, concreteType: TypeDescription, erasedToConcreteExistential: Bool)]()
		for case let .instantiated(property, promotedScope, erasedToConcreteExistential) in mockRootScope.propertiesToGenerate[scope.propertiesToGenerate.count...] {
			promoted.append((property: property, concreteType: promotedScope.instantiable.concreteInstantiable, erasedToConcreteExistential: erasedToConcreteExistential))
		}
		return MockRootPromotionComparison.text(
			mockedType: instantiable.concreteInstantiable,
			ownChildProperties: mockRootScope.propertiesToGenerate[..<scope.propertiesToGenerate.count].map(\.property),
			promoted: promoted,
			allReceived: allReceived,
			allOnlyIfAvailable: allOnlyIfAvailable,
			allRequired: allRequired,
			surfacedByPublicMockCalls: surfacedByPublicMockCalls,
		)
	}

	/// The second half of `createMockRootScopeGenerator`: the generator tree of the mock root `promoted` holds, and the
	/// checks of the root that read it.
	func buildMockRootTree(
		of promoted: PromotedMockRoot,
		receivedPropertiesCache cache: inout ReceivedPropertiesCache,
		constructionMemo: inout ConstructionMemo,
		worldAnswersFold: inout TypeFactsWorldAnswersFold,
		worldBuiltWhole: TypeFactsGraph? = nil,
		foldsCaptures: Bool,
		filledCalls: FilledCallsJudging? = nil,
	) async throws -> MockRootTree {
		let instantiable = promoted.instantiable
		TreeFallbackObservation.mockRootTreeObserver?(instantiable.concreteInstantiable.asSource)
		let mockRootScope = promoted.mockRootScope
		let frozenScopeMap = promoted.frozenScopeMap
		let flatParameterMockDefaults = promoted.flatParameterMockDefaults
		let publicMockContext = promoted.publicMockContext
		let scopeTreeChecks = promoted.scopeTreeChecks
		let mockRootTable = promoted.mockRootTable
		let mockRootRecord = promoted.mockRootRecord
		var allReceived = promoted.allReceived
		let receivesPassedNil = promoted.receivesPassedNil
		let surfacedByPublicMockCalls = promoted.surfacedByPublicMockCalls
		let worldRoot = promoted.worldRoot
		// The instances the tree reads by value through a wrapper a public mock takes as a parameter, which it reads as
		// `<label>.instance` when it builds the type that reads it, as production reads a received wrapper's instance.
		var instancesReadThroughWrapperParameters = Set<Property>()
		// A public mock's tree built with builders has holes, whose places no memo holds, so only the tree built without
		// them shares the mock roots' memo.
		func mockRootGenerator(builders: ShapedBuilders?, constructionMemo: inout ConstructionMemo) throws -> ScopeGenerator {
			try mockRootRecord.createScopeGenerator(
				in: mockRootTable,
				// The mock root binds every received property it does not promote, which encloses its whole tree.
				nearestDeclarations: .binding(allReceived, passingNilTo: receivesPassedNil),
				lazilyInstantiatedInstanceProperties: instancesReadThroughWrapperParameters,
				mockBuilders: builders,
				erasedToConcreteExistential: false,
				forMockGeneration: true,
				declaredTypeNames: declaredTypeNames,
				constructionMemo: &constructionMemo,
			)
		}
		func mockRootGeneratorWithHoles(builders: ShapedBuilders) throws -> ScopeGenerator {
			var memoOfTreeWithHoles = ConstructionMemo()
			return try mockRootGenerator(builders: builders, constructionMemo: &memoOfTreeWithHoles)
		}
		var generator = try mockRootGenerator(builders: nil, constructionMemo: &constructionMemo)
		// An internal mock binds no override for a value only the calls of other modules' public mocks receive where a call
		// reads it inside a `@Sendable` function (`ScopeGenerator.passedByPublicMockCallLabelsReadInsideSendableFunctions(of:)`,
		// a deliberate gap): which calls read it there is decided by the tree the generator holds, so a tree with one is built
		// again without binding the value, and its calls pass `nil`.
		if !surfacedByPublicMockCalls.isEmpty {
			let labelsReadInsideSendableFunctions = generator.passedByPublicMockCallLabelsReadInsideSendableFunctions(of: instantiable)
			if !labelsReadInsideSendableFunctions.isEmpty {
				for property in surfacedByPublicMockCalls where labelsReadInsideSendableFunctions.contains(property.label) {
					allReceived.remove(property)
				}
				generator = try mockRootGenerator(builders: nil, constructionMemo: &constructionMemo)
			}
		}
		if instantiable.generateMock == .public, allReceived.contains(where: \.propertyType.isLazilyInstantiated) {
			// A public mock takes a value its tree receives lazily as the wrapper (`ScopeGenerator.publicMockWrapperParameters`),
			// which a type of the tree that receives the value by value reads the instance of. Which values it takes so is
			// decided by the tree the generator holds, so a tree that reads one is built again. The memo keys each place by
			// the instances it reads through a wrapper, so the second build shares only what it reads alike.
			instancesReadThroughWrapperParameters = await generator.instancesReadThroughPublicMockWrapperParameters(of: instantiable, mockDefaults: flatParameterMockDefaults)
			if !instancesReadThroughWrapperParameters.isEmpty {
				generator = try mockRootGenerator(builders: nil, constructionMemo: &constructionMemo)
			}
		}
		MockTreeNamesObservation.recordsMockRootPromotion?(MockRootPromotion(
			mockedType: instantiable.concreteInstantiable,
			received: allReceived,
		))
		// The world's capture check answers the tree's where the root's scopes ask it (`MockRootTreeChecks`), and is compared
		// with the tree's on every root where a test asks. It reads what the mock root binds once the tree is final: what it
		// binds once the values only calls of public mocks receive inside `@Sendable` functions are left out, and the
		// wrappers a public mock takes whose instances its tree reads, which the tree declares above its root.
		// A root that builds no world walks its tree for every check its scopes keep (`MockRootTreeChecks.buildsNoWorld`):
		// its world is asked only for its labels no one parameter can pass, which no tree reports, and built beyond that
		// only where a test compares the tree's checks with it, which is no work of generation's.
		let worldAnswers: MockRootWorldAnswers? = if scopeTreeChecks.buildsNoWorld {
			Self.worldAnswersCountingQuestions(of: promoted, boundProperties: allReceived, instancesReadThroughWrapperParameters: instancesReadThroughWrapperParameters, fold: &worldAnswersFold, leavesSendableCaptureToTree: true)
		} else {
			Self.worldAnswersCountingQuestions(of: promoted, boundProperties: allReceived, instancesReadThroughWrapperParameters: instancesReadThroughWrapperParameters, fold: &worldAnswersFold, worldBuiltWhole: worldBuiltWhole, filledCalls: filledCalls)
		}
		// A root that builds no world keeps its walked checks where a test builds its world for the comparison too, so the
		// comparison chooses no path.
		let treeChecks = scopeTreeChecks.buildsNoWorld ? scopeTreeChecks : worldAnswers.map { scopeTreeChecks.answering(fromWorld: $0) } ?? scopeTreeChecks
		// The root's captures, from its world, where the module checks captures: a root that builds no world for its other
		// checks builds one for them where a function of it may capture a wrapper.
		let sendableCaptures = foldsCaptures ? Self.sendableCaptures(
			of: promoted,
			boundProperties: allReceived,
			instancesReadThroughWrapperParameters: instancesReadThroughWrapperParameters,
			worldAnswers: scopeTreeChecks.buildsNoWorld ? nil : worldAnswers,
			worldBuiltWhole: worldBuiltWhole,
		) : []
		// The parameters the facts of the mock root's world find for each function a lazy cycle closes on, beside those its
		// tree declares, where a test compares the two (`UnpassableCycleLabelObservation.factsObserver`).
		// The world built for the comparison alone is no work of generation's (`GenerationWork.Step.buildingTypeFactsGraphs`).
		if let observer = UnpassableCycleLabelObservation.factsObserver {
			GenerationWork.$observer.withValue(nil) {
				Self.world(of: promoted)
			}.compareCycleFunctionParameters(of: "mock of \(instantiable.concreteInstantiable.asSource)", with: generator, observer: observer.function)
		}
		// A tree whose scopes declare no label they receive in two forms, or whose world holds none a cycle closes around,
		// holds no unpassable label (`MockRootTreeChecks.asksWorldForCycleLabels`); elsewhere its world's facts name each.
		if let unpassableCycleLabels = worldAnswers?.unpassableCycleLabels {
			try Self.validateCycleLabelsArePassable(unpassableCycleLabels)
		}
		// Each place of the tree against the body the plan of a tree by declaration builds for it, built only where a test
		// compares the two.
		try Self.compareMockBodies(
			ofMockOf: instantiable,
			mockRootScope: mockRootScope,
			todaysTree: generator,
			boundProperties: allReceived,
			receivesPassedNil: receivesPassedNil,
			lazilyInstantiatedInstanceProperties: instancesReadThroughWrapperParameters,
			frozenScopeMap: frozenScopeMap,
			declaredTypeNames: declaredTypeNames,
			cache: &cache,
		)
		// An internal mock takes one builder for the places of one hole type and family its calls of other modules' public
		// mocks pass up, as its production tree's initializer does (`ScopeGenerator.seamMockBuilders`), so those places must
		// forward one value, as that initializer's places must.
		if instantiable.generateMock != .public, generator.passesUpBuilder {
			var placesByFamily = [ScopeGenerator.MockRootParameters.SeamMockBuilder.Family: [SeamSignature.Hole]]()
			var familiesInOrder = [ScopeGenerator.MockRootParameters.SeamMockBuilder.Family]()
			for place in Self.placesPassedUp(inMockTreeOf: instantiable, generator: generator) {
				let family = ScopeGenerator.MockRootParameters.SeamMockBuilder.Family(holeType: place.holeType, isSendable: place.isSendable)
				if placesByFamily[family] == nil {
					familiesInOrder.append(family)
				}
				placesByFamily[family, default: []].append(place)
			}
			let errors = familiesInOrder.flatMap { family in
				Self.placesForwardingOtherValuesErrors(of: instantiable, places: placesByFamily[family, default: []], holeType: family.holeType, isSendable: family.isSendable, instantiables: typeDescriptionToFulfillingInstantiableMap, declaredTypeNames: declaredTypeNames)
			}
			if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
				throw error
			}
		}
		// A public mock's tree holds a site for each hole (see `createMockTypeDescriptionToScopeMapping`), and a call of
		// another module's public mock passes up the places it cannot fill: `mock()` takes builders for them, shaped as a
		// seam's are. The sites' fields are what is in scope there, read from the tree as a seam's are, and the tree is built
		// again so that each site calls its builder, and each call hands its builders up.
		guard instantiable.generateMock == .public, let publicMockContext, generator.containsBuildSite || generator.passesUpBuilder else {
			return MockRootTree(generator: generator, worldRoot: worldRoot, treeChecks: treeChecks, worldAnswers: worldAnswers, sendableCaptures: sendableCaptures)
		}
		// The root level holds what `mock()` binds under its bare label before its tree, as a seam's holds its parameters; the
		// builders do not change what it binds, so the generator built without them gives it.
		let rootLevelParameters = await generator.mockRootParameters(instantiable: instantiable, mockDefaults: flatParameterMockDefaults)
		let rootLevel = Self.publicMockRootLevel(
			of: instantiable,
			parameters: rootLevelParameters,
			holeSiteProperties: Set(generator.children.compactMap { child in child.holeSite == nil ? nil : child.property }),
			rootChildProperties: generator.children.compactMap(\.property),
			builtInstantiables: rootLevelParameters.treeNames.propertyNodes.map(\.instantiable),
			context: publicMockContext,
		)
		// The mock root's facts, built only where a test observes the place graph (`SeamPlaceLevels.observer`), as a seam's
		// are (`seamRoot`), so that the builders shaped from them are compared with the tree's (`composedFromFacts`). The work
		// of building them is no run's. The world is the root's own until public mock roots read the module's set.
		let factsView: SeamFactsView? = if SeamPlaceLevels.observer != nil {
			GenerationWork.$observer.withValue(nil) {
				SeamFactsView(ofSeamWorld: Self.world(of: promoted))
			}
		} else {
			nil
		}
		let assembledPlaces = factsView.map { factsView in
			GenerationWork.$observer.withValue(nil) {
				SeamPlacesDrafts(world: factsView.world).assembledPlaces(parameters: rootLevel.parameters, access: SeamPlacesFieldAccess(proof: publicMockContext.proof, seam: instantiable, instantiables: typeDescriptionToFulfillingInstantiableMap, publicMockRoot: SeamPlacesPublicMockRoot(receiversByField: rootLevel.receiversByField, labelsNoRootChildDeclares: rootLevel.namesApart.labels.union(rootLevel.parameters.map(\.property.label)), receivesBoundAgainByType: Self.receivesBoundAgainOfAnyBuild(inTreeRootedAt: generator, rootFields: rootLevel.parameters.map(\.property), namesApartAtRoot: rootLevel.namesApart))))
			}
		}
		var holes = Self.holes(
			of: instantiable,
			generator: generator,
			bindsReceivesAgain: true,
			namesApartAtRoot: rootLevel.namesApart,
			parameters: rootLevel.parameters,
			assembledPlaces: assembledPlaces,
			factsView: factsView,
			receiversByParameter: rootLevel.receiversByField,
			proof: publicMockContext.proof,
			instantiables: typeDescriptionToFulfillingInstantiableMap,
		)
		// Where a test turns the switch on, the place graph is the one the facts drafts assemble, as for a seam (`seamRoot`).
		if let (places, caseIndexBySite) = holes.assembledBesideWalk {
			holes.places = places
			holes.caseIndexBySite = caseIndexBySite
		}
		let treeFunctionNames = Self.builderFunctionNamesOfProperties(in: generator, includingHoleSites: false)
		let rootLevelLabels = Set(rootLevel.parameters.map(\.property.label))
		func shapedBuilders(namedApartFrom otherParameters: [(label: String, access: AccessLevel)], factsView: SeamFactsView? = nil) -> ShapedBuilders {
			var builders = Self.shapedBuilders(
				of: instantiable,
				generator: generator,
				holesAndPlaces: holes,
				parameters: rootLevel.parameters,
				// The root level's fields are parameters of `mock()` already named apart by `parameters`.
				otherParameters: otherParameters.filter { !rootLevelLabels.contains($0.label) },
				treeFunctionNames: treeFunctionNames,
				proof: publicMockContext.proof,
				instantiables: typeDescriptionToFulfillingInstantiableMap,
				ownScopeEnums: [:],
				scopeTypeNames: .publicMock,
				bindsReceivesAgain: true,
				namesApartAtRoot: rootLevel.namesApart,
				factsView: factsView,
			)
			builders.places = holes.places
			builders.caseIndexBySite = holes.caseIndexBySite
			return builders
		}
		let builders = shapedBuilders(namedApartFrom: [], factsView: factsView)
		holes.handOnObservedPlaceLevels(with: builders, isPublicMock: true)
		let builtGenerator = try mockRootGeneratorWithHoles(builders: builders)
		// The builders follow every other parameter, and each tier's are named apart from the parameters it takes as a seam's
		// are. A builder's name changes no other parameter's, so the tree is built again only when a builder takes another
		// name in some tier.
		let parameters = await builtGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: flatParameterMockDefaults)
		let otherParameters = ScopeGenerator.publicMockPlan(
			of: instantiable,
			parameters: parameters,
			parameterNames: ScopeGenerator.mockRootParameterNames(of: parameters),
			context: publicMockContext,
		).parameters.filter { $0.builder == nil }.map { (label: $0.name, access: $0.access) }
		let buildersNamedApart = shapedBuilders(namedApartFrom: otherParameters)
		// The places of one builder must forward one value, as a seam's must.
		let enumsByKey = Dictionary(buildersNamedApart.scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		let errors = buildersNamedApart.builders.flatMap { builder in
			let reachedSites = SeamSignature.ScopeEnum.sitesReached(from: builder.enumKey, in: enumsByKey)
			return Self.placesForwardingOtherValuesErrors(of: instantiable, places: holes.holes.filter { reachedSites.contains($0.site) }, holeType: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable, instantiables: typeDescriptionToFulfillingInstantiableMap, declaredTypeNames: declaredTypeNames)
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
		guard buildersNamedApart.builders.map(SeamSignature.CallShape.Builder.init) != builders.builders.map(SeamSignature.CallShape.Builder.init) else {
			return MockRootTree(generator: builtGenerator, worldRoot: worldRoot, treeChecks: treeChecks, worldAnswers: worldAnswers, sendableCaptures: sendableCaptures)
		}
		return try MockRootTree(generator: mockRootGeneratorWithHoles(builders: buildersNamedApart), worldRoot: worldRoot, treeChecks: treeChecks, worldAnswers: worldAnswers, sendableCaptures: sendableCaptures)
	}

	/// What the module judged once of the calls of other modules' public mocks that fill builders, by the call's key
	/// (`MockWorldsGraph.filledCallsFindingNothing`), with what a world needs to judge its fills itself: the module the
	/// mocks compile in, and whether the build compiles the generated mocks.
	typealias FilledCallsJudging = (answeredByCall: [PublicMockCallKey: Bool], callParts: MockWorldsCallParts, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool)

	/// The world of `promoted`'s mock root, built from its world root alone: the one place a mock root's own world is built
	/// beside the module's set, which its world answers and its public mock's places from facts both read.
	static func world(of promoted: PromotedMockRoot) -> TypeFactsGraph {
		TypeFactsGraph(root: promoted.worldRoot, forMockGeneration: true)
	}

	/// Where the root's scopes ask its world (`MockRootTreeChecks.asksWorldForSendableCaptures`,
	/// `MockRootTreeChecks.asksWorldForCycleLabels`), or a test compares the tree's checks, what the world of the mock root
	/// `promoted` holds answers of them: whether its per-type facts find a `Sendable` capture (`DeclarationsAnsweringReads`),
	/// with the root binding `boundProperties` and taking the wrappers of `instancesReadThroughWrapperParameters`, unless
	/// the root `leavesSendableCaptureToTree`, and the labels no one parameter of a cycle's function can pass; `nil`
	/// otherwise. `fold`, the module's, answers no to each question it clears (`TypeFactsWorldAnswersFold`), and the world,
	/// built once for both, answers the rest; where a test compares the tree's checks, the world answers both, and is
	/// compared with the fold (`MockRootTreeChecksObservation.comparesFold`), its capture clearance only where the caller
	/// handed the fold what the world reads (`comparesWithFold` false: a root asked only for cycle labels hands it no wrapper
	/// parameters). Where the scopes ask it of a root that keeps its tree (`MockRootTreeChecks.asksWorldForFillFindings`)
	/// and `filledCalls` is handed, the world also answers whether its fills find anything.
	static func worldAnswers(of promoted: PromotedMockRoot, boundProperties: Set<Property>, instancesReadThroughWrapperParameters: Set<Property>, fold: inout TypeFactsWorldAnswersFold, worldBuiltWhole: TypeFactsGraph? = nil, leavesSendableCaptureToTree: Bool = false, comparesWithFold: Bool = true, filledCalls: FilledCallsJudging? = nil) -> MockRootWorldAnswers? {
		let checks = promoted.scopeTreeChecks
		let comparesTree = MockRootTreeChecksObservation.comparesTree != nil
		let generationAsksSendableCapture = checks.asksWorldForSendableCaptures && !leavesSendableCaptureToTree
		let asksSendableCapture = generationAsksSendableCapture || comparesTree
		let asksCycleLabel = checks.asksWorldForCycleLabels || comparesTree
		// The check of fills is asked only where the scopes ask it, and of a root that keeps its tree, which is handed what
		// the module judged once of its calls.
		let fillsAsked = checks.asksWorldForFillFindings ? filledCalls : nil
		guard asksSendableCapture || asksCycleLabel || fillsAsked != nil else { return nil }
		let mockRoot = answeringMockRoot(boundProperties: boundProperties, instancesReadThroughWrapperParameters: instancesReadThroughWrapperParameters)
		let clearance = fold.clearance(ofMockRootRootedAt: promoted.worldRoot, handed: mockRoot)
		// A world built, or a capture check run, only for a test's comparison is no work of generation's
		// (`GenerationWork.Step.buildingTypeFactsGraphs`, `buildingMockRootWorld`, `findingMockSendableCapture`).
		let generationAsksWorld = (generationAsksSendableCapture && !clearance.clearsSendableCapture) || (checks.asksWorldForCycleLabels && !clearance.clearsCycleLabel) || fillsAsked != nil
		// The root's world, where its driver built it whole already, is the one this builds: both are built from the
		// root's world root alone (`UnbuiltMockRoot.worldBuiltWhole(of:recordFacts:)`), so it is not built again.
		var world = worldBuiltWhole
		func builtWorld() -> TypeFactsGraph {
			if let world {
				return world
			}
			let built = GenerationWork.$observer.withValue(generationAsksWorld ? GenerationWork.observer : nil) {
				Self.world(of: promoted)
			}
			if generationAsksWorld {
				GenerationWork.record(built.declarationCount, by: .buildingMockRootWorld)
			}
			world = built
			return built
		}
		let foldedCaptures: [ScopeGenerator.NonSendableWrapperCapture]? = if asksSendableCapture, comparesTree || !clearance.clearsSendableCapture {
			Self.foldedSendableCaptures(
				of: promoted,
				in: builtWorld(),
				boundProperties: boundProperties,
				wrapperParameters: mockRoot.wrapperParameters,
				countingWork: generationAsksSendableCapture && !clearance.clearsSendableCapture,
			)
		} else {
			nil
		}
		let worldFindsSendableCapture = foldedCaptures.map { !$0.isEmpty }
		let worldMayHoldUnpassableCycleLabel = asksCycleLabel && (comparesTree || !clearance.clearsCycleLabel) ? builtWorld().mayHoldUnpassableCycleLabel : nil
		// Where the world may hold such a label, its facts name each, as the diagnostic reports it, so no tree is built to
		// word the error.
		let unpassableCycleLabels = checks.asksWorldForCycleLabels && !clearance.clearsCycleLabel && worldMayHoldUnpassableCycleLabel == true ? Self.unpassableCycleLabels(of: builtWorld()) : []
		if comparesTree, let observer = MockRootTreeChecksObservation.comparesFold {
			observer(MockRootWorldAnswersFoldComparison(
				root: promoted.instantiable.concreteInstantiable.asSource,
				scopesAsk: (sendableCapture: generationAsksSendableCapture, cycleLabel: checks.asksWorldForCycleLabels),
				// A fold handed less than the world reads clears no capture the comparison could hold it to.
				sendableCapture: (foldClears: comparesWithFold && clearance.clearsSendableCapture, worldFinds: worldFindsSendableCapture),
				cycleLabel: (
					foldClears: clearance.clearsCycleLabel,
					worldFinds: worldMayHoldUnpassableCycleLabel,
					// Found whatever the gates above say, for the test alone, so that each gate is held to the labels.
					factsFind: GenerationWork.$observer.withValue(nil) { !Self.unpassableCycleLabels(of: builtWorld()).isEmpty },
				),
			))
		}
		return MockRootWorldAnswers(
			findsSendableCapture: asksSendableCapture ? !clearance.clearsSendableCapture && worldFindsSendableCapture == true : nil,
			unpassableCycleLabels: checks.asksWorldForCycleLabels ? unpassableCycleLabels : nil,
			findsFillFinding: fillsAsked.map { !builtWorld().filledCallsFindNothing(answeredByCall: $0.answeredByCall, callParts: $0.callParts, callerModule: $0.callerModule, compilesGeneratedMocks: $0.compilesGeneratedMocks) },
			worldComparedForFillFindings: FillFindingsObservation.boundObserver == nil ? nil : builtWorld(),
			sendableCaptures: asksSendableCapture ? clearance.clearsSendableCapture ? [] : foldedCaptures : nil,
		)
	}

	/// The `@Sendable` captures of a wrapper that is not `Sendable` folded from `world`, the world of the mock root
	/// `promoted` (`WorldCaptureFold`), whose root binds `boundProperties` and takes `wrapperParameters`, a public mock's
	/// wrappers whose instances its tree reads, which are declared above its root. Counted as work of generation's only
	/// where `countingWork` (`GenerationWork.Step.findingMockSendableCapture`).
	private static func foldedSendableCaptures(of promoted: PromotedMockRoot, in world: TypeFactsGraph, boundProperties: Set<Property>, wrapperParameters: [DeclarationsAnsweringReads.Declaration], countingWork: Bool) -> [ScopeGenerator.NonSendableWrapperCapture] {
		if countingWork {
			GenerationWork.record(world.declarationCount, by: .findingMockSendableCapture)
		}
		return GenerationWork.$observer.withValue(countingWork ? GenerationWork.observer : nil) {
			WorldCaptureFold.captures(
				in: world,
				rootDeclarations: Dictionary(grouping: wrapperParameters.map { CaptureFold.Declaration(property: $0.property, instanceProperty: $0.instanceProperty, declaringType: nil, declarationLocation: nil) }, by: \.property.label),
				mockBoundProperties: boundProperties,
				mockReceivesPinned: promoted.receivesPassedNil.pinnedWhereverBuilt,
			)
		}
	}

	/// The `@Sendable` captures of a wrapper that is not `Sendable` in the mock root `promoted`'s world, which the module's
	/// check reports (`validateSendableBuildersCaptureNoNonSendableWrapper(capturing:)`), whatever its code is laid out from:
	/// what its world answers (`worldAnswers`) where it was asked them, and otherwise, where a function of its world may
	/// capture a wrapper (`MockRootTreeChecks.mayCaptureWrapper`), the fold of `worldBuiltWhole`, or of its world built here.
	static func sendableCaptures(of promoted: PromotedMockRoot, boundProperties: Set<Property>, instancesReadThroughWrapperParameters: Set<Property>, worldAnswers: MockRootWorldAnswers?, worldBuiltWhole: TypeFactsGraph?) -> [ScopeGenerator.NonSendableWrapperCapture] {
		if let captures = worldAnswers?.sendableCaptures {
			return captures
		}
		guard promoted.scopeTreeChecks.mayCaptureWrapper else { return [] }
		let world = worldBuiltWhole ?? {
			let built = Self.world(of: promoted)
			GenerationWork.record(built.declarationCount, by: .buildingMockRootWorld)
			return built
		}()
		return foldedSendableCaptures(
			of: promoted,
			in: world,
			boundProperties: boundProperties,
			wrapperParameters: Self.answeringMockRoot(boundProperties: boundProperties, instancesReadThroughWrapperParameters: instancesReadThroughWrapperParameters).wrapperParameters,
			countingWork: true,
		)
	}

	/// What the root of a mock world binds, as the world's checks read it: the labels of `boundProperties`, and the wrappers of
	/// `instancesReadThroughWrapperParameters` it takes.
	static func answeringMockRoot(boundProperties: Set<Property>, instancesReadThroughWrapperParameters: Set<Property>) -> DeclarationsAnsweringReads.MockRoot {
		DeclarationsAnsweringReads.MockRoot(
			boundLabels: Set(boundProperties.map(\.label)),
			wrapperParameters: instancesReadThroughWrapperParameters.sorted().flatMap { instanceProperty in
				boundProperties.filter { property in
					property.label == instanceProperty.label
						&& property.propertyType.isLazilyInstantiated
						&& property.asValidatedForDependencyCycles.asUnwrappedProperty == instanceProperty.asUnwrappedProperty
				}.map { DeclarationsAnsweringReads.Declaration(property: $0.asUnwrappedProperty, instanceProperty: instanceProperty) }.sorted { $0.property < $1.property }
			},
		)
	}

	/// What `promoteMockRootScope` decides of a mock root before its generator tree is built: its promoted scope, frozen into
	/// the table its world and its tree are both made from, and what the mock root binds. Held on the generator's actor
	/// only until the tree is built, or, for a root `generateMockCode` lays out from node records with no tree
	/// (`UnbuiltMockRoot`), until its records are known to accept it.
	struct PromotedMockRoot {
		let instantiable: Instantiable
		let mockRootScope: Scope
		let frozenScopeMap: FrozenScopeMap
		let flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]
		let publicMockContext: PublicMockContext?
		/// Which checks of the root's tree its scopes say can find anything there (`MockRootTreeChecks`).
		let scopeTreeChecks: MockRootTreeChecks
		let mockRootTable: ScopeTable
		let mockRootRecord: ScopeRecord
		/// What the mock root binds of what its tree and its promoted scopes' trees receive.
		let allReceived: Set<Property>
		let receivesPassedNil: MockReceivesPassedNil
		/// What only the calls of other modules' public mocks in the tree pass, which the mock root binds too.
		let surfacedByPublicMockCalls: Set<Property>

		/// The root of the mock root's world.
		var worldRoot: ConstructionScope {
			ConstructionScope(table: mockRootTable, record: mockRootRecord)
		}
	}

	/// A mock root's generator tree and the root of its world, which every build of the generator is made from: the world
	/// holds the declarations of the mock's tree, which its file's imports are folded over (`TypeFactsImports`). It holds
	/// the generator and the world's frozen table, which shares its storage with the other mock roots' tables, for as long
	/// as its owner keeps it: `generateMockCode` folds the imports as soon as the mock root is accepted and keeps only the
	/// generator.
	struct MockRootTree: Sendable {
		/// The mock root's generator, from which its code is lowered.
		let generator: ScopeGenerator
		/// The root of the mock root's world.
		let worldRoot: ConstructionScope
		/// Which checks of the mock root's tree can find anything in it (`MockRootTreeChecks`).
		let treeChecks: MockRootTreeChecks
		/// Where the root's scopes ask its world, or a test compares the tree's checks (`MockRootTreeChecksObservation`):
		/// what the root's world answers of them (`DependencyTreeGenerator.worldAnswers(of:boundProperties:instancesReadThroughWrapperParameters:fold:)`).
		/// `nil` otherwise.
		var worldAnswers: MockRootWorldAnswers?
		/// The `@Sendable` captures of a wrapper that is not `Sendable` folded from the root's world, where the module checks
		/// captures (`DependencyTreeGenerator.sendableCaptures(of:boundProperties:instancesReadThroughWrapperParameters:worldAnswers:worldBuiltWhole:)`).
		let sendableCaptures: [ScopeGenerator.NonSendableWrapperCapture]
	}

	/// What a public mock's root level holds beside the root's children: the payload of every case of its root enums, and the
	/// first level on the route to every place beneath.
	struct PublicMockRootLevel {
		/// The fields `mock()`'s own bindings give the root level, before the root's children, each a binding `mock()` holds
		/// under its bare label before it builds its tree, as a seam's root level holds the seam's parameters: each `@Forwarded`
		/// property, in declaration order; each received dependency the mock cannot build, then each received only if
		/// available, as `T?`, then each closure, tuple, array or optional the mocked type itself instantiates that nothing
		/// builds, each in `mock()`'s order. One field per label. A received instance a type in the tree receives as a
		/// `LazilyInstantiated` is held as the wrapper `mock()` binds around it.
		let parameters: [SeamSignature.Parameter]
		/// What the root binds only under names apart.
		let namesApart: NamesApart
		/// The declarations in the mock's tree that receive each of `parameters`' own forms, in tree order, by the parameter's
		/// property: what a seam's parameter records as its receivers, which a fill's diagnostic names as the twin's does
		/// (`SeamSignature.Hole.Field.seamParameterOrigin`). A parameter no declaration receives in its own form has none.
		let receiversByField: [Property: [SeamSignature.Receiver]]

		/// What a public mock's root binds only under names apart, which no field of its root level holds.
		struct NamesApart {
			/// The labels the root binds only under names apart (`user_User` and `user_Draft`, `id_Badge` and `id_Token`): every
			/// receive of one beneath the root is bound again from the binding of its form, and its type's level carries it.
			var labels = Set<String>()
			/// The wrappers `mock()` builds around the instances it takes and binds under names apart (`session_lazilyInstantiated`
			/// beside the instance `session`), which it hands each receiver of one by that name: no scope binds one again. Where
			/// the instance keeps its label, the root level's field of it is the wrapper, which provides both forms. Where
			/// `mock()` names the instance apart too, no field holds the label, so a fill beneath that reads the wrapper finds
			/// no field of it, and the place is passed up.
			var wrappers = Set<Property>()
		}
	}

	/// The root level of `instantiable`'s public mock, whose `mock()` takes `parameters`, read from its tree's names alone, so
	/// that its world answers it too: `holeSiteProperties`, the root's children that are sites of holes, and
	/// `rootChildProperties`, every property the root's children list, in build order (`ScopeGenerator.children`, or the
	/// world's root edges), and `builtInstantiables`, the declarations the tree builds its types from, in the order the tree
	/// first meets them (`MockTreeNames.propertyNodes`, or `MockTreeNamesFromWorld.builtInstantiables(ofWorld:)`).
	///
	/// A parameter `mock()` names apart has no field: the other holder of its label keeps the field, and a type beneath that
	/// receives the named-apart form binds it again (`mockBindsAgain(receiving:beneath:)`), or, where no binding holds the
	/// bare label, from the binding of its form (`NamesApart.labels`). A fill whose own receive is of a named-apart form that
	/// no type on its path receives is not filled: the place is passed up, as for a label the root's children share, and the
	/// caller's builder can capture the value instead. `fields(of:)` and `receivesBoundAgainOfAnyBuild` say so too.
	static func publicMockRootLevel(
		of instantiable: Instantiable,
		parameters: ScopeGenerator.MockRootParameters,
		holeSiteProperties: Set<Property>,
		rootChildProperties: [Property],
		builtInstantiables: [Instantiable],
		context: PublicMockContext,
	) -> PublicMockRootLevel {
		let parameterNames = ScopeGenerator.mockRootParameterNames(of: parameters)
		let mockedTypeAccess = parameterAccess(instantiable.effectiveTypeAccess)
		let receiverModulesByLabel = ScopeGenerator.receiverModules(ofTypesBuiltFrom: builtInstantiables, context: context)
		// The wrapper `mock()` binds around each instance it takes for a type that receives a `LazilyInstantiated`, by the
		// instance's property, the first `mock()` binds where wrappers of two kinds share an instance.
		var wrapperByInstance = [Property: Property]()
		for wrapper in parameters.lazilyInstantiatedReceivedProperties.map(\.asUnwrappedProperty) where wrapperByInstance[wrapper.asValidatedForDependencyCycles] == nil {
			wrapperByInstance[wrapper.asValidatedForDependencyCycles] = wrapper
		}
		// The field of a binding `mock()` holds under its bare label, which takes `parameter`: as visible as the parameter,
		// capped at the mocked type, as a seam's parameter field is. Where a type in the tree receives the instance the
		// parameter holds as a `LazilyInstantiated`, the field is the wrapper `mock()` binds around it, which a seam's
		// root level holds where its tree receives the wrapper, and generated code reads it from the binding `mock()` names
		// apart (`SeamHoles.valuesArguments`).
		func field(takenBy parameter: Property, receivedAs receivedLabel: String?, isOnlyIfAvailable: Bool) -> SeamSignature.Parameter {
			let access = ScopeGenerator.publicMockParameterAccess(ofType: parameter.typeDescription, receivedAs: receivedLabel, mockedType: instantiable, receiverModulesByLabel: receiverModulesByLabel, context: context)
			let fieldProperty = if let wrapper = wrapperByInstance[parameter.asUnwrappedProperty] {
				// `mock()` wraps an optional instance only where it holds one, so the wrapper is as optional as the parameter.
				parameter.typeDescription == wrapper.asValidatedForDependencyCycles.typeDescription ? wrapper : Property(label: wrapper.label, typeDescription: .optional(wrapper.typeDescription))
			} else {
				parameter
			}
			return SeamSignature.Parameter(
				property: fieldProperty,
				isPassThrough: false,
				access: access.level,
				tierAccess: min(access.level, mockedTypeAccess),
				isOnlyIfAvailable: isOnlyIfAvailable,
				accessCause: access.cause,
			)
		}
		// Each binding `mock()` holds under its bare label, in the root level's order; `mock()`'s parameters have distinct
		// names, so each label is held once.
		var fields = [SeamSignature.Parameter]()
		var labelsBoundApart = Set<String>()
		for dependency in instantiable.dependencies where dependency.source == .forwarded {
			fields.append(field(takenBy: dependency.property, receivedAs: nil, isOnlyIfAvailable: false))
		}
		for (property, name) in zip(parameters.flatReceivedProperties, parameterNames.flatReceivedNames) {
			if name == property.label {
				fields.append(field(takenBy: property, receivedAs: property.label, isOnlyIfAvailable: false))
			} else {
				labelsBoundApart.insert(property.label)
			}
		}
		// A field received only if available is `T?`, which fills no fulfiller's required receive of `T`. Where a call beneath
		// requires `T` that this module cannot build, the twin's seam requires it and fills such a receive, and a calling
		// mock's fill is rejected, a breach `public-mocks.md` states. What a call requires that this module builds when passed
		// `nil` is a child instead, held as the `T` it binds (`mockRootBinding(ofChild:of:)`).
		for override in parameterNames.onlyIfAvailableOverrides {
			if override.name == override.receivedProperty.label {
				fields.append(field(takenBy: Property(label: override.name, typeDescription: override.typeDescription), receivedAs: override.name, isOnlyIfAvailable: true))
			} else {
				labelsBoundApart.insert(override.receivedProperty.label)
			}
		}
		// What the mocked type instantiates that nothing can build and no builder builds – a closure, a tuple, an array or an
		// optional – is a parameter of `mock()`, by value, which the type's tree receives. One a type built inside a `@Sendable`
		// function instantiates is taken as a closure, which binds no value. A hole is a parameter of the tree built without
		// builders only. Only the mocked type's own: one a type in its tree instantiates is a parameter `mock()` binds at its
		// root too, but on no level, so a fill beneath that type that reads it is passed up, a written limit
		// `public-mocks.md` states.
		let mockedTypeInstantiatedProperties = Set(instantiable.dependencies.compactMap { dependency -> Property? in
			if case .instantiated = dependency.source, !holeSiteProperties.contains(dependency.property) {
				dependency.property
			} else {
				nil
			}
		})
		for uncovered in parameters.flatUncoveredParameters where mockedTypeInstantiatedProperties.contains(uncovered.property) && !uncovered.isSendableAutoclosure {
			if uncovered.label == uncovered.property.label {
				fields.append(field(takenBy: uncovered.property, receivedAs: uncovered.property.label, isOnlyIfAvailable: false))
			} else {
				labelsBoundApart.insert(uncovered.property.label)
			}
		}
		let fieldLabels = Set(fields.map(\.property.label))
		// A child holds its label bare unless the root's children share it, or a field holds it.
		let labelsChildrenShare = ScopeGenerator.labelsShared(among: rootChildProperties)
		let labelsChildrenHoldBare = Set(rootChildProperties.map(\.label)).subtracting(labelsChildrenShare)
		// The declarations in the tree that receive each field's own form, in tree order, as a seam's parameter records them. A
		// form the mocked type's own received or forwarded property provides is received by the mocked type alone, as the
		// twin's seam takes that property as its own parameter, whose receiver is the seam: the types beneath it receive the
		// form from the mocked type.
		let accessByField = Dictionary(fields.map { ($0.property, $0.access) }, uniquingKeysWith: { first, _ in first })
		var formsMockedTypeProvides = Set<Property>()
		for dependency in instantiable.dependencies where dependency.source.isReceived || dependency.source == .forwarded {
			formsMockedTypeProvides.formUnion(Self.formsProvided(by: dependency.property))
		}
		var receiversByField = [Property: [SeamSignature.Receiver]]()
		for (index, receiver) in ScopeGenerator.treeReceivers(ofTypesBuiltFrom: builtInstantiables, mockedType: instantiable).enumerated() {
			// An alias received only if available spells its fulfilling property non-optional, as its receiver records it, and
			// receives the field's optional form.
			let (receivedProperty, receivedForm, aliasProperty): (Property?, Property?, Property?) = switch receiver.dependency.source {
			case .received:
				(receiver.dependency.property, receiver.dependency.property, nil)
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				(fulfillingProperty, onlyIfAvailable ? fulfillingProperty.asOptionalProperty : fulfillingProperty, receiver.dependency.property)
			case .instantiated, .forwarded:
				(nil, nil, nil)
			}
			// The mocked type's own dependencies come first.
			let isMockedTypesOwn = index < instantiable.dependencies.count
			guard let receivedProperty, let receivedForm, let access = accessByField[receivedForm], isMockedTypesOwn || !formsMockedTypeProvides.contains(receivedForm) else { continue }
			receiversByField[receivedForm, default: []].append(SeamSignature.Receiver(property: receivedProperty, declaringType: receiver.declaringType, declarationLocation: receiver.dependency.declarationLocation, access: access, aliasProperty: aliasProperty))
		}
		return PublicMockRootLevel(
			parameters: fields,
			namesApart: PublicMockRootLevel.NamesApart(
				labels: labelsBoundApart.union(labelsChildrenShare).subtracting(fieldLabels).subtracting(labelsChildrenHoldBare),
				wrappers: Set(parameters.lazilyInstantiatedReceivedProperties),
			),
			receiversByField: receiversByField,
		)
	}

	/// The names `instantiables` and `plainTypeDeclarations` declare types by at file scope. A type of such a name hides the
	/// standard library's type or the module of that name, so comparing an erased instantiator's first generic argument with
	/// a built type's forwarded properties does not see through it. An extension declares no type of the name it extends.
	static func namesOfTypesDeclaredAtFileScope(instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration]) -> DeclaredTypeNames {
		var moduleNamesByTypeName = [String: Set<String?>]()
		for instantiable in instantiables where !instantiable.declarationType.isExtension {
			if case let .simple(name, _) = instantiable.concreteInstantiable {
				moduleNamesByTypeName[name, default: []].insert(instantiable.moduleName)
			}
		}
		for declaration in plainTypeDeclarations where declaration.extendedType == nil {
			if case let .simple(name, _) = declaration.typeDescription {
				moduleNamesByTypeName[name, default: []].insert(declaration.moduleName)
			}
		}
		return DeclaredTypeNames(moduleNamesByTypeName: moduleNamesByTypeName)
	}

	/// The concrete type a mock builds `property` from when no `@Instantiable` fulfills its type, or `nil` when
	/// `erasedToConcreteTypeMap` names none. A lazily instantiated property is built from the type its instance
	/// is erased from, whichever form declares the erasure and whether or not the property is optional.
	/// The scope of `typeDescriptionToScopeMap` that builds `receivedProperty` promoted to a mock root, when the mock can
	/// build one, and whether the property's type is erased from the scope's concrete type. A received dependency the mock
	/// cannot build stays received: the root's `mock()` takes it as a parameter.
	static func scopeToPromote(
		for receivedProperty: Property,
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
		erasedToConcreteTypeMap: [TypeDescription: TypeDescription],
	) -> (scope: Scope, erasedToConcreteExistential: Bool)? {
		let dependencyType = receivedProperty.typeDescription.asInstantiatedType
		let scopeOfReceivedProperty: (scope: Scope, erasedToConcreteExistential: Bool)? = if let receivedScope = typeDescriptionToScopeMap[dependencyType] {
			(receivedScope, false)
		} else if let concreteType = concreteTypeErased(to: receivedProperty, in: erasedToConcreteTypeMap),
		          let receivedScope = typeDescriptionToScopeMap[concreteType]
		{
			(receivedScope, true)
		} else {
			nil
		}
		guard let scopeOfReceivedProperty, mockCanBuild(receivedProperty, from: scopeOfReceivedProperty.scope) else {
			return nil
		}
		return scopeOfReceivedProperty
	}

	static func concreteTypeErased(to property: Property, in erasedToConcreteTypeMap: [TypeDescription: TypeDescription]) -> TypeDescription? {
		erasedToConcreteTypeMap[property.typeDescription]
			?? property.asLazilyInstantiatedInstanceProperty.flatMap { erasedToConcreteTypeMap[$0.typeDescription] }
	}

	/// Whether a mock can build the received `property` from `scope` when it promotes the property to a
	/// child of the mock root. A type with `@Forwarded` properties can be built only by an `Instantiator`
	/// that is handed the forwarded values, so a mock cannot build a constant of that type, or lazily
	/// instantiate one: as in production, where such a property is never `@Instantiated`, it must be received.
	/// Nor can it build an erased instantiator whose first generic argument is not the type's `@Forwarded`
	/// properties, or is a tuple of them whose elements are not each one bare name (`Property.mockBuildsFirstGeneric(of:)`).
	/// Such a received property stays a `mock()` parameter; an `@Instantiated` declaration of a mismatched type is reported
	/// where a tree builds that declaration, and the tuple is built where a tree declares it.
	static func mockCanBuild(_ property: Property, from scope: Scope) -> Bool {
		mockCanBuild(property, from: scope.instantiable)
	}

	/// Whether a mock can build the received `property` from a scope of `instantiable`: see `mockCanBuild(_:from:)`.
	static func mockCanBuild(_ property: Property, from instantiable: Instantiable) -> Bool {
		guard property.mockBuildsFirstGeneric(of: instantiable) else { return false }
		return !(property.propertyType.isConstant || property.propertyType.isLazilyInstantiated)
			|| !instantiable.dependencies.contains(where: \.isForwarded)
	}

	/// A scope that `forwardedPropertyHiddenInPromotedTree` has yet to walk.
	private struct ScopeToWalkForHiddenForwardedProperty {
		let scope: Scope
		/// The receive of the forwarded label in another form that hides the forwarded property in `scope`, with the
		/// types from the one that declares it to `scope`, or `nil` when none does.
		let hidingReceive: (dependency: Dependency, chain: [TypeDescription])?
	}

	/// The first receive, walking the trees of a mock root's promoted children depth first in declaration order, of a
	/// property in `forwardedDependencies` beneath a type that receives its label in another form. The mock binds that
	/// form under a name of its own and passes it to the type under the label, inside the function that builds the type
	/// and the types it builds, where the label then names that form rather than the forwarded parameter. `nil` when
	/// there is none. Production rejects the same pair of receives under any root, since the closer of the two
	/// declarations they need hides the other.
	/// - Parameters:
	///   - forwardedDependencies: The mocked type's `@Forwarded` dependencies to look for.
	///   - instantiable: The mocked type.
	///   - promotedChildren: The mock root's promoted children, in the order the mock declares them.
	///   - isReceivedUnderItsLabel: Whether the mock passes a receive of a property under its label, rather than by name.
	static func forwardedPropertyHiddenInPromotedTree(
		forwardedDependencies: [Dependency],
		of instantiable: Instantiable,
		promotedChildren: ArraySlice<Scope.PropertyToGenerate>,
		isReceivedUnderItsLabel: (Property) -> Bool,
	) -> DependencyTreeGeneratorError.ForwardedPropertyHiddenInPromotedTree? {
		let forwardedProperties = instantiable.forwardedReceivableProperties
		/// The property a dependency receives from the scopes above it: the fulfilling property of an alias, the declared
		/// property of a receive, and `nil` for a property the type declares.
		func receivedProperty(of dependency: Dependency) -> Property? {
			switch dependency.source {
			case .received:
				dependency.property
			case let .aliased(fulfillingProperty, _, _):
				fulfillingProperty
			case .instantiated, .forwarded:
				nil
			}
		}
		for forwardedDependency in forwardedDependencies {
			let label = forwardedDependency.property.label
			/// Whether a receive of `property` is passed the forwarded property: its label's, of its type or of the
			/// optional form of its type, or the instance of a forwarded lazily instantiated property.
			func isForwardedProperty(_ property: Property) -> Bool {
				property.label == label && (forwardedProperties.contains(property) || forwardedProperties.contains(property.asUnwrappedProperty))
			}
			// Each scope is walked once beneath a hiding receive and once beneath none, which also ends a walk around a
			// cycle of `Instantiator`s.
			var walkedScopes = Set<ScopeVisit>()
			var promotedScopesToWalk = [ScopeToWalkForHiddenForwardedProperty]()
			for case let .instantiated(_, promotedScope, _) in promotedChildren
				where walkedScopes.insert(ScopeVisit(scope: ObjectIdentifier(promotedScope), isBeneathHidingReceive: false)).inserted
			{
				promotedScopesToWalk.append(ScopeToWalkForHiddenForwardedProperty(scope: promotedScope, hidingReceive: nil))
			}
			// The scope walked next is the last one on the stack, so the first goes last.
			var scopesToWalk = Array(promotedScopesToWalk.reversed())
			while let scopeToWalk = scopesToWalk.popLast() {
				let scope = scopeToWalk.scope
				if let hidingReceive = scopeToWalk.hidingReceive,
				   let hiddenReceive = scope.instantiable.dependencies.lazy
				   	.compactMap({ dependency in receivedProperty(of: dependency).map { (dependency: dependency, property: $0) } })
				   	.first(where: { isForwardedProperty($0.property) })
				{
					return .init(
						property: hiddenReceive.property,
						declarationLocation: hiddenReceive.dependency.declarationLocation,
						mockedType: instantiable.concreteInstantiable,
						forwardedProperty: forwardedDependency.property,
						hidingProperty: hidingReceive.dependency.property,
						hidingDeclarationLocation: hidingReceive.dependency.declarationLocation,
						chain: hidingReceive.chain,
					)
				} else {
					// The closest receive of the label in another form is what the types this scope builds read under it.
					let hidingReceive = scope.instantiable.dependencies
						.first { dependency in
							dependency.source.isReceived
								&& dependency.property.label == label
								&& !isForwardedProperty(dependency.property)
								&& isReceivedUnderItsLabel(dependency.property)
						}
						.map { (dependency: $0, chain: [scope.instantiable.concreteInstantiable]) }
						?? scopeToWalk.hidingReceive
					// A type that declares the label itself is what the types it builds receive under it, as in production.
					let declaresLabel = scope.instantiable.dependencies.contains { !$0.source.isReceived && $0.property.label == label }
					let firstChildIndex = scopesToWalk.endIndex
					for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate
						where !declaresLabel
						&& walkedScopes.insert(ScopeVisit(scope: ObjectIdentifier(childScope), isBeneathHidingReceive: hidingReceive != nil)).inserted
					{
						scopesToWalk.append(ScopeToWalkForHiddenForwardedProperty(
							scope: childScope,
							hidingReceive: hidingReceive.map { ($0.dependency, $0.chain + [childScope.instantiable.concreteInstantiable]) },
						))
					}
					// The scope walked next is the last one on the stack, so the first child goes last.
					scopesToWalk.reverseElements(from: firstChildIndex)
				}
			}
		}
		return nil
	}

	/// A visit of a scope by `forwardedPropertyHiddenInPromotedTree`.
	private struct ScopeVisit: Hashable {
		let scope: ObjectIdentifier
		let isBeneathHidingReceive: Bool
	}

	/// A receive of a label, in a mock's tree, from above the type that declares it.
	struct HidingReceive {
		let dependency: Dependency
		/// The property received: the fulfilling property for an aliased dependency, the declared property otherwise.
		let property: Property
		/// Whether `dependency` requires `property`: it is not `onlyIfAvailable`.
		let isRequired: Bool
		/// The type that declares `dependency`.
		let hidingType: TypeDescription

		/// What `dependency` reads, which decides what it hides.
		var propertiesRead: Set<Property> {
			DependencyTreeGenerator.propertiesRead(byReceiveOf: dependency)
		}
	}

	/// A scope that `receivesPassedNilInMockTree` has yet to walk.
	private struct ScopeToWalkForHiddenReceivedProperty {
		let scope: Scope
		/// The tree of the mock that holds `scope`.
		let tree: DependencyTreeGeneratorError.ReceivedPropertyHiddenInMockTree.Tree
		/// The types from the type at the top of `tree` to the type of `scope`.
		let chain: [TypeDescription]
		/// The receives of each label walked by the closest type above `scope` that receives it, when no type between
		/// declares it, in declaration order.
		let hidingReceivesByLabel: [String: [HidingReceive]]
		/// The required receives of each label walked by every type above `scope`, back to the closest type that declares
		/// it, in the order they are walked: each pins the one declaration every receive of the label there reads.
		let requiredReceivesAboveByLabel: [String: [HidingReceive]]
		/// The labels walked that a type above `scope` declares, whose receives beneath resolve to that declaration.
		let declaredLabels: Set<String>
	}

	/// A visit of a scope by `receivesPassedNilInMockTree`: what the walk carries into it decides what it finds.
	private struct HiddenReceivedPropertyScopeVisit: Hashable {
		let scope: ObjectIdentifier
		let hidingPropertiesReadByLabel: [String: [Set<Property>]]
		let requiredPropertiesReadAboveByLabel: [String: [Set<Property>]]
		let declaredLabels: Set<String>
	}

	/// The labels the type of `scope` declares, which the types it builds receive under them and which its own aliases
	/// of them rename, and the receives of its dependencies from above it, as `receivesPassedNilInMockTree` walks them.
	/// A builder passed up to the mock's own parameter is read there, which the mock names apart from every label.
	private static func declaredLabelsAndReceivesFromAbove(of scope: Scope) -> (declaredLabels: Set<String>, receives: [HidingReceive]) {
		declaredLabelsAndReceivesFromAbove(of: scope.instantiable, publicMockCall: scope.publicMockCall)
	}

	/// See `declaredLabelsAndReceivesFromAbove(of:)`: of the type `instantiable` declares, built by `publicMockCall`.
	static func declaredLabelsAndReceivesFromAbove(of instantiable: Instantiable, publicMockCall: PublicMockCall?) -> (declaredLabels: Set<String>, receives: [HidingReceive]) {
		let scopeType = instantiable.concreteInstantiable
		let declaredLabels = Set(instantiable.dependencies.lazy.filter { !$0.source.isReceived }.map(\.property.label))
		let receives = instantiable.dependencies.compactMap { dependency -> HidingReceive? in
			guard !(publicMockCall?.passesUpBuilder(receivedAs: dependency.property) ?? false) else { return nil }
			return Self.propertyReceivedFromAbove(byReceiveOf: dependency, onTypeDeclaring: declaredLabels).map {
				HidingReceive(dependency: dependency, property: $0.property, isRequired: $0.isRequired, hidingType: scopeType)
			}
		}
		return (declaredLabels, receives)
	}

	/// The properties each required receive of `label` beneath `scope` reads, in the trees of the types `scope` builds,
	/// back to a type that declares the label: every receive there resolves to the declaration `scope`'s receives of
	/// the label resolve to.
	private static func propertiesReadByRequiredReceives(of label: String, beneath scope: Scope) -> [Set<Property>] {
		var propertiesRead = [Set<Property>]()
		var visitedScopes: Set<ObjectIdentifier> = [ObjectIdentifier(scope)]
		var scopesToVisit = [scope]
		while let scopeToVisit = scopesToVisit.popLast() {
			for case let .instantiated(_, childScope, _) in scopeToVisit.propertiesToGenerate
				where visitedScopes.insert(ObjectIdentifier(childScope)).inserted
			{
				let (declaredLabels, receives) = declaredLabelsAndReceivesFromAbove(of: childScope)
				for receive in receives where receive.isRequired && receive.property.label == label {
					propertiesRead.append(receive.propertiesRead)
				}
				if !declaredLabels.contains(label) {
					scopesToVisit.append(childScope)
				}
			}
		}
		return propertiesRead
	}

	/// The receives only if available that a mock passes `nil`, as production does wherever its trees are built. In
	/// production every receive of a label in the mocked type's own tree, or in a promoted dependency's tree, back to a
	/// type in it that declares the label, resolves to the one declaration of the label above that tree – above the mocked
	/// type for its own tree, and above a promoted dependency's tree, which is built above the mocked type. A required
	/// receive of one of `labels` there, above a receive only if available, on its type, or beneath it, pins that
	/// declaration to its form, so the receive only if available, which reads no form one declaration provides together
	/// with it, is passed `nil` wherever the tree is built. The mock root binds the other form for the receivers that read
	/// it, so the mock passes the receive `nil` itself, and offers it nothing where no other receive reads that form.
	///
	/// A required receive on the receiving type, or beneath it, pins the receive wherever the type is built, so the walk
	/// lists those by the concrete type that declares each (`MockReceivesPassedNil.pinnedWhereverBuilt`). One above it
	/// pins it only in the places beneath that required receive, so the walk lists only its label
	/// (`MockReceivesPassedNil.labelsPinnedFromAbove`), and the mock judges each place of a receive of the label against
	/// the required receives above that place (`NearestDeclarations.recordRequiredReceives(of:)`): a type the trees build
	/// twice, pinned in one place and not in the other, is passed `nil` in the one and keeps what the mock binds in the
	/// other, as in production.
	///
	/// Two required receives of a label that no one declaration provides together pin it to two forms, so production can
	/// build neither one beneath or beside the other: the walk throws for the first such receive, walking the mocked
	/// type's own tree and then the trees of a mock root's promoted children, each depth first in declaration order. The
	/// mock binds the forms of the label apart and would pass one of the two under the label where the other would read
	/// it, or bind it in a scope where the other is read. A type that declares the label is what the types it builds
	/// receive under it, as in production, and the validation of each tree reports what that declaration hides.
	/// - Parameters:
	///   - labels: The labels the mock binds in several forms, the only ones that can hold such a pair.
	///   - instantiable: The mocked type.
	///   - scope: The scope of the mocked type, without the promoted children.
	///   - promotedChildren: The mock root's promoted children, in the order the mock declares them.
	private static func receivesPassedNilInMockTree(
		labels: Set<String>,
		of instantiable: Instantiable,
		scope mockedTypeScope: Scope,
		promotedChildren: ArraySlice<Scope.PropertyToGenerate>,
	) throws -> MockReceivesPassedNil {
		var walkedScopes = Set<HiddenReceivedPropertyScopeVisit>()
		var scopesToWalk = [ScopeToWalkForHiddenReceivedProperty]()
		// The mocked type's own tree is walked first: it is what the mock builds above its promoted children's trees.
		walkedScopes.insert(HiddenReceivedPropertyScopeVisit(scope: ObjectIdentifier(mockedTypeScope), hidingPropertiesReadByLabel: [:], requiredPropertiesReadAboveByLabel: [:], declaredLabels: []))
		scopesToWalk.append(ScopeToWalkForHiddenReceivedProperty(
			scope: mockedTypeScope,
			tree: .mockedType,
			chain: [mockedTypeScope.instantiable.concreteInstantiable],
			hidingReceivesByLabel: [:],
			requiredReceivesAboveByLabel: [:],
			declaredLabels: [],
		))
		for case let .instantiated(_, promotedScope, _) in promotedChildren
			where walkedScopes.insert(HiddenReceivedPropertyScopeVisit(scope: ObjectIdentifier(promotedScope), hidingPropertiesReadByLabel: [:], requiredPropertiesReadAboveByLabel: [:], declaredLabels: [])).inserted
		{
			let promotedType = promotedScope.instantiable.concreteInstantiable
			scopesToWalk.append(ScopeToWalkForHiddenReceivedProperty(
				scope: promotedScope,
				tree: .promotedDependency(promotedType),
				chain: [promotedType],
				hidingReceivesByLabel: [:],
				requiredReceivesAboveByLabel: [:],
				declaredLabels: [],
			))
		}
		var receivesPassedNil = MockReceivesPassedNil()
		// The scope walked next is the last one on the stack, so the first goes last.
		scopesToWalk.reverse()
		while let scopeToWalk = scopesToWalk.popLast() {
			let scope = scopeToWalk.scope
			let (labelsDeclaredByScope, receives) = Self.declaredLabelsAndReceivesFromAbove(of: scope)
			var receivesByLabel = [String: [HidingReceive]]()
			for receive in receives
				where labels.contains(receive.property.label) && !scopeToWalk.declaredLabels.contains(receive.property.label)
			{
				// Every receive of the label above, back to the closest type that declares it, and every earlier receive
				// of it on this type, resolve to the declaration this receive resolves to. Two required receives pin that
				// declaration to the forms both read, which no one declaration may provide. The closest type above that
				// receives the label and this type's earlier receives are compared first, then every required receive above.
				let receivesAbove = scopeToWalk.hidingReceivesByLabel[receive.property.label, default: []]
				let earlierReceives = receivesAbove + receivesByLabel[receive.property.label, default: []]
				let propertiesRead = receive.propertiesRead
				func isHiddenBy(_ earlierReceive: HidingReceive) -> Bool {
					earlierReceive.isRequired && !Self.oneDeclarationFulfills(propertiesRead, and: earlierReceive.propertiesRead)
				}
				let hidingReceive: (receive: HidingReceive, isOnItsOwnType: Bool)? = if !receive.isRequired {
					nil
				} else if let hidingReceiveIndex = earlierReceives.firstIndex(where: isHiddenBy) {
					(earlierReceives[hidingReceiveIndex], hidingReceiveIndex >= receivesAbove.count)
				} else {
					scopeToWalk.requiredReceivesAboveByLabel[receive.property.label]?.first(where: isHiddenBy).map { ($0, false) }
				}
				if let hidingReceive {
					throw DependencyTreeGeneratorError.receivedPropertyHiddenInMockTree(.init(
						property: receive.property,
						declarationLocation: receive.dependency.declarationLocation,
						mockedType: instantiable.concreteInstantiable,
						tree: scopeToWalk.tree,
						hidingProperty: hidingReceive.receive.property,
						hidingDeclarationLocation: hidingReceive.receive.dependency.declarationLocation,
						hidingType: hidingReceive.receive.hidingType,
						isHiddenOnItsOwnType: hidingReceive.isOnItsOwnType,
						chain: scopeToWalk.chain,
					))
				} else {
					receivesByLabel[receive.property.label, default: []].append(receive)
				}
			}
			// A receive only if available beneath, beside or above a required receive of its label in a form no one
			// declaration provides together with it is always passed `nil` in production. Two receives only if available
			// pin nothing: production fulfills each where it is built beneath a declaration of its type, and the mock
			// offers each its own override, as it does for siblings.
			let scopeType = scope.instantiable.concreteInstantiable
			for (label, receivesOfLabel) in receivesByLabel {
				var requiredPropertiesReadBeneath: [Set<Property>]?
				for receive in receivesOfLabel where !receive.isRequired {
					let propertiesRead = receive.propertiesRead
					func pins(_ requiredReceivePropertiesRead: Set<Property>) -> Bool {
						!Self.oneDeclarationFulfills(propertiesRead, and: requiredReceivePropertiesRead)
					}
					let isPinnedWhereverBuilt: Bool
					if receivesOfLabel.contains(where: { $0.isRequired && pins($0.propertiesRead) }) {
						isPinnedWhereverBuilt = true
					} else {
						let propertiesReadBeneath = requiredPropertiesReadBeneath ?? Self.propertiesReadByRequiredReceives(of: label, beneath: scope)
						requiredPropertiesReadBeneath = propertiesReadBeneath
						isPinnedWhereverBuilt = propertiesReadBeneath.contains(where: pins)
					}
					if isPinnedWhereverBuilt {
						receivesPassedNil.pinnedWhereverBuilt[label, default: [:]][scopeType, default: []].insert(receive.property)
					} else if scopeToWalk.requiredReceivesAboveByLabel[label, default: []].contains(where: { pins($0.propertiesRead) }) {
						receivesPassedNil.labelsPinnedFromAbove.insert(label)
					}
				}
			}
			var hidingReceivesByLabel = scopeToWalk.hidingReceivesByLabel.merging(receivesByLabel) { _, receivesOfScope in receivesOfScope }
			// Each form is kept once, the receive highest above first, so the walk of a tree a cycle builds again meets each
			// scope with what it carried there before and ends.
			var requiredReceivesAboveByLabel = scopeToWalk.requiredReceivesAboveByLabel
			for (label, receivesOfLabel) in receivesByLabel {
				for receive in receivesOfLabel where receive.isRequired {
					let propertiesRead = receive.propertiesRead
					if !requiredReceivesAboveByLabel[label, default: []].contains(where: { $0.propertiesRead == propertiesRead }) {
						requiredReceivesAboveByLabel[label, default: []].append(receive)
					}
				}
			}
			var declaredLabels = scopeToWalk.declaredLabels
			for label in labelsDeclaredByScope where labels.contains(label) {
				// A type that declares the label is what the types it builds receive under it, as in production.
				declaredLabels.insert(label)
				hidingReceivesByLabel[label] = nil
				requiredReceivesAboveByLabel[label] = nil
			}
			let hidingPropertiesReadByLabel = hidingReceivesByLabel.mapValues { $0.map(\.propertiesRead) }
			let requiredPropertiesReadAboveByLabel = requiredReceivesAboveByLabel.mapValues { $0.map(\.propertiesRead) }
			let firstChildIndex = scopesToWalk.endIndex
			for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate
				where walkedScopes.insert(HiddenReceivedPropertyScopeVisit(scope: ObjectIdentifier(childScope), hidingPropertiesReadByLabel: hidingPropertiesReadByLabel, requiredPropertiesReadAboveByLabel: requiredPropertiesReadAboveByLabel, declaredLabels: declaredLabels)).inserted
			{
				scopesToWalk.append(ScopeToWalkForHiddenReceivedProperty(
					scope: childScope,
					tree: scopeToWalk.tree,
					chain: scopeToWalk.chain + [childScope.instantiable.concreteInstantiable],
					hidingReceivesByLabel: hidingReceivesByLabel,
					requiredReceivesAboveByLabel: requiredReceivesAboveByLabel,
					declaredLabels: declaredLabels,
				))
			}
			// The scope walked next is the last one on the stack, so the first child goes last.
			scopesToWalk.reverseElements(from: firstChildIndex)
		}
		if !receivesPassedNil.labelsPinnedFromAbove.isEmpty {
			// The mocked type's own receives are above its own children, not above the children it promotes, whose trees
			// production builds above it.
			for case let .instantiated(promotedProperty, _, _) in promotedChildren {
				receivesPassedNil.promotedProperties.insert(promotedProperty)
			}
		}
		return receivesPassedNil
	}

	/// The properties each required receive of `instantiable`, built as `publicMockCall` where it is one, reads from above
	/// it, by label, as
	/// `receivesPassedNilInMockTree` walks them: each pins the declaration of its label that every receive of it beneath
	/// the type reads, back to a type that declares the label.
	static func propertiesReadByRequiredReceivesFromAbove(of instantiable: Instantiable, publicMockCall: PublicMockCall?) -> [(label: String, propertiesRead: Set<Property>)] {
		declaredLabelsAndReceivesFromAbove(of: instantiable, publicMockCall: publicMockCall).receives.compactMap { receive in
			receive.isRequired ? (receive.property.label, receive.propertiesRead) : nil
		}
	}

	/// The receives only if available of the type of `scope` that read from above it, as `receivesPassedNilInMockTree`
	/// walks them: each with the property it receives (an alias's fulfilling property) and its dependency.
	static func onlyIfAvailableReceivesFromAbove(of scope: ConstructionScope) -> [(property: Property, dependency: Dependency)] {
		declaredLabelsAndReceivesFromAbove(of: scope.instantiable, publicMockCall: scope.publicMockCall).receives.compactMap { receive in
			receive.isRequired ? nil : (receive.property, receive.dependency)
		}
	}

	/// What a mock root's pins read of the type of `scope` (`TypeFactsMockRootPins`), from one walk of its dependencies:
	/// `propertiesReadByRequiredReceivesFromAbove(of:publicMockCall:)`, `onlyIfAvailableReceivesFromAbove(of:)` and
	/// `labelsDeclared(by:)`, in that order.
	static func mockRootPinReads(of scope: ConstructionScope) -> (required: [(label: String, propertiesRead: Set<Property>)], onlyIfAvailable: [(property: Property, dependency: Dependency)], declaredLabels: Set<String>) {
		let (declaredLabels, receives) = declaredLabelsAndReceivesFromAbove(of: scope.instantiable, publicMockCall: scope.publicMockCall)
		var required = [(label: String, propertiesRead: Set<Property>)]()
		var onlyIfAvailable = [(property: Property, dependency: Dependency)]()
		for receive in receives {
			if receive.isRequired {
				required.append((receive.property.label, receive.propertiesRead))
			} else {
				onlyIfAvailable.append((receive.property, receive.dependency))
			}
		}
		return (required, onlyIfAvailable, declaredLabels)
	}

	/// The labels the type of `scope` declares, as `receivesPassedNilInMockTree` walks them: the types it builds receive
	/// those from it, so no receive of one beneath it reads the declaration above it.
	static func labelsDeclared(by scope: ConstructionScope) -> Set<String> {
		declaredLabelsAndReceivesFromAbove(of: scope.instantiable, publicMockCall: scope.publicMockCall).declaredLabels
	}

	/// Whether a required receive that reads `requiredReceivePropertiesRead` pins the declaration a receive only if
	/// available of `dependency` reads to a form it cannot read, so that production passes it `nil`, as
	/// `receivesPassedNilInMockTree` judges it.
	static func requiredReceive(reading requiredReceivePropertiesRead: Set<Property>, pinsReceiveOf dependency: Dependency) -> Bool {
		!oneDeclarationFulfills(propertiesRead(byReceiveOf: dependency), and: requiredReceivePropertiesRead)
	}

	/// The property a receive of `dependency` reads from above the type that declares it, which declares
	/// `labelsDeclaredByType`: the received property, or an alias's fulfilling property, with whether the receive
	/// requires it. `nil` for a dependency the type creates, and for an alias of a label the type declares, which renames
	/// that property, unless the alias keeps the label it renames.
	private static func propertyReceivedFromAbove(
		byReceiveOf dependency: Dependency,
		onTypeDeclaring labelsDeclaredByType: Set<String>,
	) -> (property: Property, isRequired: Bool)? {
		switch dependency.source {
		case let .received(onlyIfAvailable):
			(dependency.property, !onlyIfAvailable)
		case let .aliased(fulfillingProperty, _, onlyIfAvailable):
			fulfillingProperty.label == dependency.property.label || !labelsDeclaredByType.contains(fulfillingProperty.label)
				? (fulfillingProperty, !onlyIfAvailable)
				: nil
		case .instantiated, .forwarded:
			nil
		}
	}

	/// The properties a receive of `dependency` reads, as the validation of hidden received properties judges them: a
	/// receive of an optional property reads its non-optional form too, and an `onlyIfAvailable` alias reads the
	/// optional form of its fulfilling property.
	static func propertiesRead(byReceiveOf dependency: Dependency) -> Set<Property> {
		switch dependency.source {
		case let .aliased(fulfillingProperty, _, onlyIfAvailable):
			onlyIfAvailable
				? Set(fulfillingProperty.formsReadByOnlyIfAvailableReceive)
				: [fulfillingProperty, fulfillingProperty.asUnwrappedProperty]
		case .received, .instantiated, .forwarded:
			[dependency.property, dependency.property.asUnwrappedProperty]
		}
	}

	/// Whether one declaration can fulfill two receives that read `properties` and `otherProperties`: a declaration
	/// fulfills a receive that reads it, or, when it is lazily instantiated, the instance it provides. A declaration that
	/// fulfills both is therefore among the properties one of them reads.
	static func oneDeclarationFulfills(_ properties: Set<Property>, and otherProperties: Set<Property>) -> Bool {
		func fulfills(_ declaredProperty: Property, _ propertiesRead: Set<Property>) -> Bool {
			propertiesRead.contains(declaredProperty)
				|| declaredProperty.asLazilyInstantiatedInstanceProperty.map(propertiesRead.contains) ?? false
		}
		return properties.union(otherProperties).contains { fulfills($0, properties) && fulfills($0, otherProperties) }
	}

	/// A record that `validateMockRootRecordsForCycles(of:rows:)` has yet to walk.
	private struct RecordToWalkForCycles {
		/// The record, or `nil` for the mock root, which the plan describes.
		let record: ScopeRecord?
		/// The properties of the records `record` is built inside, innermost first, as cycle validation sees them.
		let propertyStack: [Property]
		/// The records built for the entries of `propertyStack`, beside it: `record` first, then the records it is built
		/// inside, up to the mock root's child.
		let recordStack: [ScopeRecord]
		/// The lazily instantiated properties on `propertyStack`, keyed by the constant each is validated as.
		let lazilyInstantiatedDeclarations: [Property: Property]
		/// The first error the walk of `record`'s subtree finds, decided once per map (`MockRootCycleSubtrees.replay`), which
		/// the walk reports where it would walk the subtree, or `nil` where it walks it.
		var replayedError: DependencyTreeGeneratorError?

		/// `ScopeToWalkForCycles.nearestDeclaration(of:mockRootScope:)` of a record, where `mockRootDeclarations` gives the
		/// properties of a label the mock root declares.
		func nearestDeclaration(of label: String, mockRootDeclarations: (String) -> [Property]) -> (properties: [Property], depth: Int)? {
			for index in recordStack.indices.dropFirst() {
				let record = recordStack[index]
				let properties = DependencyTreeGenerator.declarations(of: label, by: record.instantiable, generating: record.propertiesToGenerate.map(\.property))
				guard properties.isEmpty else { return (properties, recordStack.count - index) }
			}
			let properties = mockRootDeclarations(label)
			return properties.isEmpty ? nil : (properties, 0)
		}
	}

	/// The properties of `label` that a scope of `instantiable` that generates `generatedProperties` declares for the
	/// scopes it builds, as cycle validation sees them, in the order it declares them: those its type creates, then those
	/// it generates besides.
	static func declarations(of label: String, by instantiable: Instantiable, generating generatedProperties: [Property]) -> [Property] {
		let createdProperties = Scope.createdProperties(of: instantiable)
		var properties = [Property]()
		for dependency in instantiable.dependencies where dependency.property.label == label && createdProperties.contains(dependency.property) {
			properties.append(dependency.property.asValidatedForDependencyCycles)
		}
		for property in generatedProperties where property.label == label && !createdProperties.contains(property) {
			properties.append(property.asValidatedForDependencyCycles)
		}
		return properties
	}

	/// A scope that `validateMockRootScopeForCycles` has yet to walk.
	private struct ScopeToWalkForCycles {
		let scope: Scope
		/// The properties of the scopes `scope` is built inside, innermost first, as cycle validation sees them.
		let propertyStack: [Property]
		/// The scopes built for the entries of `propertyStack`, beside it: `scope` first, then the scopes it is built
		/// inside, up to the mock root's child.
		let scopeStack: [Scope]
		/// The lazily instantiated properties on `propertyStack`, keyed by the constant each is validated as.
		let lazilyInstantiatedDeclarations: [Property: Property]

		/// The properties the nearest declaration of `label` above `scope` declares, as cycle validation sees them, with how
		/// many scopes the declaring scope is built inside, or `nil` when no scope above declares the label. Each scope
		/// above declares, for the scopes it builds, the properties it creates and, at the mock root, which is built inside
		/// no scope, the dependencies it promotes, several forms of one label among them. Asked only of a dependency that
		/// might close a cycle, so nothing is gathered for any other.
		func nearestDeclaration(of label: String, mockRootScope: Scope) -> (properties: [Property], depth: Int)? {
			for index in scopeStack.indices.dropFirst() {
				let properties = Self.declarations(of: label, by: scopeStack[index])
				guard properties.isEmpty else { return (properties, scopeStack.count - index) }
			}
			let properties = Self.declarations(of: label, by: mockRootScope)
			return properties.isEmpty ? nil : (properties, 0)
		}

		/// The properties of `label` that `scope` declares for the scopes it builds, as cycle validation sees them, in the
		/// order it declares them.
		private static func declarations(of label: String, by scope: Scope) -> [Property] {
			DependencyTreeGenerator.declarations(of: label, by: scope.instantiable, generating: scope.propertiesToGenerate.map(\.property))
		}
	}

	/// The children a mock root promotes, in the order its tree first receives them: the order in which a walk first
	/// meets a receive of each. The walk visits the mock root's own dependencies in declaration order, then the tree of
	/// each child it instantiates, depth first, each type's dependencies before its children's trees, all in
	/// declaration order. It then walks, in the order it first met them, the trees of the dependencies the mock builds
	/// for what its receivers require, which are where the mock tree receives the rest, and, once those are walked, the
	/// trees of the fills the calls of other modules' public mocks it met pass, in the order it met the calls: a call
	/// inside a fill can be the only receiver of a dependency its called mock builds when passed `nil`, which the mock
	/// promotes (`builtWhenNilByPublicMockCalls`). A receive of a promoted child is one of its property, of the property's
	/// optional form, or of the instance of a lazily instantiated property.
	///
	/// The order depends only on where properties are declared and how they are nested, never on their labels or type
	/// names: when two promoted children receive each other only if available, the one received first is built second,
	/// as the property declared first is in production.
	/// - Parameters:
	///   - promotedChildren: The children the mock root promotes. The walk meets a receive of each, since each is a
	///     dependency that the mock root's tree, the tree of a dependency the mock builds for a receiver, or the tree of a
	///     fill in either, receives.
	///   - mockRootScope: The scope of the mocked type, without the promoted children.
	///   - scopesBuiltForRequiredProperties: The scope from which the mock builds each received property that a
	///     receiver requires, when it builds one: the scopes whose trees the promotion worklist walks.
	private static func inOrderTheMockTreeFirstReceives(
		_ promotedChildren: [Scope.PropertyToGenerate],
		walkingFrom mockRootScope: Scope,
		scopesBuiltForRequiredProperties: [Property: Scope],
	) -> [Scope.PropertyToGenerate] {
		var promotedChildIndexByReceivedProperty = [Property: Int]()
		for (index, promotedChild) in promotedChildren.enumerated() {
			for receivableProperty in promotedChild.receivableProperties {
				promotedChildIndexByReceivedProperty[receivableProperty.asUnwrappedProperty] = index
			}
		}
		var orderedIndices = [Int]()
		var orderedIndexSet = Set<Int>()
		var walkedScopes = Set<ObjectIdentifier>()
		// Every receive the walk meets, in order. The trees of the dependencies the mock builds for them are walked in
		// that order once the trees met before are walked, and only while a promoted child is left to order.
		var receivedProperties = [Property]()
		// The fills of the calls of other modules' public mocks the walk meets, in order, whose trees are walked last.
		var fillScopes = [Scope]()
		/// Walks the tree of `rootScope` depth first, each scope's dependencies before its children's trees, with a
		/// stack of the scopes left to walk, since a tree can be as deep as the module has types.
		func walk(_ rootScope: Scope) {
			var scopesToWalk = [rootScope]
			while let scope = scopesToWalk.popLast() {
				// Once every promoted child is ordered, nothing further can change the order.
				guard orderedIndices.count < promotedChildren.count else { return }
				guard walkedScopes.insert(ObjectIdentifier(scope)).inserted else { continue }
				for dependency in scope.instantiable.dependencies {
					let receivedProperty: Property? = switch dependency.source {
					case .received:
						dependency.property
					case let .aliased(fulfillingProperty, _, _):
						fulfillingProperty
					case .instantiated, .forwarded:
						nil
					}
					if let receivedProperty {
						receivedProperties.append(receivedProperty)
						if let index = promotedChildIndexByReceivedProperty[receivedProperty.asUnwrappedProperty],
						   orderedIndexSet.insert(index).inserted
						{
							orderedIndices.append(index)
						}
					}
				}
				let firstChildIndex = scopesToWalk.endIndex
				for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
					scopesToWalk.append(childScope)
				}
				// The scope walked next is the last one on the stack, so the first child goes last.
				scopesToWalk.reverseElements(from: firstChildIndex)
				if scope.publicMockCall != nil {
					for case let .fill(_, fillScope) in scope.holeArguments {
						fillScopes.append(fillScope)
					}
				}
			}
		}
		walk(mockRootScope)
		var receivedPropertyIndex = 0
		var fillScopeIndex = 0
		while orderedIndices.count < promotedChildren.count,
		      receivedPropertyIndex < receivedProperties.count || fillScopeIndex < fillScopes.count
		{
			if receivedPropertyIndex < receivedProperties.count {
				if let builtScope = scopesBuiltForRequiredProperties[receivedProperties[receivedPropertyIndex]] {
					walk(builtScope)
				}
				receivedPropertyIndex += 1
			} else {
				walk(fillScopes[fillScopeIndex])
				fillScopeIndex += 1
			}
		}
		GenerationWork.record(walkedScopes.count, by: .promotingMockRoot)
		return orderedIndices.map { promotedChildren[$0] }
	}

	/// Walks the tree of a mock root's promotion plan for dependency cycles. The mock root has its `@Received`
	/// dependencies promoted as children, which can create cycles not visible in the pre-promotion scope. The walk reads
	/// the plan and the map's records, goes depth first, in the order each record declares its children, and keeps its own
	/// stack of the records left to walk, since a tree can be as deep as the module has types. It skips each subtree that
	/// closes no cycle beneath the entries above it (`MockRootCycleSubtrees`), so it reports the first error the whole walk
	/// reports, in the same order; a test compares the two (`MockRootCycleValidationObservation`), the whole walk reading
	/// the mock root's scope (`validateMockRootScopeForCycles`).
	private func validateMockRootForCycles(of plan: MockRootPromotionPlan, rows: some PromotionRows, mockRootScope: Scope) throws {
		let observer = MockRootCycleValidationObservation.comparesWholeWalk
		var wholeWalkError: String?
		if observer != nil {
			do {
				try validateMockRootScopeForCycles(mockRootScope)
			} catch {
				wholeWalkError = String(describing: error)
			}
		}
		let root = plan.instantiable.concreteInstantiable.asSource
		// Where a test observes the walk, it counts each record the walk asks about that no mock root's walk can reach, which
		// the module decided nothing of (`MockRootCycleSubtrees.isReached(_:)`).
		var recordsAskedOutsideReach: Int? = observer == nil ? nil : 0
		do {
			try validateMockRootRecordsForCycles(of: plan, rows: rows, recordsAskedOutsideReach: &recordsAskedOutsideReach)
			observer?(MockRootCycleValidationComparison(root: root, skippingWalkError: nil, wholeWalkError: wholeWalkError, foldedCycleLabelReach: nil, walkedCycleLabelReach: nil, recordsAskedOutsideReach: recordsAskedOutsideReach))
		} catch {
			observer?(MockRootCycleValidationComparison(root: root, skippingWalkError: String(describing: error), wholeWalkError: wholeWalkError, foldedCycleLabelReach: nil, walkedCycleLabelReach: nil, recordsAskedOutsideReach: recordsAskedOutsideReach))
			throw error
		}
	}

	/// The walk of `validateMockRootForCycles(of:rows:mockRootScope:)`, over the plan's root and the map's records.
	private func validateMockRootRecordsForCycles(of plan: MockRootPromotionPlan, rows: some PromotionRows, recordsAskedOutsideReach: inout Int?) throws {
		var recordsWalked = 0
		let error = firstCycleError(
			beneath: plan.instantiable,
			children: plan.rootChildren(rows: rows),
			declarations: plan.rootDeclarations(of:),
			childrenOfRecord: rows.instantiatedChildren(of:),
			cycleSubtrees: rows.cycleSubtrees,
			recordsWalked: &recordsWalked,
			recordsAskedOutsideReach: &recordsAskedOutsideReach,
		)
		GenerationWork.record(recordsWalked, by: .promotingMockRoot)
		guard let error else { return }
		throw error
	}

	/// The first cycle error of the tree a scope of `instantiable` builds, beneath no entry, whose children are `children`
	/// and which declares `declarations` of a label: a mock root's, or a record's (`MockRootCycleSubtrees.firstErrorInside`).
	/// The walk goes depth first, in the order each record declares its children, as `validateMockRootScopeForCycles`
	/// walks the scopes, and keeps its own stack of the records left to walk, since a tree can be as deep as the module has
	/// types. It skips each child whose subtree holds no record at which it can find an error
	/// (`MockRootCycleSubtrees.mayHoldCycleError(beneath:)`), and walks nothing where no child's does, so the walk of a tree
	/// with no error costs nothing. Where a child's subtree is decided and closes nothing on the entries above it (`MockRootCycleSubtrees.replay`),
	/// it skips the subtree, or reports its first error where it would walk it, so it finds the first error the whole walk
	/// finds. Each record walked, and each error reported so, counts in `recordsWalked`; where `recordsAskedOutsideReach` is
	/// not `nil`, each record the walk asks about that no mock root's walk can reach counts in it
	/// (`MockRootCycleSubtrees.isReached(_:)`).
	func firstCycleError(
		beneath instantiable: Instantiable,
		children: [(property: Property, record: ScopeRecord)],
		declarations: (String) -> [Property],
		childrenOfRecord: (ScopeRecord) -> [(property: Property, record: ScopeRecord)],
		cycleSubtrees: MockRootCycleSubtrees,
		recordsWalked: inout Int,
		recordsAskedOutsideReach: inout Int?,
	) -> DependencyTreeGeneratorError? {
		let rootInstantiable = instantiable
		// The tree itself closes no cycle on an empty stack, so where no child's subtree holds a record at which the walk can
		// find an error, there is none to find, and nothing is walked.
		guard children.contains(where: { cycleSubtrees.mayHoldCycleError(beneath: $0.record) }) else { return nil }
		var recordsToWalk = [RecordToWalkForCycles(record: nil, propertyStack: [], recordStack: [], lazilyInstantiatedDeclarations: [:])]
		while let recordToWalk = recordsToWalk.popLast() {
			recordsWalked += 1
			guard recordToWalk.replayedError == nil else { return recordToWalk.replayedError }
			let record = recordToWalk.record
			let instantiable = record?.instantiable ?? rootInstantiable
			let propertyStack = recordToWalk.propertyStack
			for dependency in instantiable.dependencies where !dependency.isForwarded {
				let declaredPropertyForDependency = dependency.source.fulfillingProperty ?? dependency.property
				let propertyForDependency = declaredPropertyForDependency.asValidatedForDependencyCycles
				// As in `validateMockRootScopeForCycles`, whose checks this makes of a record.
				guard dependency.canCloseDependencyCycle,
				      propertyStack.contains(where: { $0.label == propertyForDependency.label })
				else { continue }
				let closingReceive = Self.closingReceive(of: dependency, declaredBy: instantiable)
				guard closingReceive != nil || propertyForDependency.propertyType.isConstant else { continue }
				let receivedForms: [Property] = if dependency.isInstantiated {
					[propertyForDependency]
				} else {
					[propertyForDependency, Property(label: propertyForDependency.label, typeDescription: .optional(propertyForDependency.typeDescription))]
				}
				guard let cycleIndex = Self.indexOfEntryClosedOn(
					by: declaredPropertyForDependency,
					builtType: { property in
						let builtChildren = record.map(childrenOfRecord) ?? children
						return builtChildren.first { $0.property == property }?.record.instantiable.concreteInstantiable
					},
					receivedForms: receivedForms,
					closesByReceive: closingReceive != nil,
					propertyStack: propertyStack,
					concreteTypeOfEntry: { recordToWalk.recordStack[$0].instantiable.concreteInstantiable },
					nearestDeclaration: { recordToWalk.nearestDeclaration(of: $0, mockRootDeclarations: declarations) },
				) else {
					continue
				}
				let propertiesInCycle = [propertyForDependency] + propertyStack[0...cycleIndex]
				guard let error = invalidCycle(
					propertiesInCycle: propertiesInCycle,
					declaredProperty: closingReceive == nil ? declaredPropertyForDependency : dependency.property,
					declarationLocation: dependency.declarationLocation,
					directParent: instantiable.concreteInstantiable,
					closingReceive: closingReceive,
					lazilyInstantiatedProperties: Self.lazilyInstantiatedProperties(
						closingCycleWith: declaredPropertyForDependency,
						validatedPropertiesInCycle: propertiesInCycle,
						lazilyInstantiatedDeclarations: recordToWalk.lazilyInstantiatedDeclarations,
					),
				) else { continue }
				return error
			}

			// Walk the children next, but for a subtree whose walk is decided for the map.
			let firstChildIndex = recordsToWalk.endIndex
			// A child whose subtree holds no record at which the walk can find an error holds none beneath any stack.
			for (declaredChildProperty, childRecord) in record.map(childrenOfRecord) ?? children where cycleSubtrees.mayHoldCycleError(beneath: childRecord) {
				let childProperty = declaredChildProperty.asValidatedForDependencyCycles
				let childPropertyStack = [childProperty] + propertyStack
				let repeatsEntry = propertyStack.indices.contains {
					propertyStack[$0] == childProperty && recordToWalk.recordStack[$0].instantiable.concreteInstantiable == childRecord.instantiable.concreteInstantiable
				}
				guard !repeatsEntry else { continue }
				var childToWalk = RecordToWalkForCycles(
					record: childRecord,
					propertyStack: childPropertyStack,
					recordStack: [childRecord] + recordToWalk.recordStack,
					lazilyInstantiatedDeclarations: recordToWalk.lazilyInstantiatedDeclarations.recordingLazilyInstantiated(declaredChildProperty),
				)
				if let asked = recordsAskedOutsideReach {
					recordsAskedOutsideReach = asked + (cycleSubtrees.isReached(childRecord) ? 0 : 1)
				}
				switch cycleSubtrees.replay(childRecord, beneath: childPropertyStack) {
				case .walk:
					recordsToWalk.append(childToWalk)
				case .skip:
					break
				case let .report(error):
					childToWalk.replayedError = error
					recordsToWalk.append(childToWalk)
				}
			}
			// The record walked next is the last one on the stack, so the first child goes last.
			recordsToWalk.reverseElements(from: firstChildIndex)
		}
		return nil
	}

	/// Walks a post-promotion mock root scope for dependency cycles, every scope of it: the whole walk a test compares the
	/// walk of the records with (`validateMockRootForCycles(of:rows:mockRootScope:)`), which counts no work.
	/// The walk goes depth first, in the order each scope declares its children, and keeps its own stack of
	/// the scopes left to walk, since a tree can be as deep as the module has types.
	private func validateMockRootScopeForCycles(_ mockRootScope: Scope) throws {
		var scopesToWalk = [ScopeToWalkForCycles(scope: mockRootScope, propertyStack: [], scopeStack: [], lazilyInstantiatedDeclarations: [:])]
		while let scopeToWalk = scopesToWalk.popLast() {
			let scope = scopeToWalk.scope
			let propertyStack = scopeToWalk.propertyStack
			// Check dependencies for cycles (catches @Received references back to ancestors).
			for dependency in scope.instantiable.dependencies where !dependency.isForwarded {
				let declaredPropertyForDependency = dependency.source.fulfillingProperty ?? dependency.property
				let propertyForDependency = declaredPropertyForDependency.asValidatedForDependencyCycles
				// An `onlyIfAvailable` dependency is passed `nil` instead (`Dependency.canCloseDependencyCycle`), and an
				// `onlyIfAvailable` alias is bound to `nil`, which a receive of it reads.
				guard dependency.canCloseDependencyCycle,
				      // Every form a stack entry can match has the property's label, and nearly every dependency's label is on no
				      // entry, so the forms are made only for one whose label is.
				      propertyStack.contains(where: { $0.label == propertyForDependency.label })
				else { continue }
				let closingReceive = Self.closingReceive(of: dependency, in: scope)
				// `throwIfInvalidCycle` throws for an instantiation only when every property on the cycle, its own included, is
				// constant, so an instantiation of an instantiator closes no cycle it could report.
				guard closingReceive != nil || propertyForDependency.propertyType.isConstant else { continue }
				// A mock promotes a received optional property as the non-optional value it builds, so a receive of the
				// non-optional form inside the tree it builds reaches it too.
				let receivedForms: [Property] = if dependency.isInstantiated {
					[propertyForDependency]
				} else {
					[propertyForDependency, Property(label: propertyForDependency.label, typeDescription: .optional(propertyForDependency.typeDescription))]
				}
				guard let cycleIndex = Self.indexOfEntryClosedOn(
					by: declaredPropertyForDependency,
					builtType: { Self.concreteTypeBuilt(for: $0, by: scope) },
					receivedForms: receivedForms,
					closesByReceive: closingReceive != nil,
					propertyStack: propertyStack,
					concreteTypeOfEntry: { scopeToWalk.scopeStack[$0].instantiable.concreteInstantiable },
					nearestDeclaration: { scopeToWalk.nearestDeclaration(of: $0, mockRootScope: mockRootScope) },
				) else {
					continue
				}
				let propertiesInCycle = [propertyForDependency] + propertyStack[0...cycleIndex]
				try throwIfInvalidCycle(
					propertiesInCycle: propertiesInCycle,
					// A receive is reported as declared; an instantiation as the property it instantiates.
					declaredProperty: closingReceive == nil ? declaredPropertyForDependency : dependency.property,
					declarationLocation: dependency.declarationLocation,
					directParent: scope.instantiable.concreteInstantiable,
					closingReceive: closingReceive,
					lazilyInstantiatedProperties: Self.lazilyInstantiatedProperties(
						closingCycleWith: declaredPropertyForDependency,
						validatedPropertiesInCycle: propertiesInCycle,
						lazilyInstantiatedDeclarations: scopeToWalk.lazilyInstantiatedDeclarations,
					),
				)
			}

			// Walk the children next.
			let firstChildIndex = scopesToWalk.endIndex
			for childPropertyToGenerate in scope.propertiesToGenerate {
				switch childPropertyToGenerate {
				case let .instantiated(declaredChildProperty, childScope, _):
					let childProperty = declaredChildProperty.asValidatedForDependencyCycles
					guard !propertyStack.indices.contains(where: {
						propertyStack[$0] == childProperty && scopeToWalk.scopeStack[$0].instantiable.concreteInstantiable == childScope.instantiable.concreteInstantiable
					}) else { continue }
					scopesToWalk.append(ScopeToWalkForCycles(
						scope: childScope,
						propertyStack: [childProperty] + propertyStack,
						scopeStack: [childScope] + scopeToWalk.scopeStack,
						lazilyInstantiatedDeclarations: scopeToWalk.lazilyInstantiatedDeclarations.recordingLazilyInstantiated(declaredChildProperty),
					))
				case .aliased, .hole:
					// A hole's tree is a fill's, which a mock never builds: a mock's scopes hold no hole.
					break
				}
			}
			// The scope walked next is the last one on the stack, so the first child goes last.
			scopesToWalk.reverseElements(from: firstChildIndex)
		}
	}
}

/// A mock root whose own checks have passed: the cycles and hidden receives of the trees of the dependencies it
/// promotes, and the access of every construction its mock makes. Made only in this file, where
/// `createMockRootScopeGenerator` runs those checks, and the one way that function freezes the root's tree, so no other
/// mock root's outcome decides whether this one is built. As `ValidatedWorld` is, a convention the compiler enforces by
/// access.
struct MockRootPlan {
	fileprivate init(mockRootScope: Scope, frozenScopeMap: FrozenScopeMap) {
		self.mockRootScope = mockRootScope
		self.frozenScopeMap = frozenScopeMap
	}

	/// The root's record, and the table its tree is found in.
	func freezingRoot() -> (table: ScopeTable, record: ScopeRecord) {
		frozenScopeMap.freezing(rootScope: mockRootScope)
	}

	private let mockRootScope: Scope
	private let frozenScopeMap: FrozenScopeMap
}

extension Scope {
	/// The mock root's scope made of its promotion plan (`MockRootPromotionPlan`): the mocked type's own children, each
	/// built as the plan's property, then the promoted children, in the plan's order and spellings, each with the map's
	/// scope of the record the plan promotes. The checks of the mock root's tree that still walk scopes, and its freeze into
	/// records (`MockRootPlan`), read it.
	///
	/// The one place a mock root's `Scope` is still built: it goes once the checks of the forwarded properties, labels,
	/// renames and hand-written mocks, of the promoted trees and of the constructions, and the freeze, read the plan.
	/// - Parameters:
	///   - mockedTypeScope: The map's scope of the mocked type, whose own children the mock root builds.
	///   - promotedScopes: Each of the plan's promoted children, in its order, with the map's scope of its type.
	convenience init(plan: MockRootPromotionPlan, mockedTypeScope: Scope, promotedScopes: [(promotedChild: MockRootPromotionPlan.PromotedChild, scope: Scope)]) {
		self.init(instantiable: plan.instantiable)
		var propertiesToGenerate = [PropertyToGenerate]()
		for (propertyToGenerate, builtProperty) in zip(mockedTypeScope.propertiesToGenerate, plan.ownChildProperties) {
			switch propertyToGenerate {
			case let .instantiated(_, childScope, erasedToConcreteExistential):
				propertiesToGenerate.append(.instantiated(builtProperty, childScope, erasedToConcreteExistential: erasedToConcreteExistential))
			case .hole, .aliased:
				propertiesToGenerate.append(propertyToGenerate)
			}
		}
		for (promotedChild, promotedScope) in promotedScopes {
			propertiesToGenerate.append(.instantiated(promotedChild.property, promotedScope, erasedToConcreteExistential: promotedChild.erasedToConcreteExistential))
		}
		self.propertiesToGenerate = propertiesToGenerate
	}
}

extension DependencyTreeGenerator {
	// MARK: The Scope path's checks of sections D, F and H, which a test compares the records path's with

	/// The checks of the declarations the tree of `mockRootScope` builds, as the records path's
	/// `validateDeclarations(inMockTreeOf:rows:compilesGeneratedMocks:recordsWithValidatedDeclarations:)` runs them on its
	/// plan, walked whole, uncounted, only where a test compares the two (`MockRootPromotionObservation.comparesChecks`).
	private func scopePathValidateDeclarations(inMockTreeRootedAt mockRootScope: Scope) throws {
		var instantiablesInMockTree = [Instantiable]()
		var visitedScopesInMockTree = Set<ObjectIdentifier>()
		var scopesInMockTreeToVisit = [mockRootScope]
		var forwardedPropertyErrors = [DependencyTreeGeneratorError]()
		while let scopeToVisit = scopesInMockTreeToVisit.popLast() {
			guard visitedScopesInMockTree.insert(ObjectIdentifier(scopeToVisit)).inserted else { continue }
			instantiablesInMockTree.append(scopeToVisit.instantiable)
			for case let .instantiated(property, childScope, _) in scopeToVisit.propertiesToGenerate {
				scopesInMockTreeToVisit.append(childScope)
				// A promoted dependency is one the mocked type receives, which production builds above it.
				if let dependency = scopeToVisit.instantiable.dependencies.first(where: { $0.property == property && $0.source.isInstantiated }),
				   let error = Self.forwardedPropertyError(for: dependency, instantiable: childScope.instantiable, parent: scopeToVisit.instantiable)
				{
					forwardedPropertyErrors.append(error)
				}
			}
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: forwardedPropertyErrors) {
			throw error
		}
		try Self.validateDependencyLabelsAreDistinct(in: instantiablesInMockTree)
		try Self.validateRenamesAreSpelledAsTheMacroAccepts(in: instantiablesInMockTree)
		if compilesGeneratedMocks {
			try Self.validateHandWrittenMocksTakeOnlyFulfilledParameters(inMockTreeRootedAt: mockRootScope)
		}
	}

	/// The checks of the promoted trees of `mockRootScope` and of the receives of the labels it binds in several forms, as
	/// the records path's `receivesPassedNil(inMockTreeOf:rows:)` runs them on its plan, only where a test compares the two.
	/// A forwarded parameter keeps its label, so the mock binds every other property of that label under a name of its
	/// own, and a type that receives one is passed it under the label inside the function that builds it. A type built in
	/// that function that receives the forwarded property would read that binding instead. Only a promoted dependency's
	/// tree can hold such a pair. A `LazilyInstantiated` the mock does not build is passed by name, never under its label.
	fileprivate static func scopePathReceivesPassedNil(
		of instantiable: Instantiable,
		scope: Scope,
		mockRootScope: Scope,
		allReceived: Set<Property>,
		promotedProperties: Set<Property>,
	) throws -> MockReceivesPassedNil {
		let forwardedProperties = instantiable.forwardedReceivableProperties
		func isForwarded(_ property: Property) -> Bool {
			// A forwarded `x: X` fulfills an `x: X?` too.
			forwardedProperties.contains(property) || forwardedProperties.contains(property.asUnwrappedProperty)
		}
		func isReceivedUnderItsLabel(_ property: Property) -> Bool {
			property.typeDescription.lazilyInstantiatedInstanceType == nil || promotedProperties.contains(property.asUnwrappedProperty)
		}
		let forwardedDependencies = instantiable.dependencies.filter { dependency in
			dependency.isForwarded && allReceived.contains { receivedProperty in
				receivedProperty.label == dependency.property.label && !isForwarded(receivedProperty) && isReceivedUnderItsLabel(receivedProperty)
			}
		}
		if let forwardedPropertyHiddenInPromotedTree = Self.forwardedPropertyHiddenInPromotedTree(
			forwardedDependencies: forwardedDependencies,
			of: instantiable,
			promotedChildren: mockRootScope.propertiesToGenerate[scope.propertiesToGenerate.count...],
			isReceivedUnderItsLabel: isReceivedUnderItsLabel,
		) {
			throw DependencyTreeGeneratorError.forwardedPropertyHiddenInPromotedTree(forwardedPropertyHiddenInPromotedTree)
		}
		// Every receive of a label in a mock's tree, back to a type in it that declares the label, resolves in production to
		// the one declaration of the label above that tree – above the mocked type for its own tree, and above the tree of a
		// promoted dependency, which is built above the mocked type. A required receive there pins that declaration to its
		// type. So two required receives of it, one beneath or beside the other, must be fulfillable by one declaration,
		// through an alias or by name alike, or production cannot build the tree, while the mock binds the forms of the
		// label apart and passes one form under the label where the other would read it. A receive only if available that
		// a required receive pins to a form it cannot read is always passed `nil` in production, so the mock passes it `nil`
		// too and offers it nothing, though it binds that form for other receivers. Two `onlyIfAvailable` receives pin
		// nothing: production fulfills each where it is built beneath a declaration of its type, and the mock offers each
		// its own override, as it does for siblings. One rule covers every tree the mock builds inline, at every depth, so
		// whether a mock is accepted never depends on how it binds names. Only a label the mock binds in several forms can
		// hold such a pair, so the trees are walked only for those.
		var formsByLabel = [String: Set<Property>]()
		for receivedProperty in allReceived {
			formsByLabel[receivedProperty.label, default: []].insert(receivedProperty.asUnwrappedProperty)
		}
		for dependency in instantiable.dependencies where !dependency.source.isReceived {
			formsByLabel[dependency.property.label, default: []].insert(dependency.property.asUnwrappedProperty)
		}
		let labelsBoundInSeveralForms = Set(formsByLabel.lazy.filter { $0.value.count > 1 }.map(\.key))
		return labelsBoundInSeveralForms.isEmpty
			? MockReceivesPassedNil()
			: try Self.receivesPassedNilInMockTree(
				labels: labelsBoundInSeveralForms,
				of: instantiable,
				scope: scope,
				promotedChildren: mockRootScope.propertiesToGenerate[scope.propertiesToGenerate.count...],
			)
	}

	/// The access of every construction the mock of `instantiable`, whose tree is `mockRootScope`'s, makes, as the records
	/// path's `validateConstructions(inMockTreeOf:rows:emittingModule:extendedTypes:compilesGeneratedMocks:)` checks it on
	/// its plan, uncounted, only where a test compares the two.
	private func scopePathValidateConstructions(of instantiable: Instantiable, inMockTreeRootedAt mockRootScope: Scope, emittingModule: EmittingModule) throws {
		// The mock of a type declared in this module refers to its tree from the type's declaration; the mock of a
		// type this module lists in `additionalMocksToGenerate`, from the `#SafeDIConfiguration` that lists it.
		let rootReferenceLocation = instantiable.sourceFilePath.map(emittingModule.isOwnFile) ?? false
			? instantiable.declarationLocation
			: emittingModule.additionalMocksToGenerateLocation
		// A mock constructs its root with the root's hand-written mock whenever it has one. The fills of the calls its tree
		// makes are constructions of its code too, which `holesFilled(byCallsOf:in:)` left to this check in a build that
		// compiles the generated mocks; elsewhere it made only fills whose every construction this module can reach.
		let constructions = Self.constructions(
			inTreeRootedAt: mockRootScope,
			rootIsConstructedWithMockMethod: instantiable.mockInitializer != nil,
			rootReferenceLocation: rootReferenceLocation,
			isMock: true,
			emittingModule: emittingModule,
			extendedTypes: extendedTypeDeclarations,
			walksFillsOfPublicMockCalls: compilesGeneratedMocks,
		)
		let inaccessibleConstructions = Self.inaccessibleConstructions(
			constructions,
			from: emittingModule,
			extendedTypes: extendedTypeDeclarations,
			mockRoot: DependencyTreeGeneratorError.InaccessibleConstruction.MockRoot(type: instantiable.concreteInstantiable, declarationLocation: instantiable.declarationLocation),
		)
		guard inaccessibleConstructions.isEmpty else {
			throw DependencyTreeGeneratorError.inaccessibleConstructions(inaccessibleConstructions)
		}
	}
}
