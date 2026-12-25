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

/// The records of the mock worlds' shared graph (`MockWorldsSharedGraph`), made once per module: a row per shared
/// variant and set of answers its record read of a world's names (`MockRootNames`). The shared graph has no mock root,
/// so its own names are empty: a variant's row is made with the names of the first world that reaches it, and each
/// answer its making read is logged (`MockRootNamesLog`); a later world that answers every logged question alike takes
/// the row, and one that answers one otherwise makes another row of the same variant with its own names. What a record's
/// making asks of its declaration's parents (whether an actor is sent it, whether one body builds it, whether its first
/// parent is a `@Sendable` function's node whose overrides local it captures) differs by world, since a shared
/// declaration's parents do and the shared graph gives the declaration a world calls first none: the world answers each
/// from the parents it reaches the declaration through (`MockWorldParents`), and the answer is an entry of the same log.
/// A world's walk stops at its frontier calls: each takes the first row of its variant whose own log the world answers
/// alike and whose callee rows it takes in turn, each row checked at most once per world, and the walk goes beneath a
/// frontier call only where no row matches, to make the rows that are missing. No path, parent, count or world identity enters a row's identity otherwise: only the variant,
/// the log, and the rows it calls.
///
/// A row holds its record with the overrides its placing body hands its children unresolved
/// (`ValuePath.handedToChildrenByPlacingBody`), which each body that places it resolves, and its record's `PlanNode` is
/// the one every world that takes the row reads. Its children are held by reference, as the rows it calls: the record
/// is made from a placeholder per call (its function is declared where it calls anything), never from a child's place.
///
/// The whole-world passes of a world's walk
/// (`NodeRecords.init(world:seamHoles:outerDeclarations:declaredTypeNames:)`) are decided here, each where it
/// is used: `mockLoopLevels` is none (the table shares no member of a loop of builders, and only a whole world finds
/// them, `NodeRecordMockLoopFacts`), and
/// `NodeBuildOrder`'s order is the edges' build positions, read as they are; `MockEnteredSlots` is none, since the table
/// shares nothing a cycle reaches; what a variant reads of `mockNamesReadApart` is a question of the names (`labelsReadApart(by:in:)`),
/// and a variant that reads one is no row; `OnlyIfAvailableAnswers` follow the calls from a root, so a variant whose
/// declaration receives or renames a label only if available is answered by the world from the declaration's ancestors
/// (`MockWorldParents.answersAbove(_:reading:)`, `renameAnswers(_:fulfilledBy:)`) and, where a path reaches the mock
/// root's level, from what the root binds of the label (`rootBindings(ofLabel:)`), each a question of the row's log, so
/// two worlds that answer alike share the row; a read from above no declaration of the shared graph answers is typed
/// by the same question of the root's bindings (`reads(of:in:arrivals:answers:rootBindings:)`), so two worlds whose
/// roots bind the label otherwise take two rows; `DeclarationsAnsweringReads` judges a world,
/// whose refusal takes no row, so it does not run here.
///
/// Built only where a test observes the rows (`MockWorldsRowsObservation`) or turns sharing on, by the mock worlds'
/// pre-pass (`MockWorldsSharing`). It holds every row's record for as long as
/// the mock generation that made it keeps it: one run's.
struct MockWorldsRows: Sendable {
	/// Why a shared variant, with one world's names, has no record.
	enum NoRowReason: Equatable, Sendable {
		/// The declaration holds a refusal of node records (`NodeRecordRefusal`), or making its record threw one.
		case refused(NodeRecordRefusal)
		/// The declaration receives a label the world's mock root binds apart (`MockRootNames.namesBoundAgain`,
		/// `wrapperBindingNames`, an uncovered dependency's parameter), whose name a declaration above it can hide
		/// (`NodeRecords.mockNamesReadApart(in:)`).
		case readsNameMockRootBindsApart

	}

	/// One row: a shared variant, made with one world's names.
	struct Row: Sendable {
		/// The shared variant the row is of.
		let sharedVariant: VariantID
		/// The row's record, or why it has none.
		let content: Result<PlaceRecord, NoRowError>
		/// The rows the variant calls, by row ID, in the order its body builds them.
		let callees: [Int32]
		/// Each question the record's making asked of the world's names, with the answer it read, in the order it asked.
		let namesLog: [(question: MockWorldQuestion, answer: String)]
		/// Whether the module's configurations leave out the edge from the variant's node to each callee
		/// (`MockRootNames.edgesConfigurationsLeaveOut`), in the order of `callees`, where the node is overridden by its
		/// configuration, whose fields and walk read it (`NodeRecords.mockConfigurationRecords(in:handWrittenMockDefaultParameters:)`);
		/// `nil` where it is not. Asked of the world's names as the record is made, so it is an answer of the row's log
		/// and two worlds that answer it otherwise take two rows.
		let calleesLeftOut: [Bool]?
		/// Whether the variant is built in the `@Sendable` family (`TypeFactsWorld.family(of:)`), a fact of the shared
		/// variant.
		let isInSendableFamily: Bool
		/// What the variant's function reads from above (`reads(of:in:arrivals:answers:rootBindings:)`), one entry per label, in the order
		/// of the declaration's reads: none where the row has no record. That order is the shared variant's, its reads' IDs
		/// in the shared graph, which `TypeFactsGraph.init` interns where the shared graph's walk first meets each read
		/// (`ownReads(of:forMockGeneration:labels:formsReadOnlyIfAvailable:)`, over the shared subtree alone), so it is the
		/// same for every world that takes the row and is not any world's own order: a world built whole interns its root's
		/// children first, each reading its own label, so it can order the same reads otherwise, and
		/// `differences(fromWorldsBuiltWhole:)` compares the reads sorted.
		let reads: [RowRead]
	}

