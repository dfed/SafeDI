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
/// a declaration's row in the build that gives the declaration its module ID, where that world finds it clean; a
/// declaration first given its ID where it is not clean gets no row, and every world that reaches it holds its own.
/// Each store is appended in runs (`TypeFactsSharedValues`), one run a build, so a world that holds the column, built or
/// not yet frozen, holds every row given before it by one reference per run, and the next build copies none of it.
///
/// Until scaling's served edge row holds each declared edge's build position and loop, the module reads them, and each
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

	/// Builds the rows of the clean declarations `world` gives their module IDs, which are `firstNewDeclaration` on, from
	/// each declaration's own inputs, by the IDs `moduleIDs` gives; and compares each clean declaration's bindings in the
	/// world with its row, where a test observes.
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
		let observer = TypeFactsModuleBindingsObservation.observer
		var newRows = [Row](repeating: Row(bindingStart: -1, bindingCount: 0, bindingsBeforeStart: -1, declaringModule: -1), count: worldModuleIDs.declarations.count(where: { $0 >= firstNewDeclaration }))
		var newBindings = [Binding]()
		var newBindingsBefore = [Int32]()
		for (index, node) in graph.nodes.enumerated() where world.isCleanNode[index] {
			let declaration = worldModuleIDs.declarations[index]
			let declaredEdges = graph.edgeIndices(from: index).filter { !world.edgeFacts[$0].isFill }
			if declaration >= firstNewDeclaration {
				// The node's bindings from its record and its declared children, each child in the order its scope builds it:
				// read from the world's build order until scaling's served edge row holds it.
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
							let (label, property) = switch binding.property {
							case let .id(propertyID):
								(moduleIDs.labelID(of: interner.labelID(of: propertyID), interner: interner, in: &tables), moduleIDs.id(of: propertyID, interner: interner))
							case let .value(property):
								(moduleIDs.labelID(ofText: property.label, in: &tables), moduleIDs.id(of: property))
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
			guard let observer else { continue }
			// The world's own bindings of the node, by the module's IDs, beside the row the module holds of it.
			let held: [String]
			if declaration >= firstNewDeclaration {
				let row = newRows[Int(declaration - firstNewDeclaration)]
				let start = Int(row.bindingStart) - bindings.count
				let beforeStart = Int(row.bindingsBeforeStart) - bindingsBefore.count
				held = description(of: newBindings[start..<start + Int(row.bindingCount)], before: newBindingsBefore[beforeStart..<beforeStart + declaredEdges.count], module: row.declaringModule, moduleIDs: moduleIDs, tables: tables)
			} else if let row = row(of: declaration) {
				held = description(of: bindings(of: row), before: bindingsBefore(of: row, edgeCount: declaredEdges.count), module: row.declaringModule, moduleIDs: moduleIDs, tables: tables)
			} else {
				continue
			}
			let worldBindings = world.worldBindings(of: index)
			let folded = description(
				of: worldBindings.map { binding in
					Binding(
						label: binding.label,
						property: worldModuleIDs.properties[Int(binding.property)],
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
		// The declarations before this build's first that hold no row, then this build's, up to its last row: a build
		// that gives none, such as one whose only new declaration is its root, appends nothing.
		if let lastRow = newRows.lastIndex(where: { $0.bindingStart >= 0 }) {
			let none = Row(bindingStart: -1, bindingCount: 0, bindingsBeforeStart: -1, declaringModule: -1)
			rows.append(contentsOf: [Row](repeating: none, count: Int(firstNewDeclaration) - rows.count)[...] + newRows[...lastRow])
		}
		bindings.append(contentsOf: newBindings[...])
		bindingsBefore.append(contentsOf: newBindingsBefore[...])
	}

	/// A row as text, for an observer alone: each binding, then each declared edge's count before it, then the module.
	private func description(of rowBindings: ArraySlice<Binding>, before: ArraySlice<Int32>, module: Int32, moduleIDs: TypeFactsModuleIDs.Builder, tables: TypeFactsModuleTables) -> [String] {
		rowBindings.map { binding in
			var text = "\(tables.labels.values[Int(binding.label)]): \(moduleIDs.property(binding.property).asSource)"
			if binding.declarationLocation >= 0 {
				let location = moduleIDs.declarationLocation(binding.declarationLocation)
				text += " at \(location.filePath.split(separator: "/").last ?? "") \(location.order)\(location.position.map { " \($0.line):\($0.column)" } ?? "")"
			}
			if binding.isForwarded {
				text += " forwarded"
			}
			if binding.isReceivedOnlyIfAvailable {
				text += " only if available"
			}
			if binding.isReboundByBuilderFunction {
				text += " rebound"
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
