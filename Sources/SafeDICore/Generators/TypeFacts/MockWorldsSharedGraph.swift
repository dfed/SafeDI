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
		let reads = readRow(ofNode: node)
		for (position, key) in variants.keys(of: variant).enumerated() {
			let read = readTable[Int(reads[reads.startIndex + position])]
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
	/// - Parameters:
	///   - seedVariants: The variant each seed is, in the order of `seeds`.
	///   - statements: The statements offered so far, by entry, which this extends: a round's seeds name the statements
	///     the seeds of the rounds before them named by the same IDs.
	static func seedOutcomes(of seeds: some Collection<Seed>, seedVariants: some Collection<Int32>, statements: inout TypeFactsInterner<Seed.Entry>, variants: TypeFactsVariants, readTable: TypeFactsSharedValues<Read>, labels: [String], readRow: (_ node: Int) -> ArraySlice<Int32>) -> [(variant: Int32, outcomes: [TypeFactsOutcomes.Outcome])] {
		zip(seeds, seedVariants).map { seed, variant in
			var offeredByRead = [Seed.Read: (entry: Seed.Entry, outcome: Seed.Outcome)]()
			for (entry, outcome) in zip(seed.keys, seed.outcomes) {
				offeredByRead[entry.read] = (entry, outcome)
			}
			let node = Int(variants.node(of: Int(variant)))
			let offered = readRow(node).map { readID -> TypeFactsOutcomes.Outcome in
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
		/// What a mock root's tree names (`MockTreeNamesFromWorld.treeNames(of:world:declarationVisits:nameListReader:answersPublicMockRoot:)`) read of the
		/// declaration's subtree, the declaration itself included, which the shared graph computes once for every world
		/// (`MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf:declarationVisits:)`): empty in the shared graph's own
		/// rows, which are made before it, and set on the rows each top graph takes (`MockWorldsSharedGraph`).
		var treeNames = TreeNames()

		/// What a mock root's tree names read beneath a frontier: the uncovered dependencies and the properties bound to `nil`
		/// by value, as the frontier's other rows are held, each of a subtree's facts that a declaration above the frontier
		/// can change a flag the top graph's walk joins with what it finds above, so that no world walks the subtree again;
		/// and the builder function names and declared labels by reference, through the frontier's shared declaration
		/// (`MockWorldsTreeNameLists`), since a union over the subtree is all a root reads of them. The by-value rows are
		/// still a copy of the subtree's per shared declaration, which grows with the declarations times the uncovered
		/// dependencies beneath each.
		struct TreeNames: Sendable {
			/// One dependency the subtree instantiates that no child builds, by property, at the first declaration of the
			/// subtree that leaves it uncovered in the tree's walk (generation order, depth first).
			struct UncoveredDependency: Sendable {
				let dependency: Dependency
				/// Whether a declaration of the subtree on a path from the frontier to a declaration that leaves the dependency
				/// uncovered, the frontier included and that declaration left out, declares its label. A declaration above the
				/// frontier that declares it hides it too, which the top graph's walk adds.
				var isHiddenBeneath: Bool
				/// Whether some declaration that leaves the dependency uncovered is reached from the frontier through a child
				/// built in a `@Sendable` builder function. The top graph's walk adds the frontier's own state.
				var isInstantiatedInSendableFunctionBeneath: Bool
				/// The types of the declarations that leave the dependency uncovered, each once, in the order a walk from the
				/// frontier in declaration order first meets them.
				var creatingTypes: [TypeDescription]
			}

			/// Every dependency the subtree leaves uncovered, each property once, in the order the tree's walk from the
			/// frontier first meets it.
			var uncoveredDependencies = [UncoveredDependency]()
			/// The properties nothing fulfills that the declarations reached from the frontier outside every `@Sendable`
			/// builder function bind to `nil`, the frontier's own first, each once, in the tree's walk's order.
			var unavailablePropertiesOutsideSendableFunctions = [Property]()
			/// The declaration's position in the mock worlds' shared graph built for its rows, from which a root's tree names
			/// read the names of the builder functions beneath the frontier and the labels those functions declare, as a union
			/// over the shared graph's built edges (`MockWorldsTreeNameListReader`), never a copy of the subtree's names.
			/// `nil` in the shared graph's own rows, which are made before it.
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
	/// Its records' facts are read from, and made into, `recordFacts`, the mock driver's store.
	init(topOf root: ConstructionScope, forMockGeneration: Bool, recordFacts: inout TypeFactsRecordFacts.ByRecord, frontierRows: (TypeFactsDeclaration) -> FrontierRows?) {
		self.init(
			roots: [TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)],
			forMockGeneration: forMockGeneration,
			mockRootNames: MockRootNames(),
			seeds: nil,
			frontierRows: frontierRows,
			recordFacts: &recordFacts,
		)
	}

	/// A frontier's rows by value, from the rows of the mock worlds' shared graph built with no seed, which this graph is:
	/// made for the nodes the top graphs hold as frontiers, never for every node.
	/// - Parameters:
	///   - node: The frontier's node in this graph.
	///   - inputs: What this graph's build handed out (`init(walk:…seedInputs:)`).
	///   - unionFacts: This graph's union facts (`unionFacts()`), folded once for every frontier.
	func frontierRows(ofNode node: Int, inputs: SeedInputs, unionFacts: UnionFacts) -> FrontierRows {
		let properties = propertyTable
		let types = typeTable
		let labels = labelTexts
		let forms = inputs.forms
		return FrontierRows(
			required: receives.required.columns(inRow: node).map { properties[Int($0)] },
			onlyIfAvailable: inputs.onlyIfAvailable.columns(inRow: node).map { properties[Int($0)] },
			onlyIfAvailableUnwrappedIncludingRequired: inputs.onlyIfAvailableUnwrappedIncludingRequired.columns(inRow: node).map { properties[Int($0)] },
			requiredAliasFulfilling: receives.requiredAliasFulfilling.columns(inRow: node).map { properties[Int($0)] },
			typesBeneath: unionFacts.typesBeneath.columns(inRow: node).map { types[Int($0)] },
			typesDeclaredEscaping: unionFacts.typesDeclaredEscaping.columns(inRow: node).map { types[Int($0)] },
			reads: reads.columns(inRow: node).map { readID in
				let read = readTable[Int(readID)]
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

/// One world's top graph (`MockWorldsSharedGraph`), built in a task of its own: the world's position in the table, by
/// which the graphs are kept, and the graph. A struct, never a tuple (`taskGroupTupleElement` in
/// `.claude/rules/source-rules.md`).
private struct MockWorldTopGraph: Sendable {
	let world: Int
	let graph: TypeFactsGraph
}

/// The mock worlds' shared graph: one `TypeFactsGraph` over the shareable declarations (`MockWorldsTable`) the module's
/// mock worlds call into, rooted at each world's frontier in turn, whose variants start from the worlds' calls into it
/// (`TypeFactsGraph.Seed`), so a body two worlds call with one key is one variant. It pins nothing and holds no place,
/// which the table's exclusions make true of every declaration in it, so it conforms as any world's graph does
/// (`NodeRecordSources`), with one root per seed.
///
/// Each world is built as a top graph (`TypeFactsGraph.init(topOf:forMockGeneration:frontierRows:)`): its own
/// declarations, and its frontier as leaves whose rows the shared graph gives by value. The shared graph is built once,
/// with no seed, for its rows, which no seed changes and which the top graphs need; its variants and outcomes are then
/// found again from the calls the top graphs make into it, over the same columns, in rounds of worlds
/// (`addWorlds(_:)`, `TypeFactsGraph.SeededRounds`), the facts joined over every world made once, after the last round
/// (`finishJoinedFacts()`). The build grows with the shared declarations, and each round with the declarations its worlds
/// reach, but for the outcomes, which each round finds again for every variant so far (counted,
/// `GenerationWork.Step.findingSharedGraphOutcomes`). The mock worlds' pin columns
/// (`MockWorldsPinColumns`) are folded once, over the build, and handed to the top graphs with the rows.
///
/// Per world it keeps the top graph, the calls the world makes into the shared graph, each from a variant of a frontier
/// of the top graph to the shared variant it lands on, and, for each shared declaration the world reaches, the parents
/// the world reaches it through, in the world's order: a top declaration by its table ID, a shared one by its position
/// in the shared graph.
///
/// Built only where a module shares its mock worlds. It holds the shared graph, the top graph of each world a reader
/// before the rounds or a round asked for, and the added worlds' calls and parents for as long as `generateMockCode` keeps
/// it: one run's mock generation; and what a top graph is built from (each frontier's rows, made with the build,
/// `init(table:recordFacts:)`, so what they read of the build with no seed dies there, and the record facts of every
/// declaration of the table, frozen) only until the last round (`finishJoinedFacts()`), after which a stand-in makes it
/// again (`rebuiltTopGraphInputs()`). A world's top graph is made only where a round adds the world or a reader before the rounds
/// asks for it, each batch asked for at once on tasks of their own (`makeTopGraphs(ofWorlds:)`), and a round takes the one
/// made before rather than making it again. No top graph is made for a world left out of the rows, but where a test's
/// oracle or report stands in for one (`standInWorld(ofWorld:)`).
struct MockWorldsSharedGraph: Sendable {
	/// Whether a test's oracle or report is reading the worlds (`standInWorld(ofWorld:)`), so that a top graph it stands in
	/// for is counted apart from generation's (`GenerationWork.Step.standingInForTests`). Set only around those readers.
	@TaskLocal static var standsInForTests = false

	/// What `read` returns, run with `standsInForTests` set: a test's oracle or report reading the worlds. Never inlined, for
	/// the reason `GenerationWork.unobserved(_:)` gives: an async function sets no synchronous scope of a task-local value.
	@inline(never)
	static func standingInForTests<Result>(_ read: () throws -> Result) rethrows -> Result {
		try $standsInForTests.withValue(true, operation: read)
	}

	/// The shared graph of every world of `table`, added in one round, with the facts joined over them.
	/// - Parameters:
	///   - table: The module's mock worlds' table.
	///   - recordFacts: The mock driver's store of record facts (`init(table:recordFacts:)`).
	init(everyWorldOf table: MockWorldsTable, forMockGeneration: Bool = true, rootDeclarationsByWorld: [[Property]]? = nil, recordFacts: inout TypeFactsRecordFacts.ByRecord) async {
		await self.init(table: table, forMockGeneration: forMockGeneration, rootDeclarationsByWorld: rootDeclarationsByWorld, recordFacts: &recordFacts)
		await addWorlds(Array(0..<table.worldCount))
		finishJoinedFacts()
	}

	/// The shared graph of no world yet: the build with no seed, whose rows every world's top graph reads, and nothing of
	/// any world, each of whose slots is `nil` until a round adds it (`addWorlds(_:)`).
	/// - Parameters:
	///   - table: The module's mock worlds' table.
	///   - recordFacts: The mock driver's store of record facts, which the rows' graph and every top graph read and make
	///     into, so a record every world reaches has its facts made once for the module.
	init(table: MockWorldsTable, forMockGeneration: Bool = true, rootDeclarationsByWorld: [[Property]]? = nil, recordFacts: inout TypeFactsRecordFacts.ByRecord) async {
		GenerationWork.record(1, by: .buildingMockWorldsSharedGraph)
		self.table = table
		self.forMockGeneration = forMockGeneration
		self.rootDeclarationsByWorld = rootDeclarationsByWorld
		let build = Self.rowsBuild(of: table, forMockGeneration: forMockGeneration, recordFacts: &recordFacts)
		topByWorld = build.topByWorld
		treeNamesDeclarationVisits = build.treeNamesDeclarationVisits
		treeNameLists = build.treeNameLists
		uncoveredDependencyEntriesHeld = build.treeNamesBeneath.reduce(0) { $0 + $1.uncoveredDependencies.count }
		unavailablePropertyEntriesHeld = build.treeNamesBeneath.reduce(0) { $0 + $1.unavailablePropertiesOutsideSendableFunctions.count }
		pinColumns = build.pinColumns
		parentsFold = build.parentsFold
		rounds = TypeFactsGraph.SeededRounds(graph: build.rowsGraph, inputs: build.seedInputs)
		unseeded = build.rowsGraph
		graph = build.rowsGraph
		ownImports = MockWorldsOwnImports(graph: build.rowsGraph.graph)
		worldSlots = [World?](repeating: nil, count: table.worldCount)
		topGraphsBeforeRounds = [TypeFactsGraph?](repeating: nil, count: table.worldCount)
		topGraphInputs = Self.topGraphInputs(of: build, table: table, forMockGeneration: forMockGeneration, rootDeclarationsByWorld: rootDeclarationsByWorld, recordFacts: &recordFacts)
	}

	/// The build of `table`'s shared declarations with no seed, for its rows, and what is folded once over it: the rows'
	/// graph with its seed inputs, what a root's tree names read beneath each shared declaration, the pin columns, the
	/// parents' fold and the union facts. Made where the shared graph is built (`init(table:recordFacts:)`), and again only
	/// where a top graph is stood in for after the last round dropped what top graphs are built from
	/// (`rebuiltTopGraphInputs()`).
	private struct RowsBuild {
		let topByWorld: [Set<Int32>]
		let rowsGraph: TypeFactsGraph
		let seedInputs: TypeFactsGraph.SeedInputs
		let treeNamesBeneath: [TypeFactsGraph.FrontierRows.TreeNames]
		let treeNameLists: MockWorldsTreeNameLists
		let treeNamesDeclarationVisits: Int
		let pinColumns: MockWorldsPinColumns
		let parentsFold: MockWorldsSharedParentsFold
		let unionFacts: TypeFactsGraph.UnionFacts
	}

	private static func rowsBuild(of table: MockWorldsTable, forMockGeneration: Bool, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> RowsBuild {
		var roots = [TypeFactsDeclaration]()
		var topByWorld = [Set<Int32>]()
		for world in 0..<table.worldCount {
			roots.append(contentsOf: table.frontierDeclarations(ofWorld: world).map(table.declaration(ofID:)))
			topByWorld.append(Set(table.topDeclarations(ofWorld: world)))
		}
		var seedInputs = TypeFactsGraph.SeedInputs.empty
		let rowsWalk = TypeFactsWalk(roots: roots, frontierRows: { _ in nil }, recordFacts: &recordFacts)
		let rowsGraph = TypeFactsGraph(walk: rowsWalk, forMockGeneration: forMockGeneration, mockRootNames: MockRootNames(), seeds: [], rootDeclarations: [], recordFacts: &recordFacts, seedInputs: &seedInputs)
		// What a root's tree names read beneath each shared declaration, in one pass over the rows' graph, for every world.
		var treeNamesDeclarationVisits = 0
		let (treeNamesBeneath, treeNameLists) = MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf: rowsGraph, declarationVisits: &treeNamesDeclarationVisits)
		return RowsBuild(
			topByWorld: topByWorld,
			rowsGraph: rowsGraph,
			seedInputs: seedInputs,
			treeNamesBeneath: treeNamesBeneath,
			treeNameLists: treeNameLists,
			treeNamesDeclarationVisits: treeNamesDeclarationVisits,
			// The pin columns are folded once, over the rows' build, and each frontier's rows carry its sets, which the top
			// graph's pins read where they meet the frontier.
			pinColumns: MockWorldsPinColumns(shared: rowsGraph),
			// What the parents of each shared declaration answer in every world, folded once over the build with no seed and
			// every world's frontier entries, never over the worlds a round has added.
			parentsFold: MockWorldsSharedParentsFold(rows: rowsGraph, table: table, topByWorld: topByWorld),
			// The rows' union facts, which every frontier's rows read, folded once.
			unionFacts: rowsGraph.unionFacts(),
		)
	}

	/// What each world's top graph is built from, made from `build`: no world's top graph is made here, only where a round
	/// adds the world, or a reader before the rounds asks for it (`makeTopGraphs(ofWorlds:)`), each batch at once, one task
	/// per world, every task reading the store frozen. Every declaration of the table, which is every declaration a top
	/// graph reaches, has its facts and its call's dispatchers made first, here, in the table's order, so a record many
	/// worlds keep top, such as a call each root makes of another module's public mock and its fills, still has its facts
	/// made once for the module, and no task makes any (`makingRecordFactsMissingFromModule`). Each frontier's rows are made
	/// once, here, for every world's frontier, with the tree names, the shared declaration and the pin sets it carries, so
	/// what they read dies here.
	private static func topGraphInputs(of build: RowsBuild, table: MockWorldsTable, forMockGeneration: Bool, rootDeclarationsByWorld: [[Property]]?, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TopGraphInputs {
		for id in 0..<Int32(table.declarationCount) {
			let scope = table.declaration(ofID: id).scope
			_ = recordFacts.facts(of: scope)
			_ = recordFacts.callDispatchers(of: scope)
		}
		let rowsGraph = build.rowsGraph
		var frontierRowsByNode = [TypeFactsGraph.FrontierRows?](repeating: nil, count: rowsGraph.graph.nodes.count)
		for world in 0..<table.worldCount {
			for id in table.frontierDeclarations(ofWorld: world) {
				guard let node = rowsGraph.graph.index(of: table.declaration(ofID: id)), frontierRowsByNode[node] == nil else { continue }
				var rows = rowsGraph.frontierRows(ofNode: node, inputs: build.seedInputs, unionFacts: build.unionFacts)
				rows.treeNames = build.treeNamesBeneath[node]
				rows.treeNames.sharedDeclaration = DeclarationID(node)
				rows.requiredSetsBeneath = build.pinColumns.requiredSetsBeneath(sharedNode: node)
				frontierRowsByNode[node] = rows
			}
		}
		return TopGraphInputs(
			table: table,
			topByWorld: build.topByWorld,
			unseeded: rowsGraph,
			frontierRowsByNode: frontierRowsByNode,
			recordFacts: recordFacts.frozenWithFillSendabilityDispatchers(),
			parentsFold: build.parentsFold,
			forMockGeneration: forMockGeneration,
			rootDeclarationsByWorld: rootDeclarationsByWorld,
		)
	}

	/// What each world's top graph is built from, made again from the table alone, with a store of record facts of its own:
	/// for a top graph stood in for after the last round dropped the inputs (`finishJoinedFacts()`), which only a test's
	/// oracle or report, or a reader of a world left out of the rows, asks. Counted in
	/// `GenerationWork.Step.rebuildingTopGraphInputs`, or `rebuildingTopGraphInputsForTests` for a test's stand-in, one per
	/// stand-in made so; each dies with its stand-in.
	private func rebuiltTopGraphInputs() -> TopGraphInputs {
		GenerationWork.record(1, by: Self.standsInForTests ? .rebuildingTopGraphInputsForTests : .rebuildingTopGraphInputs)
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		let build = GenerationWork.$observer.withValueInItsOwnFrame(nil) { Self.rowsBuild(of: table, forMockGeneration: forMockGeneration, recordFacts: &recordFacts) }
		return Self.topGraphInputs(of: build, table: table, forMockGeneration: forMockGeneration, rootDeclarationsByWorld: rootDeclarationsByWorld, recordFacts: &recordFacts)
	}

	/// What a world's top graph is built from (`builtTopGraph(ofWorld:from:)`), made once with the build and held until the
	/// last round (`finishJoinedFacts()`), so that a top graph is made only for a world a round or a reader asks for: the table, each
	/// world's own declarations, the build with no seed, each frontier's rows by its node there (`nil` for a node no world's
	/// frontier is), the facts of every record of the table and its call's dispatchers, frozen, and the parents' fold.
	/// `Sendable`, so each world's top graph is built on a task of its own.
	private struct TopGraphInputs: Sendable {
		let table: MockWorldsTable
		let topByWorld: [Set<Int32>]
		let unseeded: TypeFactsGraph
		let frontierRowsByNode: [TypeFactsGraph.FrontierRows?]
		let recordFacts: TypeFactsRecordFacts.ByRecord.Frozen
		let parentsFold: MockWorldsSharedParentsFold
		let forMockGeneration: Bool
		let rootDeclarationsByWorld: [[Property]]?
	}

	/// The top graph of the world at `world`, its own declarations and its frontier as leaves whose rows the build with no
	/// seed gives (`TypeFactsGraph.init(topOf:forMockGeneration:recordFacts:frontierRows:)`), with no seed, its records' facts
	/// read from the frozen store, its parents answered. Static, and handed only `Sendable` values, so that it is built on a
	/// task of its own (`makeTopGraphs(ofWorlds:)`).
	private static func builtTopGraph(ofWorld world: Int, from inputs: TopGraphInputs) -> TypeFactsGraph {
		let table = inputs.table
		let top = inputs.topByWorld[world]
		let unseeded = inputs.unseeded
		let frontierRowsByNode = inputs.frontierRowsByNode
		var recordFacts = TypeFactsRecordFacts.ByRecord(reading: inputs.recordFacts)
		func frontierRows(of declaration: TypeFactsDeclaration) -> TypeFactsGraph.FrontierRows? {
			guard let id = table.declarationID(of: declaration), !top.contains(id), let node = unseeded.graph.index(of: declaration) else { return nil }
			return frontierRowsByNode[node]
		}
		let rootScope = table.declaration(ofID: table.rootDeclaration(ofWorld: world)).scope
		var topGraph: TypeFactsGraph
		if let rootDeclarationsByWorld = inputs.rootDeclarationsByWorld {
			// A seam's world: its root is handed the seam's parameters, which answer the reads its tree makes from above it.
			let walk = TypeFactsWalk(roots: [TypeFactsDeclaration(scope: rootScope, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)], frontierRows: frontierRows(of:), recordFacts: &recordFacts)
			topGraph = TypeFactsGraph(walk: walk, forMockGeneration: inputs.forMockGeneration, mockRootNames: MockRootNames(), seeds: nil, rootDeclarations: rootDeclarationsByWorld[world], recordFacts: &recordFacts)
		} else {
			topGraph = TypeFactsGraph(topOf: rootScope, forMockGeneration: inputs.forMockGeneration, recordFacts: &recordFacts, frontierRows: frontierRows(of:))
		}
		// The world numbered its values in tables of its task's own, which no other world shares, so each is kept as one run.
		topGraph.compactingWorldTables()
		return answeringParents(of: topGraph, top: top, table: table, shared: unseeded, fold: inputs.parentsFold)
	}

	/// Makes the top graph of each world of `indexes`, by its index in the table, that no round added and no reader made
	/// before, its parents answered, for the round that adds the world to take: the batch at once, one task per world, each
	/// counted in `GenerationWork.Step.buildingMockWorldTopGraphInTask`, and kept by world, never in the order the tasks
	/// finish. Counted in `GenerationWork.Step.makingMockWorldTopGraphs`, one per world, each made once. A round asks it of
	/// the worlds it adds (`addWorlds(_:)`); a reader before the rounds asks it of a root's world it names a root from, whose
	/// world the rounds lay out, and of the first world that makes a call a call part is made for
	/// (`MockWorldsGraph.makeCallParts(callerModule:compilesGeneratedMocks:recordFacts:)`), so no top graph is made for a
	/// world left out of the rows but for such a call.
	/// Returns the worlds it made, in the order of `indexes`.
	@discardableResult
	mutating func makeTopGraphs(ofWorlds indexes: [Int]) async -> [Int] {
		var asked = Set<Int>()
		let worldsToMake = indexes.filter { worldSlots[$0] == nil && topGraphsBeforeRounds[$0] == nil && asked.insert($0).inserted }
		guard !worldsToMake.isEmpty else { return [] }
		let inputs = topGraphInputs ?? rebuiltTopGraphInputs()
		let made = await withTaskGroup(of: MockWorldTopGraph.self, returning: [MockWorldTopGraph].self) { taskGroup in
			for world in worldsToMake {
				taskGroup.addTask {
					GenerationWork.record(1, by: .buildingMockWorldTopGraphInTask)
					return MockWorldTopGraph(world: world, graph: Self.builtTopGraph(ofWorld: world, from: inputs))
				}
			}
			var made = [MockWorldTopGraph]()
			for await finished in taskGroup {
				made.append(finished)
			}
			return made
		}
		for topGraph in made {
			topGraphsBeforeRounds[topGraph.world] = topGraph.graph
		}
		GenerationWork.record(worldsToMake.count, by: .makingMockWorldTopGraphs)
		GenerationWork.record(1, by: .makingMockWorldTopGraphBatches)
		return worldsToMake
	}

	/// Adds the worlds of `indexes`, by their index in the table, as one round: builds each one's top graph, seeds the
	/// shared graph with the calls it makes into it, after every round before's, and takes the world's calls and parents.
	/// A world added before is left as it is. Every per-key fact of the shared graph, its outcomes included, holds for the
	/// worlds added so far; the facts joined over the final set of worlds wait for `finishJoinedFacts()`.
	///
	/// After `finishJoinedFacts()`, it adds nothing: the joined facts are made once, over the final set of worlds.
	mutating func addWorlds(_ indexes: [Int]) async {
		guard rounds != nil else { return }
		// The top graphs no reader made are made first, the round's batch at once (`makeTopGraphs(ofWorlds:)`).
		await makeTopGraphs(ofWorlds: indexes)
		addWorldsMade(indexes)
	}

	/// Adds the worlds of `indexes` as one round (`addWorlds(_:)`), taking the top graph made of each before; a world whose
	/// top graph no one made, which only a test's oracle adds so (`builtWholeReasonsSeedingEveryWorld()`), has its top graph
	/// stood in for (`standInTopGraph(ofWorld:)`).
	private mutating func addWorldsMade(_ indexes: [Int]) {
		guard var rounds else { return }
		let table = table
		var added = [(world: Int, topGraph: TypeFactsGraph)]()
		var inRound = Set<Int>()
		for world in indexes where worldSlots[world] == nil && inRound.insert(world).inserted {
			// The top graph made before, its parents answered, is the one the round takes, and is held no more apart.
			added.append((world, topGraphsBeforeRounds[world] ?? standInTopGraph(ofWorld: world)))
			topGraphsBeforeRounds[world] = nil
		}
		// A round that adds no world leaves the rounds as they are.
		guard !added.isEmpty else { return }
		// Each top graph's node is a frontier where the table does not keep it in the world's own graph.
		let isFrontierByWorld = added.map { world, topGraph in
			topGraph.graph.nodes.map { declaration in table.declarationID(of: declaration).map { !topByWorld[world].contains($0) } ?? false }
		}
		var seeds = [TypeFactsGraph.Seed]()
		var callsByWorld = [[(caller: Int32, edgeIndex: Int, callee: Int32, seed: Int)]]()
		for ((_, topGraph), isFrontier) in zip(added, isFrontierByWorld) {
			var calls = [(caller: Int32, edgeIndex: Int, callee: Int32, seed: Int)]()
			for variant in 0..<topGraph.variants.count {
				let node = Int(topGraph.variants.node(of: variant))
				for (edgeIndex, callee) in topGraph.variants.callees(of: variant).enumerated() where isFrontier[Int(topGraph.graph.edgeTargets[topGraph.graph.edgeOffset(of: node) + edgeIndex])] {
					calls.append((Int32(variant), edgeIndex, callee, seedCount + seeds.count))
					seeds.append(topGraph.seed(of: Int(callee)))
				}
			}
			callsByWorld.append(calls)
		}
		seedCount += seeds.count
		// The graph of the rounds before is dropped before the round, so the columns the round appends to are held once.
		graph = unseeded
		self.rounds = nil
		rounds.add(seeds)
		let graph = rounds.graph
		self.graph = graph
		self.rounds = rounds
		for (index, (world, topGraph)) in added.enumerated() {
			let top = topByWorld[world]
			let isFrontier = isFrontierByWorld[index]
			let frontierCalls = callsByWorld[index].map { FrontierCall(caller: $0.caller, edgeIndex: $0.edgeIndex, frontierVariant: $0.callee, sharedVariant: graph.variants.seedVariants[$0.seed]) }
			let frontiers = Self.frontiers(of: topGraph, isFrontier: isFrontier, in: graph)
			let topDeclarationByTableID = Self.topDeclarationsByTableID(of: topGraph, table: table, top: top)
			worldSlots[world] = World(
				topGraph: topGraph,
				frontiers: frontiers,
				isFrontier: isFrontier,
				frontierCalls: frontierCalls,
				top: top,
				topDeclarationByTableID: topDeclarationByTableID,
				builtWholeReason: Self.reachesVariantsApartOnlyByClass(from: frontierCalls, in: graph) ? .callsSharedDeclarationInOtherClasses : nil,
			)
		}
	}

	/// Each frontier of `topGraph`, a node `isFrontier` marks, with its node in `shared`, in the top graph's node order.
	private static func frontiers(of topGraph: TypeFactsGraph, isFrontier: [Bool], in shared: TypeFactsGraph) -> [(topNode: Int32, sharedNode: Int32)] {
		isFrontier.indices.compactMap { node in
			guard isFrontier[node], let sharedNode = shared.graph.index(of: topGraph.graph.nodes[node]) else { return nil }
			return (Int32(node), Int32(sharedNode))
		}
	}

	/// Whether each node of `topGraph`, the world at `index`'s, is a frontier: where the table does not keep it in the
	/// world's own graph.
	private func isFrontier(ofNodesOf topGraph: TypeFactsGraph, ofWorld index: Int) -> [Bool] {
		topGraph.graph.nodes.map { declaration in table.declarationID(of: declaration).map { !topByWorld[index].contains($0) } ?? false }
	}

	/// `topGraph`, the world at `index`'s, with the parents of its declarations answered across the shared graph
	/// (`MockWorldSharedParents`), which read the shared graph's nodes and edges alone, the same in every round, and the
	/// parents' fold: counted in `GenerationWork.Step.answeringWorldParents`.
	///
	/// Static, and handed only `Sendable` values, so that each world's answer is made on a task of its own (`init(table:)`).
	private static func answeringParents(of topGraph: TypeFactsGraph, top: Set<Int32>, table: MockWorldsTable, shared unseeded: TypeFactsGraph, fold parentsFold: MockWorldsSharedParentsFold) -> TypeFactsGraph {
		let isFrontier = topGraph.graph.nodes.map { declaration in table.declarationID(of: declaration).map { !top.contains($0) } ?? false }
		let frontiers = Self.frontiers(of: topGraph, isFrontier: isFrontier, in: unseeded)
		let topDeclarationByTableID = Self.topDeclarationsByTableID(of: topGraph, table: table, top: top)
		var answered = topGraph
		let worldParents = MockWorldSharedParents(topGraph: topGraph, frontiers: frontiers, isFrontier: isFrontier, top: top, topDeclarationByTableID: topDeclarationByTableID, shared: unseeded, table: table, fold: parentsFold)
		Self.answerParentsAcrossSharedGraph(in: &answered, frontiers: frontiers, isFrontier: isFrontier, parents: worldParents, topDeclarationByTableID: topDeclarationByTableID)
		GenerationWork.record(worldParents.visits, by: .answeringWorldParents)
		return answered
	}

	/// The world at `index` as the readers before the rounds, and the readers of a world no round added, read it: its slot
	/// where a round added it; otherwise its top graph made before the rounds (`makeTopGraphs(ofWorlds:)`), or else stood in
	/// for (`standInTopGraph(ofWorld:)`), with its frontiers' nodes in the build with no seed and its parents answered, no
	/// call into the shared graph and no reason it is built whole, since a world no round adds is one call of its own type's
	/// home and takes no row.
	///
	/// Generation reads it only of a world a reader before the rounds made the top graph of or a round added; only the
	/// oracles and the reports of a test that observes the sharing read a world left out of the rows, and stand in for its
	/// top graph.
	func standInWorld(ofWorld index: Int) -> World {
		if let slot = worldSlots[index] {
			return slot
		}
		let topGraph = topGraphsBeforeRounds[index] ?? standInTopGraph(ofWorld: index)
		let top = topByWorld[index]
		let isFrontier = isFrontier(ofNodesOf: topGraph, ofWorld: index)
		let frontiers = Self.frontiers(of: topGraph, isFrontier: isFrontier, in: unseeded)
		return World(
			topGraph: topGraph,
			frontiers: frontiers,
			isFrontier: isFrontier,
			frontierCalls: [],
			top: top,
			topDeclarationByTableID: Self.topDeclarationsByTableID(of: topGraph, table: table, top: top),
			builtWholeReason: nil,
		)
	}

	/// Hands each world's slot out, or the world a reader before the rounds made the top graph of as `standInWorld(ofWorld:)`
	/// reads it, `nil` for a world with neither, by its index in the table, and keeps no top graph: the mock driver hands
	/// each to its root's lowering (`MockWorldsHandedOut`), which drops it once that root is lowered, so that no top graph is
	/// held while every other root is lowered. Each world is handed out once
	/// (`GenerationWork.Step.handingOutMockWorldTopGraphs`); a reader after it stands in, as for a world no round added.
	mutating func takingWorlds() -> [World?] {
		let taken = worldSlots.indices.map { index in
			worldSlots[index] ?? topGraphsBeforeRounds[index].map { _ in standInWorld(ofWorld: index) }
		}
		GenerationWork.record(taken.count, by: .handingOutMockWorldTopGraphs)
		droppingWorlds()
		return taken
	}

	/// Drops every world this graph holds, its top graph with it, where a copy of this graph handed them out
	/// (`takingWorlds()`): a reader after it stands in, as for a world no round added.
	mutating func droppingWorlds() {
		worldSlots = [World?](repeating: nil, count: worldSlots.count)
		worlds = []
		topGraphsBeforeRounds = [TypeFactsGraph?](repeating: nil, count: topGraphsBeforeRounds.count)
	}

	/// The top graph of the world at `index` where no round added it and no reader made it, made on the asking task and
	/// kept by no one: counted in `GenerationWork.Step.standingInForTests` where a test's oracle or report asks it
	/// (`standsInForTests`), and otherwise in `GenerationWork.Step.standingInForWorldsNotAdded`, which generation counts
	/// only for a root left out of the rows that has no home of its own to call
	/// (`MockWorldsSharing.NamingLater.named(ofRootLeftOutOfRows:root:)`).
	private func standInTopGraph(ofWorld index: Int) -> TypeFactsGraph {
		GenerationWork.record(1, by: Self.standsInForTests ? .standingInForTests : .standingInForWorldsNotAdded)
		return Self.builtTopGraph(ofWorld: index, from: topGraphInputs ?? rebuiltTopGraphInputs())
	}

	/// Why each world, by its index in the table, would be built whole for its calls into the shared graph
	/// (`World.builtWholeReason`), found by seeding every world into a copy of the rounds that is then dropped, outside
	/// counted work: what the oracles of a test that observes the layout or the roots' names compare the candidacy read from
	/// the rows graph with (`MockWorldsCandidacy.fromTopGraph(of:sharedWorld:typesBuiltByShared:)`).
	/// No generation reads it: candidacy asks no world's calls before the loop, whose rounds seed the worlds laid out alone.
	///
	/// Each top graph it stands in for, of a world no round added and no reader made one for, is counted in
	/// `GenerationWork.Step.standingInForTests`, the rest of its work in no step.
	func builtWholeReasonsSeedingEveryWorld() -> [MockWorldSharingReport.BuiltWholeReason?] {
		var scratch = self
		let everyWorld = Array(0..<table.worldCount)
		GenerationWork.record(everyWorld.count { worldSlots[$0] == nil && topGraphsBeforeRounds[$0] == nil }, by: .standingInForTests)
		GenerationWork.$observer.withValueInItsOwnFrame(nil) {
			scratch.addWorldsMade(everyWorld)
		}
		return scratch.worldSlots.map { $0?.builtWholeReason }
	}

	/// Makes the facts joined over every world added (`TypeFactsGraph.SeededRounds.finishingJoinedFacts()`) and, where
	/// every world of the table was added, sets `worlds`: once, after the last round.
	mutating func finishJoinedFacts() {
		guard let rounds else { return }
		graph = rounds.finishingJoinedFacts()
		worlds = worldSlots.contains(where: { $0 == nil }) ? [] : worldSlots.compactMap(\.self)
		// What only a later round would read dies here, and what a top graph is built from with it: no round or reader
		// before the rounds asks for a top graph after the last round, and a stand-in builds it again
		// (`rebuiltTopGraphInputs()`).
		self.rounds = nil
		topGraphInputs = nil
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

	/// The shared declarations a world reaches, each with its parents in the world's order of edges, and each declaration
	/// the world keeps top that a shared one builds, with its parents (`parentsInWalkOrder(topGraph:isFrontier:shared:table:top:)`).
	typealias ParentsInWalkOrder = (shared: [(declaration: Int32, parents: [Parent])], topBeneathShared: [Int32: [Parent]])

	/// The shared declarations the world reaches, in the order the world built whole first reaches them, each with its
	/// parents in the world's order of edges: the world's walk, taking a top declaration's edges from its top graph and a
	/// shared one's from the shared graph, which the world built whole walks alike, since a declaration's edges are its
	/// scope's (`TypeFactsDeclaration.edges`). Beside them, each declaration the world keeps top that a shared one
	/// builds (a child of the root the shared graph builds too), by its position in the shared graph, with its parents in
	/// the world. The walk dies with the call.
	///
	/// A walk of the world's whole reach: generation asks it only where the order of a declaration's parents decides an
	/// answer (`MockWorldSharedParents`), which a shape whose top declaration built in a `@Sendable` function builds a
	/// declaration of several parents reaches; the oracles and the reports read it of every world they compare
	/// (`World.parentsInWalkOrder(in:)`).
	static func parentsInWalkOrder(topGraph: TypeFactsGraph, isFrontier: [Bool], shared: TypeFactsGraph, table: MockWorldsTable, top: Set<Int32>) -> ParentsInWalkOrder {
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
	/// parents the world reaches it through (`MockWorldSharedParents`), asked of each frontier and top declaration of the
	/// world, which reads above a declaration only what the fold does not answer. Once per world, before any record is made
	/// of it; a declaration whose parents are all top keeps the top graph's answers.
	private static func answerParentsAcrossSharedGraph(
		in topGraph: inout TypeFactsGraph,
		frontiers: [(topNode: Int32, sharedNode: Int32)],
		isFrontier: [Bool],
		parents: MockWorldSharedParents,
		topDeclarationByTableID: [Int32: DeclarationID],
	) {
		var parentsByTopNode = [(topNode: Int32, parents: [Parent])]()
		for (topNode, sharedNode) in frontiers {
			let frontierParents = parents.parents(ofShared: sharedNode)
			guard frontierParents.contains(where: \.isShared) else { continue }
			parentsByTopNode.append((topNode, frontierParents))
		}
		for topNode in isFrontier.indices where !isFrontier[topNode] {
			guard let topParents = parents.parents(ofTopDeclaration: Int32(topNode)) else { continue }
			parentsByTopNode.append((Int32(topNode), topParents))
		}
		guard !parentsByTopNode.isEmpty else { return }
		let rootTableID = topDeclarationByTableID.first { $0.value == topGraph.rootDeclaration }?.key
		var answers = [ParentsAcrossSharedGraph?](repeating: nil, count: topGraph.declarationCount)
		for (topNode, nodeParents) in parentsByTopNode {
			answers[Int(topNode)] = ParentsAcrossSharedGraph(
				count: nodeParents.count,
				isBuiltByRootAlone: nodeParents.allSatisfy { $0 == rootTableID.map(Parent.top) },
				isSentToActor: nodeParents.contains(where: parents.isActorBuiltWithInitializer),
			)
		}
		topGraph.parentsAcrossSharedGraph = answers
		// Whether the first parent captures its local reads that parent's own answers, so it is asked once those are set.
		let answeredGraph = topGraph
		for (topNode, nodeParents) in parentsByTopNode {
			answers[Int(topNode)]?.firstParentCapturesOverridesLocal = parents.firstParentCapturesOverridesLocal(ofTopNode: topNode, parents: nodeParents, in: answeredGraph)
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
		/// Each frontier of the top graph, a leaf there, with its node in the shared graph, in the top graph's node order,
		/// which is the order the world's walk first reaches its declarations: every reader of a world's frontiers reads them
		/// here or from `isFrontier`. A frontier's parents are its edges' sources in `topGraph`, and the world's calls through
		/// those edges are `frontierCalls`.
		let frontiers: [(topNode: Int32, sharedNode: Int32)]
		/// Whether each node of `topGraph` is a frontier, by node, computed once with the top graph.
		let isFrontier: [Bool]
		/// The world's calls into the shared graph, in its variants' order, each variant's in edge order.
		let frontierCalls: [FrontierCall]
		/// The declarations the world keeps in its own graph, by the table's IDs.
		let top: Set<Int32>
		/// The declaration of `topGraph` each parent `.top` names, by its table ID.
		let topDeclarationByTableID: [Int32: DeclarationID]
		/// Why the shared graph's facts cannot stand for the world's, so that it is built whole, or `nil` where they can.
		let builtWholeReason: MockWorldSharingReport.BuiltWholeReason?

		/// Each shared declaration the world reaches, by its position in the shared graph, in the order the world first
		/// reaches them, with the parents the world reaches it through, in the world's order of edges, and each declaration
		/// the world keeps top that a shared declaration builds, with its parents: a walk of the world's whole reach, which
		/// only the oracles and the reports make (`parentsInWalkOrder(topGraph:isFrontier:shared:table:top:)`).
		func parentsInWalkOrder(in shared: MockWorldsSharedGraph) -> ParentsInWalkOrder {
			MockWorldsSharedGraph.parentsInWalkOrder(topGraph: topGraph, isFrontier: isFrontier, shared: shared.graph, table: shared.table, top: top)
		}

		/// What the world's parents answer, found as they are asked (`MockWorldSharedParents`), for one maker to keep.
		func sharedParents(in shared: MockWorldsSharedGraph) -> MockWorldSharedParents {
			MockWorldSharedParents(topGraph: topGraph, frontiers: frontiers, isFrontier: isFrontier, top: top, topDeclarationByTableID: topDeclarationByTableID, shared: shared.graph, table: shared.table, fold: shared.parentsFold)
		}
	}

	/// The shared graph: with no seed before the first round, the worlds added so far after each, and with the facts
	/// joined over them once `finishJoinedFacts()` ran.
	private(set) var graph: TypeFactsGraph
	/// Every world of the table, by its index there, once `finishJoinedFacts()` ran after rounds that added every one;
	/// empty before, and empty for good where a world was never added, so no reader indexes a partial set by world. A
	/// caller that adds only some worlds reads `worldSlots`.
	private(set) var worlds = [World]()
	/// Each world's top graph, calls and parents, by its index in the table: `nil` for a world no round added.
	private(set) var worldSlots: [World?]
	/// Each world's top graph a reader before the rounds made (`makeTopGraphs(ofWorlds:)`), its parents answered, by its
	/// index in the table, which a round that adds the world takes into its slot, sharing its storage; `nil` for a world no
	/// one asked for and for a world a round took it from.
	private var topGraphsBeforeRounds: [TypeFactsGraph?]
	/// What each world's top graph is built from (`TopGraphInputs`), held until the last round: `nil` once
	/// `finishJoinedFacts()` ran.
	private var topGraphInputs: TopGraphInputs?
	/// The table the worlds are of.
	let table: MockWorldsTable
	/// Whether the worlds are mock roots', or seams' own roots' (`DependencyTreeGenerator.SeamWorldsGraph`).
	let forMockGeneration: Bool
	/// What each seam world's root is handed (`RootScopeInfo.SeamTree.rootDeclarations`), by world; `nil` for mock worlds.
	let rootDeclarationsByWorld: [[Property]]?
	/// The declarations each world keeps in its own graph, by the table's IDs, in the table's order of worlds.
	private let topByWorld: [Set<Int32>]
	/// The build with no seed, which each round starts from and whose rows the top graphs take.
	private let unseeded: TypeFactsGraph
	private let pinColumns: MockWorldsPinColumns
	/// What the parents of each shared declaration answer in every world (`MockWorldsSharedParentsFold`).
	let parentsFold: MockWorldsSharedParentsFold
	/// The rounds so far, `nil` once the joined facts are made.
	private var rounds: TypeFactsGraph.SeededRounds?
	/// How many seeds the rounds so far added.
	private var seedCount = 0
	/// How many declarations the one pass that computes what a root's tree names read beneath each shared declaration
	/// visited (`TypeFactsGraph.FrontierRows.TreeNames`): one per shared declaration, however many worlds reach it.
	let treeNamesDeclarationVisits: Int
	/// Each shared declaration's own builder function name and declared labels, and its built children, which a root's
	/// tree names read beneath each of its frontiers.
	let treeNameLists: MockWorldsTreeNameLists
	/// How many entries the shared declarations' rows of uncovered dependencies hold together, and how many their rows of
	/// properties bound to `nil` outside every `@Sendable` builder function hold, which a test reads to show how they grow.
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
/// (`MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf:declarationVisits:)`), and held by the shared graph for as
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
}

/// What a root's tree names read of the shared declarations beneath its frontiers (`MockWorldsTreeNameLists`): one walk
/// beneath each frontier over the built edges, by ID alone, each declaration read once per root however many paths or
/// frontiers reach it, and then the names of those it read, each once, sorted. One reader serves every root of a module
/// in turn: each root's reads are stamped apart, so no set is allocated or cleared per root.
///
/// It holds the lists and a stamp per declaration and per name for as long as its caller keeps it: the naming of one
/// module's mock roots.
struct MockWorldsTreeNameListReader {
	init(lists: MockWorldsTreeNameLists, fillTreeNamesByCall: [PublicMockCallKey: MockTreeNamesFromWorld.FillTreeNames] = [:], callParts: MockWorldsCallParts = MockWorldsCallParts()) {
		self.lists = lists
		self.fillTreeNamesByCall = fillTreeNamesByCall
		self.callParts = callParts
		declarationStamps = [Int](repeating: 0, count: lists.ownBuilderFunctionNames.count)
		builderFunctionNameStamps = [Int](repeating: 0, count: lists.names.count)
		declaredNameStamps = [Int](repeating: 0, count: lists.names.count)
	}

	/// What the trees of the fills of each call the module answered once declare, labels and places, by the call's key
	/// (`MockWorldsGraph.fillTreeNamesByCall`): a top graph ends a fill's tree at each frontier, so a root's names
	/// read a call's here rather than walk its fills.
	let fillTreeNamesByCall: [PublicMockCallKey: MockTreeNamesFromWorld.FillTreeNames]
	/// The module's call parts, whose list of the families a shared call fills a root's names hold rather than make
	/// (`MockWorldsCallParts.filledFamilies(ofCallWithRecord:isInsideSendableFunction:)`).
	let callParts: MockWorldsCallParts

	/// How many shared declarations the current root's reads visited: each declaration beneath one of its frontiers, once.
	var sharedDeclarationsVisited: Int {
		declarationsRead.count
	}

	/// Starts the reads of another root.
	mutating func startRoot() {
		stamp += 1
		declarationsRead.removeAll(keepingCapacity: true)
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

	/// The builder function names and the declared labels of every declaration the current root read, each once, sorted.
	mutating func namesRead() -> (builderFunctionNames: [String], namesDeclaredInBuilderFunctions: [String]) {
		var builderFunctionNames = [String]()
		var namesDeclared = [String]()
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
			differences += parentAnswerDifferences(ofWorld: index)
			var isShared = [Bool](repeating: false, count: whole.graph.nodes.count)
			let sharedUnionFacts = graph.unionFacts()
			let wholeUnionFacts = whole.unionFacts()
			for (declaration, _) in world.parentsInWalkOrder(in: self).shared {
				let wholeNode = whole.graph.index(of: graph.graph.nodes[Int(declaration)])
				differences += Self.difference(if: wholeNode == nil, "world \(index): shared d\(declaration) is no declaration of the world built whole")
				guard let node = wholeNode else { continue }
				isShared[node] = true
				let shared = graph.declarationFacts(of: Int(declaration), unionFacts: sharedUnionFacts)
				let built = whole.declarationFacts(of: node, unionFacts: wholeUnionFacts)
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
	/// Where what the world's parents answer, as generation finds them (the fold's constants, `MockWorldSharedParents`, and
	/// the top graph's `parentsAcrossSharedGraph`), differs from what the world's walk of its whole reach answers, the
	/// walk the answers stood on before the fold (`parentsInWalkOrder(topGraph:isFrontier:shared:table:top:)`): for each
	/// shared declaration the world reaches, whether it has exactly one parent, is sent to an actor, and its first parent
	/// captures its local; for each declaration of the top graph, its answers across the shared graph. Dropping a condition
	/// of a constant of the fold (`MockWorldsSharedParentsFold`) makes
	/// `generate_answersParentsAsTheWalkDoes_whenLaterWorldEntersSharedDeclarationAtFrontier` fail here.
	private func parentAnswerDifferences(ofWorld index: Int) -> [String] {
		let world = worlds[index]
		let walk = world.parentsInWalkOrder(in: self)
		let answers = parentAnswers(ofWorld: index, declarations: Self.askedDeclarations(of: walk))
		var differences = [String]()
		let rootTableID = world.topDeclarationByTableID.first { $0.value == world.topGraph.rootDeclaration }?.key
		func capturesLocal(_ parent: Parent?, excludingRoot: Bool) -> Bool {
			guard case let .top(tableID) = parent, let declaration = world.topDeclarationByTableID[tableID], !excludingRoot || declaration != world.topGraph.rootDeclaration else { return false }
			return NodeRecords.isBuiltInSendableFunction(declaration, in: world.topGraph) && NodeRecords.capturesOverridesLocal(declaration, in: world.topGraph)
		}
		let parentsAnswers = world.sharedParents(in: self)
		var walked = [String]()
		// A row asks of a shared declaration the world keeps top, beneath a shared one it reaches, as of any shared one, and
		// reads no parent of it, as the walk's shared declarations list none for it (`MockWorldSharedParents.parents(ofShared:)`):
		// so no constant of the fold may answer it otherwise.
		for declaration in Self.askedDeclarations(of: walk) {
			let parents = walk.shared.first { $0.declaration == declaration }?.parents ?? []
			walked.append("d\(declaration) one \(parents.count == 1) actor \(parents.contains(where: parentsAnswers.isActorBuiltWithInitializer)) first \(capturesLocal(parents.first, excludingRoot: false))")
		}
		var topParents = [(topNode: Int, parents: [Parent])]()
		for (sharedNode, parents) in walk.shared where parents.contains(where: \.isShared) {
			if let topNode = world.frontiers.first(where: { $0.sharedNode == sharedNode })?.topNode {
				topParents.append((Int(topNode), parents))
			}
		}
		for (sharedNode, parents) in walk.topBeneathShared {
			if let topNode = world.topGraph.graph.index(of: graph.graph.nodes[Int(sharedNode)]) {
				topParents.append((topNode, parents))
			}
		}
		for (topNode, parents) in topParents.sorted(by: { $0.topNode < $1.topNode }) {
			walked.append("top \(topNode) count \(parents.count) root alone \(parents.allSatisfy { $0 == rootTableID.map(Parent.top) }) actor \(parents.contains(where: parentsAnswers.isActorBuiltWithInitializer)) first \(capturesLocal(parents.first, excludingRoot: true))")
		}
		differences += Self.difference(if: answers != walked, "world \(index): parents answer \(answers) ≠ the world’s walk \(walked)")
		return differences
	}

	/// The shared declarations a row can ask of the world whose walk is `walk`: those it reaches, in walk order, then those
	/// it keeps top beneath a shared one it reaches, in node order.
	private static func askedDeclarations(of walk: ParentsInWalkOrder) -> [Int32] {
		walk.shared.map(\.declaration) + walk.topBeneathShared.keys.sorted()
	}

	/// What generation answers of the world's parents, as `parentAnswerDifferences(ofWorld:)` and the rounds' oracle
	/// compare them: of each of `declarations`, shared declarations the world reaches, and of each declaration of its top
	/// graph that the world reaches through a shared parent too.
	private func parentAnswers(ofWorld index: Int, declarations: [Int32]) -> [String] {
		let world = worlds[index]
		let parents = world.sharedParents(in: self)
		// A constant of the fold answers where it holds, as the rows ask it (`MockWorldParents.fold`), so a
		// constant that does not hold in some world differs from that world's walk.
		var answers = declarations.map { declaration in
			let one = parentsFold.constantHasExactlyOneParent(of: declaration) ?? parents.hasExactlyOneParent(ofShared: declaration)
			let actor = parentsFold.constantIsSentToActor(of: declaration) ?? parents.isSentToActor(ofShared: declaration)
			let first = parentsFold.constantFirstParentCapturesOverridesLocal(of: declaration) ?? parents.firstParentCapturesOverridesLocal(ofShared: declaration, in: world.topGraph)
			return "d\(declaration) one \(one) actor \(actor) first \(first)"
		}
		for (topNode, across) in world.topGraph.parentsAcrossSharedGraph.enumerated() {
			guard let across else { continue }
			answers.append("top \(topNode) count \(across.count) root alone \(across.isBuiltByRootAlone) actor \(across.isSentToActor) first \(across.firstParentCapturesOverridesLocal)")
		}
		return answers
	}

	/// Where what each world's parents answer differs between this graph, of one round, and `rounds`, whose worlds were
	/// added in rounds of their own, in any order: the fold of the parents is made over every world before any round
	/// (`MockWorldsSharedParentsFold`), so no order of rounds changes an answer. Each world's shared declarations are those
	/// its walk reaches in this graph, which numbers its declarations as `rounds` does, since both are built from one table.
	func parentDifferences(fromWorldsAddedInRounds rounds: MockWorldsSharedGraph) -> [String] {
		var differences = [String]()
		for index in worlds.indices where index < rounds.worlds.count {
			let declarations = Self.askedDeclarations(of: worlds[index].parentsInWalkOrder(in: self))
			let answers = parentAnswers(ofWorld: index, declarations: declarations)
			let roundsAnswers = rounds.parentAnswers(ofWorld: index, declarations: declarations)
			differences += Self.difference(if: answers != roundsAnswers, "rounds: world \(index) parents answer \(roundsAnswers) ≠ one round’s \(answers)")
		}
		return differences
	}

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

	/// The parameters `variant`'s function takes, as text, in their order (`TypeFactsWorld.parameters(of:arrivals:in:)`):
	/// none in a world that holds no cycle.
	func parameterFacts(of variant: Int) -> String {
		"\((cycleFacts.map { parameters(of: VariantID(variant), arrivals: TypeFactsReadArrivals(world: self), in: $0) } ?? []).map { "\($0.property.asSource)\($0.readsInstanceOfWrapper ? " instance" : "")" })"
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
	func declarationFacts(of node: Int, unionFacts: UnionFacts) -> String {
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
		parts.append("reads [\(reads.columns(inRow: node).map { readTable[Int($0)].description(labels: labelTexts) }.sorted().joined(separator: ", "))]")
		parts.append("received \(spelled(receives.received, property)) required \(spelled(receives.required, property))")
		parts.append("unwrapped \(spelled(receives.onlyIfAvailableUnwrapped, property)) through aliases \(spelled(receives.requiredAliasFulfilling, property))")
		parts.append("types \(spelled(unionFacts.typesBeneath) { typeTable[Int($0)].asSource }) escaping \(spelled(unionFacts.typesDeclaredEscaping) { typeTable[Int($0)].asSource })")
		parts.append("parameters \((cycleFacts.map { parameterOrder(of: DeclarationID(node), in: $0) } ?? []).map { labelTexts[Int($0)] })")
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

extension MockWorldsSharedGraph {
	/// Every way this shared graph, its worlds added in one round, differs from `rounds`, the same table's worlds added
	/// over several rounds, both with their joined facts made: the rounds' oracle. Each round adds variants after the
	/// rounds before, so the two number their variants apart; they are paired by the seed each call into the shared graph
	/// is, which both add in the table's order of worlds, and then callee by callee, as `differences(fromWorldsBuiltWhole:)`
	/// pairs a world's variants. A pair differs where its declaration, family, keys, calls, outcomes or parameters differ,
	/// or a joined fact: whether it is called once, its `@Sendable` mark, or the variants its twin group holds. Each world's
	/// calls and whether it is built whole are compared too.
	func differences(fromWorldsAddedInRounds rounds: MockWorldsSharedGraph) -> [String] {
		var differences = [String]()
		let one = graph.variants
		let other = rounds.graph.variants
		differences += Self.difference(if: one.count != other.count, "rounds: \(other.count) variants ≠ one round’s \(one.count)")
		differences += Self.difference(if: one.seedVariants.count != other.seedVariants.count, "rounds: \(other.seedVariants.count) seeds ≠ one round’s \(one.seedVariants.count)")
		var roundsByOne = [Int32](repeating: -1, count: one.count)
		var oneByRounds = [Int32](repeating: -1, count: other.count)
		var pending = Array(zip(one.seedVariants, other.seedVariants))
		while let pair = pending.popLast() {
			let (variant, roundsVariant) = pair
			let isPaired = roundsByOne[Int(variant)] >= 0 || oneByRounds[Int(roundsVariant)] >= 0
			differences += Self.difference(if: isPaired && (roundsByOne[Int(variant)] != roundsVariant || oneByRounds[Int(roundsVariant)] != variant), "rounds: v\(roundsVariant) and one round’s v\(variant) pair apart")
			guard !isPaired else { continue }
			roundsByOne[Int(variant)] = roundsVariant
			oneByRounds[Int(roundsVariant)] = variant
			let facts = Self.roundFacts(of: Int(variant), in: graph)
			let roundsFacts = Self.roundFacts(of: Int(roundsVariant), in: rounds.graph)
			differences += Self.difference(if: facts != roundsFacts, "rounds: v\(roundsVariant) \(roundsFacts) ≠ one round’s v\(variant) \(facts)")
			let callees = one.callees(of: Int(variant))
			let roundsCallees = other.callees(of: Int(roundsVariant))
			differences += Self.difference(if: callees.count != roundsCallees.count, "rounds: v\(roundsVariant) makes \(roundsCallees.count) calls ≠ one round’s v\(variant) \(callees.count)")
			pending.append(contentsOf: zip(callees, roundsCallees))
		}
		for variant in roundsByOne.indices where roundsByOne[variant] < 0 {
			differences.append("rounds: one round’s v\(variant) has no variant of the rounds")
		}
		// The twin groups, each by its variants in one round's numbering.
		let groups = Set(graph.oneFunctionGroups.map { $0.sorted() })
		let roundsGroups = Set(rounds.graph.oneFunctionGroups.map { group in group.map { Int(oneByRounds[$0]) }.sorted() })
		differences += Self.difference(if: groups != roundsGroups, "rounds: twin groups \(roundsGroups.sorted { $0.lexicographicallyPrecedes($1) }) ≠ one round’s \(groups.sorted { $0.lexicographicallyPrecedes($1) })")
		for (index, (world, roundsWorld)) in zip(worlds, rounds.worlds).enumerated() {
			let calls = world.frontierCalls.map { "\($0.caller) \($0.edgeIndex) \($0.frontierVariant) v\($0.sharedVariant)" }
			let roundsCalls = roundsWorld.frontierCalls.map { "\($0.caller) \($0.edgeIndex) \($0.frontierVariant) v\(oneByRounds[Int($0.sharedVariant)])" }
			differences += Self.difference(if: calls != roundsCalls, "rounds: world \(index) calls \(roundsCalls) ≠ one round’s \(calls)")
			differences += Self.difference(if: world.builtWholeReason != roundsWorld.builtWholeReason, "rounds: world \(index) built whole \(String(describing: roundsWorld.builtWholeReason)) ≠ one round’s \(String(describing: world.builtWholeReason))")
		}
		differences += Self.difference(if: worlds.count != rounds.worlds.count, "rounds: \(rounds.worlds.count) worlds ≠ one round’s \(worlds.count)")
		return differences
	}

	/// What the rounds' oracle compares of one variant, by value: its declaration, its facts, which hold its family, keys,
	/// `@Sendable` mark and calls' sources (`variantFacts(of:)`), its outcomes and parameters, and whether it is called once.
	private static func roundFacts(of variant: Int, in graph: TypeFactsGraph) -> String {
		"d\(graph.variants.node(of: variant)) \(graph.variantFacts(of: variant)); outcomes \(graph.outcomeCells(of: variant)); parameters \(graph.parameterFacts(of: variant)); once \(graph.variants.isCalledOnce[variant])"
	}

	/// The shared graph of every world of `table`, each added in a round of its own, in the table's order, or in its
	/// reverse where `isReversed`: what the rounds' oracle compares with the graph of one round.
	init(addingOneWorldPerRoundOf table: MockWorldsTable, isReversed: Bool = false, recordFacts: inout TypeFactsRecordFacts.ByRecord) async {
		await self.init(table: table, recordFacts: &recordFacts)
		for world in 0..<table.worldCount {
			await addWorlds([isReversed ? table.worldCount - 1 - world : world])
		}
		finishJoinedFacts()
	}
}
