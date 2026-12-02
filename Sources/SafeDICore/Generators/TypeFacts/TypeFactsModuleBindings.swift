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

/// The bindings of the clean declarations of a module's worlds (`TypeFactsCleanDeclarations`), once per declaration for
/// the module, in one mode: each declaration's bindings in the order its scope binds them
/// (`TypeFactsGraph.forEachBinding(of:recordFacts:children:beforeChild:bind:)`), and how many come before each of its
/// declared edges, in the order `TypeFactsModuleGraph.edges(from:)` holds them. A clean declaration binds the same in every
/// world that reaches it, so the module builds its row once, from the declaration's own inputs, by the module's IDs, and a
/// world reads it rather than holding its own (`TypeFactsGraph.worldBindings(of:)`). A row names no ID of any world: its
/// properties, locations and module are the module's (`TypeFactsModuleIDs`), and its labels the module's tables'
/// (`TypeFactsModuleTables`). Its declaring type is the declaration's own, which each world gives an ID of its own
/// (`TypeFactsGraph.builtTypes`), so the row holds none. No ID orders a row: its order is its scope's, by values.
///
/// Built only in the driver's serial phase (`TypeFactsModuleSet.Builder`), in the order it builds worlds. The module builds
/// a declaration's row in the build that gives the declaration its module ID, where that world finds it clean. On the set,
/// whether a declaration is clean follows from its own record, the same in every world, so no row depends on which root
/// reached the declaration first: a type built as one world's root and beneath another root is two declarations, the
/// root's never clean. A world that finds a declaration clean that holds no row keeps its own; the oracle
/// (`TypeFactsModuleBindingsObservation`) reports each such declaration as a row the module does not hold, since none
/// exists while cleanness follows from the record.
/// Each store is appended in runs (`TypeFactsSharedValues`), one run a build, so a world that holds the column, built or
/// not yet frozen, holds every row given before it by one reference per run, and the next build copies none of it.
///
/// Until the module's served edge row holds each declared edge's build position and loop, the module reads them, and each
/// edge's record entry, from the world whose build gives the row: the one place a row reads a world's fold, which the
/// oracle compares (`TypeFactsModuleBindingsObservation`).
struct TypeFactsModuleBindings: Sendable {
	/// One binding of a held row, by the module's IDs.
	struct Binding: Equatable, Sendable {
		/// The module tables' ID of the binding's label.
		let label: Int32
		/// The module's ID of the property bound.
		let property: Int32
		/// The module's ID of the location of the first dependency of its label, or -1 for none.
		let declarationLocation: Int32
		let isReceivedOnlyIfAvailable: Bool
		let isReboundByBuilderFunction: Bool
		let isForwarded: Bool
	}

	/// Where a declaration's row is held.
	struct Row: Sendable {
		/// The row's first binding in `bindings`, or -1 where the module holds no row of the declaration.
		let bindingStart: Int32
		let bindingCount: Int32
		/// The row's first count in `bindingsBefore`: one for each declared edge.
		let bindingsBeforeStart: Int32
		/// The module's ID of the declaring type's module, or -1 where SafeDI knows none.
		let declaringModule: Int32
	}

	/// The row of module declaration `declaration`, or `nil` where the module holds none.
	func row(of declaration: Int32) -> Row? {
		guard Int(declaration) < rows.count else { return nil }
		let row = rows[Int(declaration)]
		return row.bindingStart < 0 ? nil : row
	}

	/// The bindings of `row`, in the order its scope binds them.
	func bindings(of row: Row) -> ArraySlice<Binding> {
		bindings.run(from: Int(row.bindingStart), count: Int(row.bindingCount))
	}

	/// How many of `row`'s bindings come before each declared edge, in the order `TypeFactsModuleGraph.edges(from:)` holds
	/// them.
	func bindingsBefore(of row: Row, edgeCount: Int) -> ArraySlice<Int32> {
		bindingsBefore.run(from: Int(row.bindingsBeforeStart), count: edgeCount)
	}

	/// How many runs the column's stores hold: what a world that holds the column holds of it, one reference a run.
	var runCount: Int {
		rows.runCount + bindings.runCount + bindingsBefore.runCount
	}

	/// The 32-bit elements the module holds: each declaration's row's four, each binding's four, and each edge's count.
	var elementCount: Int {
		4 * rows.count + 4 * bindings.count + bindingsBefore.count
	}

