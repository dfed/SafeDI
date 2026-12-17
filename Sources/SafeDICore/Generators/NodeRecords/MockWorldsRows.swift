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
/// (`NodeRecords.init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:)`) are decided here, each where it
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

		var description: String {
			switch self {
			case let .refused(refusal): "refused \(refusal.rawValue)"
			case .readsNameMockRootBindsApart: "reads a name the mock root binds apart"
			}
		}
	}

	/// One row: a shared variant, made with one world's names.
	struct Row: Sendable {
		/// The shared variant the row is of.
		let sharedVariant: VariantID
		/// The row's record, or why it has none.
		let content: Result<PlaceRecord, NoRowError>
		/// The types the variant's function spells `@escaping`, its callees' included, which a row that calls it reads
		/// whether or not it is a row.
		let escaping: Set<TypeDescription>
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

	/// - Parameters:
	///   - shared: The module's mock worlds' shared graph, with every world added (`MockWorldsSharedGraph.init(everyWorldOf:recordFacts:)`).
	///   - namesByWorld: The names of each world's mock root, in the order of the table's worlds; `nil` for a world whose
	///     records are not made, which takes no row.
	///   - rootBindingsByWorld: What each world's mock root binds before its nodes, in the order of the table's worlds, which a
	///     receive only if available reads where no nearer declaration answers it (`MockWorldParents.rootBindings(ofLabel:)`).
	init(shared: MockWorldsSharedGraph, namesByWorld: [MockRootNames?], rootBindingsByWorld: [[Property]]) {
		var builder = Builder(shared: shared, namesByWorld: namesByWorld, rootBindingsByWorld: rootBindingsByWorld)
		builder.addWorlds(Array(0..<shared.table.worldCount))
		builder.finishJoinedFacts()
		self = builder.finished()
	}

	private init(rows: [Row], rowOfVariantByWorld: [WorldRows], walkStepCountByWorld: [Int], shared: MockWorldsSharedGraph) {
		self.rows = rows
		self.rowOfVariantByWorld = rowOfVariantByWorld
		self.walkStepCountByWorld = walkStepCountByWorld
		self.shared = shared
	}

	/// The rows of the worlds added so far, which worlds are added to a few at a time (`addWorlds(_:)`), each walked once,
	/// and which `finished()` numbers. Which rows a world takes, and what each row holds, follows no order of the worlds: a
	/// world takes a row of a variant exactly where it answers every question the row's making logged as the world that
	/// made it did, and a world that does so would have logged those questions with those answers itself, since a
	/// record's questions follow its answers; so of two rows of one variant with the same callees no world answers both
	/// logs alike, and the rows of a set of worlds are the same whatever order they are added in. Only their numbers follow
	/// an order, and `finished()` gives them in the order of the worlds. Holds every row made so far and, for each world,
	/// the row it takes of each variant, for as long as the mock worlds' pre-pass keeps it.
	struct Builder {
		/// - Parameter shared: The module's mock worlds' shared graph, of no world yet or of some, to which `addWorlds(_:)`
		///   adds each round's worlds (`MockWorldsSharedGraph.addWorlds(_:)`).
		init(shared: MockWorldsSharedGraph, namesByWorld: [MockRootNames?], rootBindingsByWorld: [[Property]]) {
			self.shared = shared
			self.namesByWorld = namesByWorld
			self.rootBindingsByWorld = rootBindingsByWorld
			mockLoopLevels = NodeRecords.mockLoopLevels(in: shared.graph)
			reachedInside = ([], [])
			noNamesReadApart = NodeRecords.MockNamesReadApart(receivesBoundAgain: [], wrapperArgumentNames: [], namesReadByRenames: [:], receivesPassedNil: [])
			arrivals = TypeFactsReadArrivals(world: shared.graph)
			isBuiltBeneathFill = FilledCallRecordsMemo.declarationsBuiltBeneathFill(in: shared.graph)
			rowsByVariant = []
			rowOfVariantByWorld = [WorldRows?](repeating: nil, count: shared.table.worldCount)
			walkStepCountByWorld = [Int](repeating: 0, count: shared.table.worldCount)
			extendVariantColumns()
		}

		/// Lengthens each column the rows keep per shared variant to the variants the shared graph has after its last round,
		/// the variants a round added holding no row yet, and finds the loop levels and the reads' arrivals of that graph
		/// again: no row reads a fact joined over the worlds (`MockWorldsSharedGraph.finishJoinedFacts()`), so a round's
		/// variants are the ones the rows of every later round read.
		private mutating func extendVariantColumns() {
			let variantCount = shared.graph.variantCount
			let added = variantCount - rowsByVariant.count
			guard added > 0 else { return }
			// No variant that reads a name apart is a row, so the names read apart are none: one entry per variant.
			noNamesReadApart = NodeRecords.MockNamesReadApart(
				receivesBoundAgain: noNamesReadApart.receivesBoundAgain + [[NodeRecords.MockReceiveBoundAgain]](repeating: [], count: added),
				wrapperArgumentNames: noNamesReadApart.wrapperArgumentNames + [[Property: String]](repeating: [:], count: added),
				namesReadByRenames: [:],
				receivesPassedNil: noNamesReadApart.receivesPassedNil + [Set<Property>](repeating: [], count: added),
			)
			rowsByVariant += [[Int32]](repeating: [], count: added)
			GenerationWork.record(3 * added, by: .writingMockWorldsRowColumns)
			mockLoopLevels = NodeRecords.mockLoopLevels(in: shared.graph)
			reachedInside = NodeRecords.reachedInsideAnswers(in: shared.graph)
			arrivals = TypeFactsReadArrivals(world: shared.graph)
			GenerationWork.record(variantCount, by: .findingMockWorldsRowArrivals)
		}

		/// Adds the worlds of `worlds` to the shared graph alone, as one round (`MockWorldsSharedGraph.addWorlds(_:)`), which
		/// makes the top graph of each that no reader made, the batch at once, before their roots are named from their top
		/// graphs; `addWorlds(_:)` then walks them to their rows.
		mutating func addWorldsToSharedGraph(_ worlds: [Int]) async {
			await shared.addWorlds(worlds)
		}

		/// Walks each of `worlds`, indices of the table's worlds a round of the shared graph added
		/// (`addWorldsToSharedGraph(_:)`, or the rounds the shared graph was handed with), in the order given, making the rows
		/// each takes that no world walked before made: one walk per world, counted in
		/// `GenerationWork.Step.walkingMockWorldsForRows`. A world no round added takes no rows.
		mutating func addWorlds(_ worlds: [Int]) {
			extendVariantColumns()
			GenerationWork.record(worlds.count, by: .walkingMockWorldsForRows)
			let graph = shared.graph
			// The variants each variant calls, in the order its body builds them: step 0's build position, which a world's
			// walk reads through `NodeBuildOrder`, whose refusals are of a cycle or a loop of builders, which the table shares
			// none of.
			func calleesInBuildOrder(of variant: VariantID) -> [VariantID] {
				let calls = Array(graph.calls(of: variant))
				return graph.edgeFacts(from: graph.declaration(of: variant)).enumerated()
					.sorted { $0.element.buildPosition < $1.element.buildPosition }
					.map { calls[$0.offset] }
			}
			for worldIndex in worlds {
				guard let world = shared.worldSlots[worldIndex] else { continue }
				var rowOfVariant = WorldRows()
				defer {
					GenerationWork.record(rowOfVariant.count, by: .writingMockWorldsRowColumns)
					rowOfVariantByWorld[worldIndex] = rowOfVariant
				}
				guard let names = namesByWorld[worldIndex], world.builtWholeReason == nil else { continue }
				let parents = MockWorldParents(world: world, shared: shared, rootBindings: rootBindingsByWorld[worldIndex])
				// The world's answers are found as its rows ask them, so what they read is counted once its rows are made.
				defer {
					walkStepCountByWorld[worldIndex] = parents.walkStepCount
					GenerationWork.record(parents.parentVisits, by: .answeringWorldParents)
				}
				// Each frontier call the world makes takes the first row of its variant whose whole subtree the world answers
				// alike (`rowMatches`), and only where none does is the variant's row made, after its callees' rows, each found
				// the same way, with a stack, since a subtree can be as deep as the module has types. Two rows of one variant
				// never both match a world: a row's making reads only the answers its log holds and its callees' rows, so a world
				// that answers one row's log alike and takes its callees would make that very row, and the row a world takes is the
				// one the walk from beneath took before.
				var rowsFailed = Set<Int32>()
				var rowsMatchChecked = 0
				var questionsAsked = 0
				var walkVisits = 0
				defer {
					GenerationWork.record(walkVisits, by: .walkingMockWorldsRows)
					GenerationWork.record(rowsMatchChecked, by: .matchingMockWorldsRows)
					GenerationWork.record(questionsAsked, by: .askingMockWorldsRowQuestions)
				}
				// Whether the world answers `candidate`'s log alike and takes each of its callees, each callee row checked once per
				// world: a row that matches is the world's row of its variant, and one that does not is remembered as such.
				func rowMatches(_ candidate: Int32) -> Bool {
					func settled(_ row: Int32) -> Bool? {
						if let taken = rowOfVariant.row(of: rows[Int(row)].sharedVariant) {
							taken == row
						} else if rowsFailed.contains(row) {
							false
						} else {
							nil
						}
					}
					if let settled = settled(candidate) {
						return settled
					}
					// The rows being checked, each a callee of the one before: one that fails fails every row above it.
					var stack = [(row: candidate, next: 0)]
					while let top = stack.last {
						let row = rows[Int(top.row)]
						if top.next == 0 {
							rowsMatchChecked += 1
							let answersAlike = row.namesLog.allSatisfy { entry in
								questionsAsked += 1
								return entry.question.answer(in: names, parents: parents) == entry.answer
							}
							guard answersAlike else {
								rowsFailed.formUnion(stack.map(\.row))
								return false
							}
						}
						if top.next < row.callees.count {
							stack[stack.count - 1].next += 1
							let callee = row.callees[top.next]
							if let settled = settled(callee) {
								guard settled else {
									rowsFailed.formUnion(stack.map(\.row))
									return false
								}
							} else {
								stack.append((callee, 0))
							}
						} else {
							rowOfVariant.setRow(top.row, of: row.sharedVariant)
							stack.removeLast()
						}
					}
					return true
				}
				for call in world.frontierCalls where rowOfVariant.row(of: call.sharedVariant) == nil {
					walkVisits += 1
					guard !rowsByVariant[Int(call.sharedVariant)].contains(where: rowMatches) else { continue }
					var stack = [(variant: call.sharedVariant, callees: calleesInBuildOrder(of: call.sharedVariant), next: 0)]
					while let top = stack.last {
						if top.next < top.callees.count {
							stack[stack.count - 1].next += 1
							let callee = top.callees[top.next]
							if rowOfVariant.row(of: callee) == nil, !rowsByVariant[Int(callee)].contains(where: rowMatches) {
								stack.append((callee, calleesInBuildOrder(of: callee), 0))
							}
							continue
						}
						stack.removeLast()
						walkVisits += 1
						let calleeRows = top.callees.compactMap { rowOfVariant.row(of: $0) }
						let log = MockRootNamesLog()
						let rowWorld = MockWorldsRowWorld(graph: graph, names: LoggedMockRootNames(names: names, log: log), publicMockCallParts: graph.publicMockCallParts, parents: parents, reachedInsideSendableFunctionAnswers: reachedInside.sendableFunction, reachedBeneathActorArgumentOrCycleAnswers: reachedInside.actorArgumentOrCycle)
						let childrensEscaping = Set(calleeRows.flatMap { rows[Int($0)].escaping })
						let escaping = NodeRecords.typesDeclaredEscaping(by: graph.declaration(of: top.variant), in: graph, besideChildrens: childrensEscaping)
						let calleesReads: [[RowRead]]? = calleeRows.count == top.callees.count ? calleeRows.map { rows[Int($0)].reads } : nil
						let (content, reads) = MockWorldsRows.content(of: top.variant, in: rowWorld, calleeCount: calleeRows.count, calleesReads: calleesReads, childrensEscaping: childrensEscaping, mockLoopLevels: mockLoopLevels, noNamesReadApart: noNamesReadApart, arrivals: arrivals, isBuiltBeneathFill: isBuiltBeneathFill)
						let calleesLeftOut: [Bool]? = if case .success = content {
							MockWorldsRows.calleesLeftOut(of: top.variant, callees: top.callees, in: rowWorld)
						} else {
							nil
						}
						let id = Int32(rows.count)
						rows.append(Row(sharedVariant: top.variant, content: content, escaping: escaping, callees: calleeRows, namesLog: log.entries, calleesLeftOut: calleesLeftOut, isInSendableFamily: graph.family(of: top.variant) == .sendable, reads: reads))
						rowsByVariant[Int(top.variant)].append(id)
						rowOfVariant.setRow(id, of: top.variant)
					}
				}
			}
		}

		/// The rows of the worlds added, with dense IDs in first-meet order: worlds in the order of the table's worlds, each
		/// world's frontier calls in order, callees depth first in the order each body builds them, so the IDs follow no
		/// order the worlds were added in. A world not added takes no row.
		/// Gives the world at `index`, not added yet, the names of its root, `names`, and what that root binds before its
		/// nodes, `rootBindings`: a root named only as its world is added (`MockWorldsSharing`).
		mutating func setNames(_ names: MockRootNames, rootBindings: [Property], ofWorld index: Int) {
			namesByWorld[index] = names
			rootBindingsByWorld[index] = rootBindings
		}

		/// Makes the shared graph's facts joined over every world added (`MockWorldsSharedGraph.finishJoinedFacts()`): once,
		/// after the last round, which no row reads.
		mutating func finishJoinedFacts() {
			shared.finishJoinedFacts()
		}

		func finished() -> MockWorldsRows {
			var newID = [Int32?](repeating: nil, count: rows.count)
			var nextID: Int32 = 0
			for (world, rowOfVariant) in zip(shared.worldSlots, rowOfVariantByWorld) {
				for call in world?.frontierCalls ?? [] {
					guard let first = rowOfVariant?.row(of: call.sharedVariant) else { continue }
					var pending = [first]
					while let row = pending.popLast() {
						guard newID[Int(row)] == nil else { continue }
						newID[Int(row)] = nextID
						nextID += 1
						pending.append(contentsOf: rows[Int(row)].callees.reversed())
					}
				}
			}
			// Every row was made for a world that reaches it, so every row is met.
			let renumbered = rows.indices.map { Int32(newID[$0] ?? Int32($0)) }
			var ordered = rows
			for (index, row) in rows.enumerated() {
				ordered[Int(renumbered[index])] = Row(sharedVariant: row.sharedVariant, content: row.content, escaping: row.escaping, callees: row.callees.map { renumbered[Int($0)] }, namesLog: row.namesLog, calleesLeftOut: row.calleesLeftOut, isInSendableFamily: row.isInSendableFamily, reads: row.reads)
			}
			return MockWorldsRows(
				rows: ordered,
				rowOfVariantByWorld: rowOfVariantByWorld.map { $0?.renumbered(by: renumbered) ?? WorldRows() },
				walkStepCountByWorld: walkStepCountByWorld,
				shared: shared,
			)
		}

		/// The shared graph of the worlds added so far.
		private(set) var shared: MockWorldsSharedGraph
		private var namesByWorld: [MockRootNames?]
		private var rootBindingsByWorld: [[Property]]
		private var mockLoopLevels: NodeRecords.MockLoopLevels
		/// Whether some body that builds each declaration of the shared graph is built in a `@Sendable` function or beneath
		/// one, and whether one is built for an actor's argument or beneath one (`NodeRecords.reachedInsideAnswers(in:)`),
		/// which a row's world answers from the shared graph's own parents: folded once a round, beside the loop levels,
		/// rather than walked for each row that asks.
		private var reachedInside: (sendableFunction: [Bool], actorArgumentOrCycle: [Bool])
		private var noNamesReadApart: NodeRecords.MockNamesReadApart
		private var arrivals: TypeFactsReadArrivals
		/// Whether a fill's tree builds each declaration of the shared graph, found once for every row
		/// (`FilledCallRecordsMemo.init(isBuiltBeneathFillByDeclaration:)`) rather than by a walk of the whole graph for
		/// each row. A round adds variants and edges of no new declaration: the shared graph holds every declaration of
		/// the table from the first (`MockWorldsSharedGraph.topGraphInputs(of:table:recordFacts:)`), and the table shares
		/// no fill, so no round changes what a fill builds.
		private let isBuiltBeneathFill: [Bool]
		private var rows = [Row]()
		private var rowsByVariant: [[Int32]]
		/// The rows each world added takes; `nil` for a world not added.
		private var rowOfVariantByWorld: [WorldRows?]
		private var walkStepCountByWorld: [Int]
	}

	/// Drops every world's top graph the shared graph the rows are of holds (`MockWorldsSharedGraph.droppingWorlds()`),
	/// once the sharing hands the worlds out.
	mutating func droppingWorlds() {
		shared.droppingWorlds()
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
		/// The row of `variant`, `nil` where the world does not reach it.
		func row(of variant: VariantID) -> Int32? {
			positionByVariant[variant].map { entries[$0].row }
		}

		/// The row of each variant the world reaches, in the order the walk gave each its row.
		var rows: [Int32] {
			entries.map(\.row)
		}

		/// How many variants the world reaches.
		var count: Int {
			entries.count
		}

		/// Gives `variant`, which has no row yet, `row`: the walk gives each variant its row once, where it has none.
		fileprivate mutating func setRow(_ row: Int32, of variant: VariantID) {
			positionByVariant[variant] = entries.count
			entries.append((variant, row))
		}

		/// These rows with each row's ID renumbered by `renumbered`, in the same order.
		fileprivate func renumbered(by renumbered: [Int32]) -> WorldRows {
			var rows = self
			rows.entries = GenerationWork.taking(entries, by: .writingMockWorldsRowColumns).map { ($0.variant, renumbered[Int($0.row)]) }
			return rows
		}

		/// Each variant the world reaches with its row, in the order the walk gave each its row.
		private var entries = [(variant: VariantID, row: Int32)]()
		/// Each reached variant's position in `entries`.
		private var positionByVariant = [VariantID: Int]()
	}

	/// The record of `variant` in `world`, the shared graph read with one world's names, or why it has none, and what the
	/// variant's function reads from above where it has one (`reads(of:in:arrivals:answers:rootBindings:)`).
	private static func content(of variant: VariantID, in world: MockWorldsRowWorld, calleeCount: Int, calleesReads: [[RowRead]]?, childrensEscaping: Set<TypeDescription>, mockLoopLevels: NodeRecords.MockLoopLevels, noNamesReadApart: NodeRecords.MockNamesReadApart, arrivals: TypeFactsReadArrivals, isBuiltBeneathFill: [Bool]) -> (Result<PlaceRecord, NoRowError>, [RowRead]) {
		let declaration = world.declaration(of: variant)
		let instantiable = world.scope(of: declaration).instantiable
		guard labelsReadApart(by: instantiable, in: world).isEmpty else { return (.failure(NoRowError(reason: .readsNameMockRootBindsApart)), []) }
		// One refusal ends the row wherever it is found: the declaration's kind, the answers of its reads only if available, or
		// its record, which keeps the refusal of each. No test nor corpus graph makes a row's record refuse once its kind and
		// answers are found: the shared graph holds no root (`MockWorldsTable`'s `isShareable`, MockWorldsTable.swift:113, so no `noInitializer`), no
		// fill, hole or call of another module's public mock, and no reader only if available of a label declared lazily
		// (`MockWorldsTable.exclusions(of:nodesByComponent:worldRoots:)`, MockWorldsTable.swift:176), and the answers are found before the record. So the
		// record's refusal is caught where the two that are reached are, with no catch of its own.
		do {
			var filledCalls = FilledCallRecordsMemo(isBuiltBeneathFillByDeclaration: isBuiltBeneathFill)
			let kind = try NodeRecords.sharedDeclarationKind(of: declaration, in: world, filledCalls: &filledCalls)
			let onlyIfAvailableAnswers = try Self.onlyIfAvailableAnswers(of: variant, declaration: declaration, in: world)
			let maker = NodeRecords.VariantRecordMaker(
				world: world,
				seamCallRoutes: SeamCallRoutes(),
				mockNamesReadApart: noNamesReadApart,
				onlyIfAvailableAnswers: onlyIfAvailableAnswers,
				mockLoopLevels: mockLoopLevels,
				loopsOfBuilders: world.loopsOfBuilders,
				enteredSlots: nil,
				// Only a seam's own root binds a rename from a deferred parameter's autoclosure, and no mock world is one.
				autoclosureCallByLabel: [:],
				hasConfigurationByDeclaration: nil,
				// A row of the shared graph has no root, so no node in it starts an extraction (`startsSendableAutoclosureExtraction`).
				sendableAutoclosureExtractionStartByDeclaration: nil,
			)
			let made = try maker.record(
				of: variant,
				declaration: declaration,
				kind: kind,
				// Only a route to a seam's hole has member call places, and the table shares no hole.
				memberCallPlaces: [],
				// A placeholder per call: the record reads only whether its body builds anything.
				children: [GeneratedCode](repeating: .empty, count: calleeCount),
				childrensEscaping: childrensEscaping,
				// No function is named apart nor made `@Sendable` for a cycle, which the table shares none of.
				functionName: nil,
				isMadeSendable: false,
				cycleParameters: [],
				labelsTakenAsParameters: [],
				callCycleArguments: [],
				// No row is on a cycle, so no function's parameter hides its type's own reads.
				instanceProperties: NodeRecords.lazilyInstantiatedInstanceProperties(of: declaration, variant: variant, in: world),
				// Only a filled call's record reads its children's places and their escaping types, and no row holds one.
				childPlaces: [],
				typesDeclaredEscapingOf: { _ in [] },
				functionsClosedOnOutsideOf: { _ in [] },
				functionsAroundCallClosedOnBy: { _ in [] },
				filledCallsClosedOnBy: { _ in [] },
				// No row is a seam call's place: the table shares no hole.
				sitePath: nil,
				filledCalls: &filledCalls,
			)
			return (.success(made.record), reads(of: variant, in: world.graph, arrivals: arrivals, answers: onlyIfAvailableAnswers, calleesReads: calleesReads, rootBindings: world.rootBindings(ofLabel:)))
		} catch {
			return (.failure(NoRowError(reason: .refused(error))), [])
		}
	}

	/// What `variant`'s function reads from above, one entry per label in the order of its declaration's reads of a value
	/// (the channels `TypeFactsWorld.parameterType(of:_:arrivals:)` asks of), taken from the variant alone: each read's
	/// outcome (`TypeFactsWorld.outcomes(of:)`), which the seeds tell variants apart by (`TypeFactsGraph.Seed.Outcome`,
	/// whose class a root statement or a parameter is), says whether it is passed (a parameter) or captured. A passed read
	/// is typed as the function takes it; a captured one by the declaration its key names (`declaredProperty(ofKey:)`,
	/// which a seed carries as `TypeFactsGraph.Seed.Answer.property`); a read no declaration of the graph answers is
	/// typed by what the mock root binds of its label before its nodes (`rootBindings`: a parameter of `mock()` or an
	/// override, which no node holds; the row's logged question, `MockWorldsRowWorld.rootBindings(ofLabel:)`, or the
	/// bindings of the world built whole), the binding of the form the declaration's tree receives, and has no type where
	/// the root binds none. A read only if available is keyed alike whatever answers it (rule 1), so its key names no
	/// declaration and the graph no type: it is typed by the form the declaration's tree receives (`receivedForm(of:by:)`) where `answers` hands it a value (the
	/// row's logged answers, or the records' of the world built whole) and has none where they pass it `nil`. Of one
	/// label's reads, a passed one decides, then one with a type. The declaration's read of its own label, whether it is
	/// being built, is no read from above.
	static func reads(of variant: VariantID, in graph: TypeFactsGraph, arrivals: TypeFactsReadArrivals, answers: OnlyIfAvailableAnswers, calleesReads: [[RowRead]]?, rootBindings: (String) -> [Property]) -> [RowRead] {
		let declaration = graph.declaration(of: variant)
		let readIDs = Array(graph.reads(of: declaration))
		let outcomes = Array(graph.outcomes(of: variant))
		let keys = Array(graph.keys(of: variant))
		let ownLabel = graph.property(of: declaration)?.label
		var labelsPassedNil = Set(answers.unavailableProperties(of: variant).map(\.label))
		if answers.renameBinding(of: variant) == .boundToNil {
			// A rename bound to `nil` reads its fulfilling property's label, which its record is passed nothing of.
			for dependency in graph.scope(of: declaration).instantiable.dependencies where dependency.property == graph.property(of: declaration) {
				if case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) = dependency.source {
					labelsPassedNil.insert(fulfillingProperty.label)
				}
			}
		}
		// A label the declaration receives only if available itself, or renames, is answered by its own record. One only
		// its callees read is read by the callee rows, each of which takes it, typed, where its record is handed a value:
		// where every callee row that reads it is passed `nil` (`RowRead.type` is `nil`), the variant's function is handed
		// nothing to pass on, so it reads none from above either. Otherwise a home of the row would take a value its
		// record never reads, which a mock of the row's own type then hands it (2.4.5 hands `T7(v4: v4)` the mock's own `v4`
		// where the row was made beneath a `T4` still being built, and the home spelled `T7(v4: nil)`).
		var labelsReadByOwnDeclaration = Set<String>()
		for dependency in graph.scope(of: declaration).instantiable.dependencies {
			switch dependency.source {
			case .received:
				labelsReadByOwnDeclaration.insert(dependency.property.label)
			case let .aliased(fulfillingProperty, _, _):
				labelsReadByOwnDeclaration.insert(fulfillingProperty.label)
			case .instantiated, .forwarded:
				break
			}
		}
		if let calleesReads {
			var labelsCalleesHandValues = Set<String>()
			for read in calleesReads.joined() where read.type != nil {
				labelsCalleesHandValues.insert(read.label)
			}
			for readID in readIDs {
				let read = graph.read(readID)
				let label = graph.text(ofLabel: read.label)
				switch read.channel {
				case .optional, .optionalValue:
					if !labelsReadByOwnDeclaration.contains(label), !labelsCalleesHandValues.contains(label) {
						labelsPassedNil.insert(label)
					}
				case .value, .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
					break
				}
			}
		}
		var labels = [String]()
		var readByLabel = [String: RowRead]()
		for (position, readID) in readIDs.enumerated() {
			let read = graph.read(readID)
			let isOnlyIfAvailable: Bool
			switch read.channel {
			case .value:
				isOnlyIfAvailable = false
			case .optional, .optionalValue:
				isOnlyIfAvailable = true
			case .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
				continue
			}
			let label = graph.text(ofLabel: read.label)
			guard label != ownLabel else { continue }
			let isPassed = outcomes[position] == .parameter
			let type: TypeDescription? = if isOnlyIfAvailable {
				labelsPassedNil.contains(label) ? nil : graph.receivedForm(of: readID, by: declaration)?.typeDescription
			} else {
				switch outcomes[position] {
				case .parameter:
					graph.parameterType(of: variant, readID, arrivals: arrivals)?.property.typeDescription
				case .captured, .readBeforeSendableFunction:
					graph.declaredProperty(ofKey: keys[position])?.typeDescription
				case .none, .keysVariant:
					// No declaration of the graph answers the read, so what the mock root binds of the label before its nodes
					// does: a parameter of `mock()` or an override, which no node of the graph holds. A read of a channel that
					// carries a value, as each read here is, never keys its variant (`TypeFactsOutcomes.Input.CellRule`).
					graph.receivedForm(of: readID, by: declaration).flatMap { form in
						rootBindings(label).first { $0.typeDescription == form.typeDescription }?.typeDescription
					}
				}
			}
			let entry = RowRead(label: label, isPassed: isPassed, type: type)
			if let existing = readByLabel[label] {
				if !existing.isPassed, entry.isPassed || existing.type == nil {
					readByLabel[label] = entry
				}
			} else {
				labels.append(label)
				readByLabel[label] = entry
			}
		}
		return labels.compactMap { readByLabel[$0] }
	}

	/// What the record of `variant`, of `declaration`, reads of the receives and renames only if available, answered for
	/// the world the row is made for (`MockWorldsRowWorld.isAvailable(_:toReceiveOf:in:)`,
	/// `renameBinding(of:fulfilledBy:)`): the receives its construction is passed `nil` for, each fulfilling property of a
	/// rename it declares that is bound to `nil`, and, for a rename only if available, how it is bound. The table shares no
	/// declaration a mock root pins a receive of or that receives a label declared lazily (`MockWorldsTable`), so neither
	/// pins nor lazy answers enter.
	/// - Throws: `onlyIfAvailableAnsweredApart` where the world's calls of the declaration see declarations of a label it
	///   reads only if available that the world built whole refuses to pass one variant (`MockWorldAnswerAbove.answeredApart`).
	private static func onlyIfAvailableAnswers(of variant: VariantID, declaration: DeclarationID, in world: MockWorldsRowWorld) throws(NodeRecordRefusal) -> OnlyIfAvailableAnswers {
		let dependencies = world.scope(of: declaration).instantiable.dependencies
		var unavailableProperties = Set<Property>()
		var renameBinding: OnlyIfAvailableAnswers.RenameBinding?
		if world.kind(of: declaration) == .alias {
			for dependency in dependencies where dependency.property == world.property(of: declaration) {
				if case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) = dependency.source {
					renameBinding = try world.renameBinding(of: declaration, fulfilledBy: fulfillingProperty).map {
						// Only a seam's root holds a wrapper whose instance a rename reads, and no mock world is one: a constant.
						.bound(fulfillingBindingIsOptional: $0.typeDescription.isOptional, fulfillingBindingIsLazyWrapper: $0.asLazilyInstantiatedInstanceProperty != nil, readsRootWrappersInstance: false)
					} ?? .boundToNil
				}
			}
		} else {
			for dependency in dependencies where dependency.source == .received(onlyIfAvailable: true) {
				if try !world.isAvailable(dependency.property, toReceiveOf: declaration, in: variant) {
					unavailableProperties.insert(dependency.property)
				}
			}
			for rename in world.edges(from: declaration) where world.kind(of: rename) == .alias {
				for dependency in dependencies where dependency.property == world.property(of: rename) {
					if case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) = dependency.source, try world.renameBinding(of: rename, fulfilledBy: fulfillingProperty) == nil {
						unavailableProperties.insert(fulfillingProperty)
					}
				}
			}
		}
		return OnlyIfAvailableAnswers(answering: variant, unavailableProperties: unavailableProperties, renameBinding: renameBinding)
	}

	/// Whether the module's configurations leave out the edge from `variant`'s node to each of `callees`, asked of the
	/// world's names where the node is overridden by its configuration (`Row.calleesLeftOut`); `nil` where it is not.
	private static func calleesLeftOut(of variant: VariantID, callees: [VariantID], in world: MockWorldsRowWorld) -> [Bool]? {
		let declaration = world.declaration(of: variant)
		guard NodeRecords.isOverriddenByConfiguration(declaration, in: world) else { return nil }
		let edgesLeftOut = world.mockRootNames.edgesConfigurationsLeaveOut
		let parentConcreteType = world.scope(of: declaration).instantiable.concreteInstantiable.asSource
		return callees.map { callee in
			edgesLeftOut.contains(ScopeGenerator.CycleEdge(parent: parentConcreteType, child: world.scope(of: world.declaration(of: callee)).instantiable.concreteInstantiable.asSource))
		}
	}

	/// The labels `instantiable` receives or renames that the world's mock root binds apart, where a node's own receive
	/// reads the name (`NodeRecords.mockNamesReadApart(in:)`): what `mock()` binds again under another name, a lazy
	/// wrapper it makes, or an uncovered dependency's parameter named apart, which a declaration above can hide. Asked of
	/// the names, so a world that binds apart no label the declaration reads gives the same answers.
	private static func labelsReadApart(by instantiable: Instantiable, in world: MockWorldsRowWorld) -> [String] {
		var labels = [String]()
		for dependency in instantiable.dependencies {
			let label: String
			switch dependency.source {
			case .received:
				label = dependency.property.label
			case let .aliased(fulfillingProperty, _, _):
				label = fulfillingProperty.label
			case .instantiated, .forwarded:
				continue
			}
			let names = world.mockRootNames
			if names.namesBoundAgain[label] != nil || names.wrapperBindingNames[label] != nil || names.labelsOfUncoveredParametersNamedApart.contains(label) {
				labels.append(label)
			}
		}
		return labels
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

	var takesRows: Bool {
		true
	}

	/// A row is no whole world: it is a mock world's, so no production kind claims its nodes, and the table shares no
	/// fill and no call of another module's public mock (`MockWorldsTable`), so it asks nothing only a whole world
	/// answers (`NodeRecordWholeWorldFacts`). `TypeFactsGraph` names the type only because `Never` is no world.
	var wholeWorld: TypeFactsGraph? {
		nil
	}

	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.isSentToActor(declaration), constant: $0.fold.constantIsSentToActor(of: declaration), in: $0) { $0.isSentToActor(declaration) } } ?? graph.isSentToActor(declaration)
	}

	/// Where the shared graph's own parents reach `declaration` inside a `@Sendable` function, every world's do; otherwise
	/// the world's parents above the shared graph answer it, logged.
	func isReachedInsideSendableFunction(_ declaration: DeclarationID) -> Bool {
		let sharedAnswer = reachedInsideSendableFunctionAnswers[Int(declaration)]
		return parents.map { logged(.isReachedInsideSendableFunction(declaration), constant: sharedAnswer ? true : nil, in: $0) { $0.isReachedInsideSendableFunction(declaration) } } ?? sharedAnswer
	}

	func hasExactlyOneParent(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.hasExactlyOneParent(declaration), constant: $0.fold.constantHasExactlyOneParent(of: declaration), in: $0) { $0.hasExactlyOneParent(declaration) } } ?? graph.hasExactlyOneParent(declaration)
	}

	func firstParentCapturesOverridesLocal(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.firstParentCapturesOverridesLocal(declaration), constant: $0.fold.constantFirstParentCapturesOverridesLocal(of: declaration), in: $0) { $0.firstParentCapturesOverridesLocal(declaration) } } ?? graph.firstParentCapturesOverridesLocal(declaration)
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

	/// Whether the construction of `declaration`, in `variant`, is handed a value for its receive only if available of
	/// `property`: where a statement of the root body binds the label (the read's class, `TypeFactsGraph.Seed.Outcome`),
	/// it is; otherwise the world answers what the read finds above the declaration (`MockWorldParents.answersAbove(_:reading:)`),
	/// and, where a path reaches the mock root's level, what the root binds of the label before its nodes, which the shared
	/// graph's facts do not see. Each answer is logged.
	/// - Throws: `onlyIfAvailableAnsweredApart` where the world's calls of the declaration see declarations of the label
	///   that the world built whole refuses to pass one variant (`MockWorldAnswerAbove.answeredApart`). A read a statement
	///   of the root body binds asks nothing of the world, so it refuses nothing.
	func isAvailable(_ property: Property, toReceiveOf declaration: DeclarationID, in variant: VariantID) throws(NodeRecordRefusal) -> Bool {
		let outcome = zip(reads(of: declaration), outcomes(of: variant)).first { readID, _ in
			read(readID).channel == .optional && text(ofLabel: read(readID).label) == property.label
		}?.1
		guard outcome != .captured, outcome != .readBeforeSendableFunction else { return true }
		return try binding(readBy: property, among: parents.map { parents in
			let answers = parents.answersAbove(declaration, reading: property)
			names.log.record(.parents(.answersAbove(declaration, reading: property)), answer: MockWorldParentsQuestion.spelled(answers))
			return answers
		} ?? []) != nil
	}

	/// The declaration the rename only if available `rename`, fulfilled by `property`, is bound from in the world, or
	/// `nil` where it is bound to `nil` (`MockWorldParents.renameAnswers(_:fulfilledBy:)`), each answer logged.
	/// - Throws: `onlyIfAvailableAnsweredApart`, as `isAvailable(_:toReceiveOf:in:)` does.
	func renameBinding(of rename: DeclarationID, fulfilledBy property: Property) throws(NodeRecordRefusal) -> Property? {
		try binding(readBy: property, among: parents.map { parents in
			let answers = parents.renameAnswers(rename, fulfilledBy: property)
			names.log.record(.parents(.renameAnswers(rename, fulfilledBy: property)), answer: MockWorldParentsQuestion.spelled(answers))
			return answers
		} ?? [])
	}

	/// The declaration a read of `property` is handed among `answers`, what it finds on each path: the first a nearer
	/// declaration provides, else, where a path reaches the mock root's level, the first of the root's bindings of the
	/// label that provides a form it reads, asked of the world and logged; `nil` where none does.
	/// - Throws: `onlyIfAvailableAnsweredApart` where the answers say the world's calls answer the label apart, or where the
	///   world's parents find no path above the declaration: one the world keeps top, whose shared reads find no parent
	///   (`MockWorldsSharedParents.parents(ofShared:)`), is built both by the world's root, which may see none of the label,
	///   and beneath the shared declaration the row is made for, which may see one (corpus seed 29887: `M0`'s home built
	///   `R0(x0: nil)` while it handed its own `x0` to `R1` and `R2`).
	private func binding(readBy property: Property, among answers: [MockWorldAnswerAbove]) throws(NodeRecordRefusal) -> Property? {
		guard !answers.contains(.answeredApart), parents == nil || !answers.isEmpty else { throw .onlyIfAvailableAnsweredApart }
		for answer in answers {
			if case let .value(declared) = answer {
				return declared
			}
		}
		guard answers.contains(.mockRoot), parents != nil else { return nil }
		return rootBindings(ofLabel: property.label).first { ScopeGenerator.provides($0, aFormReadBy: property) }
	}

	/// What the world's mock root binds of `label` before its nodes (`MockWorldParents.rootBindings(ofLabel:)`), asked of
	/// the world and logged. Only a row made for a world asks it, whose records read the world's parents.
	func rootBindings(ofLabel label: String) -> [Property] {
		let bindings = parents?.rootBindings(ofLabel: label) ?? []
		names.log.record(.parents(.rootBindings(label: label)), answer: MockWorldParentsQuestion.spelled(bindings))
		return bindings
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

	func mockConfigurationFieldArguments(of declaration: DeclarationID) -> [(position: Int, argument: Initializer.Argument)] {
		graph.mockConfigurationFieldArguments(of: declaration)
	}

	func isOnCycle(_ declaration: DeclarationID) -> Bool {
		graph.isOnCycle(declaration)
	}

	/// The shared graph has no root, so the root the records ask of (`TypeFactsGraph.noRoot`) builds nothing.
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32> {
		declaration == TypeFactsGraph.noRoot ? [] : graph.edges(from: declaration)
	}

	/// The shared graph holds no part of a loop of builders.
	var loopsOfBuilders: TypeFactsGraph? {
		nil
	}

	func madeAgain(of variant: VariantID) -> ArraySlice<Int32> {
		graph.madeAgain(of: variant)
	}

	func madeAgainProperties(of variant: VariantID) -> [Property] {
		graph.madeAgainProperties(of: variant)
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

	func formProperty(_ form: Int32) -> Property? {
		graph.formProperty(form)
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

	func declaredProperty(ofKey key: AnswerID) -> Property? {
		graph.declaredProperty(ofKey: key)
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.scope(of: declaration)
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.property(of: declaration)
	}

	func isErased(_ declaration: DeclarationID) -> Bool {
		graph.isErased(declaration)
	}

	func text(ofLabel label: WorldLabelID) -> String {
		graph.text(ofLabel: label)
	}
}

extension TypeFactsGraph {
	/// The form of `read`'s label that `declaration`'s tree receives, as a function taking it would take it
	/// (`CycleParameter.property(passing:requiredForms:)`, as `parameterType(of:_:arrivals:)` types a parameter); `nil`
	/// where no one form takes every receive.
	func receivedForm(of read: ReadID, by declaration: DeclarationID) -> Property? {
		let label = readTable[Int(read)].label
		var forms = Set<Property>()
		for received in receives.received.columns(inRow: Int(declaration)) where propertyFacts.labels[Int(received)] == label {
			forms.insert(propertyTable[Int(received)])
		}
		var requiredForms = Set<Property>()
		for required in receives.required.columns(inRow: Int(declaration)) where propertyFacts.labels[Int(required)] == label {
			requiredForms.insert(propertyTable[Int(required)])
		}
		return CycleParameter.property(passing: forms, requiredForms: requiredForms.intersection(forms))?.property ?? forms.sorted().first
	}
}

extension MockWorldsRows {
	/// Every way a row's record differs from the record its world built whole makes for the same variant, each line
	/// starting with the world's mocked type, in the order of the worlds: for each shared variant the world's calls reach,
	/// paired with the world's own variant by the call that reaches both, as the shared graph's facts are paired
	/// (`MockWorldsSharedGraph.differences(fromWorldsBuiltWhole:)`), each callee by its edge. Both records are resolved
	/// with the overrides the world's first parent of the declaration hands its children
	/// (`NodeRecords.mockOverridesOfChildren(of:in:slots:)`), their values compared field by field, and the row's callees
	/// with the places the world's body of the variant holds. A row that is no row, and a world whose records are not made,
	/// is not compared.
	///
	/// - Parameter worldsBuiltWhole: Each world's graph and records built whole, in the order of the table's worlds.
	func differences(fromWorldsBuiltWhole worldsBuiltWhole: [MockWorldBuiltWhole?]) -> [String] {
		var differences = [String]()
		let mutation = MockWorldsOracleMutation.current
		for ((world, rowOfVariant), builtWhole) in zip(zip(shared.worldSlots, rowOfVariantByWorld), worldsBuiltWhole) {
			// A world no round added takes no row.
			guard let world, let builtWhole, let records = builtWhole.records else { continue }
			let whole = builtWhole.world
			let name = builtWhole.mockedType
			var isShared = [Bool](repeating: false, count: whole.graph.nodes.count)
			for (declaration, _) in world.parentsInWalkOrder(in: shared).shared {
				if let node = whole.graph.index(of: shared.graph.graph.nodes[Int(declaration)]) {
					isShared[node] = true
				}
			}
			var wholeVariantsBySeed = [TypeFactsGraph.Seed.Projection: [Int32]]()
			for variant in 0..<whole.variants.count where isShared[Int(whole.variants.node(of: variant))] {
				wholeVariantsBySeed[whole.seed(of: variant).projection, default: []].append(Int32(variant))
			}
			var isPaired = [Bool](repeating: false, count: shared.graph.variantCount)
			var pending = [(shared: Int32, whole: Int32)]()
			for call in world.frontierCalls {
				let matching = mutation == .unpairsFrontierCalls ? [] : wholeVariantsBySeed[world.topGraph.seed(of: Int(call.frontierVariant)).projection] ?? []
				guard matching.count == 1, let wholeVariant = matching.first else {
					differences.append("\(name): the call of v\(call.sharedVariant) matches \(matching.count) variants of the world built whole")
					continue
				}
				pending.append((call.sharedVariant, wholeVariant))
			}
			// Each frontier row's reads from above, label, passed or captured, and type, beside what the world built whole's
			// variant at that place reads, answered as its records answer it. Both are sorted by their spelling: the row's
			// order is the shared graph's (`Row.reads`), which a row shared by worlds whose own orders differ cannot match
			// in each, and the order is no difference of meaning
			// (`generate_findsNoDifferenceInReads_whenTwoRootsBuildReadLabelsInOppositeOrders`). A read no declaration answers
			// is typed by what the lowered root binds of its label, read from the world built whole, apart from the row's
			// logged question (`generate_typesReadByRootsBinding_whenSharedSubtreeRequiresValueEachRootTakesAsFlatParameter`
			// fails on a row that types it otherwise).
			let wholeArrivals = TypeFactsReadArrivals(world: whole)
			let wholeRootBindings = NodeRecords.mockRootBindings(outerDeclarations: builtWhole.outerDeclarations, in: whole)
			// What each variant of the world built whole reads from above, its callees' reads first, as a row's are made after
			// its callee rows'.
			var wholeReadsByVariant = [VariantID: [RowRead]]()
			func wholeReads(of variant: VariantID) -> [RowRead] {
				if let reads = wholeReadsByVariant[variant] {
					return reads
				}
				var stack = [(variant: variant, next: 0)]
				while let top = stack.last {
					let callees = Array(whole.calls(of: top.variant))
					if top.next < callees.count {
						stack[stack.count - 1].next += 1
						if wholeReadsByVariant[callees[top.next]] == nil {
							stack.append((callees[top.next], 0))
						}
						continue
					}
					stack.removeLast()
					wholeReadsByVariant[top.variant] = Self.reads(of: top.variant, in: whole, arrivals: wholeArrivals, answers: records.onlyIfAvailableAnswers, calleesReads: callees.map { wholeReadsByVariant[$0] ?? [] }, rootBindings: { label in wholeRootBindings.filter { $0.label == label } })
				}
				return wholeReadsByVariant[variant] ?? []
			}
			for (sharedVariant, wholeVariant) in pending {
				guard let rowID = rowOfVariant.row(of: sharedVariant), case .success = rows[Int(rowID)].content else { continue }
				let rowReads = Array(rows[Int(rowID)].reads.map(Self.spelling(of:)).sorted().dropLast(mutation == .dropsRowsLastRead ? 1 : 0))
				let wholeReads = wholeReads(of: wholeVariant).map(Self.spelling(of:)).sorted()
				if rowReads != wholeReads {
					differences.append("\(name): row \(rowID) (v\(sharedVariant)): reads \(rowReads) in the row, \(wholeReads) built whole")
				}
			}
			while let (sharedVariant, wholeVariant) = pending.popLast() {
				guard !isPaired[Int(sharedVariant)] else { continue }
				isPaired[Int(sharedVariant)] = true
				for (sharedCallee, wholeCallee) in zip(shared.graph.calls(of: sharedVariant), whole.calls(of: wholeVariant)) {
					pending.append((sharedCallee, wholeCallee))
				}
				guard let rowID = rowOfVariant.row(of: sharedVariant), case let .success(rowRecord) = rows[Int(rowID)].content else { continue }
				let comparedRowRecord = mutation.map { Self.record(rowRecord, changedBy: $0) } ?? rowRecord
				let row = rows[Int(rowID)]
				let wholeDeclaration = whole.declaration(of: wholeVariant)
				let label = "\(name): row \(rowID) (v\(sharedVariant))"
				guard let parent = whole.parents(of: wholeDeclaration).first?.parent, mutation != .dropsRecordsBuiltWhole, let wholeRecord = records.record(of: wholeDeclaration, variant: wholeVariant) else {
					differences.append("\(label): the world built whole has no parent or no record of v\(wholeVariant)")
					continue
				}
				let overrides = NodeRecords.mockOverridesOfChildren(of: parent, in: whole, slots: nil)
				differences += Self.differences(between: comparedRowRecord, and: wholeRecord, resolvedTo: overrides).map { "\(label): \($0)" }
				// The row's callees, by declaration, beside the places the world's body of the variant holds.
				let rowCallees = row.callees.dropLast(mutation == .dropsRowsLastCallee ? 1 : 0).map { shared.graph.graph.nodes[Int(shared.graph.declaration(of: rows[Int($0)].sharedVariant))] }
				// A world with no cycle closes none on a place above, so its bodies hold places only.
				let wholeCallees = records.bodyEntries[Int(wholeVariant)].compactMap { entry -> TypeFactsDeclaration? in
					guard case let .place(callee) = entry else { return nil }
					return whole.graph.nodes[Int(whole.declaration(of: callee))]
				}
				if rowCallees != wholeCallees {
					differences.append("\(label): calls \(rowCallees.count) rows, the world built whole’s body holds \(wholeCallees.count) places")
				}
			}
		}
		return differences
	}

	/// `record` as `mutation` changes it for the oracle to compare: a test's alone (`MockWorldsOracleMutation`).
	private static func record(_ record: PlaceRecord, changedBy mutation: MockWorldsOracleMutation) -> PlaceRecord {
		switch (mutation, record) {
		case var (.retypesRowsFunction, .built(built)):
			built.functionReturnType = .simple(name: "Never", generics: [])
			return .built(built)
		case var (.passesRowsArgumentsAgainToCycle, .built(built)):
			built.callCycleArguments = built.arguments
			return .built(built)
		case (.makesRowsClosers, _):
			return .closer(ClosingPlaceRecord(property: record.boundProperty, isErased: false, isExtension: false, closedOnFunctionName: "", forwardedProperties: [], cycleArguments: []))
		case var (.bindsRowsRenameAgain, .alias(alias)):
			alias.otherBindings.append(alias.property)
			return .alias(alias)
		case (.retypesRowsFunction, .alias), (.retypesRowsFunction, .closer), (.passesRowsArgumentsAgainToCycle, .alias), (.passesRowsArgumentsAgainToCycle, .closer), (.bindsRowsRenameAgain, .built), (.bindsRowsRenameAgain, .closer), (.unpairsFrontierCalls, _), (.dropsRowsLastRead, _), (.dropsRecordsBuiltWhole, _), (.dropsRowsLastCallee, _), (.dropsLastRowAfterLowering, _), (.dropsCleanLoweringsCode, _):
			return record
		}
	}

	/// The fields of `row` that differ from `whole`'s, each resolved to `overrides`, children aside: every value a record
	/// holds, as text where its type compares by no `==`. A clean world's records are compared by it too
	/// (`MockWorldsSharing.report(worldsBuiltWhole:lowerings:typesBuiltWholeByLowering:handWrittenMockDefaultParameters:moduleConfigurationEntryCount:configurationEntriesExpandedCount:worldsWalkedForImports:sharedDeclarationsVisitedForImports:)`).
	static func differences(between row: PlaceRecord, and whole: PlaceRecord, resolvedTo overrides: ValuePath) -> [String] {
		switch (row, whole) {
		case let (.built(rowBuilt), .built(wholeBuilt)):
			let rowResolved = rowBuilt.resolvingHandedToChildrenByPlacingBody(to: overrides)
			let wholeResolved = wholeBuilt.resolvingHandedToChildrenByPlacingBody(to: overrides)
			var differences = NodeRecordsObservation.fieldDifferences(between: wholeResolved, and: rowResolved)
			func compare(_ name: String, _ rowValue: String, _ wholeValue: String) {
				guard rowValue != wholeValue else { return }
				differences.append("\(name) is \(rowValue) in the row, \(wholeValue) built whole")
			}
			compare("passedArguments", "\(rowResolved.passedArguments)", "\(wholeResolved.passedArguments)")
			compare("constructionValue", "\(String(describing: rowResolved.constructionValue))", "\(String(describing: wholeResolved.constructionValue))")
			compare("alternatives", "\(rowResolved.alternatives)", "\(wholeResolved.alternatives)")
			compare("argumentValues", "\(rowResolved.argumentValues.sorted { $0.key < $1.key })", "\(wholeResolved.argumentValues.sorted { $0.key < $1.key })")
			compare("functionReturnType", rowResolved.functionReturnType?.asSource ?? "nil", wholeResolved.functionReturnType?.asSource ?? "nil")
			compare("returnsPropertyType", "\(rowResolved.returnsPropertyType)", "\(wholeResolved.returnsPropertyType)")
			compare("functionAlwaysWritesReturn", "\(rowResolved.functionAlwaysWritesReturn)", "\(wholeResolved.functionAlwaysWritesReturn)")
			compare("wrapsCallOnOneLine", "\(rowResolved.wrapsCallOnOneLine)", "\(wholeResolved.wrapsCallOnOneLine)")
			compare("declaresOnlyItsFunction", "\(rowResolved.declaresOnlyItsFunction)", "\(wholeResolved.declaresOnlyItsFunction)")
			return differences
		case let (.alias(rowAlias), .alias(wholeAlias)):
			return NodeRecordsObservation.fieldDifferences(between: wholeAlias, and: rowAlias)
		case (.built, _), (.alias, _), (.closer, _):
			return ["the row is another kind of record than built whole"]
		}
	}

	/// `read` as a test reads it: its label, `passed` or `captured`, and its type, or `nil` where nothing answers it.
	static func spelling(of read: RowRead) -> String {
		"\(read.label) \(read.isPassed ? "passed" : "captured") \(read.type?.asSource ?? "nil")"
	}

	/// Each row and world of these rows, the pre-pass's, made before any root is lowered from the names the pre-pass gave
	/// each root (`MockWorldsSharing`), that is not the same of `afterLowering`, made from the names and bindings each world
	/// built whole read once the roots were lowered, compared as a test reads them (`MockWorldsRowsReport`), each line
	/// starting with the row or the world: empty where the two paths make the same rows.
	func differences(fromRowsAfterLowering afterLowering: MockWorldsRows, mockedTypes: [String]) -> [String] {
		let prePassReport = report(mockedTypes: mockedTypes, differences: [])
		let afterLoweringReport = afterLowering.report(mockedTypes: mockedTypes, differences: [])
		let afterLoweringRows = afterLoweringReport.rows.dropLast(MockWorldsOracleMutation.current == .dropsLastRowAfterLowering ? 1 : 0)
		var differences = [String]()
		if prePassReport.rows.count != afterLoweringRows.count {
			differences.append("the pre-pass made \(prePassReport.rows.count) rows, \(afterLoweringRows.count) after the roots are lowered")
		}
		for (prePassRow, afterLoweringRow) in zip(prePassReport.rows, afterLoweringRows) where prePassRow != afterLoweringRow {
			differences.append("row \(prePassRow.id): \(prePassRow) in the pre-pass, \(afterLoweringRow) after the roots are lowered")
		}
		for (prePassWorld, afterLoweringWorld) in zip(prePassReport.worlds, afterLoweringReport.worlds) where prePassWorld != afterLoweringWorld {
			differences.append("\(prePassWorld.mockedType): \(prePassWorld) in the pre-pass, \(afterLoweringWorld) after the roots are lowered")
		}
		return differences
	}

	/// What a test reads of the rows (`MockWorldsRowsObservation`), with `differences` from the worlds built whole.
	func report(mockedTypes: [String], differences: [String]) -> MockWorldsRowsReport {
		var rowCountByVariant = [Int](repeating: 0, count: shared.graph.variantCount)
		let reportedRows = rows.enumerated().map { id, row in
			rowCountByVariant[Int(row.sharedVariant)] += 1
			let declaration = shared.graph.declaration(of: row.sharedVariant)
			let content = switch row.content {
			case .success: "record"
			case let .failure(error): "no row: \(error.reason.description)"
			}
			return MockWorldsRowsReport.Row(
				id: id,
				sharedVariant: Int(row.sharedVariant),
				property: shared.graph.property(of: declaration).map(\.asSource) ?? "root",
				content: content,
				callees: row.callees.map(Int.init),
				namesRead: row.namesLog.map { "\($0.question.name)(\($0.question.argument)): \($0.answer)" },
				isInSendableFamily: row.isInSendableFamily,
				reads: row.reads.map(Self.spelling(of:)),
			)
		}
		let worlds = zip(mockedTypes, rowOfVariantByWorld).enumerated().map { index, world in
			MockWorldsRowsReport.World(
				mockedType: world.0,
				rowsCalled: (shared.worldSlots[index]?.frontierCalls ?? []).compactMap { world.1.row(of: $0.sharedVariant).map(Int.init) },
				onlyIfAvailableWalkSteps: walkStepCountByWorld[index],
			)
		}
		return MockWorldsRowsReport(rows: reportedRows, rowCountsOfVariantsWithRows: rowCountByVariant.filter { $0 > 0 }, worlds: worlds, differences: differences)
	}
}

/// A mock root's world built whole, as its lowering builds it, the records made of it, `nil` where node records refuse
/// it, and what its root's body is declared inside, which a clean world's records read alike (`MockWorldsRowsObservation`,
/// `MockWorldSharingObservation`).
struct MockWorldBuiltWhole: Sendable {
	let mockedType: String
	let world: TypeFactsGraph
	let records: NodeRecords?
	let outerDeclarations: [Property]
}

/// What a test observes of the rows of a module's mock worlds' shared graph (`MockWorldsRows`), where it sets `observer`:
/// once per module's mock generation, after every mock root is lowered, the rows made with each world's names and every
/// way a row's record differs from the record its world built whole makes. The worlds' records are made only where a
/// test lays mock roots out from them (`NodeRecordsObservation.laysOutMockRoots`).
public enum MockWorldsRowsObservation {
	/// Handed the rows' report of each module's mock generation, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockWorldsRowsReport) -> Void>?

	/// Handed each mock root's world built whole as the mock root is lowered (`ScopeGenerator.nodeRecordsMockStatements`),
	/// where `observer` is set: set by the generator around the module's lowering.
	@TaskLocal static var recordsWorldBuiltWhole: TaskLocalFunction<@Sendable (TypeDescription, MockWorldBuiltWhole) -> Void>?

	/// What `work` returns, run with `recordsWorldBuiltWhole` set to `recorder`. Never inlined, for the reason
	/// `GenerationWork.unobserved(_:)` gives: an async function sets no synchronous scope of a task-local value.
	@inline(never)
	static func recordingWorldsBuiltWhole<Result>(with recorder: TaskLocalFunction<@Sendable (TypeDescription, MockWorldBuiltWhole) -> Void>?, _ work: () throws -> Result) rethrows -> Result {
		try $recordsWorldBuiltWhole.withValue(recorder, operation: work)
	}
}

/// A change a test makes to what the mock worlds' oracles compare, so that each kind of difference they report is seen
/// reported: `MockWorldsRows.differences(fromWorldsBuiltWhole:)`, `MockWorldsRows.differences(fromRowsAfterLowering:mockedTypes:)`,
/// and the clean lowering's (`DependencyTreeGenerator.settlingCleanConfigurations(of:mockedTypes:configurations:handWrittenMockDefaultParameters:)`).
/// Each case is named for what it changes.
public enum MockWorldsOracleMutation: Sendable {
	/// Pairs no frontier call with a variant of the world built whole.
	case unpairsFrontierCalls
	/// Drops the last of each frontier row's reads.
	case dropsRowsLastRead
	/// Drops the record the world built whole makes of each row's variant.
	case dropsRecordsBuiltWhole
	/// Drops the last of each row's callees.
	case dropsRowsLastCallee
	/// Makes the function of each row built by one return `Never`.
	case retypesRowsFunction
	/// Makes each row's record a closer.
	case makesRowsClosers
	/// Passes each row built by one its arguments again as the arguments of a call that closes a cycle.
	case passesRowsArgumentsAgainToCycle
	/// Adds the property of each row's rename to the values its record binds besides.
	case bindsRowsRenameAgain
	/// Drops the last row made after the roots are lowered.
	case dropsLastRowAfterLowering
	/// Drops the code of each clean lowering the oracle compares.
	case dropsCleanLoweringsCode

	/// The change the oracles inside compare; `nil`, as outside a test, changes nothing. Only a test sets it.
	@TaskLocal public static var current: MockWorldsOracleMutation?
}

/// The rows of a module's mock worlds' shared graph (`MockWorldsRowsObservation`).
public struct MockWorldsRowsReport: Equatable, Sendable {
	/// One row.
	public struct Row: Equatable, Sendable {
		/// The row's ID: dense, in the order the worlds first meet the rows (worlds in lowering order, each world's calls
		/// into the shared graph in order, callees depth first in the order each body builds them).
		public let id: Int
		/// The shared variant the row is of.
		public let sharedVariant: Int
		/// The property the variant's declaration is built as.
		public let property: String
		/// `record`, or `no row: ` and why.
		public let content: String
		/// The rows the row calls, by ID, in the order its body builds them.
		public let callees: [Int]
		/// Each question the record's making asked of a world's names with the answer it read, in the order it asked them,
		/// spelled `question(argument): answer`.
		public let namesRead: [String]
		/// Whether the row's variant is of the `Sendable` family (`TypeFactsWorld.family(of:)`), which `printed` leaves out.
		public let isInSendableFamily: Bool
		/// What the row's function reads from above (`MockWorldsRows.reads(of:in:arrivals:answers:rootBindings:)`), each spelled
		/// `label passed|captured type`, `nil` for a read nothing answers, which `printed` leaves out.
		public let reads: [String]
	}

	/// One world: the rows its calls into the shared graph take, in the order of its calls.
	public struct World: Equatable, Sendable {
		public let mockedType: String
		public let rowsCalled: [Int]
		/// How many steps the world's walk above its reads only if available took (`MockWorldParents.walkStepCount`), which
		/// `printed` leaves out.
		public let onlyIfAvailableWalkSteps: Int
	}

	public let rows: [Row]
	/// How many rows each shared variant that has a row has, in the order of the shared graph's variants.
	public let rowCountsOfVariantsWithRows: [Int]
	public let worlds: [World]
	public let differences: [String]

	/// The report but its differences, which a test compares apart, as lines a test compares whole.
	public var printed: String {
		var lines = ["rows:"]
		for row in rows {
			lines.append("\(row.id): v\(row.sharedVariant) \(row.property), \(row.content), calls \(row.callees)")
			lines += row.namesRead.map { "  \($0)" }
		}
		lines.append("rows per variant: \(rowCountsOfVariantsWithRows)")
		lines.append("worlds:")
		lines += worlds.map { "\($0.mockedType): \($0.rowsCalled)" }
		return lines.joined(separator: "\n")
	}
}
