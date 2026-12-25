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
/// what is found above it. An answer the fold gives every world alike is a constant (`fold`), which no row logs.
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
		sharedParents = { fatalError("REHEARSAL") }()
		fold = shared.parentsFold
		topGraph = world.topGraph
		topDeclarationByTableID = world.topDeclarationByTableID
		self.shared = shared.graph
	}

	/// Whether some parent the world reaches `declaration` through is an actor the mock builds with its initializer
	/// (`NodeRecords.isActorBuiltWithInitializer(_:in:)`), asked of the graph that holds the parent.
	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		sharedParents.isSentToActor(ofShared: declaration)
	}

	/// How many steps of the walk the world's reads took (`answers(found:)`): one per parent's edge to a declaration above
	/// a read only if available, per property read, of the reads its rows asked. Read only by a test (`MockWorldsRowsReport`).
	private(set) var walkStepCount = 0

	/// A read only if available of a shared declaration: the declaration, the property it reads, and whether it is a
	/// rename's, which its scope binds from what it creates first.
	private struct ReadOnlyIfAvailable: Hashable {
		let declaration: DeclarationID
		let property: Property
		let bindsRename: Bool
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

	private let sharedParents: MockWorldSharedParents
	/// The fold of the shared graph's parents, whose constants every world that reaches a declaration answers alike, so a
	/// row that asks one logs nothing.
	let fold: MockWorldsSharedParentsFold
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
	/// whole refuses to pass one variant (`OnlyIfAvailableAnswers.bindings(merging:with:)`), so its row is none. Listed
	/// after every path's answer, and only where it holds.
	case answeredApart

}

/// One question a record asks of its declaration's parents in one world (`MockWorldParents`), with its argument.
enum MockWorldParentsQuestion: Hashable, Sendable {
	case isSentToActor(DeclarationID)
	case isReachedInsideSendableFunction(DeclarationID)
	case hasExactlyOneParent(DeclarationID)
	case firstParentCapturesOverridesLocal(DeclarationID)
	case answersAbove(DeclarationID, reading: Property)
	case renameAnswers(DeclarationID, fulfilledBy: Property)
	case rootBindings(label: String)

}

/// One question a row's record asked as it was made: of a world's names (`MockRootNamesQuestion`), or of its
/// declaration's parents in the world (`MockWorldParentsQuestion`). Both are entries of one log (`MockRootNamesLog`), so
/// a row is shared by the worlds that answer every question it asked alike.
enum MockWorldQuestion: Hashable, Sendable {
	case names(MockRootNamesQuestion)
	case parents(MockWorldParentsQuestion)

}
