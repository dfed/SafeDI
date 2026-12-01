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

/// What the clean declarations of a module's worlds read from above (`TypeFactsCleanDeclarations`), once per declaration
/// for the module, in one mode: a world's fold of a clean declaration's subtree finds the same reads in every world that
/// reaches it, so the first world to reach it hands its row here, by the module's IDs, and every later world's row of it
/// is that row. Reads are by the module's IDs of their labels (`TypeFactsModuleIDs`). A row is held in the order of its
/// values (reads by channel and then label text, properties by `Property`'s order), never of their IDs: module IDs are
/// given in the order worlds are built, so a row in ID order would follow whichever root is built first. Equal rows are
/// held once.
///
/// Built only in the driver's serial phase (`TypeFactsModuleSet.Builder`), in the order it builds worlds, so no ID
/// depends on which of several tasks finished first.
struct TypeFactsModuleReads: Sendable {
	/// A row the module holds of each clean declaration.
	enum Row: Int, CaseIterable {
		/// What the subtree reads from above (`ReadsFromAbove`), by module read ID.
		case reads
		/// What the subtree receives from above (`TypeFactsReceives`), by module property ID.
		case received
		case required
		case requiredIncludingFills
		case onlyIfAvailableUnwrapped
		case requiredAliasFulfilling

		var name: String {
			switch self {
			case .reads:
				"reads"
			case .received:
				"received"
			case .required:
				"required"
			case .requiredIncludingFills:
				"requiredIncludingFills"
			case .onlyIfAvailableUnwrapped:
				"onlyIfAvailableUnwrapped"
			case .requiredAliasFulfilling:
				"requiredAliasFulfilling"
			}
		}
	}

	/// Each read, by its module ID: its channel and the module's ID of its label, or -1.
	private(set) var readTable = TypeFactsInterner<Read>()

	/// Takes the rows of `world`'s clean declarations, which `moduleIDs` gives the module's IDs of: a declaration no world
	/// handed a row yet keeps this world's, and one that has a row is compared with it where a test observes.
	mutating func take(rowsOf world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) {
		var moduleReadByWorldRead = [Int32](repeating: -1, count: world.readTable.count)
		func moduleRead(_ worldRead: Int32) -> Int32 {
			if moduleReadByWorldRead[Int(worldRead)] < 0 {
				let read = world.readTable[Int(worldRead)]
				// The world's label IDs are the module's (`TypeFactsModuleTables`).
				let moduleLabel = read.label
				if moduleLabel >= 0, textByModuleLabel[moduleLabel] == nil {
					textByModuleLabel[moduleLabel] = world.labelTexts[Int(read.label)]
				}
				moduleReadByWorldRead[Int(worldRead)] = readTable.id(of: Read(read.channel, label: moduleLabel))
			}
			return moduleReadByWorldRead[Int(worldRead)]
		}
		func moduleProperty(_ worldProperty: Int32) -> Int32 {
			let moduleProperty = moduleIDs.properties[Int(worldProperty)]
			if textByModuleProperty[moduleProperty] == nil {
				textByModuleProperty[moduleProperty] = world.propertyTable[Int(worldProperty)].asSource
			}
			return moduleProperty
		}
		// In the order of their values, which is the same in every world (see the type's comment).
		func inValueOrder(reads worldReads: some Sequence<Int32>) -> [Int32] {
			worldReads.sorted { lhs, rhs in
				let lhsRead = world.readTable[Int(lhs)]
				let rhsRead = world.readTable[Int(rhs)]
				guard lhsRead.channel == rhsRead.channel else { return lhsRead.channel.rawValue < rhsRead.channel.rawValue }
				return (lhsRead.label < 0 ? "" : world.labelTexts[Int(lhsRead.label)]) < (rhsRead.label < 0 ? "" : world.labelTexts[Int(rhsRead.label)])
			}.map(moduleRead)
		}
		func inValueOrder(properties worldProperties: some Sequence<Int32>) -> [Int32] {
			worldProperties.sorted { world.propertyTable[Int($0)] < world.propertyTable[Int($1)] }.map(moduleProperty)
		}
		let receives = world.receives
		for (index, declaration) in world.graph.nodes.enumerated() where world.isCleanNode[index] {
			for row in Row.allCases {
				let folded = switch row {
				case .reads:
					inValueOrder(reads: world.reads.reads(of: index))
				case .received:
					inValueOrder(properties: receives.received.columns(inRow: index))
				case .required:
					inValueOrder(properties: receives.required.columns(inRow: index))
				case .requiredIncludingFills:
					inValueOrder(properties: receives.requiredIncludingFills.columns(inRow: index))
				case .onlyIfAvailableUnwrapped:
					inValueOrder(properties: receives.onlyIfAvailableUnwrapped.columns(inRow: index))
				case .requiredAliasFulfilling:
					inValueOrder(properties: receives.requiredAliasFulfilling.columns(inRow: index))
				}
				if let held = rowIDByDeclaration[row.rawValue][declaration] {
					if let observer = TypeFactsModuleReadsObservation.observer {
						observer(TypeFactsModuleReadsObservation(
							declaration: world.description(ofNode: index),
							row: row.name,
							held: rows.values[Int(held)].map { description(of: $0, in: row) },
							folded: folded.map { description(of: $0, in: row) },
						))
					}
				} else {
					if let observer = TypeFactsModuleReadsObservation.heldObserver {
						let held = folded.map { description(of: $0, in: row) }
						observer(TypeFactsModuleReadsObservation(declaration: world.description(ofNode: index), row: row.name, held: held, folded: held))
					}
					let (id, isNew) = rows.insertingID(of: folded)
					rowIDByDeclaration[row.rawValue][declaration] = id
					heldElementCount += 1 + (isNew ? folded.count : 0)
				}
			}
		}
	}

