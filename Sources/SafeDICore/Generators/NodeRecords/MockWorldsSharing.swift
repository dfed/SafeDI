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

/// The mock worlds' pre-pass: what a module's mock generation decides once, before it lowers any mock root, where
/// `NodeRecordsObservation.sharesMockWorlds` is on and the module has two mock roots or more. It holds the worlds'
/// table and shared graph (`MockWorldsTable`, `MockWorldsSharedGraph`), the rows of the shared graph made with each
/// world's names (`MockWorldsRows`), what each world pins (`TypeFactsMockRootPins`, its frontier read from the pin
/// columns the module folds once, `MockWorldsPinColumns`), and the complete names of each mock root left unbuilt
/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`), which that root's lowering reads rather than naming the root again.
/// A root that keeps its generator tree is named from its world too where its world names it
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:)`), though its lowering still reads the names its walk
/// computes; where its world does not, its world takes no row (`MockWorldSharingReport.BuiltWholeReason.rootKeepsTree`).
///
/// Immutable and `Sendable`: the driver builds it on one task and hands it to every root's lowering through the closure
/// that lowers the roots. It holds the shared graph, every row's record, every world's top graph and pins, and the rows'
/// configuration records with no entry for as long as `generateMockCode` keeps it: one module's mock generation. The
/// driver fills a copy of those records once every root is lowered (`MockWorldsConfigurationRecords`).
struct MockWorldsSharing: Sendable {
	/// One mock root's world, as the pre-pass is handed it.
	struct World: Sendable {
		let mockedType: TypeDescription
		/// The root of the world (`MockWorldRoot.scope`).
		let root: ConstructionScope
		/// The root's complete names, or `nil` for a root that keeps its generator tree and its world does not name.
		let names: UnbuiltMockRootNames?
		/// What the root's level is lowered from, `nil` exactly where `names` is: the mocked type's declaration and the
		/// `mock()` signature its world's names lower.
		let level: Level?

		struct Level: Sendable {
			let instantiable: Instantiable
			let signature: MockLowering.RootSignature
		}
	}

	/// - Parameter worlds: Every mock root's world, in the order the module lowers its mock roots.
	init(worlds: [World]) {
		let table = MockWorldsTable(worlds: worlds.map { (mockedType: $0.mockedType, root: $0.root) })
		let shared = MockWorldsSharedGraph(table: table)
		rootTableDeclarations = (0..<table.worldCount).map(table.rootDeclaration(ofWorld:))
		self.worlds = worlds
		self.shared = shared
		// What each world pins, from its top graph, each frontier standing for its shared subtree with what the pin columns
		// fold beneath it once for the module, which the top graph's frontier rows carry.
		pinsByWorld = shared.worlds.map { world in
			TypeFactsMockRootPins(
				graph: world.topGraph.graph,
				root: 0,
				edgeIsFill: world.topGraph.edgeFacts.map(\.isFill),
				requiredSetsBeneath: world.topGraph.frontierRequiredSetsBeneath(of:),
				countingWorkAs: .findingMockRootPins,
			)
		}
		var namesByMockedType = [TypeDescription: UnbuiltMockRootNames]()
		var indexByMockedType = [TypeDescription: Int]()
		var outerDeclarationsByWorld = [[Property]?]()
		var rootBindingsByWorld = [[Property]]()
		for (index, (world, sharedWorld)) in zip(worlds, shared.worlds).enumerated() {
			namesByMockedType[world.mockedType] = world.names
			indexByMockedType[world.mockedType] = index
			// Read from the world's top graph, which holds the root's level, never from the world built whole.
			let outerDeclarations = world.level.map { level in
				MockLowering.rootLevelDeclarations(of: level.instantiable, signature: level.signature, rootLevelNodes: MockLowering.rootLevelNodes(ofWorld: sharedWorld.topGraph)).outerDeclarations
			}
			outerDeclarationsByWorld.append(outerDeclarations)
			// What the root binds before its nodes, from the same level and the names it binds apart there.
			var namedTopGraph = sharedWorld.topGraph
			if let names = world.names?.names, let outerDeclarations {
				namedTopGraph.mockRootNames = names
				rootBindingsByWorld.append(NodeRecords.mockRootBindings(outerDeclarations: outerDeclarations, in: namedTopGraph))
			} else {
				rootBindingsByWorld.append([])
			}
		}
		let rows = MockWorldsRows(shared: shared, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: rootBindingsByWorld)
		self.rows = rows
		configurations = MockWorldsConfigurationRecords(rows: rows)
		self.namesByMockedType = namesByMockedType
		self.indexByMockedType = indexByMockedType
		self.outerDeclarationsByWorld = outerDeclarationsByWorld
	}

