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

extension TypeFactsGraph {
	/// A call into the mock worlds' shared graph from a mock world's own graph, by value, since the two graphs number
	/// their reads, labels, properties and answers apart: the declaration called, the family and `@Sendable` mark of the
	/// caller's call, and the key the call hands each read of the declaration from above. The shared graph interns each
	/// key as its own (`init(roots:forMockGeneration:mockRootNames:seeds:)`).
	struct Seed: Hashable, Sendable {
		/// A read by value: its channel, and the label it asks about where it asks about one.
		struct Read: Hashable, Sendable {
			let channel: ReadChannel
			let label: String?
		}

		/// A key that names an answer, by value: its text and what the answers fold reads of it.
		struct Answer: Hashable, Sendable {
			let text: String
			let isBeingBuilt: Bool
			let isMadeAgain: Bool
			/// The declared kind's position among `Property.PropertyType.allCases`, which is not `Sendable`.
			let kindPosition: Int
			/// The declaration that answers, `nil` for an answer of none.
			let property: Property?
			let isInReadForm: Bool

			var kind: Property.PropertyType {
				Property.PropertyType.allCases.first { OnlyIfAvailableForm.position(of: $0) == kindPosition } ?? .constant
			}
		}

		/// A read's key: one of the keys that name no answer (none, and the optional parameters' keys), or an answer's.
		enum Key: Hashable, Sendable {
			case parameter(Int32)
			case answer(Answer)
		}

		struct Entry: Hashable, Sendable {
			let read: Read
			let key: Key
		}

		/// The outcome the caller's graph found for one read of the variant it calls (`TypeFactsOutcomes`), by its form
		/// alone: a statement of the caller's root body is the statement that binds the read's label in the answer its key
		/// names, whichever world's root it is, so two worlds whose roots each bind it offer one statement.
		struct Outcome: Hashable, Sendable {
			let form: TypeFactsOutcome

			/// The class the shared graph's variants are told apart by (`TypeFactsVariants.OfferedClass`).
			var offeredClass: TypeFactsVariants.OfferedClass {
				switch form {
				case .none:
					.nothing
				case .captured, .readBeforeSendableFunction:
					.rootStatement
				case .parameter:
					.parameter
				case .keysVariant:
					.unclassed
				}
			}
		}

		let declaration: TypeFactsDeclaration
		let family: VariantFamily
		let buildsInSendableFunction: Bool
		/// One entry per read of the declaration from above, in the caller's read order.
		let keys: [Entry]
		/// One outcome per entry of `keys`.
		let outcomes: [Outcome]
	}

	/// What a call of `variant` hands it, by value: the seed the shared graph starts the variant's body from where this
	/// world's own graph makes the call.
	func seed(of variant: Int) -> Seed {
		let node = Int(variants.node(of: variant))
		var entries = [Seed.Entry]()
		let seedOutcomes = outcomes.forms(of: Int32(variant)).map(Seed.Outcome.init(form:))
		for (position, key) in variants.keys(of: variant).enumerated() {
			let read = readTable[Int(readColumn[Int(readOffsets[node]) + position])]
			let seedRead = Seed.Read(channel: read.channel, label: read.label >= 0 ? labelTexts[Int(read.label)] : nil)
			guard key >= 0 else {
				entries.append(Seed.Entry(read: seedRead, key: .parameter(key)))
				continue
			}
			let answer = Int(key)
			entries.append(Seed.Entry(read: seedRead, key: .answer(Seed.Answer(
				text: answerTexts[answer],
				isBeingBuilt: answerIsBeingBuilt[answer],
				isMadeAgain: answerIsMadeAgain[answer],
				kindPosition: answerKindPositions[answer],
				property: answerProperties[answer] >= 0 ? propertyTable[Int(answerProperties[answer])] : nil,
				isInReadForm: answerIsInReadForm[answer],
			))))
		}
		return Seed(declaration: graph.nodes[node], family: variants.family(of: variant), buildsInSendableFunction: variantBuildsInSendableFunction[variant], keys: entries, outcomes: seedOutcomes)
	}

	/// The outcomes each seed offers the variant it is, in that variant's read order, matched to the seed's entries by
	/// read: a statement is the one that binds the read's label in the answer its key names (`Seed.Outcome`), one
	/// statement of the shared graph's for every world that offers it.
	static func seedOutcomes(of seeds: [Seed], variants: TypeFactsVariants, readTable: [Read], labels: [String], readColumn: [Int32], readOffsets: [Int32]) -> [(variant: Int32, outcomes: [TypeFactsOutcomes.Outcome])] {
		var statements = TypeFactsInterner<Seed.Entry>()
		return zip(seeds, variants.seedVariants).map { seed, variant in
			var offeredByRead = [Seed.Read: (entry: Seed.Entry, outcome: Seed.Outcome)]()
			for (entry, outcome) in zip(seed.keys, seed.outcomes) {
				offeredByRead[entry.read] = (entry, outcome)
			}
			let node = Int(variants.node(of: Int(variant)))
			let offered = readColumn[Int(readOffsets[node])..<Int(readOffsets[node + 1])].map { readID -> TypeFactsOutcomes.Outcome in
				let read = readTable[Int(readID)]
				guard let (entry, outcome) = offeredByRead[Seed.Read(channel: read.channel, label: read.label >= 0 ? labels[Int(read.label)] : nil)] else { return .none }
				return switch outcome.form {
				case .none:
					.none
				case .parameter:
					.parameter
				case .keysVariant:
					.keysVariant
				// A statement of the caller's world, read before a `@Sendable` function or not: whether the variant reads it
				// before one is the shared graph's to decide, from the variant's family, as for any statement it is offered.
				case .captured, .readBeforeSendableFunction:
					.statement(statements.id(of: entry))
				}
			}
			return (variant, offered)
		}
	}
}

extension TypeFactsGraph {
	/// A frontier's rows: what a declaration of the shared graph's subtree reads from above it and holds beneath it, by
	/// value, which a mock world's top graph, holding the declaration as a leaf, takes as its own (`init(topOf:…)`). Each
	/// row is the one the shared graph computed, after the declarations of the subtree hid what they hide.
	struct FrontierRows: Sendable {
		/// A form of a label the subtree reads only if available from above.
		struct FormRead: Hashable, Sendable {
			let label: String
			/// The kind's position among `Property.PropertyType.allCases`, which is not `Sendable`.
			let kindPosition: Int
		}