	/// The 32-bit elements the module holds: each distinct row's IDs, each declaration's row ID, and each read's channel
	/// and label.
	var elementCount: Int {
		heldElementCount + 2 * readTable.values.count
	}

	private func description(of id: Int32, in row: Row) -> String {
		switch row {
		case .reads:
			let read = readTable.values[Int(id)]
			return read.channel.asksAboutLabel ? "\(read.channel.name)(\(textByModuleLabel[read.label] ?? ""))" : read.channel.name
		case .received, .required, .requiredIncludingFills, .onlyIfAvailableUnwrapped, .requiredAliasFulfilling:
			return textByModuleProperty[id] ?? ""
		}
	}

	private var rowIDByDeclaration = [[TypeFactsDeclaration: Int32]](repeating: [:], count: Row.allCases.count)
	private var rows = TypeFactsInterner<[Int32]>()
	private var heldElementCount = 0
	/// The text of each label a read asks about and of each property a row holds, for an observer's descriptions alone.
	private var textByModuleLabel = [Int32: String]()
	private var textByModuleProperty = [Int32: String]()
}

/// What a test sees of the module's rows: a clean declaration's row as the module holds it, beside the row a later world
/// folds of it, which must be the same.
public struct TypeFactsModuleReadsObservation: Sendable {
	/// The declaration, as the later world describes it.
	public let declaration: String
	/// The row compared: `reads`, or one of the receives.
	public let row: String
	/// The reads of the row the module holds, and of the later world's fold, as text.
	public let held: [String]
	public let folded: [String]

	/// Called with each row of a clean declaration a later world folds, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleReadsObservation) -> Void>?
	/// Called with each row the module holds, once per declaration and row, as the first world to reach the declaration
	/// gives it (`held` and `folded` are then the same): by the tests, never by the tool.
	@TaskLocal public static var heldObserver: TaskLocalFunction<@Sendable (TypeFactsModuleReadsObservation) -> Void>?
}