	/// What a clean world's lowering reads of the pre-pass (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`):
	/// the world's top graph, its calls into the shared graph, the module's rows, the row the world takes of each shared
	/// variant, and the module's configuration records as the pre-pass made them, which the lowering reads without
	/// filling (`MockWorldsConfigurationRecords.frontier(rowByVariant:)`). It holds the top graph and refers to the
	/// module's rows and records, for as long as the root's lowering keeps it.
	struct CleanWorld: Sendable {
		/// The world's top graph (`MockWorldsSharedGraph.World.topGraph`), its names those of no root yet: the lowering
		/// gives it the root's.
		let topGraph: TypeFactsGraph
		let frontierCalls: [MockWorldsSharedGraph.FrontierCall]
		let rows: MockWorldsRows
		/// The row the world takes of each shared variant (`MockWorldsRows.rowOfVariantByWorld`).
		let rowOfVariant: [Int32?]
		let configurations: MockWorldsConfigurationRecords
		/// What the world's records are declared inside, read from its top graph (`MockWorldsSharing.outerDeclarations(ofMockedType:)`).
		let outerDeclarations: [Property]

		/// The row each variant of the top graph takes, `nil` for a variant of the world's own.
		var rowByVariant: [Int32?] {
			var rowByVariant = [Int32?](repeating: nil, count: topGraph.variantCount)
			for call in frontierCalls {
				rowByVariant[Int(call.frontierVariant)] = rowOfVariant[Int(call.sharedVariant)]
			}
			return rowByVariant
		}
	}