		let required: [Property]
		let onlyIfAvailable: [Property]
		let onlyIfAvailableUnwrappedIncludingRequired: [Property]
		let requiredAliasFulfilling: [Property]
		let typesBeneath: [TypeDescription]
		let typesDeclaredEscaping: [TypeDescription]
		let reads: [Seed.Read]
		let formsRead: [FormRead]
		/// Whether the declaration builds a child with an override of its own, which makes its override a configuration
		/// (`NodeRecords.buildsMockChildWithOverride(_:in:)`): a fact of the shared graph, which every world's top graph,
		/// holding the declaration as a leaf, reads rather than its own empty edges.
		let buildsMockChildWithOverride: Bool
		/// What a mock root's tree names (`MockTreeNamesFromWorld.treeNames(of:world:declarationVisits:)`) read of the
		/// declaration's subtree, the declaration itself included, which the shared graph computes once for every world
		/// (`MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf:labelsDeclaredAbove:declarationVisits:)`): empty in the shared graph's own
		/// rows, which are made before it, and set on the rows each top graph takes (`MockWorldsSharedGraph`).
		var treeNames = TreeNames()

		/// What a mock root's tree names read beneath a frontier: its builder function names, declared labels, properties
		/// bound to `nil` and uncovered dependencies, each by reference, through the frontier's shared declaration
		/// (`MockWorldsTreeNameLists`, `MockWorldsUnavailableRuns`, `MockWorldsUncoveredRuns`), since what a root reads of each
		/// is a union over the subtree, and each flag of an uncovered dependency is a run of its own, so that no world walks
		/// the subtree again and no shared declaration holds a copy of what lies beneath it.
		struct TreeNames: Sendable {
			/// The declaration's position in the mock worlds' shared graph built for its rows, from which a root's tree names
			/// read what lies beneath the frontier (`MockWorldsTreeNameListReader`). `nil` in the shared graph's own rows,
			/// which are made before it.
			var sharedDeclaration: DeclarationID?
		}

		/// The labels and read sets of the required receives beneath the declaration, down to a declaration of each label,
		/// as the mock worlds' pin columns fold them (`MockWorldsPinColumns`): what a world's pins meet beneath its frontier.
		/// Empty in the shared graph's own rows; the top graphs are handed them with the rows.
		var requiredSetsBeneath = [MockWorldsPinColumns.RequiredSet]()
	}

	/// A mock world's top graph: the world's graph from `root`, in which each declaration `frontierRows` gives rows of is a
	/// leaf whose subtree is the mock worlds' shared graph's (`MockWorldsSharedGraph`). Its variants of a frontier are the
	/// calls the world makes into the shared graph, keyed as the world built whole keys them.
	init(topOf root: ConstructionScope, forMockGeneration: Bool, frontierRows: (TypeFactsDeclaration) -> FrontierRows?) {
		self.init(
			roots: [TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)],
			forMockGeneration: forMockGeneration,
			mockRootNames: MockRootNames(),
			seeds: nil,
			frontierRows: frontierRows,
		)
	}

	/// Each node's rows by value, from the shared graph's own rows.
	static func frontierRows(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		properties: [Property],
		types: [TypeDescription],
		labels: [String],
		reads: (table: [Read], rows: BitRows),
		forms: (table: [OnlyIfAvailableForm], rows: BitRows),
		receives: TypeFactsReceives,
		onlyIfAvailable: BitRows,
		onlyIfAvailableUnwrappedIncludingRequired: BitRows,
		typesBeneath: BitRows,
		typesDeclaredEscaping: BitRows,
		kinds: [TypeFactsKind],
	) -> [FrontierRows] {
		graph.nodes.indices.map { node in
			FrontierRows(
				required: receives.required.columns(inRow: node).map { properties[Int($0)] },
				onlyIfAvailable: onlyIfAvailable.columns(inRow: node).map { properties[Int($0)] },
				onlyIfAvailableUnwrappedIncludingRequired: onlyIfAvailableUnwrappedIncludingRequired.columns(inRow: node).map { properties[Int($0)] },
				requiredAliasFulfilling: receives.requiredAliasFulfilling.columns(inRow: node).map { properties[Int($0)] },
				typesBeneath: typesBeneath.columns(inRow: node).map { types[Int($0)] },
				typesDeclaredEscaping: typesDeclaredEscaping.columns(inRow: node).map { types[Int($0)] },
				reads: reads.rows.columns(inRow: node).map { readID in
					let read = reads.table[Int(readID)]
					return Seed.Read(channel: read.channel, label: read.label >= 0 ? labels[Int(read.label)] : nil)
				},
				formsRead: forms.rows.columns(inRow: node).map { formID in
					let form = forms.table[Int(formID)]
					return FrontierRows.FormRead(label: labels[Int(form.label)], kindPosition: form.kind)
				},
				buildsMockChildWithOverride: graph.edges(from: node).contains { child in
					NodeRecords.isChildWithOverride(kind: kinds[Int(child)], scope: graph.nodes[Int(child)].scope)
				},
			)
		}
	}
}