	/// `NoRowReason` as an error, so a row's content is a `Result`.
	struct NoRowError: Error {
		let reason: NoRowReason
	}

	/// Every row, by row ID.
	let rows: [Row]
	/// The rows each world takes, in the order of the table's worlds: of each shared variant it reaches, the row it takes.
	let rowOfVariantByWorld: [WorldRows]
	/// The shared graph the rows are of, which holds each world's top graph until the sharing hands them out
	/// (`MockWorldsSharing.takingWorlds()`).
	private(set) var shared: MockWorldsSharedGraph
	/// How many steps each world's walk above its reads only if available took (`MockWorldParents.walkStepCount`), in the
	/// order of the table's worlds; 0 for a world that takes no row. Read only by a test's report.
	let walkStepCountByWorld: [Int]

	/// The rows one world takes, by the shared variant each is of: only the variants the world reaches, each with its row,
	/// in the order the world's walk gives each its row, and a dictionary from a variant to its position there, built as
	/// the walk meets each, so that asking a variant's row costs the same however many variants the shared graph has, and
	/// nothing is as long as the shared graph has variants (a column of every variant per world grew with the worlds times
	/// the variants). A dictionary rather than a sorted list searched: the walk asks a variant's row before it gives it
	/// one, so a sorted list would be searched and moved at each insertion. Nothing iterates the dictionary.
	struct WorldRows: Sendable {

		/// Each variant the world reaches with its row, in the order the walk gave each its row.
		private var entries = [(variant: VariantID, row: Int32)]()
		/// Each reached variant's position in `entries`.
		private var positionByVariant = [VariantID: Int]()
	}

}

/// The mock worlds' shared graph, read with one world's names, which log what each record reads of them: the world a
/// row's record is made in (`MockWorldsRows`). Where it is made for one world (`parents`), it answers what a record asks
/// of a declaration's parents as that world does, and logs each answer beside the names'; otherwise it answers from the
/// shared graph's own parents. Made for one row, on the task that makes it.
struct MockWorldsRowWorld: NodeRecordSources {
	let graph: TypeFactsGraph
	let names: LoggedMockRootNames
	/// The shared graph's, which holds none: a row is a declaration the worlds share, and a call of another module's
	/// public mock is never shared (`MockWorldsTable`), so no row reads a call part.
	let publicMockCallParts: MockWorldsCallParts
	/// The parents of the world the row is made for, `nil` where the shared graph's own parents answer.
	var parents: MockWorldParents?
	/// The shared graph's answers of `NodeRecords.reachedInsideAnswers(in:)`, which read only its parents, folded once a
	/// round (`MockWorldsRows.Builder`); empty where the world makes no record.
	var reachedInsideSendableFunctionAnswers = [Bool]()
	var reachedBeneathActorArgumentOrCycleAnswers = [Bool]()

	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.isSentToActor(declaration), constant: $0.fold.constantIsSentToActor(of: declaration), in: $0) { $0.isSentToActor(declaration) } } ?? graph.isSentToActor(declaration)
	}

	/// The answer `parents` give `question`: `constant`, the shared graph's fold's answer, which every world that reaches
	/// the declaration gives, so it is asked of no world and logged in no row (`MockWorldParents.fold`), or, where the
	/// fold holds none, the world's own, logged.
	private func logged(_ question: MockWorldParentsQuestion, constant: Bool?, in parents: MockWorldParents, answer: (MockWorldParents) -> Bool) -> Bool {
		if let constant {
			return constant
		}
		let answer = answer(parents)
		names.log.record(.parents(question), answer: "\(answer)")
		return answer
	}

	var mockRootNames: LoggedMockRootNames {
		names
	}

	/// None: a row is at no root's level (`NodeRecordVariantFacts.rootLevelNames`). Read where a record asks whether a node
	/// names its children apart, which asks the root's level only of the root.
	var rootLevelNames: MockRootNames {
		MockRootNames()
	}

	var isMockWorld: Bool {
		graph.isMockWorld
	}

	var rootDeclaration: DeclarationID {
		graph.rootDeclaration
	}

	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool {
		graph.isBuiltByRootAlone(declaration)
	}

	var declarationCount: Int {
		graph.declarationCount
	}

	func kind(of declaration: DeclarationID) -> TypeFactsKind {
		graph.kind(of: declaration)
	}

	func construction(of declaration: DeclarationID) -> TypeFactsConstruction {
		graph.construction(of: declaration)
	}

	func isOnCycle(_ declaration: DeclarationID) -> Bool {
		graph.isOnCycle(declaration)
	}

	/// The shared graph has no root, so the root the records ask of (`TypeFactsGraph.noRoot`) builds nothing.
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32> {
		declaration == TypeFactsGraph.noRoot ? [] : graph.edges(from: declaration)
	}

	func madeAgain(of variant: VariantID) -> ArraySlice<Int32> {
		graph.madeAgain(of: variant)
	}

	func parents(of declaration: DeclarationID) -> ArraySlice<TypeFactsParent> {
		graph.parents(of: declaration)
	}

	func reads(of declaration: DeclarationID) -> ArraySlice<ReadID> {
		graph.reads(of: declaration)
	}

	func read(_ read: ReadID) -> Read {
		graph.read(read)
	}

	func declaration(of variant: VariantID) -> DeclarationID {
		graph.declaration(of: variant)
	}

	func keys(of variant: VariantID) -> ArraySlice<AnswerID> {
		graph.keys(of: variant)
	}

	func outcomes(of variant: VariantID) -> ArraySlice<TypeFactsOutcome> {
		graph.outcomes(of: variant)
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.scope(of: declaration)
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.property(of: declaration)
	}

	func text(ofLabel label: WorldLabelID) -> String {
		graph.text(ofLabel: label)
	}
}

