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

/// The module's type facts: one set per module, keyed by each root's `ScopeRecord`, read through a view of one root
/// (`facts(of:forMockGeneration:)`). The driver builds every world the run reads, in its serial phase, through a
/// `Builder`, and freezes the set (`Builder.frozen()`) before any task of the parallel phase starts; the set is then
/// `Sendable` and takes no more worlds, so nothing is built on a reader's first ask and no reader decides what is built.
/// The worlds of mock roots are built only where the module has a mock root, so a module with none pays nothing for
/// them.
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
/// It holds each world it was built to keep, and the record of each root, for as long as its owner keeps it: the
/// production set lives as long as the module's dependency trees (`DependencyTreeGenerator.DependencyTrees`). A world only
/// the step that builds it reads is not kept (`Builder.build(rootedAt:forMockGeneration:walk:keeps:)`).
struct TypeFactsModuleSet: Sendable {
	/// What the set holds of one root in one mode.
	struct View: Sendable {
		/// The world the root builds: every declaration it reaches, and their facts.
		let world: TypeFactsGraph
		/// The module ID of each value and declaration the world gives an ID of its own (`TypeFactsModuleIDs`).
		let moduleIDs: TypeFactsWorldModuleIDs
		/// The module's columns of the world's mode, which every world of the mode reads (`TypeFactsFrozenModuleColumns`):
		/// `nil` until the set freezes.
		var columns: TypeFactsFrozenModuleColumns?
	}

	/// The module's IDs, which mean one value in every world of the set.
	let moduleIDs: TypeFactsModuleIDs

	/// The facts of the world `scope` roots, as a mock root's where `forMockGeneration` holds, or `nil` where the driver
	/// built no such world. Reads only: the set is frozen.
	func facts(of scope: ConstructionScope, forMockGeneration: Bool) -> View? {
		viewsByRoot[Key(scope: scope, forMockGeneration: forMockGeneration)]?.view
	}

	/// A root in a mode, by its record's identity, which the entry keeps alive so that no other record takes its address
	/// while the set lives. The identity orders nothing and reaches no output.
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

	fileprivate let viewsByRoot: [Key: Entry]

	fileprivate init(viewsByRoot: [Key: Entry], moduleIDs: TypeFactsModuleIDs) {
		self.viewsByRoot = viewsByRoot
		self.moduleIDs = moduleIDs
	}

	/// The driver's builder of the set, used only in its serial phase.
	struct Builder {
		init(internerSpace: ConstructionInternerSpace) {
			moduleIDs = TypeFactsModuleIDs.Builder(internerSpace: internerSpace)
		}

		/// The view of the world `scope` roots, built now unless the builder holds it already: a root several of the
		/// driver's steps read is built once. `walk`, the walk of the world's declarations a step made to decide whether
		/// to build it, is handed to the world rather than walked again. The set keeps the world only where `keeps` holds:
		/// a world no step after the caller's reads is released with the caller's view, as each root finishes, so a module
		/// of many roots never holds every finished root's world at once.
		@discardableResult
		mutating func build(rootedAt scope: ConstructionScope, forMockGeneration: Bool, walk: TypeFactsWalk? = nil, keeps: Bool = true) -> View {
			let key = Key(scope: scope, forMockGeneration: forMockGeneration)
			if let entry = viewsByRoot[key] {
				return entry.view
			}
			let world = TypeFactsGraph(
				walk: walk ?? TypeFactsWalk(root: scope),
				forMockGeneration: forMockGeneration,
				mockRootNames: MockRootNames(),
				seeds: nil,
				recordFacts: &recordFacts,
			)
			let view = View(world: world, moduleIDs: moduleIDs.moduleIDs(of: world))
			// The clean declarations' rows, by the module's IDs, which the module holds once (`TypeFactsModuleReads`).
			let held = moduleColumns[forMockGeneration ? 1 : 0].reads.elementCount
			moduleColumns[forMockGeneration ? 1 : 0].reads.take(rowsOf: world, moduleIDs: view.moduleIDs)
			GenerationWork.record(moduleColumns[forMockGeneration ? 1 : 0].reads.elementCount - held, by: .holdingModuleReadColumns)
			// Each declaration's declared edges, which the module holds once (`TypeFactsModuleGraph`).
			let heldEdges = moduleColumns[forMockGeneration ? 1 : 0].graph.elementCount
			moduleColumns[forMockGeneration ? 1 : 0].graph.take(edgesOf: world, moduleIDs: view.moduleIDs)
			GenerationWork.record(moduleColumns[forMockGeneration ? 1 : 0].graph.elementCount - heldEdges, by: .holdingModuleGraphColumns)
			if let observer = TypeFactsModuleIDsObservation.observer {
				observer(TypeFactsModuleIDsObservation(world: world, moduleIDs: view.moduleIDs))
			}
			if keeps {
				viewsByRoot[key] = Entry(record: scope.identity, view: view)
			}
			return view
		}

		/// The set, which takes no more worlds.
		func frozen() -> TypeFactsModuleSet {
			NodeRecordsObservation.heldWorldsObserver?(viewsByRoot.count)
			// Each world of the set reads the module's columns of its mode from here on, through one reference.
			let frozenColumns = moduleColumns.map(TypeFactsFrozenModuleColumns.init)
			return TypeFactsModuleSet(
				viewsByRoot: viewsByRoot.mapValues { entry in
					let columns = frozenColumns[entry.view.world.forMockGeneration ? 1 : 0]
					return Entry(record: entry.record, view: View(world: entry.view.world.attaching(columns), moduleIDs: entry.view.moduleIDs, columns: columns))
				},
				moduleIDs: moduleIDs.frozen(),
			)
		}

		private var viewsByRoot = [Key: Entry]()
		/// The module IDs of every world built here, given as each is built.
		private var moduleIDs: TypeFactsModuleIDs.Builder
		/// The module's columns of the worlds built here, production's and then mocks' (`TypeFactsModuleColumns`): a world is
		/// only ever in one mode.
		private var moduleColumns = [TypeFactsModuleColumns(), TypeFactsModuleColumns()]
		/// What each record gives the facts of every world built here, made once per record for the module.
		private var recordFacts = TypeFactsRecordFacts.ByRecord()
	}
}
