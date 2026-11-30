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
/// from the parents it reaches the declaration through (`MockWorldParents`), and the answer is an entry of the same log. No path, parent, count or world identity enters a row's identity otherwise: only the variant,
/// the log, and the rows it calls.
///
/// A row holds its record with the overrides its placing body hands its children unresolved
/// (`ValuePath.handedToChildrenByPlacingBody`), which each body that places it resolves, and its record's `PlanNode` is
/// the one every world that takes the row reads. Its children are held by reference, as the rows it calls: the record
/// is made from a placeholder per call (its function is declared where it calls anything), never from a child's place.
///
/// The whole-world passes of a world's walk
/// (`NodeRecords.init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:)`) are decided here, each where it
/// is used: `mockLoopLevels` runs over the shared graph as it is (the table shares no member of a loop of builders), and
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
	///   - shared: The module's mock worlds' shared graph.
	///   - namesByWorld: The names of each world's mock root, in the order of `shared.worlds`; `nil` for a world whose
	///     records are not made, which takes no row.
	///   - rootBindingsByWorld: What each world's mock root binds before its nodes, in the order of `shared.worlds`, which a
	///     receive only if available reads where no nearer declaration answers it (`MockWorldParents.rootBindings(ofLabel:)`).
	init(shared: MockWorldsSharedGraph, namesByWorld: [MockRootNames?], rootBindingsByWorld: [[Property]]) async {
		let graph = shared.graph
		// The variants each variant calls, in the order its body builds them: step 0's build position, which a world's walk
		// reads through `NodeBuildOrder`, whose refusals are of a cycle or a loop of builders, which the table shares none of.
		func calleesInBuildOrder(of variant: VariantID) -> [VariantID] {
			let calls = Array(graph.calls(of: variant))
			return graph.edgeFacts(from: graph.declaration(of: variant)).enumerated()
				.sorted { $0.element.buildPosition < $1.element.buildPosition }
				.map { calls[$0.offset] }
		}
		let mockLoopLevels = NodeRecords.mockLoopLevels(in: graph)
		// No variant that reads a name apart is a row, so the names read apart are none: made once for every row, since
		// each of its columns is as long as the shared graph has variants.
		let noNamesReadApart = NodeRecords.MockNamesReadApart(
			receivesBoundAgain: [[NodeRecords.MockReceiveBoundAgain]](repeating: [], count: graph.variantCount),
			wrapperArgumentNames: [[Property: String]](repeating: [:], count: graph.variantCount),
			wrapperNamesReadByRenames: [:],
			receivesPassedNil: [Set<Property>](repeating: [], count: graph.variantCount),
		)
		GenerationWork.record(3 * graph.variantCount, by: .writingMockWorldsRowColumns)
		// Each world's walk, without the rows: the variants it reaches, each after the variants it calls, in the order the
		// walk meets them, with a stack, since a subtree can be as deep as the module has types. A variant's height, one more
		// than its highest callee's, is the graph's, whichever world reaches it.
		var calleesByVariant = [VariantID: [VariantID]]()
		var heightByVariant = [VariantID: Int]()
		var parentsByWorld = [MockWorldParents?]()
		var reachedByWorld = [[VariantID]]()
		var walkStepCountByWorld = [Int](repeating: 0, count: shared.worlds.count)
		for (worldIndex, (world, names)) in zip(shared.worlds, namesByWorld).enumerated() {
			guard names != nil, world.builtWholeReason == nil else {
				parentsByWorld.append(nil)
				reachedByWorld.append([])
				continue
			}
			let parents = MockWorldParents(world: world, shared: graph, rootBindings: rootBindingsByWorld[worldIndex])
			parentsByWorld.append(parents)
			walkStepCountByWorld[worldIndex] = parents.walkStepCount
			var reached = Set<VariantID>()
			var reachedInOrder = [VariantID]()
			func callees(of variant: VariantID) -> [VariantID] {
				if let callees = calleesByVariant[variant] {
					return callees
				} else {
					let callees = calleesInBuildOrder(of: variant)
					calleesByVariant[variant] = callees
					return callees
				}
			}
			for call in world.frontierCalls where !reached.contains(call.sharedVariant) {
				var stack = [(variant: call.sharedVariant, callees: callees(of: call.sharedVariant), next: 0)]
				while let top = stack.last {
					if top.next < top.callees.count {
						stack[stack.count - 1].next += 1
						let callee = top.callees[top.next]
						if !reached.contains(callee) {
							stack.append((callee, callees(of: callee), 0))
						}
						continue
					}
					stack.removeLast()
					reached.insert(top.variant)
					reachedInOrder.append(top.variant)
					if heightByVariant[top.variant] == nil {
						heightByVariant[top.variant] = top.callees.lazy.compactMap { heightByVariant[$0] }.max().map { $0 + 1 } ?? 0
					}
				}
			}
			reachedByWorld.append(reachedInOrder)
		}
		// The worlds that reach each variant, in world order, and the variants of each height, in variant order.
		var worldsByVariant = [VariantID: [Int]]()
		for (worldIndex, reached) in reachedByWorld.enumerated() {
			for variant in reached {
				worldsByVariant[variant, default: []].append(worldIndex)
			}
		}
		var variantsByHeight = [[VariantID]](repeating: [], count: (heightByVariant.values.max() ?? -1) + 1)
		for (variant, height) in heightByVariant {
			variantsByHeight[height].append(variant)
		}
		// A variant's rows, in waves by height, callees first: in one wave each variant's rows are made in a task of their
		// own, since a variant's rows read only its callees' rows, which an earlier wave made. Inside the task, the worlds
		// that reach the variant are walked in world order, as one walk of the worlds in order meets them: the first world
		// makes the variant's first row, and each later world takes the first row made so far whose callees and names log it
		// answers the same, or makes the next. The rows are added in the waves' order, variant order inside each, which
		// decides only the IDs the renumbering below replaces, never which world takes which row.
		let context = RowContext(graph: graph, namesByWorld: namesByWorld, parentsByWorld: parentsByWorld, mockLoopLevels: mockLoopLevels, noNamesReadApart: noNamesReadApart, arrivals: TypeFactsReadArrivals(world: graph))
		var rows = [Row]()
		var rowByWorld = [[VariantID: Int32]](repeating: [:], count: shared.worlds.count)
		for wave in variantsByHeight {
			let jobs = wave.sorted().map { variant in
				let callees = calleesByVariant[variant] ?? []
				return VariantJob(variant: variant, callees: callees, worlds: (worldsByVariant[variant] ?? []).map { world in
					VariantJob.World(index: world, calleeRows: callees.compactMap { rowByWorld[world][$0] })
				})
			}
			let made = await Self.rows(of: jobs, madeBefore: rows, context: context)
			for (job, variantRows) in zip(jobs, made) {
				let firstID = Int32(rows.count)
				rows.append(contentsOf: variantRows.rows)
				for (world, row) in zip(job.worlds, variantRows.rowOfWorld) {
					rowByWorld[world.index][job.variant] = firstID + row
				}
			}
		}
		// Each world's rows in the order its walk met the variants.
		var rowOfVariantByWorld = [WorldRows]()
		for (reached, rowOfVariant) in zip(reachedByWorld, rowByWorld) {
			var worldRows = WorldRows()
			for variant in reached {
				if let row = rowOfVariant[variant] {
					worldRows.setRow(row, of: variant)
				}
			}
			GenerationWork.record(worldRows.count, by: .writingMockWorldsRowColumns)
			rowOfVariantByWorld.append(worldRows)
		}
		// Dense IDs in first-meet order: worlds in order, each world's frontier calls in order, callees depth first in the
		// order each body builds them.
		var newID = [Int32?](repeating: nil, count: rows.count)
		var nextID: Int32 = 0
		for (world, rowOfVariant) in zip(shared.worlds, rowOfVariantByWorld) {
			for call in world.frontierCalls {
				guard let first = rowOfVariant.row(of: call.sharedVariant) else { continue }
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
		self.rows = ordered
		rowOfVariantByWorld = rowOfVariantByWorld.map { $0.renumbered(by: renumbered) }
		self.rowOfVariantByWorld = rowOfVariantByWorld
		self.walkStepCountByWorld = walkStepCountByWorld
		self.shared = shared
	}

	/// What every task of `rows(of:madeBefore:context:)` reads: the shared graph and each world's names and parents.
	private struct RowContext: Sendable {
		let graph: TypeFactsGraph
		let namesByWorld: [MockRootNames?]
		let parentsByWorld: [MockWorldParents?]
		let mockLoopLevels: NodeRecords.MockLoopLevels
		let noNamesReadApart: NodeRecords.MockNamesReadApart
		let arrivals: TypeFactsReadArrivals
	}

	/// One variant of a wave: its callees in build order, and each world that reaches it, in world order, with the rows that
	/// world takes of the callees.
	private struct VariantJob: Sendable {
		struct World: Sendable {
			let index: Int
			let calleeRows: [Int32]
		}

		let variant: VariantID
		let callees: [VariantID]
		let worlds: [World]
	}

	/// The rows one variant's job made, in the order made, and the position there of the row each of its worlds takes.
	private struct VariantRows: Sendable {
		let rows: [Row]
		let rowOfWorld: [Int32]
	}

	/// The rows of each job of one wave, in the jobs' order, at most `BoundedConcurrency.mockRootWidth` jobs at once.
	/// `madeBefore` holds the rows of every lower wave, by row ID, which each job's callee rows name.
	private static func rows(of jobs: [VariantJob], madeBefore: [Row], context: RowContext) async -> [VariantRows] {
		// A job never throws, so the map returns every job's rows.
		(try? await BoundedConcurrency.map(jobs, width: BoundedConcurrency.mockRootWidth) { job, _ in rows(of: job, madeBefore: madeBefore, context: context) }) ?? []
	}

	/// The rows of `job`'s variant: each world that reaches it, in world order, takes the first row made so far whose callees
	/// and names log it answers the same, or makes the next.
	private static func rows(of job: VariantJob, madeBefore: [Row], context: RowContext) -> VariantRows {
		let graph = context.graph
		var made = [Row]()
		var rowOfWorld = [Int32]()
		for world in job.worlds {
			guard let names = context.namesByWorld[world.index], let parents = context.parentsByWorld[world.index] else { continue }
			let calleeRows = world.calleeRows
			if let existing = made.firstIndex(where: { row in
				row.callees == calleeRows && row.namesLog.allSatisfy { $0.question.answer(in: names, parents: parents) == $0.answer }
			}) {
				rowOfWorld.append(Int32(existing))
			} else {
				let log = MockRootNamesLog()
				let rowWorld = MockWorldsRowWorld(graph: graph, names: LoggedMockRootNames(names: names, log: log), parents: parents)
				let childrensEscaping = Set(calleeRows.flatMap { madeBefore[Int($0)].escaping })
				let escaping = NodeRecords.typesDeclaredEscaping(by: graph.declaration(of: job.variant), in: graph, besideChildrens: childrensEscaping)
				let (content, reads) = Self.content(of: job.variant, in: rowWorld, calleeCount: calleeRows.count, childrensEscaping: childrensEscaping, mockLoopLevels: context.mockLoopLevels, noNamesReadApart: context.noNamesReadApart, arrivals: context.arrivals)
				let calleesLeftOut: [Bool]? = if case .success = content {
					Self.calleesLeftOut(of: job.variant, callees: job.callees, in: rowWorld)
				} else {
					nil
				}
				rowOfWorld.append(Int32(made.count))
				made.append(Row(sharedVariant: job.variant, content: content, escaping: escaping, callees: calleeRows, namesLog: log.entries, calleesLeftOut: calleesLeftOut, isInSendableFamily: graph.family(of: job.variant) == .sendable, reads: reads))
			}
		}
		return VariantRows(rows: made, rowOfWorld: rowOfWorld)
	}

	/// Every row, by row ID.
	let rows: [Row]
	/// The rows each world takes, in the order of `shared.worlds`: of each shared variant it reaches, the row it takes.
	let rowOfVariantByWorld: [WorldRows]
	/// The shared graph the rows are of.
	let shared: MockWorldsSharedGraph
	/// How many steps each world's walk above its reads only if available took (`MockWorldParents.walkStepCount`), in the
	/// order of `shared.worlds`; 0 for a world that takes no row. Read only by a test's report.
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
	private static func content(of variant: VariantID, in world: MockWorldsRowWorld, calleeCount: Int, childrensEscaping: Set<TypeDescription>, mockLoopLevels: NodeRecords.MockLoopLevels, noNamesReadApart: NodeRecords.MockNamesReadApart, arrivals: TypeFactsReadArrivals) -> (Result<PlaceRecord, NoRowError>, [RowRead]) {
		let declaration = world.declaration(of: variant)
		let instantiable = world.scope(of: declaration).instantiable
		guard labelsReadApart(by: instantiable, in: world).isEmpty else { return (.failure(NoRowError(reason: .readsNameMockRootBindsApart)), []) }
		let kind: NodeRecordKind
		do {
			kind = try NodeRecords.sharedDeclarationKind(of: declaration, in: world)
		} catch {
			return (.failure(NoRowError(reason: .refused(error))), [])
		}
		let onlyIfAvailableAnswers: OnlyIfAvailableAnswers
		do {
			onlyIfAvailableAnswers = try Self.onlyIfAvailableAnswers(of: variant, declaration: declaration, in: world)
		} catch {
			return (.failure(NoRowError(reason: .refused(error))), [])
		}
		let maker = NodeRecords.VariantRecordMaker(
			world: world,
			seamCallRoutes: SeamCallRoutes(),
			mockNamesReadApart: noNamesReadApart,
			onlyIfAvailableAnswers: onlyIfAvailableAnswers,
			mockLoopLevels: mockLoopLevels,
			enteredSlots: nil,
			hasConfigurationByDeclaration: nil,
		)
		do {
			let made = try maker.record(
				of: variant,
				declaration: declaration,
				kind: kind,
				// A placeholder per call: the record reads only whether its body builds anything.
				children: [GeneratedCode](repeating: .empty, count: calleeCount),
				childrensEscaping: childrensEscaping,
				// No function is named apart nor made `@Sendable` for a cycle, which the table shares none of.
				functionName: nil,
				isMadeSendable: false,
				cycleParameters: [],
				callCycleArguments: [],
				// No row is on a cycle, so no function's parameter hides its type's own reads.
				instanceProperties: NodeRecords.lazilyInstantiatedInstanceProperties(of: declaration, variant: variant, in: world),
			)
			return (.success(made.record), reads(of: variant, in: world.graph, arrivals: arrivals, answers: onlyIfAvailableAnswers, rootBindings: world.rootBindings(ofLabel:)))
		} catch let refusal as NodeRecordRefusal {
			return (.failure(NoRowError(reason: .refused(refusal))), [])
		} catch {
			return (.failure(NoRowError(reason: .refused(.recordsThrew))), [])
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
	static func reads(of variant: VariantID, in graph: TypeFactsGraph, arrivals: TypeFactsReadArrivals, answers: OnlyIfAvailableAnswers, rootBindings: (String) -> [Property]) -> [RowRead] {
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
			case .alias, .madeAgain, .mock, .carrier, .fill, .family, .override:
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
					renameBinding = try world.renameBinding(of: declaration, fulfilledBy: fulfillingProperty).map { .bound(fulfillingBindingIsOptional: $0.typeDescription.isOptional) } ?? .boundToNil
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
	/// The parents of the world the row is made for, `nil` where the shared graph's own parents answer.
	var parents: MockWorldParents?

	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.isSentToActor(declaration), $0.isSentToActor(declaration)) } ?? graph.isSentToActor(declaration)
	}

	func hasExactlyOneParent(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.hasExactlyOneParent(declaration), $0.hasExactlyOneParent(declaration)) } ?? graph.hasExactlyOneParent(declaration)
	}

	func firstParentCapturesOverridesLocal(_ declaration: DeclarationID) -> Bool {
		parents.map { logged(.firstParentCapturesOverridesLocal(declaration), $0.firstParentCapturesOverridesLocal(declaration)) } ?? graph.firstParentCapturesOverridesLocal(declaration)
	}

	private func logged(_ question: MockWorldParentsQuestion, _ answer: Bool) -> Bool {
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
	/// - Throws: `onlyIfAvailableAnsweredApart` where the answers say the world's calls answer the label apart.
	private func binding(readBy property: Property, among answers: [MockWorldAnswerAbove]) throws(NodeRecordRefusal) -> Property? {
		guard !answers.contains(.answeredApart) else { throw .onlyIfAvailableAnsweredApart }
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

	var isMockWorld: Bool {
		graph.isMockWorld
	}

	var rootDeclaration: DeclarationID {
		graph.rootDeclaration
	}

	var rootVariant: VariantID {
		graph.rootVariant
	}

	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool {
		graph.isBuiltByRootAlone(declaration)
	}

	var declarationCount: Int {
		graph.declarationCount
	}

	var loopMembersSharedApart: [Int32] {
		graph.loopMembersSharedApart
	}

	var rootCount: Int {
		graph.rootCount
	}

	var variantCount: Int {
		graph.variantCount
	}

	func kind(of declaration: DeclarationID) -> TypeFactsKind {
		graph.kind(of: declaration)
	}

	func construction(of declaration: DeclarationID) -> TypeFactsConstruction {
		graph.construction(of: declaration)
	}

	func propertyID(of declaration: DeclarationID) -> Int32 {
		graph.propertyID(of: declaration)
	}

	func builtType(of declaration: DeclarationID) -> TypeID {
		graph.builtType(of: declaration)
	}

	func cycle(of declaration: DeclarationID) -> CycleID {
		graph.cycle(of: declaration)
	}

	func component(of declaration: DeclarationID) -> ComponentID {
		graph.component(of: declaration)
	}

	func isOnCycle(_ declaration: DeclarationID) -> Bool {
		graph.isOnCycle(declaration)
	}

	func firstRoute(to declaration: DeclarationID) -> [DeclarationID] {
		graph.firstRoute(to: declaration)
	}

	/// The shared graph has no root, so the root the records ask of (`TypeFactsGraph.noRoot`) builds nothing.
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32> {
		declaration == TypeFactsGraph.noRoot ? [] : graph.edges(from: declaration)
	}

	func madeAgain(from declaration: DeclarationID) -> ArraySlice<Int32> {
		graph.madeAgain(from: declaration)
	}

	func madeAgainLabels(from declaration: DeclarationID) -> ArraySlice<WorldLabelID> {
		graph.madeAgainLabels(from: declaration)
	}

	func edgeFacts(from declaration: DeclarationID) -> ArraySlice<TypeFactsEdge> {
		declaration == TypeFactsGraph.noRoot ? [] : graph.edgeFacts(from: declaration)
	}

	func bindings(of declaration: DeclarationID) -> ArraySlice<TypeFactsBinding> {
		graph.bindings(of: declaration)
	}

	func parents(of declaration: DeclarationID) -> ArraySlice<TypeFactsParent> {
		graph.parents(of: declaration)
	}

	func hole(_ declaration: DeclarationID) -> TypeFactsHole? {
		graph.hole(declaration)
	}

	func received(by declaration: DeclarationID) -> ArraySlice<TypeFactsReceived> {
		graph.received(by: declaration)
	}

	func receives(of declaration: DeclarationID) -> ArraySlice<TypeFactsReceive> {
		graph.receives(of: declaration)
	}

	func reads(of declaration: DeclarationID) -> ArraySlice<ReadID> {
		graph.reads(of: declaration)
	}

	func read(_ read: ReadID) -> Read {
		graph.read(read)
	}

	func labels(of declaration: DeclarationID) -> ArraySlice<WorldLabelID> {
		graph.labels(of: declaration)
	}

	func rootVariant(_ root: Int) -> VariantID {
		graph.rootVariant(root)
	}

	func declaration(of variant: VariantID) -> DeclarationID {
		graph.declaration(of: variant)
	}

	func family(of variant: VariantID) -> VariantFamily {
		graph.family(of: variant)
	}

	func buildsInSendableFunction(_ variant: VariantID) -> Bool {
		graph.buildsInSendableFunction(variant)
	}

	func keys(of variant: VariantID) -> ArraySlice<AnswerID> {
		graph.keys(of: variant)
	}

	func answer(_ answer: AnswerID) -> TypeFactsAnswer {
		graph.answer(answer)
	}

	func forms(of answer: AnswerID) -> ArraySlice<PropertyID> {
		graph.forms(of: answer)
	}

	func calls(of variant: VariantID) -> ArraySlice<VariantID> {
		graph.calls(of: variant)
	}

	func sources(ofCall edgeIndex: Int, of variant: VariantID) -> ArraySlice<AnswerSource> {
		graph.sources(ofCall: edgeIndex, of: variant)
	}

	func madeAgainCalls(of variant: VariantID) -> ArraySlice<VariantID> {
		graph.madeAgainCalls(of: variant)
	}

	func sources(ofMadeAgainCall index: Int, of variant: VariantID) -> ArraySlice<AnswerSource> {
		graph.sources(ofMadeAgainCall: index, of: variant)
	}

	func isCalledOnce(_ variant: VariantID) -> Bool {
		graph.isCalledOnce(variant)
	}

	func outcomes(of variant: VariantID) -> ArraySlice<TypeFactsOutcome> {
		graph.outcomes(of: variant)
	}

	func boundBefore(of variant: VariantID) -> ArraySlice<Int32> {
		graph.boundBefore(of: variant)
	}

	func owedFacts(of declaration: DeclarationID) -> TypeFactsOwedFacts {
		graph.owedFacts(of: declaration)
	}

	func providesFormRead(by answer: AnswerID, _ read: ReadID, beneath declaration: DeclarationID) -> Bool {
		graph.providesFormRead(by: answer, read, beneath: declaration)
	}

	func parameterOrder(of declaration: DeclarationID) -> [WorldLabelID] {
		graph.parameterOrder(of: declaration)
	}

	func parameterOrder(of declaration: DeclarationID, among labels: Set<WorldLabelID>) -> [WorldLabelID] {
		graph.parameterOrder(of: declaration, among: labels)
	}

	func parameterType(of variant: VariantID, _ read: ReadID, arrivals: TypeFactsReadArrivals) -> TypeFactsParameter? {
		graph.parameterType(of: variant, read, arrivals: arrivals)
	}

	func parameters(of variant: VariantID, arrivals: TypeFactsReadArrivals) -> [TypeFactsParameter] {
		graph.parameters(of: variant, arrivals: arrivals)
	}

	var rootReadArrivals: TypeFactsArrivals {
		graph.rootReadArrivals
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
	/// - Parameter worldsBuiltWhole: Each world's graph and records built whole, in the order of `shared.worlds`.
	func differences(fromWorldsBuiltWhole worldsBuiltWhole: [MockWorldBuiltWhole?]) -> [String] {
		var differences = [String]()
		for ((world, rowOfVariant), builtWhole) in zip(zip(shared.worlds, rowOfVariantByWorld), worldsBuiltWhole) {
			guard let builtWhole, let records = builtWhole.records else { continue }
			let whole = builtWhole.world
			let name = builtWhole.mockedType
			var isShared = [Bool](repeating: false, count: whole.graph.nodes.count)
			for (declaration, _) in world.parentsByDeclaration {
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
				let matching = wholeVariantsBySeed[world.topGraph.seed(of: Int(call.frontierVariant)).projection] ?? []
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
			for (sharedVariant, wholeVariant) in pending {
				guard let rowID = rowOfVariant.row(of: sharedVariant), case .success = rows[Int(rowID)].content else { continue }
				let rowReads = rows[Int(rowID)].reads.map(Self.spelling(of:)).sorted()
				let wholeReads = Self.reads(of: wholeVariant, in: whole, arrivals: wholeArrivals, answers: records.onlyIfAvailableAnswers, rootBindings: { label in wholeRootBindings.filter { $0.label == label } }).map(Self.spelling(of:)).sorted()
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
				let row = rows[Int(rowID)]
				let wholeDeclaration = whole.declaration(of: wholeVariant)
				let label = "\(name): row \(rowID) (v\(sharedVariant))"
				guard let parent = whole.parents(of: wholeDeclaration).first?.parent, let wholeRecord = records.record(of: wholeDeclaration, variant: wholeVariant) else {
					differences.append("\(label): the world built whole has no parent or no record of v\(wholeVariant)")
					continue
				}
				let overrides = NodeRecords.mockOverridesOfChildren(of: parent, in: whole, slots: nil)
				differences += Self.differences(between: rowRecord, and: wholeRecord, resolvedTo: overrides).map { "\(label): \($0)" }
				// The row's callees, by declaration, beside the places the world's body of the variant holds.
				let rowCallees = row.callees.map { shared.graph.graph.nodes[Int(shared.graph.declaration(of: rows[Int($0)].sharedVariant))] }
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
			compare("functionReturnType", "\(String(describing: rowResolved.functionReturnType))", "\(String(describing: wholeResolved.functionReturnType))")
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
		var differences = [String]()
		if prePassReport.rows.count != afterLoweringReport.rows.count {
			differences.append("the pre-pass made \(prePassReport.rows.count) rows, \(afterLoweringReport.rows.count) after the roots are lowered")
		}
		for (prePassRow, afterLoweringRow) in zip(prePassReport.rows, afterLoweringReport.rows) where prePassRow != afterLoweringRow {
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
				rowsCalled: shared.worlds[index].frontierCalls.compactMap { world.1.row(of: $0.sharedVariant).map(Int.init) },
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