/// The mock worlds' shared graph: one `TypeFactsGraph` over the shareable declarations (`MockWorldsTable`) the module's
/// mock worlds call into, rooted at each world's frontier in turn, whose variants start from the worlds' calls into it
/// (`TypeFactsGraph.Seed`), so a body two worlds call with one key is one variant. It pins nothing and holds no place,
/// which the table's exclusions make true of every declaration in it, so it conforms as any world's graph does
/// (`NodeRecordSources`), with one root per seed.
///
/// Each world is built as a top graph (`TypeFactsGraph.init(topOf:forMockGeneration:frontierRows:)`): its own
/// declarations, and its frontier as leaves whose rows the shared graph gives by value. The shared graph is built twice:
/// once for its rows, which no seed changes and which the top graphs need, and once seeded with the calls the top graphs
/// make into it. Both builds grow with the shared declarations, never with the worlds that reach them; a later change can
/// split the graph's initializer so that its variants alone are found the second time. The mock worlds' pin columns
/// (`MockWorldsPinColumns`) are folded once, over the first build, and handed to the top graphs with the rows.
///
/// Per world it keeps the top graph, the calls the world makes into the shared graph, each from a variant of a frontier
/// of the top graph to the shared variant it lands on, and, for each shared declaration the world reaches, the parents
/// the world reaches it through, in the world's order: a top declaration by its table ID, a shared one by its position
/// in the shared graph.
///
/// Built only where a test observes the mock worlds' sharing. It holds the shared graph, each world's top graph, and the
/// worlds' calls and parents for as long as `generateMockCode` keeps it: one run's mock generation. The build of the
/// shared graph for its rows dies with the initializer.
struct MockWorldsSharedGraph: Sendable {
	/// - Parameter table: The module's mock worlds' table.
	init(table: MockWorldsTable) {
		var roots = [TypeFactsDeclaration]()
		var topByWorld = [Set<Int32>]()
		// Every label a top declaration declares, which a top graph's walk can hand down to a frontier.
		var labelsDeclaredAbove = Set<String>()
		for world in 0..<table.worldCount {
			roots.append(contentsOf: table.frontierDeclarations(ofWorld: world).map(table.declaration(ofID:)))
			topByWorld.append(Set(table.topDeclarations(ofWorld: world)))
			for id in table.topDeclarations(ofWorld: world) {
				labelsDeclaredAbove.formUnion(table.declaration(ofID: id).scope.instantiable.dependencies.map(\.property.label))
			}
		}
		let rowsGraph = TypeFactsGraph(roots: roots, forMockGeneration: true, mockRootNames: MockRootNames(), seeds: [])
		// What a root's tree names read beneath each shared declaration, in one pass over the rows' graph, for every world.
		var treeNamesDeclarationVisits = 0
		let treeNameLists = MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf: rowsGraph, labelsDeclaredAbove: labelsDeclaredAbove, declarationVisits: &treeNamesDeclarationVisits)
		self.treeNamesDeclarationVisits = treeNamesDeclarationVisits
		self.treeNameLists = treeNameLists
		uncoveredDependencyEntriesHeld = treeNameLists.uncoveredRuns.entriesHeld
		unavailablePropertyEntriesHeld = treeNameLists.unavailableRuns.entriesHeld
		// The pin columns are folded once, over the rows' build, and each frontier's rows carry its sets, which the top
		// graph's pins read where they meet the frontier.
		let pinColumns = MockWorldsPinColumns(shared: rowsGraph)
		let topGraphs = topByWorld.enumerated().map { world, top in
			TypeFactsGraph(topOf: table.declaration(ofID: table.rootDeclaration(ofWorld: world)).scope, forMockGeneration: true) { declaration in
				guard let id = table.declarationID(of: declaration), !top.contains(id), let node = rowsGraph.graph.index(of: declaration) else { return nil }
				var rows = rowsGraph.frontierRowsByNode[node]
				rows.treeNames.sharedDeclaration = DeclarationID(node)
				rows.requiredSetsBeneath = pinColumns.requiredSetsBeneath(sharedNode: node)
				return rows
			}
		}
		// Each top graph's node is a frontier where the table does not keep it in the world's own graph.
		let isFrontierByWorld = zip(topGraphs, topByWorld).map { world, top in
			world.graph.nodes.map { declaration in table.declarationID(of: declaration).map { !top.contains($0) } ?? false }
		}
		var seeds = [TypeFactsGraph.Seed]()
		var callsByWorld = [[(caller: Int32, edgeIndex: Int, callee: Int32, seed: Int)]]()
		for (topGraph, isFrontier) in zip(topGraphs, isFrontierByWorld) {
			var calls = [(caller: Int32, edgeIndex: Int, callee: Int32, seed: Int)]()
			for variant in 0..<topGraph.variants.count {
				let node = Int(topGraph.variants.node(of: variant))
				for (edgeIndex, callee) in topGraph.variants.callees(of: variant).enumerated() where isFrontier[Int(topGraph.graph.edgeTargets[topGraph.graph.edgeOffset(of: node) + edgeIndex])] {
					calls.append((Int32(variant), edgeIndex, callee, seeds.count))
					seeds.append(topGraph.seed(of: Int(callee)))
				}
			}
			callsByWorld.append(calls)
		}
		let graph = TypeFactsGraph(roots: roots, forMockGeneration: true, mockRootNames: MockRootNames(), seeds: seeds)
		self.graph = graph
		ownImports = MockWorldsOwnImports(graph: graph.graph)
		worlds = zip(zip(topGraphs, topByWorld), zip(isFrontierByWorld, callsByWorld)).map { topAndSet, frontierAndCalls in
			let (builtTopGraph, top) = topAndSet
			let (isFrontier, calls) = frontierAndCalls
			let frontierCalls = calls.map { FrontierCall(caller: $0.caller, edgeIndex: $0.edgeIndex, frontierVariant: $0.callee, sharedVariant: graph.variants.seedVariants[$0.seed]) }
			let parents = Self.parentsOfSharedDeclarations(topGraph: builtTopGraph, isFrontier: isFrontier, shared: graph, table: table, top: top)
			let frontierNodes: [(topNode: Int32, sharedNode: Int32)] = isFrontier.indices.compactMap { node in
				guard isFrontier[node], let sharedNode = graph.graph.index(of: builtTopGraph.graph.nodes[node]) else { return nil }
				return (Int32(node), Int32(sharedNode))
			}
			let topDeclarationByTableID = Self.topDeclarationsByTableID(of: builtTopGraph, table: table, top: top)
			var topGraph = builtTopGraph
			Self.answerParentsAcrossSharedGraph(in: &topGraph, frontierNodes: frontierNodes, parents: parents, shared: graph, topDeclarationByTableID: topDeclarationByTableID)
			return World(
				topGraph: topGraph,
				frontierNodes: frontierNodes,
				frontierCalls: frontierCalls,
				parentsByDeclaration: parents.shared,
				parentsOfTopDeclarationsBeneathShared: parents.topBeneathShared,
				topDeclarationByTableID: topDeclarationByTableID,
				builtWholeReason: Self.reachesVariantsApartOnlyByClass(from: frontierCalls, in: graph) ? .callsSharedDeclarationInOtherClasses : nil,
			)
		}
	}

	/// Whether the shared variants a world's calls reach, its frontier calls' and every variant those call in turn, hold two
	/// of one declaration in one family with one key that the shared graph tells apart only by the class a read is offered
	/// (`TypeFactsVariants.OfferedClass`): two frontier calls that offer one read in different classes, or two variants
	/// whose calls converge on one callee with a label passed through in different classes. Built whole, the world makes
	/// one variant of those calls, whose outcome joins the two classes and so equals neither shared variant's, so such a
	/// world is built whole. One walk of the variants this world reaches, which dies with the call; no fold across worlds.
	private static func reachesVariantsApartOnlyByClass(from calls: [FrontierCall], in graph: TypeFactsGraph) -> Bool {
		let variants = graph.variants
		var isReached = [Bool](repeating: false, count: variants.count)
		// The reached variants of each declaration, in the order the walk reaches them; read only to compare, so no order
		// of the dictionary reaches the result.
		var reachedByNode = [Int32: [Int32]]()
		var pending = calls.map(\.sharedVariant)
		while let variant = pending.popLast() {
			guard !isReached[Int(variant)] else { continue }
			isReached[Int(variant)] = true
			let node = variants.node(of: Int(variant))
			for other in reachedByNode[node, default: []] where variants.family(of: Int(other)) == variants.family(of: Int(variant)) && variants.keys(of: Int(other)).elementsEqual(variants.keys(of: Int(variant))) {
				return true
			}
			reachedByNode[node, default: []].append(variant)
			pending.append(contentsOf: variants.callees(of: Int(variant)))
		}
		return false
	}

	/// A node of a world walked whole across its top graph and the shared graph: a node of either, by its position there.
	private enum WorldNode: Hashable, Sendable {
		case top(Int)
		case shared(Int)
	}

	/// The shared declarations the world reaches, in the order the world built whole first reaches them, each with its
	/// parents in the world's order of edges: the world's walk, taking a top declaration's edges from its top graph and a
	/// shared one's from the shared graph, which the world built whole walks alike, since a declaration's edges are its
	/// scope's (`TypeFactsDeclaration.edges`). Beside them, each declaration the world keeps top that a shared one
	/// builds (a child of the root the shared graph builds too), by its position in the shared graph, with its parents in
	/// the world. The walk dies with the call.
	private static func parentsOfSharedDeclarations(topGraph: TypeFactsGraph, isFrontier: [Bool], shared: TypeFactsGraph, table: MockWorldsTable, top: Set<Int32>) -> (shared: [(declaration: Int32, parents: [Parent])], topBeneathShared: [Int32: [Parent]]) {
		let walk = OrderedGraph(root: WorldNode.top(0)) { node in
			switch node {
			case let .top(index):
				topGraph.graph.edges(from: index).compactMap { target in
					isFrontier[Int(target)] ? shared.graph.index(of: topGraph.graph.nodes[Int(target)]).map(WorldNode.shared) : .top(Int(target))
				}
			case let .shared(index):
				// A declaration the world keeps top is one node of the world, reached from wherever its parents are.
				shared.graph.edges(from: index).compactMap { target in
					let declaration = shared.graph.nodes[Int(target)]
					return table.declarationID(of: declaration).map(top.contains) ?? false ? topGraph.graph.index(of: declaration).map(WorldNode.top) : .shared(Int(target))
				}
			}
		}
		var parentsByNode = [[Parent]](repeating: [], count: walk.nodes.count)
		for (index, node) in walk.nodes.enumerated() {
			let parent: Parent = switch node {
			case let .top(topIndex):
				.top(table.declarationID(of: topGraph.graph.nodes[topIndex]) ?? -1)
			case let .shared(sharedIndex):
				.shared(Int32(sharedIndex))
			}
			for target in walk.edges(from: index) {
				parentsByNode[Int(target)].append(parent)
			}
		}
		var topBeneathShared = [Int32: [Parent]]()
		let sharedParents: [(declaration: Int32, parents: [Parent])] = walk.nodes.enumerated().compactMap { index, node in
			switch node {
			case let .top(topIndex):
				if parentsByNode[index].contains(where: \.isShared), let sharedIndex = shared.graph.index(of: topGraph.graph.nodes[topIndex]) {
					topBeneathShared[Int32(sharedIndex)] = parentsByNode[index]
				}
				return nil
			case let .shared(sharedIndex):
				return (Int32(sharedIndex), parentsByNode[index])
			}
		}
		return (sharedParents, topBeneathShared)
	}

	/// The declaration of `topGraph` each declaration the world keeps top is, by its table ID: what a parent `.top` names.
	private static func topDeclarationsByTableID(of topGraph: TypeFactsGraph, table: MockWorldsTable, top: Set<Int32>) -> [Int32: DeclarationID] {
		var declarations = [Int32: DeclarationID]()
		for (index, declaration) in topGraph.graph.nodes.enumerated() {
			if let id = table.declarationID(of: declaration), top.contains(id) {
				declarations[id] = DeclarationID(index)
			}
		}
		return declarations
	}

	/// What a world's top graph answers of the parents of a declaration the world reaches through a parent of the shared
	/// graph too (`TypeFactsGraph.parentsAcrossSharedGraph`), which the top graph's own parents lack: the questions a
	/// record's making and a world's refusals ask of a declaration's parents (`NodeRecordSources`), answered over every
	/// parent the world reaches it through, as the world built whole answers them. A shared parent is built beneath a
	/// root's child at the nearest (`MockWorldsTable`), never by the root, so it captures no local of its own.
	struct ParentsAcrossSharedGraph: Sendable {
		let count: Int
		let isBuiltByRootAlone: Bool
		let isSentToActor: Bool
		var firstParentCapturesOverridesLocal = false
	}

	/// Sets the answers of `topGraph`'s declarations that the world reaches through a parent of the shared graph too: each
	/// frontier a shared declaration builds, and each declaration the world keeps top that a shared one builds, from the
	/// parents the world reaches it through (`parentsOfSharedDeclarations`). Once per world, before any record is made of
	/// it; a declaration whose parents are all top keeps the top graph's answers.
	private static func answerParentsAcrossSharedGraph(
		in topGraph: inout TypeFactsGraph,
		frontierNodes: [(topNode: Int32, sharedNode: Int32)],
		parents: (shared: [(declaration: Int32, parents: [Parent])], topBeneathShared: [Int32: [Parent]]),
		shared: TypeFactsGraph,
		topDeclarationByTableID: [Int32: DeclarationID],
	) {
		var parentsByTopNode = [(topNode: Int32, parents: [Parent])]()
		let sharedParentsByDeclaration = Dictionary(parents.shared, uniquingKeysWith: { first, _ in first })
		for (topNode, sharedNode) in frontierNodes {
			guard let frontierParents = sharedParentsByDeclaration[sharedNode], frontierParents.contains(where: \.isShared) else { continue }
			parentsByTopNode.append((topNode, frontierParents))
		}
		for (sharedNode, topParents) in parents.topBeneathShared.sorted(by: { $0.key < $1.key }) {
			guard let topNode = topGraph.graph.index(of: shared.graph.nodes[Int(sharedNode)]) else { continue }
			parentsByTopNode.append((Int32(topNode), topParents))
		}
		guard !parentsByTopNode.isEmpty else { return }
		let rootTableID = topDeclarationByTableID.first { $0.value == topGraph.rootDeclaration }?.key
		let graph = topGraph
		func isActorBuiltWithInitializer(_ parent: Parent) -> Bool {
			switch parent {
			case let .top(tableID):
				topDeclarationByTableID[tableID].map { NodeRecords.isActorBuiltWithInitializer($0, in: graph) } ?? false
			case let .shared(sharedDeclaration):
				NodeRecords.isActorBuiltWithInitializer(sharedDeclaration, in: shared)
			}
		}
		var answers = [ParentsAcrossSharedGraph?](repeating: nil, count: topGraph.declarationCount)
		for (topNode, nodeParents) in parentsByTopNode {
			answers[Int(topNode)] = ParentsAcrossSharedGraph(
				count: nodeParents.count,
				isBuiltByRootAlone: nodeParents.allSatisfy { $0 == rootTableID.map(Parent.top) },
				isSentToActor: nodeParents.contains(where: isActorBuiltWithInitializer),
			)
		}
		topGraph.parentsAcrossSharedGraph = answers
		// Whether the first parent captures its local reads that parent's own answers, so it is asked once those are set.
		let answeredGraph = topGraph
		for (topNode, nodeParents) in parentsByTopNode {
			guard case let .top(tableID) = nodeParents.first, let parent = topDeclarationByTableID[tableID], parent != answeredGraph.rootDeclaration else { continue }
			answers[Int(topNode)]?.firstParentCapturesOverridesLocal = NodeRecords.isBuiltInSendableFunction(parent, in: answeredGraph) && NodeRecords.capturesOverridesLocal(parent, in: answeredGraph)
		}
		topGraph.parentsAcrossSharedGraph = answers
	}

	/// A parent a world reaches a shared declaration through: a declaration of its own graph, by its table ID, or one of
	/// the shared graph, by its position there.
	enum Parent: Hashable, Sendable {
		case top(Int32)
		case shared(Int32)

		/// Whether the parent is a declaration of the shared graph.
		var isShared: Bool {
			switch self {
			case .top: false
			case .shared: true
			}
		}
	}

	/// A call a world's top declaration makes into the shared graph: the world's calling variant and the index of its
	/// edge, the variant of the frontier the call is in the top graph, and the shared variant the call's seed is.
	struct FrontierCall: Hashable, Sendable {
		let caller: Int32
		let edgeIndex: Int
		let frontierVariant: Int32
		let sharedVariant: Int32
	}

	/// What one world takes from the shared graph.
	struct World: Sendable {
		/// The world's own graph, whose frontier's variants are its calls into the shared graph.
		let topGraph: TypeFactsGraph
		/// Each frontier of the top graph, a leaf there, with its node in the shared graph, in the top graph's node order.
		let frontierNodes: [(topNode: Int32, sharedNode: Int32)]
		/// The world's calls into the shared graph, in its variants' order, each variant's in edge order.
		let frontierCalls: [FrontierCall]
		/// Each shared declaration the world reaches, by its position in the shared graph, in the order the world first
		/// reaches them, with the parents the world reaches it through, in the world's order of edges.
		let parentsByDeclaration: [(declaration: Int32, parents: [Parent])]
		/// Each declaration the world keeps top that a shared declaration builds, by its position in the shared graph, with
		/// the parents the world reaches it through, in the world's order of edges: a child of the world's root that the
		/// shared graph builds too, whose parents a shared record can ask of.
		let parentsOfTopDeclarationsBeneathShared: [Int32: [Parent]]
		/// The declaration of `topGraph` each parent `.top` names, by its table ID.
		let topDeclarationByTableID: [Int32: DeclarationID]
		/// Why the shared graph's facts cannot stand for the world's, so that it is built whole, or `nil` where they can.
		let builtWholeReason: MockWorldSharingReport.BuiltWholeReason?
	}

	/// The shared graph.
	let graph: TypeFactsGraph
	/// Each world's top graph, calls and parents, in the table's order of worlds.
	let worlds: [World]
	/// How many declarations the one pass that computes what a root's tree names read beneath each shared declaration
	/// visited (`TypeFactsGraph.FrontierRows.TreeNames`): one per shared declaration, however many worlds reach it.
	let treeNamesDeclarationVisits: Int
	/// Each shared declaration's own builder function name and declared labels, and its built children, which a root's
	/// tree names read beneath each of its frontiers.
	let treeNameLists: MockWorldsTreeNameLists
	/// How many entries and pointers the runs of uncovered dependencies hold (`MockWorldsUncoveredRuns.entriesHeld`), and
	/// how many the shared tails of properties bound to `nil` outside every `@Sendable` builder function hold
	/// (`MockWorldsUnavailableRuns.entriesHeld`), which a test reads to show how they grow.
	let uncoveredDependencyEntriesHeld: Int
	let unavailablePropertyEntriesHeld: Int
	/// What each shared declaration needs imported itself, by node of `graph`, held once per module: a clean root's imports
	/// read it beneath each of its frontiers.
	let ownImports: MockWorldsOwnImports
}

