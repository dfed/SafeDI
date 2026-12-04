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
	/// The layout of `instantiable`'s code from the node records of its world, the root `constructionScope` builds, what
	/// forces its tree (`TreeForcer`): the kind node records refused, then `readersOfEveryTree`, and the labels the world's
	/// facts find no one parameter can pass around a cycle (`unpassableCycleLabels(of:)`), which the module reports. The
	/// layout is `nil` wherever anything forces the tree, and for a world that holds a cycle whose member may be built two
	/// ways while a declaration reads a value only if available. Anything the records throw refuses the world
	/// (`NodeRecords.refusingWhatRecordsThrow(_:)`), whose tree reports it. The walk of the world's declarations is
	/// returned wherever it was made, so the root's imports read it rather than walk them again, and so is the world, wherever
	/// it was built, so the fold of the root's captures reads it rather than build it again.
	static func nodeRecordsLayout(
		of instantiable: Instantiable,
		constructionScope: ConstructionScope,
		declaredTypeNames: DeclaredTypeNames,
		readersOfEveryTree: [TreeForcer],
		drawsGraph: Bool,
		typeFacts: inout TypeFactsModuleSet.Builder,
	) throws -> (layout: NodeRecordsLayout?, treeForcers: [TreeForcer], walk: TypeFactsWalk?, unpassableCycleLabels: [UnpassableCycleLabel], world: TypeFactsGraph?, dotGraph: String?) {
		// The walk is the world's own, handed to the world and the imports, so a root without a cycle pays nothing for it. A
		// test fails where the plan finds a member built two ways the walk missed
		// (`NodeRecordsObservation.cycleVariantsWalkObserver`).
		let walk = TypeFactsWalk(root: constructionScope)
		let holdsCycle: Bool
		let walkFindsMemberMayBeBuiltTwoWays: Bool
		switch walk.cycleShape {
		case .none:
			(holdsCycle, walkFindsMemberMayBeBuiltTwoWays) = (false, false)
		case .everyMemberBuiltOneWay:
			(holdsCycle, walkFindsMemberMayBeBuiltTwoWays) = (true, false)
		case .memberMayBeBuiltTwoWays:
			(holdsCycle, walkFindsMemberMayBeBuiltTwoWays) = (true, true)
		}
		// A root every tree's reader forces is built from its tree, so only a test that observes node records makes its
		// records, to name what they refuse; a world that holds a cycle is still built, for the labels its facts find.
		let makesRecords = readersOfEveryTree.isEmpty || NodeRecordsObservation.observer != nil
		guard makesRecords || holdsCycle else { return (nil, readersOfEveryTree, walk, [], nil, nil) }
		// The world is read by the labels, the records and the layout made here, and kept in the module's type facts for any
		// reader after them, where one can look the root up (`RootScopeInfo.kept(_:)`): otherwise it dies with this step.
		let world = typeFacts.build(rootedAt: constructionScope, forMockGeneration: false, walk: walk, holds: RootScopeInfo.kept(constructionScope) != nil).world
		let solvedCycleFunctionParameters = solvedCycleFunctionParameters(of: world)
		let unpassableCycleLabels = solvedCycleFunctionParameters.map { world.unpassableCycleLabelValues(of: $0) } ?? []
		guard makesRecords else { return (nil, readersOfEveryTree, walk, unpassableCycleLabels, world, nil) }
		switch try NodeRecords.refusingWhatRecordsThrow({ () throws -> NodeRecordsLayout? in
			let nodeRecords = try NodeRecords(world: world, declaredTypeNames: declaredTypeNames, solvedCycleFunctionParameters: solvedCycleFunctionParameters)
			NodeRecordsObservation.cycleVariantsWalkObserver?(instantiable.concreteInstantiable.asSource, walkFindsMemberMayBeBuiltTwoWays, !nodeRecords.cycleVariants.isEmpty)
			// A world that holds a cycle is laid out from its records, whose code a test compares with the tree's byte for
			// byte, but only where no reader forces its tree anyway.
			guard !holdsCycle || readersOfEveryTree.isEmpty else { return nil }
			return try NodeRecordsLayout(of: instantiable, nodeRecords: nodeRecords)
		}) {
		case let .success(layout):
			guard let layout else { return (nil, [.nodeRecordKind(NodeRecordRefusal.cycle.rawValue)] + readersOfEveryTree, walk, unpassableCycleLabels, world, nil) }
			guard readersOfEveryTree.isEmpty else { return (nil, readersOfEveryTree, walk, unpassableCycleLabels, world, nil) }
			// A run that draws the graph draws a root laid out from its records from the world's facts, walking its paths
			// only then; a world whose places only a tree draws yet keeps its tree for the drawing.
			guard drawsGraph else { return (layout, [], walk, unpassableCycleLabels, world, nil) }
			guard let dotGraph = TypeFactsDOT(graph: world)?.unfolded else { return (nil, [.reader(.dotGraph)], walk, unpassableCycleLabels, world, nil) }
			return (layout, [], walk, unpassableCycleLabels, world, dotGraph)
		case let .failure(refusal):
			return (nil, [.nodeRecordKind(refusal.rawValue)] + readersOfEveryTree, walk, unpassableCycleLabels, world, nil)
		}
	}

	/// The labels `world`'s facts find no one parameter of a function a lazy cycle closes on can pass
	/// (`TypeFactsGraph.unpassableCycleLabelValues(of:)`), as the diagnostic reports each; none for a world without a
	/// cycle, and none, with no parameter computed, for a world the linear check finds no label in
	/// (`TypeFactsGraph.mayHoldUnpassableCycleLabel`), as a mock root asks it first, or none of whose labels is received in
	/// forms one parameter may not pass (`TypeFactsGraph.receivesSomeLabelInFormsOneParameterMayNotPass`), which a world
	/// with a twin can answer where the linear check cannot. Every root's error reads them, whatever
	/// its code is made from; `UnpassableCycleLabelObservation.factsObserver` compares the parameters they are found from
	/// with the tree's wherever a test still builds the tree.
	static func unpassableCycleLabels(of world: TypeFactsGraph) -> [UnpassableCycleLabel] {
		solvedCycleFunctionParameters(of: world).map { world.unpassableCycleLabelValues(of: $0) } ?? []
	}

	/// The parameters of the functions `world`'s lazy cycles close on that `unpassableCycleLabels(of:)` reads its labels from
	/// (`TypeFactsGraph.cycleFunctionParameters(in:)`): `nil`, with none solved, for a world without a cycle or one the
	/// linear checks find no label in (`mayHoldUnpassableCycleLabel`, `receivesSomeLabelInFormsOneParameterMayNotPass`).
	/// The records of the same world read them (`NodeRecords.init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:solvedCycleFunctionParameters:)`)
	/// rather than solve them again.
	static func solvedCycleFunctionParameters(of world: TypeFactsGraph) -> TypeFactsCycleFunctionParameters? {
		guard let cycleFacts = world.cycleFacts, world.mayHoldUnpassableCycleLabel, world.receivesSomeLabelInFormsOneParameterMayNotPass else { return nil }
		return world.cycleFunctionParameters(in: cycleFacts)
	}

	/// The layout of `seam`'s code, a seam this module generates whose own root is `seamRoot`, from the node records of its
	/// world, the root `constructionScope` builds, where its tree need not be built: no `treeReason` decided it already,
	/// nothing reads every tree (`readersOfEveryTree`), a cycle of the world is laid out from the per-type plan of its
	/// cycles where a root's would be, node records accept the world, and the engine lays every statement of its body out. A
	/// world that holds a call of a seam is laid out as a seam world's root is (`seamWorldRootLayout`): records refuse a
	/// filled call, and their reads refuse a call whose tier omits a value the world provides (`DeclarationsAnsweringReads`),
	/// which the tree's walk would report (`validateNoSeamTierOmitsProvidedValue`). Otherwise why not, where the seam's tree
	/// is built. Beside it, whatever the seam's code is made from, the labels of its world that no one parameter of a
	/// function a lazy cycle closes on can pass (`unpassableCycleLabels(of:)`), which the module reports
	/// (`validateCycleLabelsArePassable(_:)`). The seam's holes are its own root's (`SeamHoles(of:seamType:)`), which its
	/// signature tree settled.
	/// - Throws: What an initializer's arguments throw, as the tree's construction of the same place throws it.
	static func ownSeamRootLayout(
		of seam: Instantiable,
		seamRoot: ScopeGenerator.SeamRoot,
		constructionScope: ConstructionScope,
		declaredTypeNames: DeclaredTypeNames,
		readersOfEveryTree: [TreeForcer],
		treeReason: SeamOwnRootTreeReason? = nil,
	) throws -> (outcome: Result<NodeRecordsLayout, SeamOwnRootTreeReason>, unpassableCycleLabels: [UnpassableCycleLabel]) {
		// One store of record facts serves the walk and the world built from it.
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		let walk = seamOwnRootWalk(rootedAt: constructionScope, recordFacts: &recordFacts)
		return try ownSeamRootLayout(of: seam, seamRoot: seamRoot, walk: walk, declaredTypeNames: declaredTypeNames, treeReason: treeReason ?? readersOfEveryTree.first.map { _ in .readersOfEveryTree(readersOfEveryTree) }) { rootDeclarations in
			let world = TypeFactsGraph(walk: walk, forMockGeneration: false, mockRootNames: MockRootNames(), seeds: nil, rootDeclarations: rootDeclarations, recordFacts: &recordFacts)
			SeamRootAnswersObservation.compare(world, builtFrom: walk, rootDeclarations: rootDeclarations, ofSeam: seam.concreteInstantiable)
			return world
		}
	}

	/// The walk of the world a seam's own root builds, rooted at `constructionScope`, its records' facts made in `recordFacts`:
	/// the one site that walks a seam's own root, which the seam's layout reads here and its signature pass reads from the
	/// world it holds for the layout (`HeldSeamRootWorld`), so a seam's root is walked once per pass, not once per reader.
	static func seamOwnRootWalk(rootedAt constructionScope: ConstructionScope, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsWalk {
		TypeFactsWalk(root: constructionScope, recordFacts: &recordFacts)
	}

	/// The layout of a seam's own root from the world `walk` walks, which `world` builds with the root's declarations: built
	/// there, or answered again from the world its settled signature pass read (`OwnSeamRootLayoutInPass`), and the labels
	/// that world's facts find no one parameter can pass around a cycle. The world is built only where it holds a cycle or
	/// is laid out; `treeReason`, where set, keeps the seam's tree for its code.
	static func ownSeamRootLayout(
		of seam: Instantiable,
		seamRoot: ScopeGenerator.SeamRoot,
		walk: TypeFactsWalk,
		declaredTypeNames: DeclaredTypeNames,
		treeReason: SeamOwnRootTreeReason?,
		world makeWorld: (_ rootDeclarations: [Property]) -> TypeFactsGraph,
	) throws -> (outcome: Result<NodeRecordsLayout, SeamOwnRootTreeReason>, unpassableCycleLabels: [UnpassableCycleLabel]) {
		// The names the seam binds for its builders are its holes' (`SeamHoles.namesBoundForBuilders`), which its tree's root
		// reserves too (`ScopeGenerator.namesBoundForBuilders`).
		let seamHoles = SeamHoles(of: seamRoot, seamType: seam.concreteInstantiable)
		let seamTree = RootScopeInfo.SeamTree(seam: seam, seamRoot: seamRoot, namesBoundForBuilders: seamHoles.namesBoundForBuilders.sorted())
		var builtWorld: TypeFactsGraph?
		func world() -> TypeFactsGraph {
			if let builtWorld {
				return builtWorld
			}
			let world = makeWorld(seamTree.rootDeclarations)
			builtWorld = world
			return world
		}
		let holdsCycle = walk.cycleShape != .none
		let solvedCycleFunctionParameters = holdsCycle ? Self.solvedCycleFunctionParameters(of: world()) : nil
		let unpassableCycleLabels = solvedCycleFunctionParameters.map { world().unpassableCycleLabelValues(of: $0) } ?? []
		// A world that holds a cycle is laid out where a root's is (`nodeRecordsLayout(of:constructionScope:declaredTypeNames:readersOfEveryTree:typeFacts:)`):
		// a cycle whose every member is built one way as a root's is, and one whose member may be built two ways from the
		// per-type plan of its cycles, whose variants' functions take a read only if available as a parameter
		// (`NodeRecords.twoWaysParameters(of:)`).
		func outcome() throws -> Result<NodeRecordsLayout, SeamOwnRootTreeReason> {
			if let treeReason {
				return .failure(treeReason)
			}
			let nodeRecords: NodeRecords
			switch try NodeRecords.refusingWhatRecordsThrow({ try NodeRecords(world: world(), seamTree: seamTree, seamHoles: seamHoles, declaredTypeNames: declaredTypeNames, solvedCycleFunctionParameters: solvedCycleFunctionParameters) }) {
			case let .success(records):
				nodeRecords = records
			case let .failure(refusal):
				return .failure(.recordsRefused(refusal))
			}
			guard walk.cycleShape != .memberMayBeBuiltTwoWays || !nodeRecords.cycleVariants.isEmpty else { return .failure(.cycleWithoutVariants) }
			guard let code = try laidOutSeamRootCode(of: seam, seamRoot: seamRoot, nodeRecords: nodeRecords) else { return .failure(.notLaidOut) }
			return .success(NodeRecordsLayout(code: code, nodeRecords: nodeRecords))
		}
		return try (outcome(), unpassableCycleLabels)
	}

	/// The layout of `instantiable`'s code from the node records of its world, the root `constructionScope` builds, where
	/// `instantiable` is a root of a module with seams that is none of the module's own seams, and what forces its tree
	/// (`TreeForcer`): the kind node records refused, then the checks of the world's seam calls that read the tree
	/// (`seamCallChecks(of:)`), then `readersOfEveryTree`. The layout is `nil` wherever anything forces the tree. Unlike
	/// `nodeRecordsLayout`, every run makes the records of such a root, since the seam world built every root's tree before,
	/// except where a seam call of the world passes a fill (`SeamCallCheck.passesFill`): node records refuse every such
	/// world (`NodeRecordRefusal.fill`), so the root goes to its tree without them. That walk only narrows: the records'
	/// own refusal still judges every other world. Where records of filled calls are on
	/// (`NodeRecordsObservation.recordsFilledCalls`, which only a test turns on), records judge a world that passes a fill
	/// too, and `validatesFillsOnTree`
	/// says so: the root laid out from them builds no tree, since records refuse every fill `validateFills` may report, and a
	/// test judges the tree it builds beside them (`RootScopeInfo.fillValidationTree`). A world that holds a cycle is laid
	/// out from its records as a root's of a module without seams is, and is built whatever forces the root's tree, for the
	/// labels its facts find no one parameter can pass around the cycle (`unpassableCycleLabels(of:)`), which the module
	/// reports. The world is returned wherever it was built, so the fold of the root's captures reads it rather than build
	/// it again.
	/// - Throws: What an initializer's arguments throw, as the tree's construction of the same place throws it.
	static func seamWorldRootLayout(
		of instantiable: Instantiable,
		constructionScope: ConstructionScope,
		declaredTypeNames: DeclaredTypeNames,
		readersOfEveryTree: [TreeForcer],
		drawsGraph: Bool,
	) async throws -> (layout: NodeRecordsLayout?, treeForcers: [TreeForcer], validatesFillsOnTree: Bool, unpassableCycleLabels: [UnpassableCycleLabel], world: TypeFactsGraph?, dotGraph: String?) {
		// The dispatchers of the calls the root's records reach are made at once before the walk, which reads them as it
		// reaches each call rather than making them one after another.
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		// safedi-source-rule: allow outsideRead — the processor count decides only how many calls' dispatchers are made at once; each is kept by its record, in no completion order.
		try await recordFacts.makeCallDispatchers(of: constructionScope.table.scopesOfCallsPassingFills(reachedFrom: constructionScope.identity), width: ProcessInfo.processInfo.activeProcessorCount)
		// A world that holds a cycle is built for the labels its facts find, whatever then forces the root's tree.
		let walk = TypeFactsWalk(root: constructionScope, recordFacts: &recordFacts)
		let holdsCycle = walk.cycleShape != .none
		var builtWorld: TypeFactsGraph?
		func world() -> TypeFactsGraph {
			if let builtWorld {
				return builtWorld
			}
			let world = TypeFactsGraph(walk: walk, forMockGeneration: false)
			builtWorld = world
			return world
		}
		let solvedCycleFunctionParameters = holdsCycle ? solvedCycleFunctionParameters(of: world()) : nil
		let unpassableCycleLabels = solvedCycleFunctionParameters.map { world().unpassableCycleLabelValues(of: $0) } ?? []
		guard NodeRecordsObservation.laysOutSeamWorldRoots else { return (nil, [.seamWorld] + readersOfEveryTree, false, unpassableCycleLabels, builtWorld, nil) }
		// With filled calls off, as they are in every run no test turns them on in, records refuse every filled call, so the
		// checks read only the world's scopes, and a world that goes to its tree for a fill builds no facts it never reads,
		// nor the records of each call (`makingRecordsOfAFilledCall`).
		let checksOfScopes = NodeRecordsObservation.recordsFilledCalls ? [] : seamCallChecks(of: constructionScope.scopesOfWorld)
		guard checksOfScopes.isEmpty else { return (nil, checksOfScopes + readersOfEveryTree, false, unpassableCycleLabels, builtWorld, nil) }
		// A root that a reader forces is built from its tree whatever its records say, so only a run that names what they
		// refuse builds its records: one that a test observes, or that reports what forced each tree. Any other run would
		// pay for them and then for the tree.
		let namesRefusal = NodeRecordsObservation.observer != nil || RootScopeInfo.keepsRootScopes
		guard namesRefusal || readersOfEveryTree.isEmpty else { return (nil, readersOfEveryTree, false, unpassableCycleLabels, builtWorld, nil) }
		let world = world()
		// With filled calls on, every world's records are made, so the checks read the scopes of the facts' own walk.
		let checks = NodeRecordsObservation.recordsFilledCalls ? seamCallChecks(of: (0..<Int32(world.declarationCount)).lazy.map { world.scope(of: $0) }) : []
		let passesFill = checks.contains(.seamCallCheck(.passesFill))
		let (layout, treeForcers) = try await acceptedLayout(of: instantiable, world: world, solvedCycleFunctionParameters: solvedCycleFunctionParameters, declaredTypeNames: declaredTypeNames, holdsCycleBesideFill: holdsCycle && passesFill, forcers: checks.filter { $0 != .seamCallCheck(.passesFill) } + readersOfEveryTree)
		// A run that draws the graph draws a root laid out from its records from the world's facts, as a module without seams
		// does (`nodeRecordsLayout`).
		guard drawsGraph, layout != nil else { return (layout, treeForcers, passesFill, unpassableCycleLabels, world, nil) }
		guard let dotGraph = TypeFactsDOT(graph: world)?.unfolded else { return (nil, [.reader(.dotGraph)], passesFill, unpassableCycleLabels, world, nil) }
		return (layout, treeForcers, passesFill, unpassableCycleLabels, world, dotGraph)
	}

	/// The layout of `instantiable`'s code from the node records of `world` where `forcers` is empty, the records lay it
	/// out, and the world's cycle meets no seam call that passes a fill (`holdsCycleBesideFill`), and what forces its tree:
	/// the kind node records refused, then `forcers`. The records read the parameters of the world's cycle functions where
	/// they were solved for its labels (`solvedCycleFunctionParameters`).
	private static func acceptedLayout(
		of instantiable: Instantiable,
		world: TypeFactsGraph,
		solvedCycleFunctionParameters: TypeFactsCycleFunctionParameters?,
		declaredTypeNames: DeclaredTypeNames,
		holdsCycleBesideFill: Bool,
		forcers: [TreeForcer],
	) async throws -> (layout: NodeRecordsLayout?, treeForcers: [TreeForcer]) {
		let filledCalls = await FilledCallRecordsMemo.madeInParallel(in: world, seamTree: nil, declaredTypeNames: declaredTypeNames)
		return switch try NodeRecords.refusingWhatRecordsThrow({ () throws -> NodeRecordsLayout? in
			let nodeRecords = try NodeRecords(world: world, declaredTypeNames: declaredTypeNames, filledCalls: filledCalls, solvedCycleFunctionParameters: solvedCycleFunctionParameters)
			// A world that holds both a cycle and a seam call that passes a fill keeps its tree: the records of a fill
			// there, their checks and a fill that closes a cycle included, are not yet those of the tree (debt row 80). Only
			// records of filled calls (`NodeRecordsObservation.recordsFilledCalls`) meet one: without them such a world
			// goes to its tree before its records are made.
			guard !holdsCycleBesideFill else { return nil }
			return try NodeRecordsLayout(of: instantiable, nodeRecords: nodeRecords)
		}) {
		case let .success(layout):
			if let layout {
				(forcers.isEmpty ? layout : nil, forcers)
			} else {
				(nil, [.nodeRecordKind(NodeRecordRefusal.cycle.rawValue)] + forcers)
			}
		case let .failure(refusal):
			(nil, [.nodeRecordKind(refusal.rawValue)] + forcers)
		}
	}

	/// The checks of the seam calls of a world whose declarations' scopes are `scopes` that read the tree, where no fact answers them yet (`SeamCallCheck`), in
	/// `SeamCallCheck` order: a call that passes a fill, whose fills `validateFills` judges. A call's `@Sendable`
	/// deferrals, and its omitted and no-tier parameters, are reads `DeclarationsAnsweringReads` follows, which refuses a
	/// world where the tree would report either. Each scope is asked its fill fact
	/// (`fillsAHole`, the fact node records refuse a fill on). The check is named where any scope of the world could make
	/// it fire, whether or not it does.
	static func seamCallChecks(of scopes: some Sequence<ConstructionScope>) -> [TreeForcer] {
		// The same fact node records refuse a fill on (`refusalsOfBuiltByInitializer(_:in:)`, `seamCallClaim(of:in:)`).
		let passesFill = scopes.contains { $0.fillsAHole }
		return passesFill ? [.seamCallCheck(.passesFill)] : []
	}

	/// The kind node records refuse the world of `rootInfo`, a root of a module with seams, with; empty where they make its
	/// records, or the root is of a module without seams, whose forcers name the kind already.
	static func nodeRecordRefusal(ofSeamWorldRoot rootInfo: RootScopeInfo, typeFacts: TypeFactsModuleSet?, declaredTypeNames: DeclaredTypeNames) async throws -> [TreeForcer] {
		guard rootInfo.treeForcers.contains(.seamWorld), let rootScope = rootInfo.rootScope, let world = await typeFacts?.facts(of: rootScope, forMockGeneration: false, readBy: .refusalReport)?.world, case let .failure(refusal) = try NodeRecords.refusingWhatRecordsThrow({ try NodeRecords(world: world, seamTree: rootInfo.seamTree, declaredTypeNames: declaredTypeNames) }) else { return [] }
		return [.nodeRecordKind(refusal.rawValue)]
	}

	/// The plan of `rootInfo`'s code: its node records' layout where nothing forces its tree, and its tree's places
	/// otherwise. Where a test observes node records (`NodeRecordsObservation`), each root's records are compared with its
	/// tree's at every place, and a root laid out from them is compared with the tree built beside them: its code, its
	/// imports, and the checks its records stand in for (`TreeForcer`). A forced root whose world node records accept is
	/// laid out from them where `NodeRecordsObservation.laysOutRoots` is on, whether or not a test observes them. A run no
	/// test observes builds no tree beside the records, and lays out a seam's own root from its records where they accept
	/// its world.
	static func plannedRootCode(of rootInfo: RootScopeInfo, typeFacts: TypeFactsModuleSet, declaredTypeNames: DeclaredTypeNames) async throws -> GeneratedCode {
		switch rootInfo.built {
		case let .perType(code, _):
			// A root laid out from the per-type plan of its cycles, which node records refuse (`cycle`). Its code is
			// taken from no tree, so the oracle counts it, exempt by the differences from the tree the instructions state.
			NodeRecordsOracleObservation.report(.taken(root: rootInfo.instantiable.concreteInstantiable.asSource, path: .perTypePlan, exemption: .statedDifferenceFromTree))
			return code
		case let .nodeRecords(layout, comparisonTree):
			// Before the comparison, as for a root laid out from its tree, so that a reader that keeps a root's last report
			// keeps the comparison.
			reportPlacesDraft(of: rootInfo)
			// A root taken from its records with no tree to compare with is reported taken and never compared, which fails
			// the test that observes the oracle, where silence would read as no difference.
			let root = rootInfo.instantiable.concreteInstantiable.asSource
			NodeRecordsOracleObservation.report(.taken(root: root, path: .productionNodeRecords, exemption: nil))
			if let comparisonTree, let observer = NodeRecordsObservation.observer {
				NodeRecordsOracleObservation.report(.compared(root: root, against: .tree))
				try await observer(comparison(of: layout, with: comparisonTree, of: rootInfo.instantiable, seamTierOmissions: rootInfo.seamTierOmissions ?? []))
			}
			return layout.code
		case let .tree(scopeGenerator):
			return try await plannedTreeCode(of: rootInfo, scopeGenerator: scopeGenerator, typeFacts: typeFacts, declaredTypeNames: declaredTypeNames)
		}
	}

	/// The plan of `rootInfo`'s tree, `scopeGenerator`: its places, or its node records' layout where a test observes them,
	/// roots are laid out from them (`NodeRecordsObservation.laysOutRoots`), or it is a seam's own root whose records accept
	/// its world. Never inlined, and one call of `plannedRootCode`, for the reason
	/// `observedTreeCode(of:scopeGenerator:world:observer:declaredTypeNames:)` gives: each `await` inlined there grows the
	/// async frame every root's task holds.
	@inline(never)
	private static func plannedTreeCode(of rootInfo: RootScopeInfo, scopeGenerator: ScopeGenerator, typeFacts: TypeFactsModuleSet, declaredTypeNames: DeclaredTypeNames) async throws -> GeneratedCode {
		observeFacts(ofTreeOf: rootInfo, scopeGenerator: scopeGenerator)
		reportPlacesDraft(of: rootInfo)
		guard let rootScope = rootInfo.rootScope, NodeRecordsObservation.observer != nil || NodeRecordsObservation.laysOutRoots else {
			// A seam's own root is laid out from its node records where they accept its world, holes included: each hole
			// they accept is reached on one route or placed for each
			// (`NodeRecords.holesReachedOnSeveralRoutes(in:placedPerPath:isPlaced:)`). Its tree is still built, for its signature
			// and the checks that read it, but its places are not planned.
			guard let ownSeamRoot = rootInfo.ownSeamRoot,
			      let code = try laidOutOwnSeamRootCode(of: rootInfo, ownSeamRoot: ownSeamRoot, declaredTypeNames: declaredTypeNames)
			else { return try await scopeGenerator.generatePlan() }
			return code
		}
		// Every root but a seam's own reads the world the driver built (`buildWorldsReadAfterTrees(of:into:)`, which builds one
		// for each root this guard lets through: a tree, a kept scope, and an observer or `laysOutRoots`, so the fallback on
		// the guard's line never runs); a seam's own root is handed its parameters (`SeamTree.rootDeclarations`), which no
		// world of the module's set holds.
		let readWorld = rootInfo.ownSeamRoot == nil
			? await typeFacts.facts(of: rootScope, forMockGeneration: false, readBy: .plannedCode)?.world
			: ownSeamRootWorld(of: rootInfo, rootScope: rootScope)
		guard let world = readWorld else { return try await scopeGenerator.generatePlan() }
		guard let observer = NodeRecordsObservation.observer else {
			return try await unobservedTreeCode(of: rootInfo, scopeGenerator: scopeGenerator, world: world, declaredTypeNames: declaredTypeNames)
		}
		return try await observedTreeCode(of: rootInfo, scopeGenerator: scopeGenerator, world: world, observer: observer, declaredTypeNames: declaredTypeNames)
	}

	/// What a test observes of `rootInfo`'s facts before its tree is planned. Never inlined, so that
	/// the task that plans the root holds none of these values in its frame.
	@inline(never)
	private static func observeFacts(ofTreeOf rootInfo: RootScopeInfo, scopeGenerator: ScopeGenerator) {
		let root = rootInfo.instantiable.concreteInstantiable.asSource
		if let rootScope = rootInfo.rootScope, rootInfo.ownSeamRoot == nil {
			if FillFactsObservation.observer != nil {
				// The work of making the facts is no run's, so the tests that count a run's work count none of it.
				GenerationWork.$observer.withValue(nil) {
					FillFactsObservation.observe(root: root, world: TypeFactsGraph(root: rootScope, forMockGeneration: false), treeProjections: scopeGenerator.fillFactsProjections())
				}
			}
			if FilledCallRecordsObservation.observer != nil {
				// The work of making the records is no run's, so the tests that count a run's work count none of it.
				GenerationWork.$observer.withValue(nil) {
					FilledCallRecordsObservation.observe(root: root, world: TypeFactsGraph(root: rootScope, forMockGeneration: false))
				}
			}
		}
	}

	/// The plan of `rootInfo`'s tree, `scopeGenerator`, over `world`, where roots are laid out from node records
	/// (`NodeRecordsObservation.laysOutRoots`) and no test observes them. Never inlined, for the reason
	/// `observedTreeCode(of:scopeGenerator:world:observer:declaredTypeNames:)` gives.
	@inline(never)
	private static func unobservedTreeCode(of rootInfo: RootScopeInfo, scopeGenerator: ScopeGenerator, world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) async throws -> GeneratedCode {
		let seamTree = rootInfo.seamTree
		// A run with `laysOutRoots` on and no observer lays the root out as an observed run does, and plans its tree only
		// where the records refuse its world or the engine cannot lay it out: the observer records, and chooses nothing.
		let records = try NodeRecords.refusingWhatRecordsThrow { try NodeRecords(world: world, seamTree: seamTree, seamHoles: seamTree.map { $0.makeSeamHoles() }, declaredTypeNames: declaredTypeNames) }
		guard case let .success(nodeRecords) = records, let code = try laidOutCode(of: rootInfo, nodeRecords: nodeRecords) else {
			return try await scopeGenerator.generatePlan()
		}
		return code
	}

	/// The plan of `rootInfo`'s tree, `scopeGenerator`, over `world`, where a test observes node records: its records are
	/// compared with the tree's places, and the root is laid out from them where the test asks. A function of its own,
	/// never inlined: every root's code is planned on a task of its own, which holds `plannedRootCode`'s async frame while
	/// the tree is planned, and this path's values, inlined there, grew that frame from 5.2 to 13.7 KB, held by every root
	/// of a module at once.
	@inline(never)
	private static func observedTreeCode(
		of rootInfo: RootScopeInfo,
		scopeGenerator: ScopeGenerator,
		world: TypeFactsGraph,
		observer: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>,
		declaredTypeNames: DeclaredTypeNames,
	) async throws -> GeneratedCode {
		let root = rootInfo.instantiable.concreteInstantiable.asSource
		let seamTree = rootInfo.seamTree
		// The work of making the records is no run's, so the tests that count a run's work count none of it.
		let records = try GenerationWork.$observer.withValue(nil) {
			let seamHoles = seamTree.map { $0.makeSeamHoles() }
			return try NodeRecords.refusingWhatRecordsThrow { try NodeRecords(world: world, seamTree: seamTree, seamHoles: seamHoles, declaredTypeNames: declaredTypeNames) }
		}
		let nodeRecords: NodeRecords
		switch records {
		case let .success(made):
			nodeRecords = made
		case let .failure(refusal):
			let everyRefusal = GenerationWork.$observer.withValue(nil) { NodeRecords.refusals(in: world, seamTree: seamTree, declaredTypeNames: declaredTypeNames) }
			let (code, fillLevelDifferences) = try await planComparingFillLevels(in: world, seamTree: seamTree) { try await scopeGenerator.generatePlan() }
			observer(NodeRecordsReport(root: root, refusal: refusal.rawValue, everyRefusal: everyRefusal.map(\.rawValue), isLaidOutFromNodeRecords: false, differences: fillLevelDifferences, recordCount: 0, treePlaceCount: 0, treeForcers: rootInfo.treeForcers))
			return code
		}
		// A seam's own tree's initializers are written around its body. A root its records cannot lay out keeps its tree's
		// code.
		let laidOutCode: GeneratedCode? = if NodeRecordsObservation.laysOutRoots {
			try Self.laidOutCode(of: rootInfo, nodeRecords: nodeRecords)
		} else {
			nil
		}
		// The tree's places are planned beside node records' so that the two are compared, even where the root is
		// laid out from node records. There the laid-out code is the run's, so the tests that count a run's work count
		// none of the tree's planning; the operation is typed for the reason `comparison(of:with:of:)` gives.
		let observerOfTreeWork = laidOutCode == nil ? GenerationWork.observer : nil
		let (planned, fillLevelDifferences): (PlannedTree, [String]) = try await planComparingFillLevels(in: world, seamTree: seamTree) { () async throws -> PlannedTree in
			try await GenerationWork.$observer.withValue(observerOfTreeWork, operation: { () async throws -> PlannedTree in
				try await Self.treeCode(of: scopeGenerator, besideRecordsBody: nodeRecords.rootBody)
			})
		}
		let (treeCode, placeComparisons) = planned
		// A root laid out from the per-type plan of its cycles holds call places where the tree builds or closes on a place,
		// so its records are compared with the tree by the code alone, byte for byte (`codeDifferences`). Any other
		// laid-out root is compared by its code too, after its places: the layout declares each function where its own
		// placement puts it, which no place's record carries.
		let comparisons = nodeRecords.cycleVariants.isEmpty ? placeComparisons : [(
			differences: [String](),
			treePlaceCount: placeComparisons.map(\.treePlaceCount).reduce(0, +),
		)]
		// A root whose tree's body holds nothing is compared nowhere.
		// A hole's records stand for its places only where one route reaches it or it is placed for each
		// (`holesReachedOnSeveralRoutes(in:placedPerPath:isPlaced:)`).
		let holeDifferences = NodeRecords.holesReachedOnSeveralRoutes(in: world, placedPerPath: nodeRecords.holesPlacedPerPath, isPlaced: { nodeRecords.records[Int($0)] != nil }).map { "root: node records accept the hole \($0), which more than one route reaches" }
		let codeDifferences = (laidOutCode.map { Self.textDifferences(tree: treeCode.spelled(), nodeRecords: $0.spelled()) } ?? []) + fillLevelDifferences + holeDifferences
		if laidOutCode != nil {
			NodeRecordsOracleObservation.report(.taken(root: root, path: .productionNodeRecords, exemption: nil))
			NodeRecordsOracleObservation.report(.compared(root: root, against: .tree))
		}
		// A root that keeps its tree's code is still laid out from its records where they differ from the tree's by an
		// optional parameter's argument, for the comparison alone: a test approves that difference only where the two
		// texts are equal. A seam's own tree is never laid out here, so the difference fails there.
		let holdsDifferenceOfOptionalParameter = comparisons.contains { comparison in
			// safedi-source-rule: allow stringScan — only where a test observes node records, once for each difference of a root that keeps its tree.
			comparison.differences.contains { $0.contains(": \(NodeRecordsReport.argumentsOfOptionalParameterDifferenceName) is ") }
		}
		let comparedCode: GeneratedCode? = if laidOutCode == nil, holdsDifferenceOfOptionalParameter, rootInfo.ownSeamRoot == nil,
		                                      case let .success(code) = try NodeRecords.refusingWhatRecordsThrow({ try laidOutRootCode(of: rootInfo.instantiable, body: nodeRecords.rootBody, cycleVariants: nodeRecords.cycleVariants) })
		{
			code
		} else {
			laidOutCode
		}
		// One variant serving a call that answers a read only if available and a call that does not differs from the
		// tree's place at the second call, which only the laid-out text shows passing `nil`. Where the engine cannot lay
		// the root out, nothing shows it, so its world is reported as one function cannot serve
		// (`onlyIfAvailableAnsweredApart`), and it keeps its tree's code.
		let differsOnlyByOptionalParameter = comparisons.allSatisfy { comparison in
			// safedi-source-rule: allow stringScan — only where a test observes node records, once for each difference of a root that keeps its tree.
			comparison.differences.allSatisfy { $0.contains(": \(NodeRecordsReport.argumentsOfOptionalParameterDifferenceName) is ") }
		}
		guard comparedCode != nil || !holdsDifferenceOfOptionalParameter || rootInfo.ownSeamRoot != nil || !differsOnlyByOptionalParameter else {
			let everyRefusal = GenerationWork.$observer.withValue(nil) { NodeRecords.refusals(in: world, seamTree: seamTree, declaredTypeNames: declaredTypeNames) }
			observer(NodeRecordsReport(root: root, refusal: NodeRecordRefusal.onlyIfAvailableAnsweredApart.rawValue, everyRefusal: NodeRecordRefusal.allCases.filter { Set(everyRefusal + [.onlyIfAvailableAnsweredApart]).contains($0) }.map(\.rawValue), isLaidOutFromNodeRecords: false, differences: [], recordCount: 0, treePlaceCount: 0, treeForcers: rootInfo.treeForcers))
			return treeCode
		}
		for comparison in comparisons {
			var report = NodeRecordsReport(
				root: root,
				refusal: laidOutCode == nil && NodeRecordsObservation.laysOutRoots ? NodeRecordRefusal.notLaidOut.rawValue : nil,
				everyRefusal: [],
				isLaidOutFromNodeRecords: laidOutCode != nil,
				differences: comparison.differences + codeDifferences,
				recordCount: nodeRecords.recordCount,
				treePlaceCount: comparison.treePlaceCount,
				treeForcers: rootInfo.treeForcers,
			)
			report.comparedTexts = comparedCode.map { NodeRecordsComparedTexts(tree: treeCode.spelled(), nodeRecords: $0.spelled()) }
			report.writesSharedPlaceOnce = nodeRecords.writesSharedPlaceOnce
			observer(report)
		}
		return laidOutCode ?? treeCode
	}

	/// What `plan` returns, planning a tree of `world`, and each way node records' inner scope levels and dispatchers of the
	/// world's filled calls differ from the tree's (`FillLevelsObservation`).
	private static func planComparingFillLevels<Planned: Sendable>(in world: TypeFactsGraph, seamTree: RootScopeInfo.SeamTree?, _ plan: () async throws -> Planned) async throws -> (Planned, [String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: FillLevelsObservation.self)
		// Typed, as `comparison(of:with:of:)` says why.
		let observer = TaskLocalFunction<@Sendable (FillLevelsObservation) -> Void> { _ = continuation.yield($0) }
		let planned: Planned = try await FillLevelsObservation.$observer.withValue(observer, operation: { () async throws -> Planned in
			try await plan()
		})
		continuation.finish()
		var observations = [FillLevelsObservation]()
		for await observation in stream {
			observations.append(observation)
		}
		let differences = GenerationWork.$observer.withValue(nil) { FillLevelsObservation.differences(of: observations, in: world, seamTree: seamTree) }
		return (planned, differences)
	}

	/// Hands a test that observes node records the report of how the drafts of the place graph of `rootInfo`, a seam's own
	/// root laid out from its records or its tree, differ from its stored places. A run a test observes keeps every root's
	/// scope (`RootScopeInfo.kept(_:)`), so every seam's own root is reported.
	private static func reportPlacesDraft(of rootInfo: RootScopeInfo) {
		if let observer = NodeRecordsObservation.observer, let ownSeamRoot = rootInfo.ownSeamRoot, let rootScope = rootInfo.rootScope {
			observer(placesDraftReport(of: rootInfo.instantiable, rootScope: rootScope, places: ownSeamRoot.signature.places, parameters: ownSeamRoot.signature.parameters))
		}
	}

	/// The report, of its own, of how the drafts of `seam`'s place graph, read off the facts world of its own root,
	/// `rootScope`, differ from `places`, its stored graph.
	private static func placesDraftReport(of seam: Instantiable, rootScope: ConstructionScope, places: SeamSignature.Places, parameters: [SeamSignature.Parameter]) -> NodeRecordsReport {
		var report = NodeRecordsReport(root: seam.concreteInstantiable.asSource, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: false, differences: [], recordCount: 0, treePlaceCount: 0, treeForcers: [])
		// The work of reading the drafts is no run's, so the tests that count a run's work count none of it.
		report.placesDraftDifferences = GenerationWork.$observer.withValue(nil) {
			let drafts = SeamPlacesDrafts(world: TypeFactsGraph(root: rootScope, forMockGeneration: false))
			let assembly = drafts.assembledLevels(parameters: parameters, solvesCycleFunctionParameters: NodeRecordsObservation.assemblesPlacesFromFacts)
			var differences = drafts.levelAndSiteDifferences(from: places)
			differences += drafts.passedUpCases().map(\.draft).passedUpDifferences(from: places)
			differences += drafts.closedOnDifferences(from: places)
			differences += drafts.declarationListDifferences(from: places, parameters: parameters)
			differences += drafts.levelFieldDifferences(from: places)
			differences += assembly.differences(from: places)
			differences += assembly.caseDifferences(of: drafts, from: places)
			differences += assembly.placesInTreeDifferences(of: drafts, from: places)
			return differences
		}
		return report
	}

	/// The report of a root laid out from `layout`, its node records, beside `tree`, the tree a test builds for it: every
	/// way the records differ from the tree's places, and each fact a check of the tree reads that the records' answer
	/// for it misses (`TreeForcer`). `seamTierOmissions` are what the root's world finds of the values the tree's seam calls
	/// omit (`comparedSeamTierOmissions(of:rootScope:isCompared:typeFacts:)`).
	/// Never inlined, for the reason `observedTreeCode(of:scopeGenerator:world:observer:declaredTypeNames:)` gives.
	@inline(never)
	private static func comparison(of layout: NodeRecordsLayout, with tree: ScopeGenerator, of instantiable: Instantiable, seamTierOmissions omissions: [ScopeGenerator.SeamTierOmission]) async throws -> NodeRecordsReport {
		// The work of planning it is no run's, so the tests that count a run's work count none of it. Swift 6.4 (Xcode 27.2)
		// reports "ambiguous use of 'withValue'" between `TaskLocal.withValue`'s two async overloads, one of them
		// `nonisolated(nonsending)`, where the operation's type is inferred, so the operation and its result are typed.
		let planned: PlannedTree = try await GenerationWork.$observer.withValue(nil, operation: { () async throws -> PlannedTree in
			try await Self.treeCode(of: tree, besideRecordsBody: layout.rootBody)
		})
		let (treeCode, placeComparisons) = planned
		// The texts' difference below is the only one a root laid out from the per-type plan of its cycles is compared by.
		let comparisons = layout.isLaidOutFromCyclePlan ? placeComparisons.map { (differences: [String](), treePlaceCount: $0.treePlaceCount) } : placeComparisons
		// A `@Sendable` function's captures are folded from the world, whatever the root is laid out from, and the labels no
		// cycle parameter can pass are read from its facts, so neither is a difference of the records'.
		let texts = NodeRecordsComparedTexts(tree: treeCode.spelled(), nodeRecords: layout.code.spelled())
		// The texts' differences come first (`textDifferences(tree:nodeRecords:)`), and what no text shows after them, which
		// a test that accepts an approved difference of the texts still reports (`NodeRecordsReport.differencesNoTextShows`).
		let factsTheRecordsMiss: [(holds: Bool, difference: String)] = [
			(omissions.isEmpty, "root: the tree’s seam calls omit a value it provides, which node records cannot see"),
		]
		let differencesNoTextShows = factsTheRecordsMiss.filter { !$0.holds }.map(\.difference)
		var report = NodeRecordsReport(
			root: instantiable.concreteInstantiable.asSource,
			refusal: nil,
			everyRefusal: [],
			isLaidOutFromNodeRecords: true,
			differences: comparisons.flatMap(\.differences) + textDifferences(tree: texts.tree, nodeRecords: texts.nodeRecords) + differencesNoTextShows,
			recordCount: layout.recordCount,
			treePlaceCount: comparisons.map(\.treePlaceCount).reduce(0, +),
			treeForcers: [],
		)
		report.comparedTexts = texts
		report.differencesNoTextShows = differencesNoTextShows
		report.writesSharedPlaceOnce = layout.writesSharedPlaceOnce
		return report
	}

	/// The ways the code laid out from node records, `nodeRecords`, differs from the tree's, `tree`, as texts: each function
	/// the two declare in different bodies (`NodeRecordsObservation.enclosingFunctionDifferences(tree:nodeRecords:)`), then
	/// that the texts differ at all; none where they are equal.
	static func textDifferences(tree: String, nodeRecords: String) -> [String] {
		guard tree != nodeRecords else { return [] }
		return NodeRecordsObservation.enclosingFunctionDifferences(tree: tree, nodeRecords: nodeRecords) + ["root: the code laid out from node records differs from the tree’s"]
	}

	/// A tree's planned code, and each comparison of its root body with node records' (`treeCode(of:besideRecordsBody:)`).
	private typealias PlannedTree = (code: GeneratedCode, comparisons: [(differences: [String], treePlaceCount: Int)])

	/// The plan of `tree`'s code, and, for each time it laid out the root's body, each way that body differs from
	/// `recordsBody`, node records' root body, and how many places it holds (`NodeRecordsObservation.differences(between:and:)`).
	private static func treeCode(of tree: ScopeGenerator, besideRecordsBody recordsBody: [GeneratedCode]) async throws -> PlannedTree {
		let (stream, continuation) = AsyncStream.makeStream(of: (differences: [String], treePlaceCount: Int).self)
		let code = try await NodeRecordsObservation.$rootBodyObserver.withValue(TaskLocalFunction { treeBody in
			continuation.yield(NodeRecordsObservation.differences(between: treeBody, and: recordsBody))
		}) {
			try await tree.generatePlan()
		}
		continuation.finish()
		var comparisons = [(differences: [String], treePlaceCount: Int)]()
		for await comparison in stream {
			comparisons.append(comparison)
		}
		return (code, comparisons)
	}

	/// The extension that declares `instantiable`'s generated initializer, its body laid out from `body`, node records'
	/// root body; empty for a root with nothing to build, for which the tree generates nothing too; `nil` where the engine
	/// cannot lay out every statement of the body.
	static func laidOutRootCode(of instantiable: Instantiable, body: [GeneratedCode], cycleVariants: [CycleVariantRecord] = []) throws -> GeneratedCode? {
		guard let rootInitializer = try ScopeGenerator.rootInitializer(of: instantiable) else { return .empty }
		let censusRoot = instantiable.concreteInstantiable.asSource
		guard let hoisting = hoistingEveryRootFunction(of: body) else {
			TreeFallbackObservation.record(.notLaidOutStep("root functions not hoisted"), root: censusRoot)
			return nil
		}
		// A root whose cycle members are called by index is laid out from the per-type plan of its cycles.
		guard cycleVariants.isEmpty else {
			guard let statements = TypeKeyBody.statements(ofRootBody: body, variants: cycleVariants, hoisting: hoisting) else {
				if case let .failure(refusal) = TypeKeyBody.layOut(body, variants: cycleVariants, outerDeclarations: [], namesInScope: [], hoisting: hoisting) {
					TreeFallbackObservation.record(.notLaidOutStep("cycle plan statements: \(String(describing: refusal).prefix { $0 != "(" })"), root: censusRoot)
				}
				return nil
			}
			return rootInitializer.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim)))
		}
		// A statement the engine cannot lay out would be copied as its text, which a node records place does not hold, so
		// every loop of builders is laid out, as a mock's are, where the tree keeps the path key's body for one written once.
		guard body.allSatisfy(\.statementsAreLaidOutByTypeKey) else {
			TreeFallbackObservation.record(.notLaidOutStep("statement not laid out by type key"), root: censusRoot)
			return nil
		}
		guard let statements = TypeKeyBody.statements(ofRootBody: body, laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true, hoisting: hoisting) else {
			var censusLayout = TypeKeyLayout()
			censusLayout.declareOuter([])
			if case let .failure(refusal) = TypeKeyBody.layOut(body, in: &censusLayout, laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true, hoisting: hoisting) {
				TreeFallbackObservation.record(.notLaidOutStep("root body statements: \(String(describing: refusal).prefix { $0 != "(" }) \(censusLayout.censusPlacementRefusal)"), root: censusRoot)
			} else {
				TreeFallbackObservation.record(.notLaidOutStep("root body statements: no refusal"), root: censusRoot)
			}
			return nil
		}
		return rootInitializer.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim)))
	}

	/// The root functions `body`, a root's body laid out from node records, reaches, or `nil` where the root keeps one of them
	/// in place: two root functions of one name that the root cannot declare once (`RootFunctionHoisting`) leave the
	/// statements that hold them to the path key's code, whose text a node records place does not hold, so the root keeps
	/// its tree.
	private static func hoistingEveryRootFunction(of body: [GeneratedCode]) -> RootFunctionHoisting.Hoisting? {
		let hoisting = RootFunctionHoisting.hoisting(body, indentation: TypeKeyBody.rootStatementIndentation)
		guard hoisting.rootFunctionNames.isSubset(of: hoisting.declaredNames) else { return nil }
		return hoisting
	}

	/// The code of `rootInfo` laid out from `nodeRecords`, its world's records, where `NodeRecordsObservation.laysOutRoots`
	/// is on: a seam's own root's initializers written around its body, or a root's initializer, or `nil` where the engine
	/// cannot lay every statement out. Read alike whether or not a test observes node records.
	/// - Throws: What a seam's initializers' arguments throw, as its tree's construction of the same place throws it.
	private static func laidOutCode(of rootInfo: RootScopeInfo, nodeRecords: NodeRecords) throws -> GeneratedCode? {
		if let ownSeamRoot = rootInfo.ownSeamRoot {
			try laidOutSeamRootCode(of: rootInfo.instantiable, seamRoot: ownSeamRoot, nodeRecords: nodeRecords)
		} else {
			// Only the root's initializer's argument list throws here, which it never does: the visitor keeps only an
			// initializer that fulfills the type's dependencies (`InstantiableVisitor`'s `isValid(forFulfilling:)`), so
			// generation never throws `Initializer.GenerationError` (`ErrorReportingSites`).
			try laidOutRootCode(of: rootInfo.instantiable, body: nodeRecords.rootBody, cycleVariants: nodeRecords.cycleVariants)
		}
	}

	/// The world of `rootInfo`, a seam's own root built from `rootScope`, as node records read it: handed its parameters
	/// (`SeamTree.rootDeclarations`), which no world of the module's set holds.
	static func ownSeamRootWorld(of rootInfo: RootScopeInfo, rootScope: ConstructionScope) -> TypeFactsGraph {
		ownSeamRootWorld(rootScope: rootScope, rootDeclarations: rootInfo.seamTree?.rootDeclarations ?? [])
	}

	/// The world of a seam's own root, `rootScope`, whose root is handed `rootDeclarations` (`RootScopeInfo.SeamTree.rootDeclarations`).
	static func ownSeamRootWorld(rootScope: ConstructionScope, rootDeclarations: [Property]) -> TypeFactsGraph {
		TypeFactsGraph(root: rootScope, forMockGeneration: false, rootDeclarations: rootDeclarations)
	}

	/// The `@Sendable` captures of `seam`'s own root, `rootScope`, whose tree's root is `seamRoot`, folded from its world
	/// (`WorldCaptureFold`): what its generated initializer hands its body is declared above the root.
	static func ownSeamRootCaptures(of seam: Instantiable, seamRoot: ScopeGenerator.SeamRoot, rootScope: ConstructionScope) -> [ScopeGenerator.NonSendableWrapperCapture] {
		let seamTree = RootScopeInfo.SeamTree(seam: seam, seamRoot: seamRoot, namesBoundForBuilders: [])
		return WorldCaptureFold.captures(
			in: ownSeamRootWorld(rootScope: rootScope, rootDeclarations: seamTree.rootDeclarations),
			rootDeclarations: seamRoot.captureDeclarations(of: seam),
			mockBoundProperties: nil,
		)
	}

	/// The code of `rootInfo`, a seam's own root whose tree's root is `ownSeamRoot`, laid out from its world's node records,
	/// or `nil` where they refuse its world or the engine cannot lay every statement out.
	private static func laidOutOwnSeamRootCode(of rootInfo: RootScopeInfo, ownSeamRoot: ScopeGenerator.SeamRoot, declaredTypeNames: DeclaredTypeNames) throws -> GeneratedCode? {
		guard let rootScope = rootInfo.rootScope else { return nil }
		let seamTree = rootInfo.seamTree
		let world = ownSeamRootWorld(of: rootInfo, rootScope: rootScope)
		// Anything the records throw keeps the root's tree, which reports the world's errors (`NodeRecords.refusingWhatRecordsThrow(_:)`).
		guard case let .success(code) = try NodeRecords.refusingWhatRecordsThrow({ () throws -> GeneratedCode? in
			try laidOutSeamRootCode(of: rootInfo.instantiable, seamRoot: ownSeamRoot, nodeRecords: NodeRecords(world: world, seamTree: seamTree, seamHoles: seamTree.map { $0.makeSeamHoles() }, declaredTypeNames: declaredTypeNames))
		}) else { return nil }
		return code
	}

	/// The initializers and guard enum of `instantiable`, a seam this module generates, written around its tree's body laid
	/// out from `nodeRecords`, its own root's records, or `nil` where the engine cannot lay out every statement of it.
	static func laidOutSeamRootCode(of instantiable: Instantiable, seamRoot: ScopeGenerator.SeamRoot, nodeRecords: NodeRecords) throws -> GeneratedCode? {
		// Only a seam’s tree declares its local functions `@inline(never)` (`LocalFunctionInlining`).
		try LocalFunctionInlining.$isNeverInlined.withValue(true) { () throws -> GeneratedCode? in
			let declarations = ScopeGenerator.seamRootBodyDeclarations(of: instantiable, seamRoot: seamRoot)
			guard let hoisting = hoistingEveryRootFunction(of: nodeRecords.rootBody) else { return nil }
			// A root whose cycle members are called by index is laid out from the per-type plan of its cycles, as a root's is
			// (`laidOutRootCode(of:body:cycleVariants:)`).
			let laidOutStatements: [GeneratedCode]? = if nodeRecords.cycleVariants.isEmpty {
				nodeRecords.rootBody.allSatisfy(\.statementsAreLaidOutByTypeKey)
					? TypeKeyBody.statements(ofRootBody: nodeRecords.rootBody, outerDeclarations: declarations.outerDeclarations, namesInScope: declarations.namesInScope, laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true, hoisting: hoisting)
					: nil
			} else {
				TypeKeyBody.statements(ofRootBody: nodeRecords.rootBody, variants: nodeRecords.cycleVariants, outerDeclarations: declarations.outerDeclarations, namesInScope: declarations.namesInScope, hoisting: hoisting)
			}
			guard let statements = laidOutStatements else { return nil }
			return try .text(ScopeGenerator.seamRootCode(
				of: instantiable,
				seamRoot: seamRoot,
				narrowestTierStatements: statements,
				unavailableProperties: [],
				typesDeclaredEscaping: nodeRecords.rootTypesDeclaredEscaping,
				loopLevelsTypesInTree: nodeRecords.loopLevelsTypesInTree,
			))
		}
	}
}

