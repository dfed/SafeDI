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

/// The bindings a world holds of its declarations (`TypeFactsGraph.worldBindings(of:)`): each node's row, as the world's
/// build gives it, until the module's type facts serve the world (`serving(from:moduleIDs:isCleanNode:)`); from then on
/// only the rows of the nodes the module holds no row of, beside the module's rows (`TypeFactsModuleBindings`), which
/// it reads by the module's IDs and gives the world's. A world served holds no element per node it reaches: its own
/// rows are listed by node, and the module's are read through the world's module IDs of its declarations, which the
/// module's type facts hold of it anyway (`TypeFactsWorldModuleIDs`).
struct TypeFactsWorldBindings: Sendable {
	/// Every node's row, as a world's build gives them: `offsets` holds one offset per node, and one past the last.
	init(bindings: [TypeFactsWorldBinding], offsets: [Int32]) {
		ownBindings = bindings
		ownOffsets = offsets
	}

	/// The row of node `index`, which builds `declaringType`, in the order its scope binds them.
	func row(of index: Int, declaringType: Int32) -> TypeFactsBindingRow {
		guard let served else {
			return TypeFactsBindingRow(own: ownBindings[Int(ownOffsets[index])..<Int(ownOffsets[index + 1])])
		}
		if let position = served.ownPosition(of: Int32(index)) {
			return TypeFactsBindingRow(own: ownBindings[Int(ownOffsets[position])..<Int(ownOffsets[position + 1])])
		} else if let row = served.column.row(of: served.declarations[index]) {
			return TypeFactsBindingRow(served: served, row: row, declaringType: declaringType)
		} else {
			return TypeFactsBindingRow(own: [])
		}
	}

	/// The bindings the world served gives `self`'s rows by the module's IDs: those of every node the module holds a row
	/// of, which `isCleanNode` says is clean and `moduleIDs` gives a module declaration of, are the module's.
	func serving(from column: TypeFactsModuleBindings, moduleIDs: TypeFactsWorldModuleIDs, isCleanNode: [Bool]) -> TypeFactsWorldBindings {
		guard served == nil else { return self }
		var bindings = [TypeFactsWorldBinding]()
		var offsets: [Int32] = [0]
		var ownNodes = [Int32]()
		var cleanOwnRowCount = 0
		for index in 0..<ownOffsets.count - 1 {
			let hasModuleRow = column.row(of: moduleIDs.declarations[index]) != nil
			// Zero on every build the tests make (`GenerationWork.Step.holdingOwnRowsOfCleanDeclarations`).
			cleanOwnRowCount += isCleanNode[index] && !hasModuleRow ? 1 : 0
			let row = ownBindings[Int(ownOffsets[index])..<Int(ownOffsets[index + 1])]
			// A clean node's row is the module's; any other node keeps its own, which an empty row needs only where the
			// module would otherwise serve its declaration's.
			guard !(isCleanNode[index] && hasModuleRow), !row.isEmpty || hasModuleRow else { continue }
			bindings.append(contentsOf: row)
			offsets.append(Int32(bindings.count))
			ownNodes.append(Int32(index))
		}
		var servedBindings = TypeFactsWorldBindings(bindings: bindings, offsets: offsets)
		servedBindings.served = Served(column: column, moduleIDs: moduleIDs, ownNodes: ownNodes, cleanOwnRowCount: cleanOwnRowCount)
		return servedBindings
	}

	/// Every node's row, by offsets of one per node, node `index` building `declaringTypes[index]`, as a reader of every row
	/// at once asks.
	func everyRow(declaringTypes: [Int32]) -> (bindings: [TypeFactsWorldBinding], offsets: [Int32]) {
		guard served != nil else { return (ownBindings, ownOffsets) }
		var bindings = [TypeFactsWorldBinding]()
		var offsets = [Int32]()
		offsets.reserveCapacity(declaringTypes.count + 1)
		for index in declaringTypes.indices {
			offsets.append(Int32(bindings.count))
			bindings.append(contentsOf: row(of: index, declaringType: declaringTypes[index]))
		}
		offsets.append(Int32(bindings.count))
		return (bindings, offsets)
	}

	/// The 32-bit elements the world holds of its bindings: each own binding's eleven, each own row's offset and node, and
	/// a reference for each run of the module's column it reads.
	var elementCount: Int {
		11 * ownBindings.count + ownOffsets.count + (served.map { $0.ownNodes.count + $0.column.runCount } ?? 0)
	}

	/// How many clean nodes the world served keeps its own rows of, since the module holds none of them.
	var cleanOwnRowCount: Int {
		served?.cleanOwnRowCount ?? 0
	}

	/// The 32-bit elements of the world's IDs of the module's, by which a world served reads the module's rows: two for
	/// each ID.
	var idMapElementCount: Int {
		served.map { 2 * ($0.properties.count + $0.locations.count + $0.modules.count) } ?? 0
	}

	/// What a world served reads of the module: one reference, which each row read from the module holds.
	final class Served: Sendable {
		init(column: TypeFactsModuleBindings, moduleIDs: TypeFactsWorldModuleIDs, ownNodes: [Int32], cleanOwnRowCount: Int) {
			self.column = column
			self.cleanOwnRowCount = cleanOwnRowCount
			declarations = moduleIDs.declarations
			self.ownNodes = ownNodes
			properties = TypeFactsWorldIDsOfModuleIDs(moduleIDs.properties)
			locations = TypeFactsWorldIDsOfModuleIDs(moduleIDs.declarationLocations)
			modules = TypeFactsWorldIDsOfModuleIDs(moduleIDs.modules)
		}