	/// Builds the row of each clean declaration `world` gives its module ID, `firstNewDeclaration` on, from the
	/// declaration's own inputs, by the IDs `moduleIDs` gives. Then compares each clean declaration's bindings in the world
	/// with its row, where a test observes.
	mutating func take(
		rowsOf world: TypeFactsGraph,
		walk: TypeFactsWalk,
		worldModuleIDs: TypeFactsWorldModuleIDs,
		firstNewDeclaration: Int32,
		moduleIDs: inout TypeFactsModuleIDs.Builder,
		tables: inout TypeFactsModuleTables,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) {
		let graph = world.graph
		let none = Row(bindingStart: -1, bindingCount: 0, bindingsBeforeStart: -1, declaringModule: -1)
		var newRows = [Row](repeating: none, count: worldModuleIDs.declarations.count(where: { $0 >= firstNewDeclaration }))
		var newBindings = [Binding]()
		var newBindingsBefore = [Int32]()
		// What the tables hash finding a value the world gave its ID already, by class, is recorded by no step, as the
		// module IDs' hashing never was: the world's hashing of each value is `GenerationWork.Step.hashingWorldValues`.
		var valuesHashed = 0
		func declaredEdges(from index: Int) -> [Int] {
			graph.edgeIndices(from: index).filter { !world.edgeFacts[$0].isFill }
		}
		for (index, node) in graph.nodes.enumerated() where world.isCleanNode[index] && worldModuleIDs.declarations[index] >= firstNewDeclaration {
			let declaration = worldModuleIDs.declarations[index]
			let declaredEdges = declaredEdges(from: index)
			// The node's bindings from its record and its declared children, each child in the order its scope builds it:
			// read from the world's build order until the module's served edge row holds it.
			var childEdgesByPosition = declaredEdges
			for edge in declaredEdges {
				childEdgesByPosition[Int(world.edgeFacts[edge].buildPosition)] = edge
			}
			var beforeByPosition = [Int32](repeating: 0, count: declaredEdges.count)
			let bindingStart = bindings.count + newBindings.count
			let interner = node.scope.interner
			if node.key.leaf == .none {
				TypeFactsGraph.forEachBinding(
					of: node,
					recordFacts: recordFacts.facts(of: node.scope),
					children: childEdgesByPosition.lazy.map { edge in (child: graph.nodes[Int(graph.edgeTargets[edge])], entry: Int(walk.edgeEntries[edge]), isRebound: world.edgeFacts[edge].loop >= 0) },
					beforeChild: { position in
						beforeByPosition[position] = Int32(bindings.count + newBindings.count - bindingStart)
					},
					bind: { binding in
						let location = binding.location.map { moduleIDs.id(of: $0) } ?? -1
						// The tables' IDs, which the world gave each label and property already, found by class as it found them.
						let (label, property) = switch binding.property {
						case let .id(propertyID):
							(
								tables.labels.id(ofClass: interner.classID(of: interner.labelID(of: propertyID)).raw, global: interner.labelID(of: propertyID).raw, hashed: &valuesHashed) { interner.label(interner.labelID(of: propertyID)) },
								tables.properties.id(ofClass: interner.classID(of: propertyID).raw, global: propertyID.raw, hashed: &valuesHashed) { interner.property(propertyID) },
							)
						case let .value(property):
							(tables.labels.id(ofValue: property.label, hashed: &valuesHashed), tables.properties.id(ofValue: property, hashed: &valuesHashed))
						}
						newBindings.append(Binding(label: label, property: property, declarationLocation: location, isReceivedOnlyIfAvailable: binding.isReceivedOnlyIfAvailable, isReboundByBuilderFunction: binding.isRebound, isForwarded: binding.isForwarded))
					},
				)
			}
			let bindingsBeforeStart = bindingsBefore.count + newBindingsBefore.count
			for edge in declaredEdges {
				newBindingsBefore.append(beforeByPosition[Int(world.edgeFacts[edge].buildPosition)])
			}
			newRows[Int(declaration - firstNewDeclaration)] = Row(
				bindingStart: Int32(bindingStart),
				bindingCount: Int32(bindings.count + newBindings.count - bindingStart),
				bindingsBeforeStart: Int32(bindingsBeforeStart),
				declaringModule: node.key.leaf == .none ? node.scope.instantiable.moduleName.map { moduleIDs.id(ofModuleNamed: $0) } ?? -1 : -1,
			)
		}
		// The declarations before this build's first that hold no row in the stores by declaration, then this build's, up
		// to its last row: a build that gives none, such as one whose only new declaration is its root, appends nothing.
		if let lastRow = newRows.lastIndex(where: { $0.bindingStart >= 0 }) {
			rows.append(contentsOf: [Row](repeating: none, count: Int(firstNewDeclaration) - rows.count)[...] + newRows[...lastRow])
		}
		bindings.append(contentsOf: newBindings[...])
		bindingsBefore.append(contentsOf: newBindingsBefore[...])

		guard let observer = TypeFactsModuleBindingsObservation.observer else { return }
		// Each clean node's own bindings in the world, by the module's IDs, beside the row the module holds of it.
		for index in graph.nodes.indices where world.isCleanNode[index] {
			let declaredEdges = declaredEdges(from: index)
			// A clean declaration the module holds no row of is one whose row would depend on which root reached it first.
			let held = row(of: worldModuleIDs.declarations[index]).map { row in
				description(of: bindings(of: row), before: bindingsBefore(of: row, edgeCount: declaredEdges.count), module: row.declaringModule, moduleIDs: moduleIDs, tables: tables)
			} ?? ["no row the module holds"]
			let worldBindings = world.worldBindings(of: index)
			let folded = description(
				of: worldBindings.map { binding in
					Binding(
						label: binding.label,
						property: binding.property,
						declarationLocation: binding.declarationLocation < 0 ? -1 : worldModuleIDs.declarationLocations[Int(binding.declarationLocation)],
						isReceivedOnlyIfAvailable: binding.isReceivedOnlyIfAvailable,
						isReboundByBuilderFunction: binding.isReboundByBuilderFunction,
						isForwarded: binding.isForwarded,
					)
				}[...],
				before: declaredEdges.map { world.edgeFacts[$0].bindingsBefore }[...],
				module: worldBindings.first.map { $0.declaringModule < 0 ? -1 : worldModuleIDs.modules[Int($0.declaringModule)] } ?? -1,
				moduleIDs: moduleIDs,
				tables: tables,
			)
			observer(TypeFactsModuleBindingsObservation(declaration: world.description(ofNode: index), held: held, folded: folded))
		}
	}