/// Each declaration of the mock worlds' shared graph built for its rows, by its position there: the names it declares
/// itself, the name of the builder function it is built in and the labels that function declares (its dependencies'),
/// each name by its ID among `names`, and the declarations it builds (`MockTreeNamesFromWorld`'s built children). A
/// frontier's builder function names and declared labels are the union of the own names of every declaration beneath it
/// along these edges (`MockWorldsTreeNameListReader`), so the module holds each declaration's names once, however many
/// declarations or worlds reach it.
///
/// Made once, in the pass that computes the shared declarations' tree names
/// (`MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf:labelsDeclaredAbove:declarationVisits:)`), and held by the shared graph for as
/// long as `generateMockCode` keeps it: one module's mock generation. Its names are the fields of a declared list; a list
/// of the names a root claims would go beside them, by the same IDs.
struct MockWorldsTreeNameLists: Sendable {
	/// Every distinct name, by ID, in the order the pass first met it.
	let names: [String]
	/// Each declaration's own builder function name's ID, or -1 for a declaration that is built in none (an alias).
	let ownBuilderFunctionNames: [Int32]
	/// Each declaration's own declared labels' IDs, each declaration's in a run starting at its offset; the last offset is
	/// the count.
	let ownNamesDeclaredOffsets: [Int32]
	let ownNamesDeclared: [Int32]
	/// Each declaration's built children, in a run starting at its offset; the last offset is the count.
	let builtChildOffsets: [Int32]
	let builtChildren: [Int32]
	/// The IDs of the declared labels a mock root can ask about (`canBeAsked(_:)`) that some declaration strictly beneath
	/// each declaration declares, each once, a declaration's in a run starting at its offset; the last offset is the count.
	/// A root's walk reads a frontier's run in place of every declaration beneath it, so it reads no declaration twice
	/// across roots: each run holds at most the labels with an underscore, which few declarations have.
	let askedNamesBeneathOffsets: [Int32]
	let askedNamesBeneath: [Int32]
	/// The properties bound to `nil` outside every `@Sendable` builder function beneath each declaration, as shared tails.
	let unavailableRuns: MockWorldsUnavailableRuns
	/// The dependencies each declaration and those beneath it leave uncovered, as runs of pointers.
	let uncoveredRuns: MockWorldsUncoveredRuns