	/// The world of `mockedType`'s root where the pre-pass decides it clean (`reasonWorldIsBuiltWhole(ofWorld:)` is `nil`),
	/// else `nil`: its lowering lays it out from its top graph and its rows, and builds no world whole.
	func cleanWorld(ofMockedType mockedType: TypeDescription) -> CleanWorld? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) == nil, let outerDeclarations = outerDeclarations(ofMockedType: mockedType) else { return nil }
		return CleanWorld(topGraph: shared.worlds[index].topGraph, frontierCalls: shared.worlds[index].frontierCalls, rows: rows, rowOfVariant: rows.rowOfVariantByWorld[index], configurations: configurations, outerDeclarations: outerDeclarations)
	}

	/// Why the world at `index` is built whole, read from the pre-pass alone, or `nil` where it is clean: what its own graph
	/// holds first, a hole and then a cycle through its root, since either keeps the table from sharing anything of the
	/// world whatever names it has (`MockWorldsTable`), a hole before a root that keeps its tree by ruling; then a root that
	/// keeps its tree and its world does not name, which holds no names to take rows with; then the table's reason
	/// (`MockWorldsSharedGraph.World.builtWholeReason`), a fact of the world's calls into the shared graph; then calls of a
	/// shared declaration that answer a label read only if available apart (`MockWorldParents.answersALabelApart`), which
	/// the world built whole refuses at a variant no row reads at; and last a shared
	/// variant the world reaches that has no row, the world's own rows and those they call. A refusal of node records at a
	/// declaration beneath the world's frontier is a row's (`MockWorldsRows.NoRowReason.refused`), so it is the last reason;
	/// one at a declaration of the world's own is the clean records' (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:outerDeclarations:)`),
	/// whose lowering then builds the world whole.
	func reasonWorldIsBuiltWhole(ofWorld index: Int) -> MockWorldSharingReport.BuiltWholeReason? {
		let sharedWorld = shared.worlds[index]
		let topGraph = sharedWorld.topGraph
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.kind(of: $0) == .hole }) else { return .rootReachesHole }
		// The root's own declaration is on no cycle of its graph: a cycle through the root runs through a declaration that
		// builds the root's type again.
		let rootType = topGraph.scope(of: topGraph.rootDeclaration).instantiable.concreteInstantiable
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.isOnCycle($0) && topGraph.scope(of: $0).instantiable.concreteInstantiable == rootType }) else { return .rootOnCycle }
		guard worlds[index].names != nil else { return .rootKeepsTree }
		if let reason = sharedWorld.builtWholeReason {
			return reason
		}
		// The world built whole refuses a variant whose calls answer a label apart, which no row's record sees.
		guard !rows.answersALabelApartByWorld[index] else { return .answersOnlyIfAvailableLabelApart }
		// A node of the top graph built in a `@Sendable` function of its own is refused, built whole, where a child of it
		// builds children or has another parent (`NodeRecords.mockSendableRefusals(of:in:)`), which the top graph cannot
		// tell of a child it calls into the shared graph: that child's edges and its shared parents are the shared graph's.
		var isFrontier = [Bool](repeating: false, count: topGraph.declarationCount)
		for call in sharedWorld.frontierCalls {
			isFrontier[Int(topGraph.declaration(of: call.frontierVariant))] = true
		}
		for declaration in 0..<Int32(topGraph.declarationCount) where NodeRecords.isBuiltInSendableFunction(declaration, in: topGraph) && !topGraph.isOnCycle(declaration) {
			guard !topGraph.edges(from: declaration).contains(where: { isFrontier[Int($0)] }) else { return .sendableFunctionBuildsSharedSubtree }
		}
		// Every row the world takes, its frontier's and those they call, holds a record.
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var pending = sharedWorld.frontierCalls.map { rowOfVariant[Int($0.sharedVariant)] }
		var rowDeclarations = [Int32]()
		while let row = pending.popLast() {
			guard let row, case .success = rows.rows[Int(row)].content else { return .reachesSharedVariantThatIsNoRow }
			guard !isVisited[Int(row)] else { continue }
			isVisited[Int(row)] = true
			rowDeclarations.append(shared.graph.declaration(of: rows.rows[Int(row)].sharedVariant))
			pending += rows.rows[Int(row)].callees.map(Optional.some)
		}
		// The world built whole lays the places that build one type in one way out as one function, shared across their
		// labels and wrapper kinds (`TypeKeyBody`), where a clean world lays a row out as the row's own and names its
		// function apart: a world that builds a type in one way at a declaration of a row it takes and at another is built
		// whole, where the two take two labels or either is built in a function of its own. A constant whose type takes
		// nothing is built in line under one label, so it counts only beside another label.
		var placesByBuiltAlike = [BuiltAlike: (label: String, isBuiltInFunction: Bool)]()
		func buildsAlikeApart(_ declaration: DeclarationID, in graph: TypeFactsGraph, inserting: Bool) -> Bool {
			let key = BuiltAlike(declaration, in: graph)
			let label = graph.property(of: declaration)?.label ?? ""
			let isBuiltInFunction = graph.kind(of: declaration) != .constant || !graph.scope(of: declaration).instantiable.dependencies.isEmpty
			if let existing = placesByBuiltAlike[key] {
				return existing.label != label || existing.isBuiltInFunction || isBuiltInFunction
			}
			if inserting {
				placesByBuiltAlike[key] = (label, isBuiltInFunction)
			}
			return false
		}
		for declaration in rowDeclarations {
			guard !buildsAlikeApart(declaration, in: shared.graph, inserting: true) else { return .buildsTypeAlikeInRowAndElsewhere }
		}
		for declaration in 1..<Int32(topGraph.declarationCount) where !isFrontier[Int(declaration)] {
			guard !buildsAlikeApart(declaration, in: topGraph, inserting: false) else { return .buildsTypeAlikeInRowAndElsewhere }
		}
		return nil
	}

	/// What the world built whole's type key reads first of a place (`TypeKeyBody`): the type it builds and its
	/// construction, whatever wrapper holds it.
	private struct BuiltAlike: Hashable {
		let builtType: TypeDescription
		let construction: TypeFactsConstruction

		init(_ declaration: DeclarationID, in graph: TypeFactsGraph) {
			builtType = graph.scope(of: declaration).instantiable.concreteInstantiable
			construction = graph.construction(of: declaration)
		}
	}

	/// Every world, in the order the module lowers its mock roots.
	let worlds: [World]
	/// The worlds' shared graph.
	let shared: MockWorldsSharedGraph
	/// The rows of the shared graph, made with each world's names.
	let rows: MockWorldsRows
	/// The configuration records of the rows, with no entry yet: the module's one set, which the driver fills serially
	/// once every root is lowered (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`).
	let configurations: MockWorldsConfigurationRecords
	/// Each world's root by its table ID, which a shared declaration's parent names (`MockWorldsSharedGraph.Parent.top`).
	let rootTableDeclarations: [Int32]
	/// What each world pins (`TypeFactsMockRootPins`), from its top graph and the mock worlds' pin columns
	/// (`MockWorldsPinColumns`), in the order of `worlds`. Read today only where a test observes the sharing, which
	/// compares it with the world built whole.
	let pinsByWorld: [TypeFactsMockRootPins]

	/// The complete names of the root of `mockedType`'s world, `nil` for a root that keeps its generator tree and its world
	/// does not name.
	func names(ofMockedType mockedType: TypeDescription) -> UnbuiltMockRootNames? {
		namesByMockedType[mockedType]
	}

	/// What the body of the mock of `mockedType` is declared inside, the root's bindings around the receives its level binds
	/// again (`MockLowering.rootLevelDeclarations(of:signature:rootLevelNodes:)`), read from its world's top graph with no
	/// world built whole; `nil` where its world does not name its root. A clean world's records are declared inside it
	/// (`CleanWorld.outerDeclarations`).
	func outerDeclarations(ofMockedType mockedType: TypeDescription) -> [Property]? {
		indexByMockedType[mockedType].flatMap { outerDeclarationsByWorld[$0] }
	}

	/// Each world's outer declarations (`outerDeclarations(ofMockedType:)`), in the order of `worlds`.
	let outerDeclarationsByWorld: [[Property]?]

	private let namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
	let indexByMockedType: [TypeDescription: Int]
}

