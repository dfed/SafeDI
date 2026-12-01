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

/// What a record's making asks of its declaration's parents (`NodeRecordSources.isSentToActor(_:)`,
/// `hasExactlyOneParent(_:)`, `firstParentCapturesOverridesLocal(_:)`), answered for one world of the mock worlds'
/// shared graph: the parents the world reaches a shared declaration through (`MockWorldSharedParents`), its own top
/// declarations and the shared graph's, which differ
/// by world, where the shared graph gives the declaration a world calls first no parent.
/// A row logs each answer (`MockWorldQuestion.parents`), so a later world shares the row only where it answers alike.
///
/// Each answer is found when a row first asks it and kept for the world: the parents through the fold and the world's
/// own walk up (`MockWorldSharedParents`), and each read only if available through a walk up its parents whose table of
/// what is found above each declaration is kept for the world, so every read of one property beneath a declaration shares
/// what is found above it. An answer the fold gives every world alike is a constant (`constantAnswer(of:)`), which no row
/// logs.
///
/// Made once per world by the rows (`MockWorldsRows`) and read by each row made for that world, on the task that makes
/// them; it holds the world's top graph by value, and what it found, for as long as the rows' initializer runs.
///
/// A class because its answers are found as they are asked: every question a record's making asks reaches it through
/// the row's names (`MockWorldsRowWorld`, `MockWorldQuestion.answer(in:parents:)`), which a struct's memo would have to
/// be handed `inout` through each of them. It is never `Sendable` and nothing `Sendable` holds it: one task makes it,
/// asks it and drops it.
final class MockWorldParents {
	/// - Parameters:
	///   - world: The world, as the shared graph keeps it.
	///   - shared: The shared graph.
	///   - rootBindings: What the world's mock root binds before its nodes (`rootBindings(ofLabel:)`).
	init(world: MockWorldsSharedGraph.World, shared: MockWorldsSharedGraph, rootBindings: [Property]) {
		self.rootBindings = rootBindings
		sharedParents = world.sharedParents(in: shared)
		fold = shared.parentsFold
		topGraph = world.topGraph
		topDeclarationByTableID = world.topDeclarationByTableID
		self.shared = shared.graph
	}

	/// The answer every world that reaches its declaration gives `question`, which the fold of the shared graph's parents
	/// holds (`MockWorldsSharedParentsFold`), so a row that asks it logs nothing; `nil` where worlds can answer apart.
	func constantAnswer(of question: MockWorldParentsQuestion) -> Bool? {
		switch question {
		case let .hasExactlyOneParent(declaration):
			fold.constantHasExactlyOneParent(of: declaration)
		case let .firstParentCapturesOverridesLocal(declaration):
			fold.constantFirstParentCapturesOverridesLocal(of: declaration)
		case let .isSentToActor(declaration):
			fold.constantIsSentToActor(of: declaration)
		case let .readsOverridesOfChildCapturingLocal(declaration), let .isBeneathChildOfSendableNode(declaration):
			fold.mayBeBeneathChildOfSendableNode(declaration) ? nil : false
		case let .hasParentBuiltInSendableFunction(declaration):
			fold.mayBeChildOfSendableNode(declaration) ? nil : false
		case .answersAbove, .renameAnswers, .rootBindings, .overridesHandedToChildren:
			nil
		}
	}

	/// How many declarations, parents and frontier entries the world's answers of parents read
	/// (`GenerationWork.Step.answeringWorldParents`).
	var parentVisits: Int {
		sharedParents.visits
	}