	/// How many own names the lists hold: one builder function name per declaration built in one, and each declaration's
	/// declared labels.
	var namesHeld: Int {
		ownBuilderFunctionNames.count(where: { $0 >= 0 }) + ownNamesDeclared.count
	}

	func builtChildren(of declaration: DeclarationID) -> ArraySlice<Int32> {
		builtChildren[Int(builtChildOffsets[Int(declaration)])..<Int(builtChildOffsets[Int(declaration) + 1])]
	}

	func ownNamesDeclared(of declaration: DeclarationID) -> ArraySlice<Int32> {
		ownNamesDeclared[Int(ownNamesDeclaredOffsets[Int(declaration)])..<Int(ownNamesDeclaredOffsets[Int(declaration) + 1])]
	}

	func askedNamesBeneath(_ declaration: DeclarationID) -> ArraySlice<Int32> {
		askedNamesBeneath[Int(askedNamesBeneathOffsets[Int(declaration)])..<Int(askedNamesBeneathOffsets[Int(declaration) + 1])]
	}

	/// Whether a mock root that does not generate its dependency tree can ask whether `name`, a label a builder function of
	/// its tree declares, is declared there. Every such ask is whether a name it would bind is taken, and every such name
	/// joins a label to more with an underscore: `<label>_<type>` from `ScopeGenerator.identifierSafeNames`, which
	/// `namesApart`, `onlyIfAvailableOverrides` and `disambiguatePropertyLabels` name with, `<label>_<simplified type>` for
	/// an alias named apart (`MockLowering.rootLevelBindingNames(of:besideNamesTaken:)`), and `<label>_lazilyInstantiated`,
	/// each with underscores appended. So a label without one is never asked about. Such a root asks nothing of the names of
	/// its builder functions, which only a type that generates its dependency tree reads (`ScopeGenerator.seamMockBuilders`,
	/// whose builders it alone takes in a world, which holds no fill, call or passed-up builder), and which also asks there
	/// whether its builders' labels, with no underscore, are declared: it reads every name beneath its frontiers.
	static func canBeAsked(_ name: String) -> Bool {
		name.utf8.contains(UInt8(ascii: "_"))
	}
}