extension DependencyTreeGenerator {
	/// Builds into `typeFacts` the world of each of `roots` that a step after its tree reads, and counts each such step
	/// among the world's readers, so the frozen set gives the world up once the last of them has read it: the plan of a
	/// root's code where a test observes node records, or roots are laid out from them
	/// (`plannedRootCode(of:typeFacts:declaredTypeNames:)`), which a seam's own root reads no world of the set for; the
	/// report of what node records refuse of a seam world's root (`nodeRecordRefusal(ofSeamWorldRoot:typeFacts:declaredTypeNames:)`);
	/// and the fill findings a test compares, which read a world only where a step built one. A world the root's step
	/// before its tree built already (`nodeRecordsLayout`) is not built again. Run in the serial phase, before the set is
	/// frozen.
	static func buildWorldsReadAfterTrees(of roots: [RootScopeInfo], into typeFacts: inout TypeFactsModuleSet.Builder) {
		for root in roots {
			guard let rootScope = root.rootScope else { continue }
			if plansCodeFromWorld(of: root) {
				typeFacts.read(rootedAt: rootScope, forMockGeneration: false, by: .plannedCode)
			}
			if RootScopeInfo.keepsRootScopes, root.treeForcers.contains(.seamWorld) {
				typeFacts.read(rootedAt: rootScope, forMockGeneration: false, by: .refusalReport)
			}
			if FillFindingsObservation.boundObserver != nil, root.scopeGenerator != nil, root.ownSeamRoot == nil {
				typeFacts.readIfHeld(rootedAt: rootScope, forMockGeneration: false, by: .fillFindings)
			}
		}
	}

	/// Whether the plan of `root`'s code reads its world from the module's type facts
	/// (`plannedTreeCode(of:scopeGenerator:typeFacts:declaredTypeNames:)`): a root whose code its tree plans, where a test
	/// observes node records or roots are laid out from them, and that is no seam's own root, which is handed its
	/// parameters instead.
	private static func plansCodeFromWorld(of root: RootScopeInfo) -> Bool {
		switch root.built {
		case .tree:
			(NodeRecordsObservation.observer != nil || NodeRecordsObservation.laysOutRoots) && root.ownSeamRoot == nil
		case .nodeRecords, .perType:
			false
		}
	}
}
