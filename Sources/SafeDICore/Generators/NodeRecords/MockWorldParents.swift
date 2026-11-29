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
/// shared graph: the parents the world reaches a shared declaration through
/// (`MockWorldsSharedGraph.World.parentsByDeclaration`), its own top declarations and the shared graph's, which differ
/// by world, where the shared graph gives the declaration a world calls first no parent.
/// A row logs each answer (`MockWorldQuestion.parents`), so a later world shares the row only where it answers alike.
///
/// Made once per world by the rows (`MockWorldsRows`) and read by each row made for that world, on the task that makes
/// them; it holds the world's parents and top graph by value, for as long as the rows' initializer runs.
struct MockWorldParents: Sendable {
	/// - Parameters:
	///   - world: The world, as the shared graph keeps it.
	///   - shared: The shared graph.
	///   - rootBindings: What the world's mock root binds before its nodes (`rootBindings(ofLabel:)`).
	init(world: MockWorldsSharedGraph.World, shared: TypeFactsGraph, rootBindings: [Property]) {
		self.rootBindings = rootBindings
		var parentsByDeclaration = world.parentsOfTopDeclarationsBeneathShared
		for (declaration, parents) in world.parentsByDeclaration {
			parentsByDeclaration[declaration] = parents
		}
		self.parentsByDeclaration = parentsByDeclaration
		topGraph = world.topGraph
		topDeclarationByTableID = world.topDeclarationByTableID
		self.shared = shared
	}