/// The properties each declaration of the mock worlds' shared graph and the declarations beneath it bind to `nil` outside
/// every `@Sendable` builder function (`MockTreeNamesFromWorld.unavailableRunsBeneath(eachDeclarationOf:…)`), as shared
/// tails: each declaration's own once, and the declarations a reader goes on to from it, each the nearest outside every
/// `@Sendable` function that binds one or leads on to two or more. A reader that visits a declaration, then those it goes
/// on to depth first in order, each once, meets each property first where the tree's walk does, since a declaration's run
/// is its own, then each child's run in generation order. The module holds each property and each edge once, so what it
/// holds grows with the declarations and their edges, never with what lies beneath each.
///
/// Held in `MockWorldsTreeNameLists`, as long as they are.
struct MockWorldsUnavailableRuns: Sendable {
	/// Each declaration's own properties bound to `nil`, in a run starting at its offset; the last offset is the count.
	let ownOffsets: [Int32]
	let own: [Property]
	/// The declarations a reader goes on to from each declaration, in a run starting at its offset; the last offset is the
	/// count.
	let nextOffsets: [Int32]
	let next: [Int32]

	/// How many entries the runs hold: each declaration's own properties and the declarations it goes on to.
	var entriesHeld: Int {
		own.count + next.count
	}

	func own(of declaration: DeclarationID) -> ArraySlice<Property> {
		own[Int(ownOffsets[Int(declaration)])..<Int(ownOffsets[Int(declaration) + 1])]
	}

	func next(from declaration: DeclarationID) -> ArraySlice<Int32> {
		next[Int(nextOffsets[Int(declaration)])..<Int(nextOffsets[Int(declaration) + 1])]
	}
}

/// What a root's tree names read of the shared declarations beneath its frontiers (`MockWorldsTreeNameLists`): for a type
/// that generates its dependency tree, one walk beneath each frontier over the built edges, by ID alone, each declaration
/// read once per root however many paths or frontiers reach it; for any other, the run of labels it can ask about beneath
/// each frontier, read no declaration; and then the names it read, each once, sorted. One reader serves every root of a module
/// in turn: each root's reads are stamped apart, so no set is allocated or cleared per root.
///
/// It holds the lists and three stamps per name and one per declaration for as long as its caller keeps it: the naming of
/// one module's mock roots.
struct MockWorldsTreeNameListReader {
	init(lists: MockWorldsTreeNameLists) {
		self.lists = lists
		declarationStamps = [Int](repeating: 0, count: lists.ownBuilderFunctionNames.count)
		builderFunctionNameStamps = [Int](repeating: 0, count: lists.names.count)
		declaredNameStamps = [Int](repeating: 0, count: lists.names.count)
		askedNameStamps = [Int](repeating: 0, count: lists.names.count)
		unavailableStamps = [Int](repeating: 0, count: lists.ownBuilderFunctionNames.count)
		uncoveredReader = MockWorldsUncoveredRunsReader(runs: lists.uncoveredRuns)
	}

	/// How many runs of uncovered dependencies the current root's reads visited (`MockWorldsUncoveredRunsReader`).
	var uncoveredRunsVisited: Int {
		uncoveredReader.runsVisited
	}

	/// How many shared declarations the current root's reads of properties bound to `nil` visited: each declaration a
	/// frontier's shared tails lead to, once.
	private(set) var unavailableDeclarationsVisited = 0

	/// How many shared declarations the current root's reads visited: each declaration beneath one of its frontiers, once.
	var sharedDeclarationsVisited: Int {
		declarationsRead.count
	}

	/// Starts the reads of another root.
	mutating func startRoot() {
		stamp += 1
		declarationsRead.removeAll(keepingCapacity: true)
		askedNamesRead.removeAll(keepingCapacity: true)
		unavailableDeclarationsVisited = 0
		uncoveredReader.startRoot()
	}

	/// Hands `meet` each dependency the frontier whose shared declaration is `declaration` leaves uncovered beneath it that
	/// the current root has not met, in the order the tree's walk from the frontier first meets them.
	mutating func readUncovered(from declaration: DeclarationID, meet: (Dependency) -> Void) {
		uncoveredReader.readUncovered(from: declaration, meet: meet)
	}

	/// Hands `meet` each uncovered dependency beneath the frontier with the type of a declaration that leaves it uncovered,
	/// in the order of a walk in declaration order.
	mutating func readCreatingTypes(from declaration: DeclarationID, meet: (Property, TypeDescription) -> Void) {
		uncoveredReader.readCreatingTypes(from: declaration, meet: meet)
	}

	/// Hands `meet` each uncovered dependency beneath the frontier instantiated inside a `@Sendable` builder function:
	/// every one where the walk enters the frontier inside one (`isInside`).
	mutating func readInstantiatedInSendableFunction(from declaration: DeclarationID, isInside: Bool, meet: (Property) -> Void) {
		uncoveredReader.readInstantiatedInSendableFunction(from: declaration, isInside: isInside, meet: meet)
	}

	/// Hands `meet` each uncovered dependency beneath the frontier that a declaration on its path from the frontier hides,
	/// or one of `labelsHandedDown`, the labels the top graph declares around the frontier, names.
	mutating func readHidden(from declaration: DeclarationID, labelsHandedDown: some Sequence<String>, meet: (Property) -> Void) {
		uncoveredReader.readHidden(from: declaration, labelsHandedDown: labelsHandedDown, meet: meet)
	}

