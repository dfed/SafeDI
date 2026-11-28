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
/// `hasExactlyOneParent(_:)`), answered for one world of the mock worlds' shared graph: the parents the world reaches a
/// shared declaration through (`MockWorldsSharedGraph.World.parentsByDeclaration`), its own top declarations and the
/// shared graph's, which differ by world, where the shared graph gives the declaration a world calls first no parent.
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

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case .isSentToActor: "isSentToActor"
		case .hasExactlyOneParent: "hasExactlyOneParent"
		}
	}

	/// The question's argument, as a report spells it: the declaration's position in the shared graph.
	var argument: String {
		switch self {
		case let .isSentToActor(declaration), let .hasExactlyOneParent(declaration):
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