	/// Whether some parent the world reaches `declaration` through is an actor the mock builds with its initializer
	/// (`NodeRecords.isActorBuiltWithInitializer(_:in:)`), asked of the graph that holds the parent.
	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		parents(of: declaration).contains { parent in
			switch parent {
			case let .top(tableID):
				topDeclarationByTableID[tableID].map { NodeRecords.isActorBuiltWithInitializer($0, in: topGraph) } ?? false
			case let .shared(sharedDeclaration):
				NodeRecords.isActorBuiltWithInitializer(sharedDeclaration, in: shared)
			}
		}
	}

	/// Whether the world reaches `declaration` through exactly one parent.
	func hasExactlyOneParent(_ declaration: DeclarationID) -> Bool {
		parents(of: declaration).count == 1
	}

	/// Whether the first parent the world reaches `declaration` through is a node other than the root, built in a
	/// `@Sendable` function of its own, that captures the local its override is read into
	/// (`NodeRecords.capturesOverridesLocal(_:in:)`): a node the root alone builds. The parents are in the order the
	/// world built whole lists them (`TypeFactsGraph.parents(of:)`, each parent in the walk's order of nodes, each its
	/// edges in order), since both walk one graph's edges from one root (`MockWorldsSharedGraph.World.parentsByDeclaration`),
	/// so the first is the world built whole's. A shared parent is built beneath a root's child at the nearest
	/// (`MockWorldsTable`), never by the root alone. A parent the world keeps top is asked of the top graph, which lacks
	/// a shared parent of it (a child of the root a shared declaration builds too); such a node built in a `@Sendable`
	/// function has two parents, which refuses the world (`NodeRecords.mockSendableRefusals(of:in:)`), so its answer is
	/// never read.
	func firstParentCapturesOverridesLocal(_ declaration: DeclarationID) -> Bool {
		switch parents(of: declaration).first {
		case let .top(tableID):
			// The root builds no shared declaration, and its kind is built in no `@Sendable` function.
			guard let parent = topDeclarationByTableID[tableID] else { return false }
			return NodeRecords.isBuiltInSendableFunction(parent, in: topGraph) && NodeRecords.capturesOverridesLocal(parent, in: topGraph)
		case .shared, nil:
			return false
		}
	}

	/// The parents the world reaches `declaration`, a declaration of the shared graph, through; none for one the world
	/// does not reach, which no record the world takes asks of.
	private func parents(of declaration: DeclarationID) -> [MockWorldsSharedGraph.Parent] {
		parentsByDeclaration[declaration] ?? []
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
	func answersAbove(_ declaration: DeclarationID, reading property: Property) -> [MockWorldAnswerAbove] {
		answers(beneath: .shared(declaration), reading: property, firstStepBindsRename: false)
	}

	/// What the rename only if available `rename`, fulfilled by `property`, is bound from on each path by which the world
	/// reaches it, as `OnlyIfAvailableAnswers` binds it: a property its scope creates, else a child of the scope that
	/// declares the rename built before it, else the nearest declaration above that scope (`answersAbove(_:reading:)`).
	func renameAnswers(_ rename: DeclarationID, fulfilledBy property: Property) -> [MockWorldAnswerAbove] {
		answers(beneath: .shared(rename), reading: property, firstStepBindsRename: true)
	}

	/// A declaration of the world: one it keeps in its top graph, or one of the shared graph, by its position there.
	private enum WalkNode: Hashable {
		case top(DeclarationID)
		case shared(DeclarationID)
	}

	/// One step of the walk: the parent whose children and declarations answer, and the child the path comes from.
	private struct WalkStep: Hashable {
		let parent: WalkNode
		let child: WalkNode
		let bindsRename: Bool
	}

	/// The walk up from `start` behind `answersAbove(_:reading:)` and `renameAnswers(_:fulfilledBy:)`, an explicit stack
	/// over the world's parents, each step once; it dies with the call.
	private func answers(beneath start: WalkNode, reading property: Property, firstStepBindsRename: Bool) -> [MockWorldAnswerAbove] {
		var found = Set<MockWorldAnswerAbove>()
		var visited = Set<WalkStep>()
		var pending = parents(ofNode: start).map { WalkStep(parent: $0, child: start, bindsRename: firstStepBindsRename) }
		while let step = pending.popLast() {
			guard visited.insert(step).inserted else { continue }
			if let answer = answer(at: step, reading: property) {
				found.insert(answer)
			} else {
				pending += parents(ofNode: step.parent).map { WalkStep(parent: $0, child: step.parent, bindsRename: false) }
			}
		}
		return found.sorted { $0.description < $1.description }
	}

	/// What `step`'s parent answers a read of `property` from beneath `step`'s child, or `nil` where it declares nothing
	/// of the label and the read goes on above it. Its children of the label are the nearest declarations: the read finds
	/// one built before the child that provides a form it reads, or nothing (one still being built, as the child, or
	/// built after it, hides what is above). The mock root's level holds its children beside what it binds before them, so a
	/// read that finds none of its children reaches those bindings. Beneath any other parent, its forwarded properties and
	/// the dependencies it instantiates that no scope builds are next. A rename is bound from what its scope creates first,
	/// and a rename that keeps its label is no declaration of it.
	private func answer(at step: WalkStep, reading property: Property) -> MockWorldAnswerAbove? {
		let (graph, parent) = graphAndDeclaration(of: step.parent)
		let scope = graph.scope(of: parent)
		if step.bindsRename, let created = scope.createdBinding(of: property) {
			return .value(created)
		}
		let child = declaration(of: step.child)
		let edges = graph.edgeFacts(from: parent)
		let childPosition = edges.first { graph.graph.nodes[Int($0.child)] == child }?.buildPosition ?? 0
		let bindings = edges.compactMap { edge -> (property: Property, isBuiltBefore: Bool)? in
			guard let declared = graph.property(of: edge.child), declared.label == property.label, !(step.bindsRename && graph.kind(of: edge.child) == .alias) else { return nil }
			return (declared, graph.graph.nodes[Int(edge.child)] != child && edge.buildPosition < childPosition)
		}
		if let provided = bindings.first(where: { $0.isBuiltBefore && ScopeGenerator.provides($0.property, aFormReadBy: property) }) {
			return .value(provided.property)
		} else if step.parent == .top(topGraph.rootDeclaration) {
			return .mockRoot
		} else if !bindings.isEmpty {
			return .nothing
		} else if step.bindsRename {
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
			return walkNodes(of: parents(of: declaration))
		case let .top(declaration):
			if let index = shared.graph.index(of: topGraph.graph.nodes[Int(declaration)]), let worldParents = parentsByDeclaration[DeclarationID(index)] {
				return walkNodes(of: worldParents)
			} else {
				return topGraph.parents(of: declaration).map { WalkNode.top($0.parent) }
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

	private let parentsByDeclaration: [DeclarationID: [MockWorldsSharedGraph.Parent]]
	private let topGraph: TypeFactsGraph
	private let topDeclarationByTableID: [Int32: DeclarationID]
	private let shared: TypeFactsGraph
	private let rootBindings: [Property]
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

	var description: String {
		switch self {
		case let .value(property): "value \(property.asSource)"
		case .nothing: "nothing"
		case .mockRoot: "mock root"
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

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case .isSentToActor: "isSentToActor"
		case .hasExactlyOneParent: "hasExactlyOneParent"
		case .firstParentCapturesOverridesLocal: "firstParentCapturesOverridesLocal"
		case .answersAbove: "answersAbove"
		case .renameAnswers: "renameAnswers"
		case .rootBindings: "rootBindings"
		}
	}

	/// The question's argument, as a report spells it: the declaration's position in the shared graph, with the property
	/// a read only if available reads, or the label asked of the mock root's bindings.
	var argument: String {
		switch self {
		case let .isSentToActor(declaration), let .hasExactlyOneParent(declaration), let .firstParentCapturesOverridesLocal(declaration):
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
		}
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