	/// Hands `meet` each property `declaration`, a frontier's shared declaration, and the declarations beneath it bind to
	/// `nil` outside every `@Sendable` builder function, in the order the tree's walk from the frontier first meets them,
	/// visiting through the shared tails (`MockWorldsUnavailableRuns`) each declaration the current root has not visited
	/// yet: a property of one it visited from another frontier was met then.
	mutating func readUnavailable(from declaration: DeclarationID, meet: (Property) -> Void) {
		var pending = [Int32(declaration)]
		while let next = pending.popLast() {
			guard unavailableStamps[Int(next)] != stamp else { continue }
			unavailableStamps[Int(next)] = stamp
			unavailableDeclarationsVisited += 1
			lists.unavailableRuns.own(of: next).forEach(meet)
			pending.append(contentsOf: lists.unavailableRuns.next(from: next).reversed())
		}
	}

	/// Reads the labels a mock root can ask about that a declaration strictly beneath `declaration`, a frontier's shared
	/// declaration, declares (`MockWorldsTreeNameLists.askedNamesBeneath(_:)`), reading no declaration: what the names of a
	/// root that does not generate its dependency tree need beneath its frontiers.
	mutating func readAskedNames(beneath declaration: DeclarationID) {
		for name in lists.askedNamesBeneath(declaration) where askedNameStamps[Int(name)] != stamp {
			askedNameStamps[Int(name)] = stamp
			askedNamesRead.append(name)
		}
	}

	/// Reads every declaration strictly beneath `declaration`, a frontier's shared declaration, that the current root has
	/// not read yet.
	mutating func read(beneath declaration: DeclarationID) {
		var pending = Array(lists.builtChildren(of: declaration))
		while let next = pending.popLast() {
			guard declarationStamps[Int(next)] != stamp else { continue }
			declarationStamps[Int(next)] = stamp
			declarationsRead.append(next)
			pending.append(contentsOf: lists.builtChildren(of: next))
		}
	}

	/// The builder function names and the declared labels of every declaration the current root read, with the labels it
	/// read beneath a frontier alone, each once, sorted.
	mutating func namesRead() -> (builderFunctionNames: [String], namesDeclaredInBuilderFunctions: [String]) {
		var builderFunctionNames = [String]()
		var namesDeclared = [String]()
		for name in askedNamesRead where declaredNameStamps[Int(name)] != stamp {
			declaredNameStamps[Int(name)] = stamp
			namesDeclared.append(lists.names[Int(name)])
		}
		for declaration in declarationsRead {
			let builderFunctionName = lists.ownBuilderFunctionNames[Int(declaration)]
			if builderFunctionName >= 0, builderFunctionNameStamps[Int(builderFunctionName)] != stamp {
				builderFunctionNameStamps[Int(builderFunctionName)] = stamp
				builderFunctionNames.append(lists.names[Int(builderFunctionName)])
			}
			for name in lists.ownNamesDeclared(of: declaration) where declaredNameStamps[Int(name)] != stamp {
				declaredNameStamps[Int(name)] = stamp
				namesDeclared.append(lists.names[Int(name)])
			}
		}
		return (builderFunctionNames.sorted(), namesDeclared.sorted())
	}

	private let lists: MockWorldsTreeNameLists
	private var stamp = 0
	private var declarationsRead = [DeclarationID]()
	private var declarationStamps: [Int]
	private var builderFunctionNameStamps: [Int]
	private var declaredNameStamps: [Int]
	private var askedNamesRead = [Int32]()
	private var askedNameStamps: [Int]
	private var unavailableStamps: [Int]
	private var uncoveredReader: MockWorldsUncoveredRunsReader
}

extension MockWorldsSharedGraph {
	/// Every way the facts each world takes from the shared graph differ from those of the world built whole, in the order
	/// of the worlds: for each shared declaration the world reaches, its facts (`declarationFacts(of:)`), and for each
	/// shared variant the world's calls reach, its facts (`variantFacts(of:)`), paired with the world's own variant by the
	/// call that reaches both, each callee by its edge, so that two variants the world tells apart are never one shared
	/// variant, and every variant of a shared declaration the world builds is reached. What depends on the world's paths
	/// is left out: the parents, routes and cycles of a declaration, and whether a variant is called once.
	///
	/// A shared variant's outcomes (`TypeFactsOutcomes`) and the parameters that follow from them equal, in every world
	/// that calls it, those of the world's variant built whole, a statement compared by the label it binds and its form
	/// (`outcomeCells(of:)`): the seeds tell variants apart by what each read is offered (`TypeFactsVariants.Seed`), so
	/// no join across worlds changes an outcome.
	///
	/// - Parameter worldsBuiltWhole: Each world's graph built from its root, in the table's order of worlds.
	func differences(fromWorldsBuiltWhole worldsBuiltWhole: [TypeFactsGraph]) -> [String] {
		var differences = [String]()
		// A world built whole takes nothing of the shared graph, so nothing of it is compared.
		for (index, (world, whole)) in zip(worlds, worldsBuiltWhole).enumerated() where world.builtWholeReason == nil {
			var isShared = [Bool](repeating: false, count: whole.graph.nodes.count)
			for (declaration, _) in world.parentsByDeclaration {
				let wholeNode = whole.graph.index(of: graph.graph.nodes[Int(declaration)])
				differences += Self.difference(if: wholeNode == nil, "world \(index): shared d\(declaration) is no declaration of the world built whole")
				guard let node = wholeNode else { continue }
				isShared[node] = true
				let shared = graph.declarationFacts(of: Int(declaration))
				let built = whole.declarationFacts(of: node)
				differences += Self.difference(if: shared != built, "world \(index): shared d\(declaration) \(shared) ≠ built whole \(built)")
			}
			// The world built whole's variants of each shared declaration, by what a call of each hands it.
			var wholeVariantsBySeed = [TypeFactsGraph.Seed.Projection: [Int32]]()
			for variant in 0..<whole.variants.count where isShared[Int(whole.variants.node(of: variant))] {
				wholeVariantsBySeed[whole.seed(of: variant).projection, default: []].append(Int32(variant))
			}
			var sharedByWhole = [Int32: Int32]()
			var wholeByShared = [Int32: Int32]()
			var pending = [(shared: Int32, whole: Int32)]()
			for call in world.frontierCalls {
				let seed = world.topGraph.seed(of: Int(call.frontierVariant)).projection
				let matching = wholeVariantsBySeed[seed] ?? []
				differences += Self.difference(if: matching.count != 1, "world \(index): call of v\(call.sharedVariant) matches \(matching.count) variants of the world built whole")
				guard matching.count == 1 else { continue }
				pending.append((call.sharedVariant, matching[0]))
			}
			while let pair = pending.popLast() {
				let (sharedVariant, wholeVariant) = pair
				let isPaired = sharedByWhole[wholeVariant] != nil || wholeByShared[sharedVariant] != nil
				let pairsApart = isPaired && (sharedByWhole[wholeVariant] != sharedVariant || wholeByShared[sharedVariant] != wholeVariant)
				differences += Self.difference(if: pairsApart, "world \(index): shared v\(sharedVariant) and built whole v\(wholeVariant) pair apart")
				guard !isPaired else { continue }
				sharedByWhole[wholeVariant] = sharedVariant
				wholeByShared[sharedVariant] = wholeVariant
				let shared = graph.variantFacts(of: Int(sharedVariant))
				let built = whole.variantFacts(of: Int(wholeVariant))
				differences += Self.difference(if: shared != built, "world \(index): shared v\(sharedVariant) \(shared) ≠ built whole v\(wholeVariant) \(built)")
				let sharedOutcomes = graph.outcomeCells(of: Int(sharedVariant))
				let builtOutcomes = whole.outcomeCells(of: Int(wholeVariant))
				differences += Self.difference(if: sharedOutcomes != builtOutcomes, "world \(index): shared v\(sharedVariant) outcomes \(sharedOutcomes) ≠ built whole v\(wholeVariant) \(builtOutcomes)")
				let sharedParameters = graph.parameterFacts(of: Int(sharedVariant))
				let builtParameters = whole.parameterFacts(of: Int(wholeVariant))
				differences += Self.difference(if: sharedParameters != builtParameters, "world \(index): shared v\(sharedVariant) parameters \(sharedParameters) ≠ built whole v\(wholeVariant) \(builtParameters)")
				for (sharedCallee, wholeCallee) in zip(graph.variants.callees(of: Int(sharedVariant)), whole.variants.callees(of: Int(wholeVariant))) {
					pending.append((sharedCallee, wholeCallee))
				}
			}
			for variants in wholeVariantsBySeed.values {
				for variant in variants where sharedByWhole[variant] == nil {
					differences.append("world \(index): built whole v\(variant) of a shared declaration has no shared variant")
				}
			}
		}
		// The unpaired variants were met in dictionary order: sorted, they are reported alike on every run.
		return differences.sorted()
	}