	/// Whether some parent the world reaches `declaration` through is an actor the mock builds with its initializer
	/// (`NodeRecords.isActorBuiltWithInitializer(_:in:)`), asked of the graph that holds the parent.
	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		sharedParents.isSentToActor(ofShared: declaration)
	}

	/// Whether the world reaches `declaration` through exactly one parent.
	func hasExactlyOneParent(_ declaration: DeclarationID) -> Bool {
		sharedParents.hasExactlyOneParent(ofShared: declaration)
	}

	/// Whether the first parent the world reaches `declaration` through is a node other than the root, built in a
	/// `@Sendable` function of its own, that captures the local its override is read into
	/// (`NodeRecords.capturesOverridesLocal(_:in:)`): a node the root alone builds. The parents are in the order the
	/// world built whole lists them (`TypeFactsGraph.parents(of:)`, each parent in the walk's order of nodes, each its
	/// edges in order), since both walk one graph's edges from one root (`MockWorldsSharedGraph.parentsInWalkOrder`),
	/// so the first is the world built whole's. A shared parent is built beneath a root's child at the nearest
	/// (`MockWorldsTable`), never by the root alone. A parent the world keeps top is asked of the top graph, which lacks
	/// a shared parent of it (a child of the root a shared declaration builds too); such a node built in a `@Sendable`
	/// function has two parents, which refuses the world (`NodeRecords.mockSendableRefusals(of:in:)`), so its answer is
	/// never read. A child of a `@Sendable` node that builds children of its own reads this answer as it hands them their
	/// overrides (`NodeRecords.mockOverridesOfChildren(of:in:slots:)`), which the row asks of the world
	/// (`overridesHandedToChildren(ofCapturingChild:)`). Only where some parent captures and there are several is the world's walk asked which is first
	/// (`MockWorldSharedParents.firstParentCapturesOverridesLocal(ofShared:in:)`).
	func firstParentCapturesOverridesLocal(_ declaration: DeclarationID) -> Bool {
		sharedParents.firstParentCapturesOverridesLocal(ofShared: declaration, in: topGraph)
	}

	/// Whether `declaration` is the one child of a node with one parent that is a child of a `@Sendable` function capturing
	/// its local, or of a node beneath one so, through the parents the world reaches each through
	/// (`MockWorldSharedParents.readsOverridesOfChildCapturingLocal(ofShared:in:)`).
	func readsOverridesOfChildCapturingLocal(_ declaration: DeclarationID) -> Bool {
		sharedParents.readsOverridesOfChildCapturingLocal(ofShared: declaration, in: topGraph)
	}

	/// Whether some parent the world reaches `declaration` through, on no cycle, is built in a `@Sendable` function of
	/// its own.
	func hasParentBuiltInSendableFunction(_ declaration: DeclarationID) -> Bool {
		sharedParents.hasParentBuiltInSendableFunction(ofShared: declaration, in: topGraph)
	}

	/// What `declaration` hands its children where it reads its override of a local a `@Sendable` function captures, or
	/// beneath one so: the path from that local, through the world's top graph and the shared declarations between
	/// (`MockWorldSharedParents.overridesHandedToChildren(ofShared:in:)`).
	func overridesHandedToChildren(ofCapturingChild declaration: DeclarationID) -> ValuePath? {
		sharedParents.overridesHandedToChildren(ofShared: declaration, in: topGraph)
	}

	/// Whether `declaration` is beneath a child of a node built in a `@Sendable` function in the world
	/// (`MockWorldSharedParents.isBeneathChildOfSendableNode(ofShared:in:)`).
	func isBeneathChildOfSendableNode(_ declaration: DeclarationID) -> Bool {
		sharedParents.isBeneathChildOfSendableNode(ofShared: declaration, in: topGraph)
	}

	/// The parents the world reaches `declaration`, a declaration of the shared graph, through; none for one the world
	/// does not reach, which no record the world takes asks of.
	private func parents(of declaration: DeclarationID) -> [MockWorldsSharedGraph.Parent] {
		sharedParents.parents(ofShared: declaration)
	}

	/// What the world's mock root binds of `label` before its nodes, in the order `OnlyIfAvailableAnswers` reads them:
	/// the parameters of `mock()`, the overrides it binds, the mocked type's own receives bound again, and the wrappers and
	/// names apart it binds (`NodeRecords.mockRootBindings(outerDeclarations:in:)`). The same throughout the world: no
	/// path, parent or count enters it.
	func rootBindings(ofLabel label: String) -> [Property] {
		rootBindings.filter { $0.label == label }
	}

	/// What a receive only if available of `property` by `declaration`'s construction finds on each path by which the world
	/// reaches `declaration`, as `OnlyIfAvailableAnswers` resolves it in the world built whole: on each path, the nearest
	/// declaration of its label above it (`MockWorldAnswerAbove`), in the order of their texts, each once. Asked of the
	/// world's parents of the declarations above it, in its top graph and in the shared graph, never of the world's other
	/// declarations.
	///
	/// The answer is the declaration's, over every path the world reaches it by, not one variant's: a world whose calls
	/// reach two variants of one shared declaration that differ only in the class a read is offered is built whole
	/// (`MockWorldsSharedGraph.World.builtWholeReason`), and a variant built in a `@Sendable` family is refused where its
	/// node, or its child, has two parents (`NodeRecords.mockSendableRefusals(of:in:)`), so the paths of a declaration in a
	/// world that takes rows are those of the variants its calls reach.
	func answersAbove(_ declaration: DeclarationID, reading property: Property) -> [MockWorldAnswerAbove] {
		answers(of: ReadOnlyIfAvailable(declaration: declaration, property: property, bindsRename: false))
	}

	/// What the rename only if available `rename`, fulfilled by `property`, is bound from on each path by which the world
	/// reaches it, as `OnlyIfAvailableAnswers` binds it: a property its scope creates, else a child of the scope that
	/// declares the rename built before it, else the nearest declaration above that scope (`answersAbove(_:reading:)`).
	func renameAnswers(_ rename: DeclarationID, fulfilledBy property: Property) -> [MockWorldAnswerAbove] {
		answers(of: ReadOnlyIfAvailable(declaration: rename, property: property, bindsRename: true))
	}

	/// The answers of `read`, found the first time a row asks them (`answers(found:)`): a receive only if available the
	/// records of a row ask of (`MockWorldsRowWorld.isAvailable(_:toReceiveOf:in:)`) or a rename only if available
	/// (`renameBinding(of:fulfilledBy:)`), both of a declaration the world reaches.
	private func answers(of read: ReadOnlyIfAvailable) -> [MockWorldAnswerAbove] {
		if let known = answersByRead[read] {
			return known
		}
		let found = answers(found: read)
		answersByRead[read] = found
		return found
	}

	/// How many steps of the walk the world's reads took (`answers(found:)`): one per parent's edge to a declaration above
	/// a read only if available, per property read, of the reads its rows asked. Read only by a test (`MockWorldsRowsReport`).
	private(set) var walkStepCount = 0

	/// Whether the calls by which the world reaches some shared declaration see declarations of a label the world reads
	/// only if available that the world built whole cannot pass one variant together: the world built whole follows every
	/// such label of the world through every variant's calls (`OnlyIfAvailableAnswers`), so it refuses at a variant whose
	/// calls answer the label apart even where no read beneath it asks (a declaration between them declares the label
	/// again), which `answersAbove(_:reading:)` asks only of the declaration that reads. The world is then built whole
	/// (`MockWorldSharingReport.BuiltWholeReason.answersOnlyIfAvailableLabelApart`).
	///
	/// Asked once per world, after its rows are made. Where no declaration of the shared graph and none of the world's top
	/// graph reads a label only if available, a constant of the fold (`MockWorldsSharedParentsFold.readsALabelOnlyIfAvailable`)
	/// answers and nothing beneath the world's level is walked. Listed debt otherwise: the world's whole reach is walked
	/// (`MockWorldSharedParents.reachedSharedDeclarations()`, counted by `GenerationWork.Step.answeringWorldParents`), which
	/// a fold per shared declaration and label would make level-sized.
	func answersALabelApart() -> Bool {
		guard fold.readsALabelOnlyIfAvailable || topGraphReadsALabelOnlyIfAvailable else { return false }
		return callsAnswerALabelApart(atAnyOf: sharedParents.reachedSharedDeclarations())
	}

	/// Whether a declaration of the world's top graph reads a label only if available, as a receive or a rename.
	private var topGraphReadsALabelOnlyIfAvailable: Bool {
		(0..<Int32(topGraph.declarationCount)).contains { MockWorldsSharedParentsFold.readsALabelOnlyIfAvailable($0, in: topGraph) }
	}

	/// Whether, at any of `declarations`, shared declarations the world reaches, or at a declaration it keeps top that one
	/// of them builds, the world's calls answer a label apart (`answersALabelApart`): each label read only if available by
	/// a declaration of the world, its top graph's or one of `declarations`, folded as `isAnsweredApart(_:label:table:)`
	/// folds it; and for a label a rename only if available is fulfilled by, also one call that sees a declaration of it
	/// beside one that sees none, which the world built whole refuses too. Each label's walk is kept in one table, so each
	/// node is walked once per label.
	private func callsAnswerALabelApart(atAnyOf declarations: [DeclarationID]) -> Bool {
		var labels = Set<String>()
		var renamedLabels = Set<String>()
		func collectLabels(of declaration: DeclarationID, in graph: TypeFactsGraph) {
			guard graph.kind(of: declaration) != .alias, graph.kind(of: declaration) != .hole else { return }
			for dependency in graph.scope(of: declaration).instantiable.dependencies {
				switch dependency.source {
				case .received(onlyIfAvailable: true):
					labels.insert(dependency.property.label)
				case let .aliased(fulfillingProperty, _, onlyIfAvailable: true):
					labels.insert(fulfillingProperty.label)
					renamedLabels.insert(fulfillingProperty.label)
				case .instantiated, .forwarded, .received(onlyIfAvailable: false), .aliased(_, _, onlyIfAvailable: false):
					break
				}
			}
		}
		for declaration in 0..<Int32(topGraph.declarationCount) {
			collectLabels(of: declaration, in: topGraph)
		}
		for declaration in declarations {
			collectLabels(of: declaration, in: shared)
		}
		// A declaration the world keeps top that a shared one builds is reached by the world's calls through both graphs,
		// which the world built whole folds into one variant, as it folds a shared declaration's.
		var nodes = declarations.map(WalkNode.shared)
		for declaration in 0..<Int32(topGraph.declarationCount) {
			if sharedParents.parents(ofTopDeclaration: declaration) != nil {
				nodes.append(.top(declaration))
			}
		}
		var table = [NodeLabel: Set<[OnlyIfAvailableAnswers.Binding]>]()
		for label in labels.sorted() {
			for node in nodes {
				if isAnsweredApart(node, label: label, table: &table) {
					return true
				}
				if renamedLabels.contains(label) {
					let seen = seenByCalls(of: node, label: label, table: &table)
					if seen.contains(where: \.isEmpty), seen.contains(where: { !$0.isEmpty }) {
						return true
					}
				}
			}
		}
		return false
	}

	/// A read only if available of a shared declaration: the declaration, the property it reads, and whether it is a
	/// rename's, which its scope binds from what it creates first.
	private struct ReadOnlyIfAvailable: Hashable {
		let declaration: DeclarationID
		let property: Property
		let bindsRename: Bool
	}

	/// What `read` finds on each path above its declaration, and whether the world's calls of it are answered apart: what
	/// a read of each property finds above each declaration is found once for the world, in `readTable`, for every read of
	/// that property beneath it (`answersAbove(_:reading:table:steps:)`), so the walk takes one step per parent's edge to a
	/// declaration above a read, per property read, however many reads and paths meet there.
	private func answers(found read: ReadOnlyIfAvailable) -> [MockWorldAnswerAbove] {
		let start = WalkNode.shared(read.declaration)
		let found: Set<MockWorldAnswerAbove>
		if read.bindsRename {
			// A rename is bound from its scope first, so its first step is its own; above it, what a read finds.
			var renameFound = Set<MockWorldAnswerAbove>()
			for step in walkSteps(beneath: start) {
				walkStepCount += 1
				if let answer = answer(at: step, reading: read.property, bindsRename: true) {
					renameFound.insert(answer)
				} else {
					renameFound.formUnion(answersAbove(step.parent, reading: read.property, table: &readTable, steps: &walkStepCount))
				}
			}
			found = renameFound
		} else {
			found = answersAbove(start, reading: read.property, table: &readTable, steps: &walkStepCount)
		}
		var sorted = found.sorted { $0.description < $1.description }
		if isAnsweredApart(start, label: read.property.label, table: &seenTable) {
			sorted.append(.answeredApart)
		}
		return sorted
	}

	/// Whether the calls by which the world reaches `node` see declarations of `label` that the world built whole cannot
	/// pass one variant together (`OnlyIfAvailableAnswers.bindings(merging:with:isMockWorld:)`, the one rule both fold with): what each
	/// path's call sees, folded. A path whose call sees no declaration of the label takes what the others see, so it
	/// refuses nothing. The outcome does not depend on the order the paths are folded in, since the rule compares each
	/// path's declarations with the first's.
	///
	/// Asked of the declaration that reads the label. The world built whole folds the calls of every variant whose
	/// subtree reads the label, so where a declaration between the two declares the label again, it refuses at a variant
	/// above that declaration, which this walk does not ask of: the world built whole then has no records, beside which
	/// no clean world is compared (`MockWorldsSharing.report`), so no row is shared with it.
	private func isAnsweredApart(_ node: WalkNode, label: String, table: inout [NodeLabel: Set<[OnlyIfAvailableAnswers.Binding]>]) -> Bool {
		var merged: [OnlyIfAvailableAnswers.Binding]?
		for seen in seenByCalls(of: node, label: label, table: &table) where !seen.isEmpty {
			guard let existing = merged else {
				merged = seen
				continue
			}
			do {
				merged = try OnlyIfAvailableAnswers.bindings(merging: existing, with: seen, isMockWorld: true)
			} catch {
				return true
			}
		}
		return false
	}

	/// What each call by which the world reaches `node` sees of `label`, as `OnlyIfAvailableAnswers` finds what a variant's
	/// call sees in the world built whole, from `table` or found and kept there; an empty list for a call that sees no
	/// declaration of it. The mock root's own call sees what it binds before its nodes (`rootBindings(ofLabel:)`); any
	/// other node's call sees what its parent's call sees, the parent's forwarded property of the label or the dependency of
	/// it the parent instantiates that no scope builds in its place, and nearer, the parent's children of the label
	/// (`OnlyIfAvailableAnswers.bindingsSeenByCall(amongChildren:inside:besideParameters:isMockWorld:)`). An explicit stack, as for
	/// `answersAbove(_:reading:table:steps:)`, over the same parents, which are off every cycle.
	private func seenByCalls(of node: WalkNode, label: String, table: inout [NodeLabel: Set<[OnlyIfAvailableAnswers.Binding]>]) -> Set<[OnlyIfAvailableAnswers.Binding]> {
		let root = WalkNode.top(topGraph.rootDeclaration)
		var entered = Set<WalkNode>()
		var pending = [SeenFrame.enter(node)]
		while let frame = pending.popLast() {
			switch frame {
			case let .enter(current):
				guard table[NodeLabel(node: current, label: label)] == nil, entered.insert(current).inserted else { continue }
				if current == root {
					table[NodeLabel(node: current, label: label)] = [rootBindings(ofLabel: label).map { OnlyIfAvailableAnswers.Binding(property: $0, state: .available) }]
				} else {
					let steps = walkSteps(beneath: current)
					pending.append(.finish(current, steps))
					pending += steps.map { SeenFrame.enter($0.parent) }
				}
			case let .finish(current, steps):
				var seen = Set<[OnlyIfAvailableAnswers.Binding]>()
				for step in steps {
					for parentSeen in table[NodeLabel(node: step.parent, label: label)] ?? [] {
						seen.insert(seenByCall(at: step, label: label, parentSeen: parentSeen))
					}
				}
				table[NodeLabel(node: current, label: label)] = seen
			}
		}
		return table[NodeLabel(node: node, label: label)] ?? []
	}

	/// What the call `step` comes by sees of `label` where its parent's own call sees `parentSeen`, as
	/// `OnlyIfAvailableAnswers` finds it in the world built whole: inside the parent's builder function, its forwarded
	/// property of the label and the dependency of it its scope does not build are the nearest declarations (on the mock
	/// root's level, which binds its children beside what `mock()` binds, only the latter, beside the others), and its
	/// children of the label are nearer still, each built before, during or after the call's branch.
	private func seenByCall(at step: WalkStep, label: String, parentSeen: [OnlyIfAvailableAnswers.Binding]) -> [OnlyIfAvailableAnswers.Binding] {
		let (graph, parent) = graphAndDeclaration(of: step.parent)
		let scope = graph.scope(of: parent)
		let isRoot = step.parent == .top(topGraph.rootDeclaration)
		var inside = parentSeen
		for dependency in scope.instantiable.dependencies where dependency.source == .forwarded && dependency.property.label == label && !isRoot {
			inside = [OnlyIfAvailableAnswers.Binding(property: dependency.property, state: .available)]
		}
		for dependency in scope.instantiatedDependenciesNotGenerated where dependency.property.label == label {
			let binding = OnlyIfAvailableAnswers.Binding(property: dependency.property, state: .available)
			inside = isRoot ? inside.filter { $0 != binding } + [binding] : [binding]
		}
		let edges = graph.edgeFacts(from: parent)
		let childPosition = edges[edges.startIndex + step.edgeOffset].buildPosition
		let children = edges.enumerated().compactMap { offset, edge -> OnlyIfAvailableAnswers.Binding? in
			guard let property = graph.property(of: edge.child), property.label == label else { return nil }
			let state: OnlyIfAvailableAnswers.Binding.State = if offset == step.edgeOffset {
				.beingBuilt
			} else if edge.buildPosition < childPosition {
				.available
			} else {
				.builtLater
			}
			return OnlyIfAvailableAnswers.Binding(property: property, state: state)
		}
		guard !children.isEmpty else { return inside }
		return OnlyIfAvailableAnswers.bindingsSeenByCall(amongChildren: children, inside: inside.isEmpty ? nil : inside, besideParameters: isRoot, isMockWorld: true) ?? []
	}

	/// What a read of `property` finds on every path above `node`, from `table` or found and kept there: each parent's
	/// answer where it has one, else what is found above that parent. An explicit stack, since a world's declarations can
	/// be as deep as the module has types. Each declaration above a shared one is off every cycle (the table shares nothing
	/// a cycle reaches, `MockWorldsTable`), so the parents are walked as a tree of steps and each node's answers are
	/// found once its parents' are.
	private func answersAbove(_ node: WalkNode, reading property: Property, table: inout [NodeRead: Set<MockWorldAnswerAbove>], steps: inout Int) -> Set<MockWorldAnswerAbove> {
		var entered = Set<WalkNode>()
		var pending = [WalkFrame.enter(node)]
		while let frame = pending.popLast() {
			switch frame {
			case let .enter(current):
				guard table[NodeRead(node: current, property: property)] == nil, entered.insert(current).inserted else { continue }
				let answered = walkSteps(beneath: current).map { step in
					steps += 1
					return (parent: step.parent, answer: answer(at: step, reading: property, bindsRename: false))
				}
				pending.append(.finish(current, answered))
				pending += answered.filter { $0.answer == nil }.map { WalkFrame.enter($0.parent) }
			case let .finish(current, answered):
				var found = Set<MockWorldAnswerAbove>()
				for (parent, answer) in answered {
					found.formUnion(answer.map { [$0] } ?? table[NodeRead(node: parent, property: property)] ?? [])
				}
				table[NodeRead(node: current, property: property)] = found
			}
		}
		return table[NodeRead(node: node, property: property)] ?? []
	}

	/// A declaration of the world: one it keeps in its top graph, or one of the shared graph, by its position there.
	private enum WalkNode: Hashable {
		case top(DeclarationID)
		case shared(DeclarationID)
	}

	/// A declaration of the world and a property read above it: a cell of the walk's table.
	private struct NodeRead: Hashable {
		let node: WalkNode
		let property: Property
	}

	/// A declaration of the world and a label its calls see: a cell of the table of what each call sees.
	private struct NodeLabel: Hashable {
		let node: WalkNode
		let label: String
	}

	/// One frame of the stack of what each call sees: a node to find what its calls see, or one whose parents' calls are
	/// found, with the steps up to them.
	private enum SeenFrame {
		case enter(WalkNode)
		case finish(WalkNode, [WalkStep])
	}

	/// One frame of the walk's stack: a node to find the answers above, or one whose parents' answers are found.
	private enum WalkFrame {
		case enter(WalkNode)
		case finish(WalkNode, [(parent: WalkNode, answer: MockWorldAnswerAbove?)])
	}

	/// One step of the walk: the parent whose children and declarations answer, and the offset among the parent's edges
	/// of the edge the path comes by.
	private struct WalkStep {
		let parent: WalkNode
		let edgeOffset: Int
	}

	/// The steps up from `node`: one per edge of each parent the world reaches it through that builds it. Every such parent
	/// has one, since the world's parents of a declaration are the walk's sources of its edges
	/// (`MockWorldSharedParents.parents(ofShared:)`, `TypeFactsGraph.parents(of:)`).
	private func walkSteps(beneath node: WalkNode) -> [WalkStep] {
		let child = declaration(of: node)
		return parents(ofNode: node).flatMap { parent in
			let (graph, declaration) = graphAndDeclaration(of: parent)
			return graph.edgeFacts(from: declaration).enumerated().compactMap { offset, edge in
				graph.graph.nodes[Int(edge.child)] == child ? WalkStep(parent: parent, edgeOffset: offset) : nil
			}
		}
	}

	/// What `step`'s parent answers a read of `property` from beneath the edge the step comes by, or `nil` where it
	/// declares nothing of the label and the read goes on above it. Its children of the label are the nearest
	/// declarations: the read finds one built before that edge's child that provides a form it reads, or nothing (one
	/// still being built, as the child, or built after it, hides what is above). The mock root's level holds its children
	/// beside what it binds before them, so a read that finds none of its children reaches those bindings. Beneath any
	/// other parent, its forwarded properties and the dependencies it instantiates that no scope builds are next. A rename
	/// (`bindsRename`) is bound from what its scope creates first, and a rename that keeps its label is no declaration of it.
	private func answer(at step: WalkStep, reading property: Property, bindsRename: Bool) -> MockWorldAnswerAbove? {
		let (graph, parent) = graphAndDeclaration(of: step.parent)
		let scope = graph.scope(of: parent)
		if bindsRename, let created = scope.createdBinding(of: property) {
			return .value(created)
		}
		let edges = graph.edgeFacts(from: parent)
		let childPosition = edges[edges.startIndex + step.edgeOffset].buildPosition
		let bindings = edges.enumerated().compactMap { offset, edge -> (property: Property, isBuiltBefore: Bool)? in
			guard let declared = graph.property(of: edge.child), declared.label == property.label, !(bindsRename && graph.kind(of: edge.child) == .alias) else { return nil }
			return (declared, offset != step.edgeOffset && edge.buildPosition < childPosition)
		}
		if let provided = bindings.first(where: { $0.isBuiltBefore && ScopeGenerator.provides($0.property, aFormReadBy: property) }) {
			return .value(provided.property)
		} else if step.parent == .top(topGraph.rootDeclaration) {
			return .mockRoot
		} else if !bindings.isEmpty {
			return .nothing
		} else if bindsRename {
			// A rename reads the declarations its scope is built beneath, not what that scope forwards.
			return nil
		}
		let declared = scope.instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property) + scope.instantiatedDependenciesNotGenerated.map(\.property)
		return declared.first { $0.label == property.label }.map { ScopeGenerator.provides($0, aFormReadBy: property) ? .value($0) : .nothing }
	}

	/// The parents the world reaches `node` through: a shared declaration's are the world's, and so are those of a
	/// declaration it keeps top that a shared one builds; any other top declaration's are its top graph's.
	private func parents(ofNode node: WalkNode) -> [WalkNode] {
		switch node {
		case let .shared(declaration):
			walkNodes(of: parents(of: declaration))
		case let .top(declaration):
			if let worldParents = sharedParents.parents(ofTopDeclaration: declaration) {
				walkNodes(of: worldParents)
			} else {
				topGraph.parents(of: declaration).map { WalkNode.top($0.parent) }
			}
		}
	}

	private func walkNodes(of worldParents: [MockWorldsSharedGraph.Parent]) -> [WalkNode] {
		worldParents.compactMap { parent in
			switch parent {
			case let .top(tableID):
				topDeclarationByTableID[tableID].map(WalkNode.top)
			case let .shared(declaration):
				.shared(declaration)
			}
		}
	}

	private func graphAndDeclaration(of node: WalkNode) -> (graph: TypeFactsGraph, declaration: DeclarationID) {
		switch node {
		case let .top(declaration): (topGraph, declaration)
		case let .shared(declaration): (shared, declaration)
		}
	}

	private func declaration(of node: WalkNode) -> TypeFactsDeclaration {
		let (graph, declaration) = graphAndDeclaration(of: node)
		return graph.graph.nodes[Int(declaration)]
	}

	private let sharedParents: MockWorldSharedParents
	private let fold: MockWorldsSharedParentsFold
	private let topGraph: TypeFactsGraph
	private let topDeclarationByTableID: [Int32: DeclarationID]
	private let shared: TypeFactsGraph
	private let rootBindings: [Property]
	/// The answers of each read only if available a row of the world asked.
	private var answersByRead = [ReadOnlyIfAvailable: [MockWorldAnswerAbove]]()
	/// What a read of each property finds above each declaration of the world, and what each call of a declaration sees
	/// of a label, kept for every later read of the world.
	private var readTable = [NodeRead: Set<MockWorldAnswerAbove>]()
	private var seenTable = [NodeLabel: Set<[OnlyIfAvailableAnswers.Binding]>]()
}

