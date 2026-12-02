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
/// (`facts(of:forMockGeneration:readBy:)`). The driver builds every world the run reads, in its serial phase, through a
/// `Builder`, and freezes the set (`Builder.frozen()`) before any step that reads it after the trees starts; the set then
/// takes no more worlds, so nothing is built on a reader's first ask and no reader decides what is built. The worlds of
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
/// reads (`Builder.build(rootedAt:forMockGeneration:walk:holds:)`, `read(rootedAt:forMockGeneration:by:)`), and no world
/// whose root's scope the run drops (`DependencyTreeGenerator.RootScopeInfo.kept(_:)`), which no later step can look
/// up. At the freeze each world is counted the readers the run will make of it after the trees (`Reader`), a world
/// none reads is dropped, and the set gives each world up at its last reader's read, which then holds it alone until
/// it returns: a root's world lives until its own code is planned, not until every root's is. An actor, so that the
/// tasks that plan the roots' code take their worlds from it with no lock.
actor TypeFactsModuleSet {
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

	/// A step after the trees that reads a root's world, each counted once per root when the set freezes.
	enum Reader: Hashable, Sendable {
		/// The fill findings a test compares (`DependencyTreeGenerator.validateBeforeGeneratingCode(of:typeFacts:)`).
		case fillFindings
		/// The report of what node records refuse of a seam world's root
		/// (`DependencyTreeGenerator.nodeRecordRefusal(ofSeamWorldRoot:typeFacts:declaredTypeNames:)`).
		case refusalReport
		/// The plan of the root's code (`DependencyTreeGenerator.plannedRootCode(of:typeFacts:declaredTypeNames:)`).
		case plannedCode
	}

	/// The facts of the world `scope` roots, as a mock root's where `forMockGeneration` holds, read by `reader`, or `nil`
	/// where the set holds no such world: the driver built none, or every reader counted for it has read it. The set
	/// gives the world up once each reader counted for it has read it, so `reader` reads it at most once.
	func facts(of scope: ConstructionScope, forMockGeneration: Bool, readBy reader: Reader) -> View? {
		let key = Key(scope: scope, forMockGeneration: forMockGeneration)
		guard var entry = viewsByRoot[key] else { return nil }
		entry.readers.remove(reader)
		if entry.readers.isEmpty {
			viewsByRoot[key] = nil
			TypeFactsModuleSetObservation.heldWorldsObserver?(viewsByRoot.count)
		} else {
			viewsByRoot[key] = entry
		}
		return entry.view
	}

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
		/// The readers counted for the world that have not read it yet.
		var readers: Set<Reader>
	}

	private init(viewsByRoot: [Key: Entry], moduleIDs: TypeFactsModuleIDs) {
		self.viewsByRoot = viewsByRoot
		self.moduleIDs = moduleIDs
	}

	private var viewsByRoot: [Key: Entry]

	/// The driver's builder of the set, used only in its serial phase.
	struct Builder {
		init(internerSpace: ConstructionInternerSpace) {
			moduleIDs = TypeFactsModuleIDs.Builder(internerSpace: internerSpace)
		}

		/// The view of the world `scope` roots, built now unless the builder holds it already: a root several of the
		/// driver's steps read is built once. `walk`, the walk of the world's declarations a step made to decide whether
		/// to build it, is handed to the world rather than walked again. The builder holds a world it builds only where
		/// `holds`, so that a world no later step reads dies with the step that built it.
		@discardableResult
		mutating func build(rootedAt scope: ConstructionScope, forMockGeneration: Bool, walk: TypeFactsWalk? = nil, holds: Bool = true) -> View {
			let key = Key(scope: scope, forMockGeneration: forMockGeneration)
			if let entry = viewsByRoot[key] {
				return entry.view
			}
			let walk = walk ?? TypeFactsWalk(root: scope)
			// The declarations this build gives their module IDs are those from here on.
			let firstNewDeclaration = moduleIDs.declarationCount
			let world = TypeFactsGraph(
				walk: walk,
				forMockGeneration: forMockGeneration,
				mockRootNames: MockRootNames(),
				seeds: nil,
				recordFacts: &recordFacts,
			)
			var view = View(world: world, moduleIDs: moduleIDs.moduleIDs(of: world))
			// The clean declarations' rows, by the module's IDs, which the module holds once (`TypeFactsModuleReads`).
			let held = recordFacts.tables.columns[forMockGeneration ? 1 : 0].reads.elementCount
			recordFacts.tables.columns[forMockGeneration ? 1 : 0].reads.take(rowsOf: world, moduleIDs: view.moduleIDs)
			GenerationWork.record(recordFacts.tables.columns[forMockGeneration ? 1 : 0].reads.elementCount - held, by: .holdingModuleReadColumns)
			// Each declaration's declared edges, which the module holds once (`TypeFactsModuleGraph`).
			let heldEdges = recordFacts.tables.columns[forMockGeneration ? 1 : 0].graph.elementCount
			recordFacts.tables.columns[forMockGeneration ? 1 : 0].graph.take(edgesOf: world, moduleIDs: view.moduleIDs)
			GenerationWork.record(recordFacts.tables.columns[forMockGeneration ? 1 : 0].graph.elementCount - heldEdges, by: .holdingModuleGraphColumns)
			// The bindings of the clean declarations this build gives their IDs, which the module builds once
			// (`TypeFactsModuleBindings`), from tables taken out of the store while it reads the store's record facts.
			var tables = recordFacts.tables
			recordFacts.tables = TypeFactsModuleTables()
			var bindings = tables.columns[forMockGeneration ? 1 : 0].bindings
			tables.columns[forMockGeneration ? 1 : 0].bindings = TypeFactsModuleBindings()
			let heldBindings = bindings.elementCount
			bindings.take(rowsOf: world, walk: walk, worldModuleIDs: view.moduleIDs, firstNewDeclaration: firstNewDeclaration, moduleIDs: &moduleIDs, tables: &tables, recordFacts: &recordFacts)
			GenerationWork.record(bindings.elementCount - heldBindings, by: .holdingModuleBindingColumns)
			// The world reads the rows of its clean declarations from the module's column from here on, holding none of its
			// own: what it stops holding is what the module holds once.
			let servedWorld = world.servingBindings(from: bindings, moduleIDs: view.moduleIDs)
			let heldByWorld = servedWorld.bindingElementCount - world.bindingElementCount
			GenerationWork.record(heldByWorld, by: .holdingWorldBindings)
			GenerationWork.record(heldByWorld, by: .holdingWorldFacts)
			GenerationWork.record(servedWorld.bindingIDMapElementCount, by: .holdingWorldIDsOfModuleIDs)
			GenerationWork.record(servedWorld.cleanOwnBindingRowCount, by: .holdingOwnRowsOfCleanDeclarations)
			if let observer = TypeFactsServedBindingsObservation.observer {
				observer(TypeFactsServedBindingsObservation(world: world.description(ofNode: 0), served: servedWorld.bindingRowsDescription, own: world.bindingRowsDescription))
			}
			view = View(world: servedWorld, moduleIDs: view.moduleIDs)
			tables.columns[forMockGeneration ? 1 : 0].bindings = bindings
			recordFacts.tables = tables
			if let observer = TypeFactsModuleIDsObservation.observer {
				observer(TypeFactsModuleIDsObservation(world: world, moduleIDs: view.moduleIDs))
			}
			if holds {
				viewsByRoot[key] = Entry(record: scope.identity, view: view, readers: [])
				TypeFactsModuleSetObservation.heldWorldsObserver?(viewsByRoot.count)
			}
			return view
		}

		/// Counts `reader` among the readers of the world `scope` roots after the set freezes, building and holding it
		/// unless the builder holds it already.
		mutating func read(rootedAt scope: ConstructionScope, forMockGeneration: Bool, by reader: Reader) {
			build(rootedAt: scope, forMockGeneration: forMockGeneration)
			viewsByRoot[Key(scope: scope, forMockGeneration: forMockGeneration)]?.readers.insert(reader)
		}

		/// Counts `reader` among the readers of the world `scope` roots after the set freezes where the builder holds that
		/// world, and builds none: a reader that reads a world only where a step before it built one.
		mutating func readIfHeld(rootedAt scope: ConstructionScope, forMockGeneration: Bool, by reader: Reader) {
			viewsByRoot[Key(scope: scope, forMockGeneration: forMockGeneration)]?.readers.insert(reader)
		}

		/// The set, which takes no more worlds and holds only those a reader is counted for.
		func frozen() -> TypeFactsModuleSet {
			let read = viewsByRoot.filter { !$0.value.readers.isEmpty }
			if read.count != viewsByRoot.count {
				TypeFactsModuleSetObservation.heldWorldsObserver?(read.count)
			}
			// Each world of the set reads the module's columns of its mode from here on, through one reference.
			let frozenColumns = recordFacts.tables.columns.map(TypeFactsFrozenModuleColumns.init)
			return TypeFactsModuleSet(
				viewsByRoot: read.mapValues { entry in
					let columns = frozenColumns[entry.view.world.forMockGeneration ? 1 : 0]
					return Entry(record: entry.record, view: View(world: entry.view.world.attaching(columns), moduleIDs: entry.view.moduleIDs, columns: columns), readers: entry.readers)
				},
				moduleIDs: moduleIDs.frozen(),
			)
		}

		private var viewsByRoot = [Key: Entry]()
		/// The module IDs of every world built here, given as each is built.
		private var moduleIDs: TypeFactsModuleIDs.Builder
		/// What each record gives the facts of every world built here, made once per record for the module, with the
		/// tables and the module's columns of those worlds (`TypeFactsModuleTables`).
		private var recordFacts = TypeFactsRecordFacts.ByRecord()
	}
}

/// What a test observes of the worlds the module's type facts hold (`TypeFactsModuleSet`).
public enum TypeFactsModuleSetObservation {
	/// Called with the number of worlds the set, or its builder, holds each time that number changes: as the builder
	/// holds one more, as the freeze drops those no reader is counted for, and as a world's last reader takes it. Set by
	/// the tests, never by the tool.
	@TaskLocal public static var heldWorldsObserver: TaskLocalFunction<@Sendable (Int) -> Void>?
}
