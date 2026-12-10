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

/// The module's type facts: one set per module, keyed by each root's `ScopeRecord`. The driver builds every world the
/// run reads, in its serial phase, through a `Builder`, and freezes the set (`Builder.frozen()`) before any step after
/// the trees starts; the set then takes no more worlds, so no later step decides what is built. The worlds of
/// mock roots are built only where the module has a mock root, so a module with none pays nothing for them.
///
/// The rooted initializers of `TypeFactsGraph` (`init(root:…)`, `init(roots:…)`, `init(walk:…)`, `init(topOf:…)`) are
/// called only from this file: `SourceRuleTests`' `typeFactsRootedInitializer` fails on a call anywhere else, but in the
/// files it lists as pending, each with the lane that moves it onto the set.
///
/// Today each root's view holds the world its root reaches, built once however many readers ask for it, and what each
/// record gives a world's facts (`TypeFactsRecordFacts`) is made once for the module, however many worlds reach the
/// record. Each world still numbers its facts with IDs of its own (`TypeFactsWorldIDs`); module-wide dense IDs per
/// `ScopeRecord`, which every view reads with no translation, and the rows of the declarations several roots reach,
/// shared, come behind this API in later steps, which change no reader.
///
/// What it holds, and for how long: while the driver builds the trees, the builder holds each world a step after its own
/// reads (`Builder.build(rootedAt:forMockGeneration:walk:holds:)`), and no world whose root's scope the run drops
/// (`DependencyTreeGenerator.RootScopeInfo.kept(_:)`). No step after the trees reads a world, so the freeze drops every
/// world the builder holds, and the frozen set holds only the module's IDs. An actor, so that the tasks that plan the
/// roots' code can share it with no lock.
actor TypeFactsModuleSet {
	/// What the set holds of one root in one mode.
	struct View: Sendable {
		/// The world the root builds: every declaration it reaches, and their facts.
		let world: TypeFactsGraph
		/// The module ID of each value and declaration the world gives an ID of its own (`TypeFactsModuleIDs`).
		let moduleIDs: TypeFactsWorldModuleIDs
	}

	/// The module's IDs, which mean one value in every world of the set.
	let moduleIDs: TypeFactsModuleIDs

	/// A root in a mode, by its record's identity, which the entry keeps alive so that no other record takes its address
	/// while the set holds it. The identity orders nothing and reaches no output.
	fileprivate struct Key: Hashable, Sendable {
		init(scope: ConstructionScope, forMockGeneration: Bool) {
			record = ObjectIdentifier(scope.identity)
			self.forMockGeneration = forMockGeneration
		}

		let record: ObjectIdentifier
		let forMockGeneration: Bool
	}

	fileprivate struct Entry: Sendable {
		/// Held so that the key's identity stays the record's.
		let record: ScopeRecord
		let view: View
	}

	private init(moduleIDs: TypeFactsModuleIDs) {
		self.moduleIDs = moduleIDs
	}

	/// The driver's builder of the set, used only in its serial phase.
	struct Builder {
		/// The view of the world `scope` roots, built now. No root's world is built here twice: the step that makes a
		/// root's records builds it and hands it to the root's later steps (`DependencyTreeGenerator.nodeRecordsLayout`), and
		/// the tier omission check, which builds one too, runs only in a module with seams, whose roots the seam driver
		/// builds outside the builder. `walk`, the walk of the world's declarations a step made to decide whether
		/// to build it, is handed to the world rather than walked again. The builder holds a world it builds only where
		/// `holds`, so that a world no later step reads dies with the step that built it.
		@discardableResult
		mutating func build(rootedAt scope: ConstructionScope, forMockGeneration: Bool, walk: TypeFactsWalk? = nil, holds: Bool = true) -> View {
			let world = TypeFactsGraph(
				walk: walk ?? TypeFactsWalk(root: scope),
				forMockGeneration: forMockGeneration,
				mockRootNames: MockRootNames(),
				seeds: nil,
				recordFacts: &recordFacts,
			)
			let view = View(world: world, moduleIDs: moduleIDs.moduleIDs(of: world))
			TypeFactsModuleReadsObservation.worldReadsObserver?(world.worldReadsElementCount)
			// The clean declarations' rows, by the module's IDs, which the module holds once (`TypeFactsModuleReads`).
			let held = recordFacts.tables.columns[forMockGeneration ? 1 : 0].reads.elementCount
			recordFacts.tables.columns[forMockGeneration ? 1 : 0].reads.take(rowsOf: world)
			GenerationWork.record(recordFacts.tables.columns[forMockGeneration ? 1 : 0].reads.elementCount - held, by: .holdingModuleReadColumns)
			// Each declaration's declared edges, which the module holds once (`TypeFactsModuleGraph`).
			let heldEdges = recordFacts.tables.columns[forMockGeneration ? 1 : 0].graph.elementCount
			recordFacts.tables.columns[forMockGeneration ? 1 : 0].graph.take(edgesOf: world, moduleIDs: view.moduleIDs)
			GenerationWork.record(recordFacts.tables.columns[forMockGeneration ? 1 : 0].graph.elementCount - heldEdges, by: .holdingModuleGraphColumns)
			if let observer = TypeFactsModuleIDsObservation.observer {
				observer(TypeFactsModuleIDsObservation(world: world, moduleIDs: view.moduleIDs))
			}
			if holds {
				viewsByRoot[Key(scope: scope, forMockGeneration: forMockGeneration)] = Entry(record: scope.identity, view: view)
				TypeFactsModuleSetObservation.heldWorldsObserver?(viewsByRoot.count)
			}
			return view
		}

		/// The set, which takes no more worlds and holds only those a reader is counted for.
		func frozen() -> TypeFactsModuleSet {
			if !viewsByRoot.isEmpty {
				TypeFactsModuleSetObservation.heldWorldsObserver?(0)
			}
			return TypeFactsModuleSet(moduleIDs: moduleIDs.frozen())
		}

		private var viewsByRoot = [Key: Entry]()
		/// The module IDs of every world built here, given as each is built.
		private var moduleIDs = TypeFactsModuleIDs.Builder()
		/// What each record gives the facts of every world built here, made once per record for the module, with the
		/// tables and the module's columns of those worlds (`TypeFactsModuleTables`).
		private var recordFacts = TypeFactsRecordFacts.ByRecord()
	}
}

/// What a test observes of the worlds the module's type facts hold (`TypeFactsModuleSet`).
public enum TypeFactsModuleSetObservation {
	/// Called with the number of worlds the set, or its builder, holds each time that number changes: as the builder
	/// holds one more, and as the freeze drops them. Set by
	/// the tests, never by the tool.
	@TaskLocal public static var heldWorldsObserver: TaskLocalFunction<@Sendable (Int) -> Void>?
}

extension TypeFactsModuleSet {
	/// The shared graph over the seams' own-root worlds of `table`, which the seam driver lays out after every component
	/// settles (`DependencyTreeGenerator.SeamWorldsGraph`): one graph for the module, whatever number of seams read it,
	/// with each world's root bindings `rootDeclarationsByWorld`, in the table's order. It holds what its worlds share
	/// until the driver drops it with their layouts.
	static func seamOwnRootWorldsSharedGraph(of table: MockWorldsTable, rootDeclarationsByWorld: [[Property]], recordFacts: inout TypeFactsRecordFacts.ByRecord) async -> MockWorldsSharedGraph {
		await MockWorldsSharedGraph(everyWorldOf: table, forMockGeneration: false, rootDeclarationsByWorld: rootDeclarationsByWorld, recordFacts: &recordFacts)
	}
}