extension DependencyTreeGenerator {
	/// The mock worlds' pre-pass of a module (`MockWorldsSharing`), or `nil` where `NodeRecordsObservation.sharesMockWorlds`
	/// is off or the module has fewer than two mock roots. The worlds are the roots left unbuilt, each named here, and the
	/// roots that keep their trees, each with its tree's world root, named here where `treeMockRootsNamedFromWorld` holds
	/// the root its world names (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:)`), in type order, the order
	/// the module lowers its mock roots. `treeRootRefusals` holds why each root that keeps its tree does, and
	/// `promotedReceivedByType` what each root left unbuilt binds of what its trees receive (`PromotedMockRoot.allReceived`),
	/// both only where a test observes the roots' names from facts (`MockRootNamesFromFactsObservation`), whose report is
	/// made here, naming each clean root again from its top graph with `flatParameterMockDefaults`.
	static func mockWorldsSharing(
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeWorldRootsByType: [TypeDescription: ConstructionScope],
		treeMockRootsNamedFromWorld: [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)],
		treeRootRefusals: [TypeDescription: UnbuiltMockRoot.Refusal],
		promotedReceivedByType: [TypeDescription: Set<Property>],
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
	) -> MockWorldsSharing? {
		guard NodeRecordsObservation.sharesMockWorlds, unbuiltMockRoots.count + treeWorldRootsByType.count >= 2 else { return nil }
		var worlds = unbuiltMockRoots.map { instantiable, unbuilt in
			MockWorldsSharing.World(
				mockedType: instantiable.concreteInstantiable,
				root: unbuilt.worldRoot.scope,
				names: unbuilt.completeNames(of: instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames),
				level: MockWorldsSharing.World.Level(instantiable: instantiable, signature: unbuilt.signature),
			)
		}
		for (mockedType, root) in treeWorldRootsByType {
			let named = treeMockRootsNamedFromWorld[mockedType]
			worlds.append(MockWorldsSharing.World(
				mockedType: mockedType,
				root: root,
				names: named.map { $0.named.completeNames(of: $0.instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames) },
				level: named.map { MockWorldsSharing.World.Level(instantiable: $0.instantiable, signature: $0.named.signature) },
			))
		}
		let sharing = MockWorldsSharing(worlds: worlds.sorted { $0.mockedType < $1.mockedType })
		// Where a test compares the roots' names with those read from per-type facts, every root left unbuilt is named here.
		if let observer = MockRootNamesFromFactsObservation.observer {
			observer(MockRootNamesFromFactsReport(
				sharing: sharing,
				unbuiltMockRoots: unbuiltMockRoots,
				treeRootRefusals: treeRootRefusals,
				topGraphNaming: MockRootNamesFromFactsReport.TopGraphNaming(
					promotedReceivedByType: promotedReceivedByType,
					flatParameterMockDefaults: flatParameterMockDefaults,
					cycleEdges: cycleEdges,
					sendableConfigurationTypeNames: sendableConfigurationTypeNames,
				),
			))
		}
		return sharing
	}
}
