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

/// What each node of a production world declares and reads only if available at or beneath it, as forms by label: the
/// forms its subtree's declarations provide (`CycleParameter.forms(providedBy:)`), and the forms its subtree's receives
/// only if available read from above it (`Property.formsReadByOnlyIfAvailableReceive`), which a node binding a label
/// hides from the nodes above it. A call that binds nothing for a read only if available hands its caller's answer down,
/// and where no declaration of the world provides a form a receive of the label beneath reads, that answer is none
/// (`TypeFactsGraph.AnswerTable.binding(at:of:)`), as 2.4.5 passes `nil`.
///
/// Each row is a sorted list of keys, a key a label in its high half and a form's property ID in its low half, so a
/// label's forms are one run of the row. A clean declaration's rows (`TypeFactsCleanDeclarations`) are the same in every
/// world that reaches it, since its subtree follows only the edges its record declares and its bindings are its
/// record's, so the module holds them once (`TypeFactsModuleFormRows`) and a later world takes them rather than folding
/// its subtree: a clean component is closed under its subtree, so the first world to reach one member reached all.
/// Every other node, the root, a fill, a loop member that makes others again and whatever reaches one, is folded in each
/// world.
///
/// Built only for a production world, where nothing above the root hands its tree a value. Its work is the keys each
/// folded node merges from its own declarations and receives and from its edges' targets
/// (`GenerationWork.Step.foldingFormsBeneath`, recorded once per folded node): a world folds each node once, a node on
/// a cycle again only while a member it reaches gains a key, and a node the module serves not at all.
struct TypeFactsFormsBeneath: Sendable {
	/// The forms the declarations at or beneath each node provide, by node.
	let declared: [[Int64]]
	/// The forms the receives only if available at or beneath each node read from above it, by node.
	let read: [[Int64]]

	/// The key of form `form` of label `label`.
	static func key(label: Int32, form: Int32) -> Int64 {
		Int64(label) << 32 | Int64(UInt32(bitPattern: form))
	}

	/// The label of `key`.
	static func label(of key: Int64) -> Int32 {
		Int32(truncatingIfNeeded: key >> 32)
	}

	/// The form of `key`.
	static func form(of key: Int64) -> Int32 {
		Int32(truncatingIfNeeded: key)
	}

	/// The forms of label `label` in `row`, a run of it found by binary search.
	static func forms(ofLabel label: Int32, in row: [Int64]) -> ArraySlice<Int64> {
		let lower = Self.key(label: label, form: 0) & ~0xFFFF_FFFF
		let start = firstIndex(notBelow: lower, in: row)
		let end = firstIndex(notBelow: lower + (1 << 32), in: row)
		return row[start..<end]
	}

	/// Whether the sorted `row` holds `key`.
	static func row(_ row: [Int64], holds key: Int64) -> Bool {
		let index = firstIndex(notBelow: key, in: row)
		return index < row.count && row[index] == key
	}

	/// - Parameters:
	///   - served: The module's rows of a clean declaration an earlier world handed it, by node, or `nil`.
	///   - ownDeclared: The keys of the forms a node's own declarations provide.
	///   - ownRead: The keys of the forms a node's own receives only if available read.
	///   - hiddenLabels: The labels a node binds, which hide the forms of those labels its targets read from the nodes
	///     above it.
	init(
		graph: OrderedGraph<TypeFactsDeclaration>,
		served: (_ node: Int) -> (declared: [Int64], read: [Int64])?,
		ownDeclared: (_ node: Int) -> [Int64],
		ownRead: (_ node: Int) -> [Int64],
		hiddenLabels: (_ node: Int) -> Set<Int32>,
	) {
		var declared = [[Int64]](repeating: [], count: graph.nodes.count)
		var read = [[Int64]](repeating: [], count: graph.nodes.count)
		var membersByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for index in graph.nodes.indices {
			membersByComponent[graph.component(of: index)].append(index)
		}
		// A component's number is lower than that of every other component that reaches it, so every target outside the
		// component is folded before it.
		for members in membersByComponent {
			let servedRows = members.map(served)
			if servedRows.allSatisfy({ $0 != nil }) {
				for (member, rows) in zip(members, servedRows) {
					if let rows {
						declared[member] = rows.declared
						read[member] = rows.read
					}
				}
				continue
			}
			let ownRows = members.map { (declared: ownDeclared($0), read: ownRead($0), hidden: hiddenLabels($0)) }
			for (member, own) in zip(members, ownRows) {
				declared[member] = own.declared
				read[member] = own.read
			}
			// A member of a cycle reads what the members it reaches read: each is folded again until none gains a key.
			var changed = true
			while changed {
				changed = false
				for (member, own) in zip(members, ownRows) {
					var declaredKeys = own.declared
					var readKeys = own.read
					for edge in graph.edgeIndices(from: member) where !graph.isReentered(edge) {
						let target = Int(graph.edgeTargets[edge])
						declaredKeys.append(contentsOf: declared[target])
						for key in read[target] where !own.hidden.contains(Self.label(of: key)) {
							readKeys.append(key)
						}
					}
					GenerationWork.record(declaredKeys.count + readKeys.count, by: .foldingFormsBeneath)
					let declaredRow = Self.sortedUnique(declaredKeys)
					let readRow = Self.sortedUnique(readKeys)
					if declaredRow != declared[member] || readRow != read[member] {
						declared[member] = declaredRow
						read[member] = readRow
						changed = members.count > 1 || graph.edgeIndices(from: member).contains { Int(graph.edgeTargets[$0]) == member }
					}
				}
			}
		}
		self.declared = declared
		self.read = read
	}