	/// `text` as the one difference, where `isDifferent` holds; otherwise none. The text is spelled only for a difference,
	/// which a passing run never has.
	private static func difference(if isDifferent: Bool, _ text: @autoclosure () -> String) -> [String] {
		isDifferent ? [text()] : []
	}
}

extension TypeFactsGraph {
	/// One read's outcome, by value: the read's text, which names the label a statement binds, and the outcome's form.
	struct OutcomeCell: Hashable, Sendable {
		let read: String
		let form: TypeFactsOutcome
	}

	/// The outcome of each read of `variant`, in the order of the reads' texts.
	func outcomeCells(of variant: Int) -> [OutcomeCell] {
		let node = Int(variants.node(of: variant))
		let readTexts = reads(of: DeclarationID(node)).map { readTable[Int($0)].description(labels: labelTexts) }
		return zip(readTexts, outcomes.forms(of: Int32(variant))).map(OutcomeCell.init(read:form:)).sorted { $0.read < $1.read }
	}

	/// The parameters `variant`'s function takes, as text, in their order (`TypeFactsWorld.parameters(of:)`).
	func parameterFacts(of variant: Int) -> String {
		"\(parameters(of: VariantID(variant), arrivals: TypeFactsReadArrivals(world: self)).map { "\($0.property.asSource)\($0.readsInstanceOfWrapper ? " instance" : "")" })"
	}
}

extension TypeFactsGraph.Seed {
	/// The seed as two graphs compare it: its declaration, family and keys by value, whatever order each graph reads in.
	struct Projection: Hashable, Sendable {
		let declaration: TypeFactsDeclaration
		let family: VariantFamily
		let keys: Set<Entry>
	}

	var projection: Projection {
		Projection(declaration: declaration, family: family, keys: Set(keys))
	}
}

extension TypeFactsGraph {
	/// A declaration's facts as text, by value, every row sorted, so that two graphs that number their values apart give
	/// one text for one fact.
	func declarationFacts(of node: Int) -> String {
		func spelled(_ row: BitRows, _ spelling: (Int32) -> String) -> String {
			"[\(row.columns(inRow: node).map(spelling).sorted().joined(separator: ", "))]"
		}
		func property(_ id: Int32) -> String {
			id >= 0 ? propertyTable[Int(id)].asSource : "none"
		}
		var parts = ["\(kinds[node]) \(constructions[node]) \(property(nodeProperties[node])) \(typeTable[Int(builtTypes[node])].asSource)"]
		let edgeFacts = edgeFacts(from: DeclarationID(node))
		parts.append("edges [\(edgeFacts.map { "\(property(nodeProperties[Int($0.child)])) at \($0.buildPosition) loop \($0.loop) \($0.opens) fill \($0.isFill) after \($0.bindingsBefore)" }.joined(separator: ", "))]")
		let bindings = bindings[Int(bindingOffsets[node])..<Int(bindingOffsets[node + 1])]
		parts.append("bindings [\(bindings.map { "\(labelTexts[Int($0.label)]) \(property($0.property)) forwarded \($0.isForwarded) rebound \($0.isReboundByBuilderFunction)" }.joined(separator: ", "))]")
		parts.append("reads \(spelled(reads.rows) { readTable[Int($0)].description(labels: labelTexts) })")
		parts.append("received \(spelled(receives.received, property)) required \(spelled(receives.required, property))")
		parts.append("unwrapped \(spelled(receives.onlyIfAvailableUnwrapped, property)) through aliases \(spelled(receives.requiredAliasFulfilling, property))")
		parts.append("types \(spelled(typesBeneath) { typeTable[Int($0)].asSource }) escaping \(spelled(typesDeclaredEscaping) { typeTable[Int($0)].asSource })")
		parts.append("parameters \(parameterOrder(of: DeclarationID(node)).map { labelTexts[Int($0)] })")
		return parts.joined(separator: "; ")
	}

	/// A variant's facts as text, by value: its family, its keys, its `@Sendable` mark, and each call's sources by the read
	/// they answer; what a mock passes `nil` is a fact of a place, not of a variant. Its outcomes are folded over the calls into it, which are
	/// compared apart (`outcomeCells(of:)`), and its parameters follow from its keys and its outcomes.
	func variantFacts(of variant: Int) -> String {
		var parts = ["\(variants.family(of: variant)) sendable \(variantBuildsInSendableFunction[variant])"]
		parts.append("keys \(seed(of: variant).keys.map { "\($0)" }.sorted())")
		for (edgeIndex, callee) in variants.callees(of: variant).enumerated() {
			let calleeReads = reads(of: declaration(of: callee)).map { readTable[Int($0)].description(labels: labelTexts) }
			let sources = sources(ofCall: edgeIndex, of: VariantID(variant)).map { source in
				switch source.kind {
				case .none, .passedThrough:
					"\(source.kind)"
				case .bound:
					"bound \(answerTexts[Int(source.answer)])"
				}
			}
			parts.append("call \(edgeIndex) \(zip(calleeReads, sources).map { "\($0): \($1)" }.sorted())")
		}
		return parts.joined(separator: "; ")
	}
}