	/// A row as text, for an observer alone: each binding, then each declared edge's count before it, then the module.
	private func description(of rowBindings: ArraySlice<Binding>, before: ArraySlice<Int32>, module: Int32, moduleIDs: TypeFactsModuleIDs.Builder, tables: TypeFactsModuleTables) -> [String] {
		rowBindings.map { binding in
			var text = "\(tables.labels.values[Int(binding.label)]): \(tables.properties.values[Int(binding.property)].asSource)"
			if binding.declarationLocation >= 0 {
				let location = moduleIDs.declarationLocation(binding.declarationLocation)
				let path = location.filePath
				let fileName = path.utf8.lastIndex(of: UInt8(ascii: "/")).map { String(path[path.utf8.index(after: $0)...]) } ?? path
				text += " at \(fileName) \(location.order)\(location.position.map { " \($0.line):\($0.column)" } ?? "")"
			}
			// A binding rebound by a builder function is on a loop of builders, whose members a world makes again, so no clean
			// row holds one today; the flag is spelled all the same, so that a row which held one would be compared whole.
			let flags = [(binding.isForwarded, "forwarded"), (binding.isReceivedOnlyIfAvailable, "only if available"), (binding.isReboundByBuilderFunction, "rebound")]
			for (isSet, flag) in flags where isSet {
				text += " \(flag)"
			}
			return text
		} + before.map { "\($0) before an edge" } + (rowBindings.isEmpty ? [] : ["module \(module < 0 ? "none" : moduleIDs.moduleName(module))"])
	}

	private var rows = TypeFactsSharedValues<Row>()
	private var bindings = TypeFactsSharedValues<Binding>()
	private var bindingsBefore = TypeFactsSharedValues<Int32>()
}

/// What a test sees of the module's bindings: a clean declaration's row as the module holds it, beside the bindings a
/// world gives it, by the module's IDs, which must be the same, in the world that gave the row and in every later one.
public struct TypeFactsModuleBindingsObservation: Sendable {
	/// The declaration, as the world describes it.
	public let declaration: String
	/// The row the module holds, and the world's bindings, as text: each binding, each declared edge's count of bindings
	/// before it, and the module.
	public let held: [String]
	public let folded: [String]

	/// Called with each clean declaration of each world the module builds, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleBindingsObservation) -> Void>?
}