/// What a read only if available finds on one path above the declaration that makes it, in one world
/// (`MockWorldParents.answersAbove(_:reading:)`).
enum MockWorldAnswerAbove: Hashable, Sendable {
	/// A nearer declaration built before the path's branch that provides a form the read reads.
	case value(Property)
	/// A nearer declaration of the label that gives the read nothing: still being built, built after the branch, or of a
	/// form the read does not read.
	case nothing
	/// No declaration between the read and the mock root's level but none of the root's children that provides it: what
	/// the root binds before its nodes answers (`MockWorldParents.rootBindings(ofLabel:)`).
	case mockRoot
	/// Not one path's answer: the world's calls of the declaration see declarations of the label that the world built
	/// whole refuses to pass one variant (`OnlyIfAvailableAnswers.bindings(merging:with:isMockWorld:)`), so its row is none. Listed
	/// after every path's answer, and only where it holds.
	case answeredApart

	var description: String {
		switch self {
		case let .value(property): "value \(property.asSource)"
		case .nothing: "nothing"
		case .mockRoot: "mock root"
		case .answeredApart: "answered apart"
		}
	}
}

/// One question a record asks of its declaration's parents in one world (`MockWorldParents`), with its argument.
enum MockWorldParentsQuestion: Hashable, Sendable {
	case isSentToActor(DeclarationID)
	case hasExactlyOneParent(DeclarationID)
	case firstParentCapturesOverridesLocal(DeclarationID)
	case answersAbove(DeclarationID, reading: Property)
	case renameAnswers(DeclarationID, fulfilledBy: Property)
	case rootBindings(label: String)
	case readsOverridesOfChildCapturingLocal(DeclarationID)
	case hasParentBuiltInSendableFunction(DeclarationID)
	case overridesHandedToChildren(DeclarationID)
	case isBeneathChildOfSendableNode(DeclarationID)

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case .isSentToActor: "isSentToActor"
		case .hasExactlyOneParent: "hasExactlyOneParent"
		case .firstParentCapturesOverridesLocal: "firstParentCapturesOverridesLocal"
		case .answersAbove: "answersAbove"
		case .renameAnswers: "renameAnswers"
		case .rootBindings: "rootBindings"
		case .readsOverridesOfChildCapturingLocal: "readsOverridesOfChildCapturingLocal"
		case .hasParentBuiltInSendableFunction: "hasParentBuiltInSendableFunction"
		case .overridesHandedToChildren: "overridesHandedToChildren"
		case .isBeneathChildOfSendableNode: "isBeneathChildOfSendableNode"
		}
	}

	/// The question's argument, as a report spells it: the declaration's position in the shared graph, with the property
	/// a read only if available reads, or the label asked of the mock root's bindings.
	var argument: String {
		switch self {
		case let .isSentToActor(declaration), let .hasExactlyOneParent(declaration), let .firstParentCapturesOverridesLocal(declaration),
		     let .readsOverridesOfChildCapturingLocal(declaration), let .hasParentBuiltInSendableFunction(declaration),
		     let .overridesHandedToChildren(declaration), let .isBeneathChildOfSendableNode(declaration):
			"d\(declaration)"
		case let .answersAbove(declaration, property), let .renameAnswers(declaration, property):
			"d\(declaration) \(property.asSource)"
		case let .rootBindings(label):
			label
		}
	}

	/// The answer `parents` give the question, as text.
	func answer(in parents: MockWorldParents) -> String {
		switch self {
		case let .isSentToActor(declaration):
			"\(parents.isSentToActor(declaration))"
		case let .hasExactlyOneParent(declaration):
			"\(parents.hasExactlyOneParent(declaration))"
		case let .firstParentCapturesOverridesLocal(declaration):
			"\(parents.firstParentCapturesOverridesLocal(declaration))"
		case let .answersAbove(declaration, property):
			Self.spelled(parents.answersAbove(declaration, reading: property))
		case let .renameAnswers(declaration, property):
			Self.spelled(parents.renameAnswers(declaration, fulfilledBy: property))
		case let .rootBindings(label):
			Self.spelled(parents.rootBindings(ofLabel: label))
		case let .readsOverridesOfChildCapturingLocal(declaration):
			"\(parents.readsOverridesOfChildCapturingLocal(declaration))"
		case let .hasParentBuiltInSendableFunction(declaration):
			"\(parents.hasParentBuiltInSendableFunction(declaration))"
		case let .overridesHandedToChildren(declaration):
			Self.spelled(parents.overridesHandedToChildren(ofCapturingChild: declaration))
		case let .isBeneathChildOfSendableNode(declaration):
			"\(parents.isBeneathChildOfSendableNode(declaration))"
		}
	}

	/// A path handed to children as a report spells it, `nil` where the world holds no parent of the declaration: its
	/// members after the local a `@Sendable` function captures, which they are read from (`label: Type`), since only such a
	/// path is asked (`NodeRecords.mockOverridesOfChildren(of:in:slots:)`). The members are walked, not recursed, since a
	/// path is as deep as the mock's tree.
	static func spelled(_ path: ValuePath?) -> String {
		guard var current = path else { return "nil" }
		var members = [String]()
		while case let .memberRead(name, base) = current {
			members.append(name)
			current = base.value
		}
		var spelled = current.reads.first.map { "\($0.label): \($0.property.typeDescription.asSource)" } ?? "\(current)"
		for member in members.reversed() {
			spelled += ".\(member)"
		}
		return spelled
	}

	/// Root bindings as a report spells them.
	static func spelled(_ bindings: [Property]) -> String {
		"[\(bindings.map(\.asSource).joined(separator: ", "))]"
	}

	/// Answers above as a report spells them.
	static func spelled(_ answers: [MockWorldAnswerAbove]) -> String {
		"[\(answers.map(\.description).joined(separator: ", "))]"
	}
}

/// One question a row's record asked as it was made: of a world's names (`MockRootNamesQuestion`), or of its
/// declaration's parents in the world (`MockWorldParentsQuestion`). Both are entries of one log (`MockRootNamesLog`), so
/// a row is shared by the worlds that answer every question it asked alike.
enum MockWorldQuestion: Hashable, Sendable {
	case names(MockRootNamesQuestion)
	case parents(MockWorldParentsQuestion)

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case let .names(question): question.name
		case let .parents(question): question.name
		}
	}

	/// The question's argument, as a report spells it.
	var argument: String {
		switch self {
		case let .names(question): question.argument
		case let .parents(question): question.argument
		}
	}

	/// The answer a world, its names and its parents, gives the question.
	func answer(in names: some MockRootNamesReading, parents: MockWorldParents) -> String {
		switch self {
		case let .names(question): question.answer(in: names)
		case let .parents(question): question.answer(in: parents)
		}
	}
}
