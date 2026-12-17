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

	/// Each read a held row names, by its module ID: a world numbers its reads in the module's tables
	/// (`TypeFactsModuleTables`), so its ID of a read is the module's.
	private var readByModuleRead = [Int32: Read]()

	/// Takes the rows of `world`'s clean declarations, whose IDs are the module's: a declaration no world handed a row yet
	/// keeps this world's, and one that has a row is compared with it where a test observes.
	mutating func take(rowsOf world: TypeFactsGraph) {
		// A test's observers, read once for the world: a row a world before it handed is folded again only for the observer
		// that compares the two, and the texts are kept only for an observer's descriptions.
		let observer = TypeFactsModuleReadsObservation.observer
		let heldObserver = TypeFactsModuleReadsObservation.heldObserver
		let keepsTexts = observer != nil || heldObserver != nil
		// The world's read, label and property IDs are the module's (`TypeFactsModuleTables`).
		func moduleRead(_ read: Int32) -> Int32 {
			if readByModuleRead[read] == nil {
				let value = world.readTable[Int(read)]
				readByModuleRead[read] = value
				if keepsTexts, value.label >= 0, textByModuleLabel[value.label] == nil {
					textByModuleLabel[value.label] = world.labelTexts[Int(value.label)]
				}
			}
			return read
		}
		// The world's property IDs are the module's too.
		func moduleProperty(_ property: Int32) -> Int32 {
			if keepsTexts, textByModuleProperty[property] == nil {
				textByModuleProperty[property] = world.propertyTable[Int(property)].asSource
			}
			return property
		}
		// In the order of their values, which is the same in every world (see the type's comment).
		// Each value is read once, before the sort compares it, rather than at each comparison.
		func inValueOrder(reads worldReads: some Sequence<Int32>) -> [Int32] {
			let worldReads = Array(worldReads)
			guard worldReads.count > 1 else { return worldReads.map(moduleRead) }
			return worldReads.map { read in
				let value = world.readTable[Int(read)]
				return (read: read, channel: value.channel.rawValue, label: value.label < 0 ? "" : world.labelTexts[Int(value.label)], form: value.form < 0 ? "" : world.propertyTable[Int(value.form)].typeDescription.withoutAny.asSource)
			}.sorted { lhs, rhs in
				guard lhs.channel == rhs.channel else { return lhs.channel < rhs.channel }
				guard lhs.label == rhs.label else { return lhs.label < rhs.label }
				// One label's reads in several forms, spelled without `any`: `any P` and `P` are one form, held in whichever
				// spelling the module met first.
				return lhs.form < rhs.form
			}.map { moduleRead($0.read) }
		}
		func inValueOrder(properties worldProperties: some Sequence<Int32>) -> [Int32] {
			// `Property`'s order: by label, then by the type's source text.
			let worldProperties = Array(worldProperties)
			guard worldProperties.count > 1 else { return worldProperties.map(moduleProperty) }
			return worldProperties.map { property in
				let value = world.propertyTable[Int(property)]
				return (property: property, label: value.label, source: value.typeDescription.asSource)
			}.sorted { lhs, rhs in
				guard lhs.label == rhs.label else { return lhs.label < rhs.label }
				return lhs.source < rhs.source
			}.map { moduleProperty($0.property) }
		}
		let receives = world.receives
		var readRowsGiven = [[Int32]]()
		var labelRowsGiven = [[Int32]]()
		// A node on a read cycle of a world with a loop of builders reads, with the cycle, what every member of it reads
		// (`MadeAgainEdges.isOnReadCycle`), which its own subtree may not: that row is the world's, not the declaration's, so
		// the world neither hands it to the module nor compares it, as a world with a loop is served no row.
		let isOnReadCycle = world.madeAgain?.isOnReadCycle
		let moduleDeclarationIDs = world.moduleDeclarationIDs
		for index in world.graph.nodes.indices where world.isCleanNode[index] {
			let declaration = moduleDeclarationIDs[index]
			// A served node's reads are the module's row, which the world read rather than folded: the world's oracle
			// compares the two (`TypeFactsGraph.Fields`).
			for row in Row.allCases where row != .reads || !(world.reads.isServed(index) || isOnReadCycle?[index] == true) {
				let held = rowIDByDeclaration[row.rawValue][declaration]
				guard held < 0 || observer != nil else { continue }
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
				if held >= 0 {
					if let observer {
						observer(TypeFactsModuleReadsObservation(
							declaration: world.description(ofNode: index),
							row: row.name,
							held: rows.values[Int(held)].map { description(of: $0, in: row) },
							folded: folded.map { description(of: $0, in: row) },
						))
					}
				} else {
					if let heldObserver {
						let held = folded.map { description(of: $0, in: row) }
						heldObserver(TypeFactsModuleReadsObservation(declaration: world.description(ofNode: index), row: row.name, held: held, folded: held))
					}
					let (id, isNew) = rows.insertingID(of: folded)
					rowIDByDeclaration[row.rawValue][declaration] = id
					heldElementCount += 1 + (isNew ? folded.count : 0)
					// The row a later world reads of the declaration, in the read ID order its readers take.
					if row == .reads, Int(id) >= readRowByRowID.count || readRowByRowID[Int(id)] < 0 {
						if Int(id) >= readRowByRowID.count {
							readRowByRowID.append(contentsOf: repeatElement(-1, count: Int(id) + 1 - readRowByRowID.count))
						}
						readRowByRowID[Int(id)] = Int32(readRowsInIDOrder.count + readRowsGiven.count)
						let readRow = folded.sorted()
						var labelRow = [Int32]()
						for read in readRow {
							let label = world.readTable[Int(read)].label
							if label >= 0, !labelRow.contains(label) {
								labelRow.append(label)
							}
						}
						readRowsGiven.append(readRow)
						labelRowsGiven.append(labelRow)
						heldElementCount += 1 + readRow.count + labelRow.count
					}
				}
			}
		}
		readRowsInIDOrder.append(contentsOf: readRowsGiven[...])
		labelRowsInReadOrder.append(contentsOf: labelRowsGiven[...])
	}

	/// The position in `readRowsInIDOrder` of what the subtree of the declaration of module ID `declaration`
	/// (`TypeFactsModuleIDs`) reads from above, where an earlier world handed the module its row: a world built after reads
	/// that row rather than folding the declaration's subtree.
	func servedReadRow(of declaration: Int32) -> Int32? {
		let id = rowIDByDeclaration[Row.reads.rawValue][declaration]
		// A row of reads held for a declaration has its position: the world that handed it gave one.
		return id >= 0 ? readRowByRowID[Int(id)] : nil
	}

	/// Each distinct row of reads the module holds, in increasing read ID: held once, by one reference per run, however
	/// many worlds read it.
	private(set) var readRowsInIDOrder = TypeFactsSharedValues<[Int32]>()
	/// The labels each row of `readRowsInIDOrder` asks about, each once, in read order, at the row's position.
	private(set) var labelRowsInReadOrder = TypeFactsSharedValues<[Int32]>()

	/// The reads `reads` names, as text, in the order of their values: as the module describes a row of reads to a test.
	static func descriptions(ofReads reads: [Int32], readValues: [Read], labelValues: [String]) -> [String] {
		reads.map { readValues[Int($0)] }.sorted { lhs, rhs in
			guard lhs.channel == rhs.channel else { return lhs.channel.rawValue < rhs.channel.rawValue }
			return (lhs.label < 0 ? "" : labelValues[Int(lhs.label)]) < (rhs.label < 0 ? "" : labelValues[Int(rhs.label)])
		}.map { read in
			read.channel.asksAboutLabel ? "\(read.channel.name)(\(labelValues[Int(read.label)]))" : read.channel.name
		}
	}

	/// The 32-bit elements the module holds: each distinct row's IDs, each declaration's row ID, and each read's channel
	/// and label.
	var elementCount: Int {
		heldElementCount + 2 * readByModuleRead.count
	}

	private func description(of id: Int32, in row: Row) -> String {
		switch row {
		case .reads:
			let read = readByModuleRead[id] ?? Read(.value)
			return read.channel.asksAboutLabel ? "\(read.channel.name)(\(textByModuleLabel[read.label] ?? ""))" : read.channel.name
		case .received, .required, .requiredIncludingFills, .onlyIfAvailableUnwrapped, .requiredAliasFulfilling:
			return textByModuleProperty[id] ?? ""
		}
	}

	/// Each row's ID in `rows` by the declaration's module ID (`TypeFactsModuleIDs`), or -1 where no world handed one.
	private var rowIDByDeclaration = [TypeFactsModuleDeclarationColumn<Int32>](repeating: TypeFactsModuleDeclarationColumn(absent: -1), count: Row.allCases.count)
	/// The position in `readRowsInIDOrder` of each row of reads, by its ID in `rows`, or -1 for a row of another kind.
	private var readRowByRowID = [Int32]()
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
	/// The row compared: `reads`, `labels` (the labels of a served declaration's reads, in read order), or one of the
	/// receives.
	public let row: String
	/// The reads of the row the module holds, and of the later world's fold, as text.
	public let held: [String]
	public let folded: [String]

	/// Called with each row of a clean declaration a later world folds, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleReadsObservation) -> Void>?
	/// Called with each row the module holds, once per declaration and row, as the first world to reach the declaration
	/// gives it (`held` and `folded` are then the same): by the tests, never by the tool.
	@TaskLocal public static var heldObserver: TaskLocalFunction<@Sendable (TypeFactsModuleReadsObservation) -> Void>?
	/// Called with the elements of what each world the module's set builds holds of its reads and receives itself, rather
	/// than reading the module's rows (`TypeFactsGraph.worldReadsElementCount`), once per world: by the tests, never by the
	/// tool.
	@TaskLocal public static var worldReadsObserver: TaskLocalFunction<@Sendable (Int) -> Void>?
}