	private static func sortedUnique(_ keys: [Int64]) -> [Int64] {
		var keys = keys
		keys.sort()
		var unique = [Int64]()
		unique.reserveCapacity(keys.count)
		for key in keys where unique.last != key {
			unique.append(key)
		}
		return unique
	}

	private static func firstIndex(notBelow key: Int64, in row: [Int64]) -> Int {
		var low = 0
		var high = row.count
		while low < high {
			let middle = (low + high) / 2
			if row[middle] < key {
				low = middle + 1
			} else {
				high = middle
			}
		}
		return low
	}
}

/// The rows of what each clean declaration of a module's production worlds declares and reads only if available beneath
/// it (`TypeFactsFormsBeneath`), once per declaration for the module, by the module's declaration IDs
/// (`TypeFactsModuleIDs`): the first world to reach a clean declaration hands its rows here, and every later world takes
/// them rather than folding the declaration's subtree. Equal rows are held once.
///
/// Built only in the driver's serial phase (`TypeFactsModuleSet.Builder`), in the order it builds worlds.
struct TypeFactsModuleFormRows: Sendable {
	/// The rows of the declaration of module ID `declaration`, where an earlier world handed them.
	func rows(of declaration: Int32) -> (declared: [Int64], read: [Int64])? {
		let ids = rowIDsByDeclaration[declaration]
		guard ids.declared >= 0 else { return nil }
		return (rows.values[Int(ids.declared)], rows.values[Int(ids.read)])
	}

	/// Takes the rows of `world`'s clean declarations that no world handed yet.
	mutating func take(rowsOf world: TypeFactsGraph) {
		guard let formsBeneath = world.formsBeneath else { return }
		let moduleDeclarationIDs = world.moduleDeclarationIDs
		for index in world.graph.nodes.indices where world.isCleanNode[index] {
			let declaration = moduleDeclarationIDs[index]
			guard rowIDsByDeclaration[declaration].declared < 0 else { continue }
			let declared = rows.insertingID(of: formsBeneath.declared[index])
			let read = rows.insertingID(of: formsBeneath.read[index])
			rowIDsByDeclaration[declaration] = RowIDs(declared: declared.id, read: read.id)
			heldElementCount += 2 + (declared.isNew ? formsBeneath.declared[index].count : 0) + (read.isNew ? formsBeneath.read[index].count : 0)
		}
	}

	/// The elements the module holds: each declaration's row IDs and each distinct row's keys.
	var elementCount: Int {
		heldElementCount
	}

	private struct RowIDs: Sendable {
		let declared: Int32
		let read: Int32
	}

	private var rowIDsByDeclaration = TypeFactsModuleDeclarationColumn(absent: RowIDs(declared: -1, read: -1))
	private var rows = TypeFactsInterner<[Int64]>()
	private var heldElementCount = 0
}

extension TypeFactsGraph {
	/// What each node of a production world declares and reads only if available beneath it (`TypeFactsFormsBeneath`):
	/// a clean node's rows as the module holds them, where an earlier world handed it them, and every other node's
	/// folded from its own declarations and receives. A node's own keys are made once per record the world folds.
	static func formsBeneath(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		isCleanNode: [Bool],
		moduleDeclarationIDs: [Int32],
		ownOnlyIfAvailable: [[Int32]],
		bindings: [TypeFactsWorldBinding],
		bindingOffsets: [Int32],
		propertyFacts: TypeFactsPropertyFacts,
		ids: inout TypeFactsWorldIDs,
	) -> TypeFactsFormsBeneath {
		var servedRows = [(declared: [Int64], read: [Int64])?](repeating: nil, count: graph.nodes.count)
		for index in graph.nodes.indices where isCleanNode[index] {
			servedRows[index] = ids.formRowsBeneath(of: moduleDeclarationIDs[index])
		}
		var ownDeclaredByRecord = [ObjectIdentifier: [Int64]]()
		var ownDeclared = [[Int64]](repeating: [], count: graph.nodes.count)
		for (index, node) in graph.nodes.enumerated() where servedRows[index] == nil {
			let record = ObjectIdentifier(node.scope.identity)
			if let keys = ownDeclaredByRecord[record] {
				ownDeclared[index] = keys
			} else {
				var keys = [Int64]()
				for (property, _) in node.scope.sortedDeclaredPropertyForms {
					guard let id = ids.existingID(of: property), let label = ids.existingID(ofLabel: property.label) else { continue }
					for form in propertyFacts.formsProvided(by: id) {
						keys.append(TypeFactsFormsBeneath.key(label: label, form: form))
					}
				}
				ownDeclaredByRecord[record] = keys
				ownDeclared[index] = keys
			}
		}
		return TypeFactsFormsBeneath(
			graph: graph,
			served: { servedRows[$0] },
			ownDeclared: { ownDeclared[$0] },
			ownRead: { node in
				var keys = [Int64]()
				for receive in ownOnlyIfAvailable[node] {
					let label = propertyFacts.labels[Int(receive)]
					for form in propertyFacts.formsRead(by: receive) {
						keys.append(TypeFactsFormsBeneath.key(label: label, form: form))
					}
				}
				return keys
			},
			hiddenLabels: { node in
				Set(bindings[Int(bindingOffsets[node])..<Int(bindingOffsets[node + 1])].map(\.label))
			},
		)
	}
}