		let column: TypeFactsModuleBindings
		/// The module declaration of each node, which the module's type facts hold of the world (`TypeFactsWorldModuleIDs`).
		let declarations: [Int32]
		/// The nodes whose rows the world holds, in increasing order.
		let ownNodes: [Int32]
		/// How many of them are clean: declarations an earlier build gave their module IDs where they were not clean.
		let cleanOwnRowCount: Int
		/// The world's ID of each module ID its rows name.
		let properties: TypeFactsWorldIDsOfModuleIDs
		let locations: TypeFactsWorldIDsOfModuleIDs
		let modules: TypeFactsWorldIDsOfModuleIDs

		/// The position of `node`'s row among the world's own, or `nil` where it holds none.
		func ownPosition(of node: Int32) -> Int? {
			var low = 0
			var high = ownNodes.count
			while low < high {
				let middle = (low + high) / 2
				if ownNodes[middle] < node {
					low = middle + 1
				} else {
					high = middle
				}
			}
			return low < ownNodes.count && ownNodes[low] == node ? low : nil
		}
	}

	private var ownBindings: [TypeFactsWorldBinding]
	private var ownOffsets: [Int32]
	private var served: Served?
}

/// A node's bindings, in the order its scope binds them, by the world's IDs: the world's own, or a row of the module's
/// read through the world's IDs of the module's.
struct TypeFactsBindingRow: RandomAccessCollection, Sendable {
	init(own: ArraySlice<TypeFactsWorldBinding>) {
		self.own = own
		served = nil
		moduleRow = []
		declaringType = -1
		declaringModule = -1
	}

	init(served: TypeFactsWorldBindings.Served, row: TypeFactsModuleBindings.Row, declaringType: Int32) {
		own = []
		self.served = served
		moduleRow = served.column.bindings(of: row)
		self.declaringType = declaringType
		declaringModule = row.declaringModule < 0 ? -1 : served.modules.worldID(of: row.declaringModule)
	}

	var startIndex: Int {
		0
	}

	var endIndex: Int {
		served == nil ? own.count : moduleRow.count
	}

	subscript(position: Int) -> TypeFactsWorldBinding {
		guard let served else { return own[own.startIndex + position] }
		let binding = moduleRow[moduleRow.startIndex + position]
		return TypeFactsWorldBinding(
			label: binding.label,
			property: served.properties.worldID(of: binding.property),
			declaringType: declaringType,
			declarationLocation: binding.declarationLocation < 0 ? -1 : served.locations.worldID(of: binding.declarationLocation),
			parameterTakingType: -1,
			declaringModule: declaringModule,
			isReceivedOnlyIfAvailable: binding.isReceivedOnlyIfAvailable,
			isSeamParameter: false,
			isCycleParameter: false,
			isReboundByBuilderFunction: binding.isReboundByBuilderFunction,
			isForwarded: binding.isForwarded,
		)
	}

	private let own: ArraySlice<TypeFactsWorldBinding>
	private let served: TypeFactsWorldBindings.Served?
	private let moduleRow: ArraySlice<TypeFactsModuleBindings.Binding>
	private let declaringType: Int32
	private let declaringModule: Int32
}

/// The world's ID of each module ID of one kind the world gives an ID of its own: the world's map to the module's
/// (`TypeFactsWorldModuleIDs`) turned around, sorted by module ID and searched, so no order of a dictionary is kept.
/// A world numbers equal values once, and so does the module, so each module ID the world reaches has one world ID.
struct TypeFactsWorldIDsOfModuleIDs: Sendable {
	init(_ moduleIDByWorldID: [Int32]) {
		let worldIDs = moduleIDByWorldID.indices.sorted { moduleIDByWorldID[$0] < moduleIDByWorldID[$1] }
		moduleIDs = worldIDs.map { moduleIDByWorldID[$0] }
		self.worldIDs = worldIDs.map(Int32.init)
	}

	/// How many IDs the map holds.
	var count: Int {
		moduleIDs.count
	}

	/// The world's ID of `moduleID`, one the world reaches.
	func worldID(of moduleID: Int32) -> Int32 {
		var low = 0
		var high = moduleIDs.count
		while low < high {
			let middle = (low + high) / 2
			if moduleIDs[middle] < moduleID {
				low = middle + 1
			} else {
				high = middle
			}
		}
		return worldIDs[low]
	}

	private let moduleIDs: [Int32]
	private let worldIDs: [Int32]
}

/// A world's bindings as it reads them once the module's type facts serve it, beside the same world's before it was
/// served: each node's row, then every row at once, as text (`TypeFactsGraph.bindingRowsDescription`). The two must be
/// equal: serving changes what a world holds, never what it reads.
public struct TypeFactsServedBindingsObservation: Sendable {
	/// The world, by its root.
	public let world: String
	public let served: [String]
	public let own: [String]

	/// Called with each world the module's type facts serve, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsServedBindingsObservation) -> Void>?
}
