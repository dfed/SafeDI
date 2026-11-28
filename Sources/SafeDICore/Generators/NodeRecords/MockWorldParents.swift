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
	init(world: MockWorldsSharedGraph.World, shared: TypeFactsGraph) {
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

	private let parentsByDeclaration: [DeclarationID: [MockWorldsSharedGraph.Parent]]
	private let topGraph: TypeFactsGraph
	private let topDeclarationByTableID: [Int32: DeclarationID]
	private let shared: TypeFactsGraph
}

/// One question a record asks of its declaration's parents in one world (`MockWorldParents`), with its argument.
enum MockWorldParentsQuestion: Hashable, Sendable {
	case isSentToActor(DeclarationID)
	case hasExactlyOneParent(DeclarationID)
	case firstParentCapturesOverridesLocal(DeclarationID)

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case .isSentToActor: "isSentToActor"
		case .hasExactlyOneParent: "hasExactlyOneParent"
		case .firstParentCapturesOverridesLocal: "firstParentCapturesOverridesLocal"
		}
	}

	/// The question's argument, as a report spells it: the declaration's position in the shared graph.
	var argument: String {
		switch self {
		case let .isSentToActor(declaration), let .hasExactlyOneParent(declaration), let .firstParentCapturesOverridesLocal(declaration):
			"d\(declaration)"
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
		}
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
