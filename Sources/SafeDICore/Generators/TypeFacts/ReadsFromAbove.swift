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

/// A set of small integers per row, kept sparse: a row holds only its 64-bit words that have a bit set, each as its word
/// index and its bits, in increasing word order, every row's words in one pair of flat arrays. What a fold over a world's
/// graph keeps per node, such as the reads a node's subtree makes from above it or the labels a node binds, so what it
/// holds grows with the bits set, never with rows times columns: a world of many labels, each read in a few subtrees,
/// keeps a few words per node.
struct BitRows: Sendable {
	/// Rows in order, each given its columns by `columnsOfRow`, which calls the function it is handed once per column of
	/// the row, in any order and with repeats.
	init(rowCount: Int, columnCount: Int, columnsOfRow: (_ row: Int, _ insert: (Int32) -> Void) -> Void) {
		self.init(rowCount: rowCount, columnCount: columnCount, space: nil, columnsOfRow: columnsOfRow)
	}

	/// Rows in order whose columns are the IDs `space` holds, each given its columns, by ID, by `columnsOfRow`. The rows
	/// hold each ID at its slot in the space, so a fold of them sets aside a word per 64 IDs the space holds, never per 64
	/// IDs of the table the IDs come from; every set that a fold combines with these rows shares the space.
	init(rowCount: Int, space: BitColumnSpace, columnsOfRow: (_ row: Int, _ insert: (Int32) -> Void) -> Void) {
		self.init(rowCount: rowCount, columnCount: space.ids.count, space: space, columnsOfRow: columnsOfRow)
	}

	/// Rows in order over the columns `rows` can hold, in its space where it has one, each given its columns, by ID, by
	/// `columnsOfRow`: rows a fold combines with `rows`.
	init(rowCount: Int, columnsOf rows: BitRows, columnsOfRow: (_ row: Int, _ insert: (Int32) -> Void) -> Void) {
		self.init(rowCount: rowCount, columnCount: rows.columnCount, space: rows.space, columnsOfRow: columnsOfRow)
	}

	private init(rowCount: Int, columnCount: Int, space: BitColumnSpace?, columnsOfRow: (_ row: Int, _ insert: (Int32) -> Void) -> Void) {
		var accumulator = RowAccumulator(columnCount: columnCount)
		self.init(columnCount: columnCount, space: space)
		rowBounds.reserveCapacity(2 * rowCount)
		for row in 0..<rowCount {
			columnsOfRow(row) { id in
				let column: Int32
				if let space {
					// Every ID a row of the space is given is one the space holds: its maker numbers what the rows are given. One
					// it lacks would be left out without a sign, so a test's observer is told of it.
					guard let slot = space.slot(of: id) else {
						BitColumnSpaceObservation.observer?(.idOutsideSpace(id))
						return
					}
					column = slot
				} else {
					column = id
				}
				let (word, bit) = Int(column).quotientAndRemainder(dividingBy: 64)
				_ = accumulator.add(1 << UInt64(bit), toWord: Int32(word))
			}
			appendRow(from: &accumulator)
		}
		trimStorage()
	}

	/// Rows in order, each given its columns as ranges by `rangesOfRow`, which calls the function it is handed once per
	/// range of the row, in any order and with overlaps. A range sets its bits a word at a time, so a range of columns costs
	/// the words it spans, never its columns.
	static func ofRanges(rowCount: Int, columnCount: Int, rangesOfRow: (_ row: Int, _ insert: (Range<Int32>) -> Void) -> Void) -> BitRows {
		var accumulator = RowAccumulator(columnCount: columnCount)
		var rows = BitRows(columnCount: columnCount)
		for row in 0..<rowCount {
			rangesOfRow(row) { range in
				for (word, bits) in words(spannedBy: range) {
					_ = accumulator.add(bits, toWord: word)
				}
			}
			rows.appendRow(from: &accumulator)
		}
		rows.trimStorage()
		return rows
	}

	/// The words a range of columns spans, each with the bits of the range in it. The range holds a column.
	static func words(spannedBy range: Range<Int32>) -> [(word: Int32, bits: UInt64)] {
		(range.lowerBound / 64...(range.upperBound - 1) / 64).map { word in
			let low = max(range.lowerBound - word * 64, 0)
			let high = min(range.upperBound - word * 64, 64)
			return (word, (UInt64.max >> UInt64(64 - (high - low))) << UInt64(low))
		}
	}

	/// Whether these rows number their columns as `rows` do: the same width and the same space, or both no space. A fold
	/// masks one row with another column by column, so rows of two numberings combine the wrong bits.
	fileprivate func sharesColumns(with rows: BitRows) -> Bool {
		columnCount == rows.columnCount && space?.ids == rows.space?.ids
	}

	fileprivate init(columnCount: Int, space: BitColumnSpace? = nil) {
		self.columnCount = columnCount
		self.space = space
	}

	/// No rows, over no columns: what seed inputs no world made hold.
	static let empty = BitRows(columnCount: 0)

	/// Empty rows over the columns of `rows`, in its space.
	fileprivate init(sharingColumnsOf rows: BitRows) {
		self.init(columnCount: rows.columnCount, space: rows.space)
	}

	/// The columns a row can hold: the slots of `space` where the rows have one.
	let columnCount: Int

	/// The IDs the columns stand for, a column per ID at its slot; `nil` where each column is its own ID.
	let space: BitColumnSpace?

	func contains(_ id: Int32, inRow row: Int) -> Bool {
		guard let column = column(of: id) else { return false }
		let (word, bit) = Int(column).quotientAndRemainder(dividingBy: 64)
		// A row's words are in increasing order.
		var words = wordRange(ofRow: row)
		while !words.isEmpty {
			let middle = words.lowerBound + words.count / 2
			if wordIndices[middle] == Int32(word) {
				return wordBits[middle] & 1 << UInt64(bit) != 0
			} else if wordIndices[middle] < Int32(word) {
				words = middle + 1..<words.upperBound
			} else {
				words = words.lowerBound..<middle
			}
		}
		return false
	}

	/// The IDs set in a row, in increasing order: a space's slots are in the order of its IDs.
	func columns(inRow row: Int) -> [Int32] {
		var columns = [Int32]()
		for index in wordRange(ofRow: row) {
			var word = wordBits[index]
			while word != 0 {
				columns.append(id(ofColumn: wordIndices[index] * 64 + Int32(word.trailingZeroBitCount)))
				word &= word - 1
			}
		}
		return columns
	}

	/// The first column set in a row that `held` lacks, and whether it is the only one: `nil` where it lacks none. For rows
	/// with no space, whose columns are their IDs.
	///
	/// - Parameters:
	///   - passedWordCount: How many of the row's first words `held` is known to hold, raised to what this read finds.
	///   - readWordCount: Raised by how many words this reads.
	func firstColumn(inRow row: Int, lackedBy held: HeldColumns, passedWordCount: inout Int, readWordCount: inout Int) -> (column: Int32, isOnlyOne: Bool)? {
		let words = wordRange(ofRow: row)
		var first: Int32?
		for index in words.dropFirst(passedWordCount) {
			readWordCount += 1
			let word = wordIndices[index]
			let lacked = wordBits[index] & ~held.bits(ofWord: word)
			if lacked != 0 {
				if let first {
					return (first, false)
				} else {
					passedWordCount = index - words.lowerBound
					let column = word * 64 + Int32(lacked.trailingZeroBitCount)
					guard lacked & (lacked - 1) == 0 else { return (column, false) }
					first = column
				}
			}
		}
		if first == nil {
			passedWordCount = words.count
		}
		return first.map { ($0, true) }
	}

	/// Columns met so far among those that some rows hold: a word for each word of those rows, whatever the rows of the
	/// module can hold. For rows with no space, whose columns are their IDs.
	struct HeldColumns {
		/// None met yet, of the columns that `rowNumbers` of `rows` hold.
		init(ofRows rowNumbers: [Int], in rows: BitRows) {
			if let row = rowNumbers.first, rowNumbers.count == 1 {
				words = rows.wordIndices[rows.wordRange(ofRow: row)]
			} else {
				words = ArraySlice(Set(rowNumbers.flatMap { rows.wordIndices[rows.wordRange(ofRow: $0)] }).sorted())
			}
			bits = [UInt64](repeating: 0, count: words.count)
		}

		var wordCount: Int {
			bits.count
		}

		/// The columns met in a word: none where the rows don't hold it.
		func bits(ofWord word: Int32) -> UInt64 {
			position(ofWord: word).map { bits[$0] } ?? 0
		}

		/// Meets a column, and returns whether it is one the rows hold that was not met yet.
		mutating func insert(_ column: Int32) -> Bool {
			let (word, bit) = Int(column).quotientAndRemainder(dividingBy: 64)
			guard let position = position(ofWord: Int32(word)), bits[position] & 1 << UInt64(bit) == 0 else { return false }
			bits[position] |= 1 << UInt64(bit)
			return true
		}

		/// The words the rows hold, in increasing order.
		private let words: ArraySlice<Int32>
		private var bits: [UInt64]

		private func position(ofWord word: Int32) -> Int? {
			var candidates = words.indices
			while !candidates.isEmpty {
				let middle = candidates.lowerBound + candidates.count / 2
				if words[middle] == word {
					return middle - words.startIndex
				} else if words[middle] < word {
					candidates = middle + 1..<candidates.upperBound
				} else {
					candidates = candidates.lowerBound..<middle
				}
			}
			return nil
		}
	}

	/// How many IDs a row holds.
	func columnCount(inRow row: Int) -> Int {
		wordRange(ofRow: row).reduce(0) { $0 + wordBits[$1].nonzeroBitCount }
	}

	/// Hands each ID set in a row to `body`, in increasing order, with its rank: how many IDs of the row precede it.
	func forEachColumn(inRow row: Int, _ body: (_ column: Int32, _ rank: Int) -> Void) {
		var rank = 0
		for index in wordRange(ofRow: row) {
			var word = wordBits[index]
			while word != 0 {
				body(id(ofColumn: wordIndices[index] * 64 + Int32(word.trailingZeroBitCount)), rank)
				rank += 1
				word &= word - 1
			}
		}
	}

	/// How many IDs of a row precede `id`, where the row holds it; `nil` where it does not.
	func rank(of id: Int32, inRow row: Int) -> Int? {
		guard let column = column(of: id) else { return nil }
		let (word, bit) = Int(column).quotientAndRemainder(dividingBy: 64)
		var rank = 0
		for index in wordRange(ofRow: row) {
			let bits = wordBits[index]
			if wordIndices[index] == Int32(word) {
				guard bits & 1 << UInt64(bit) != 0 else {
					return nil
				}
				return rank + (bits & (1 << UInt64(bit) - 1)).nonzeroBitCount
			} else {
				rank += bits.nonzeroBitCount
			}
		}
		return nil
	}

	/// The column of `id`: its slot in the space, or the ID itself where there is none.
	fileprivate func column(of id: Int32) -> Int32? {
		guard let space else { return id }
		return space.slot(of: id)
	}

	/// The ID a column stands for.
	private func id(ofColumn column: Int32) -> Int32 {
		guard let space else { return column }
		return space.ids[Int(column)]
	}

	/// The words held, for a test to count what a fold keeps.
	var wordCount: Int {
		wordIndices.count
	}

	/// The words `row` holds.
	func wordCount(ofRow row: Int) -> Int {
		Int(rowBounds[2 * row + 1] - rowBounds[2 * row])
	}

	/// Adds each word of `row` to `accumulator`.
	fileprivate func add(row: Int, to accumulator: inout RowAccumulator) {
		for index in wordRange(ofRow: row) {
			_ = accumulator.add(wordBits[index], toWord: wordIndices[index])
		}
	}

	/// Adds each word of `row` to `accumulator`, without the bits `mask` holds, and returns whether that set any bit the
	/// accumulator lacked.
	fileprivate func add(row: Int, to accumulator: inout RowAccumulator, excluding mask: RowAccumulator) -> Bool {
		var changed = false
		for index in wordRange(ofRow: row) {
			let word = wordIndices[index]
			if accumulator.add(wordBits[index] & ~mask.bits(ofWord: word), toWord: word) {
				changed = true
			}
		}
		return changed
	}

	/// Adds the accumulator's words as the next row, and empties the accumulator.
	/// Gives each array its own count as its capacity, once every row is appended: a world keeps its rows until its root is
	/// lowered, and arrays grown by appending kept up to twice their bytes, in the allocator's small blocks.
	private mutating func trimStorage() {
		rowBounds = rowBounds.trimmedToCount()
		wordIndices = wordIndices.trimmedToCount()
		wordBits = wordBits.trimmedToCount()
	}

	/// The positions of `row`'s words in `wordIndices` and `wordBits`.
	private func wordRange(ofRow row: Int) -> Range<Int> {
		Int(rowBounds[2 * row])..<Int(rowBounds[2 * row + 1])
	}

	fileprivate mutating func appendRow(from accumulator: inout RowAccumulator) {
		rowBounds.append(Int32(wordIndices.count))
		accumulator.drain { word, bits in
			wordIndices.append(word)
			wordBits.append(bits)
		}
		rowBounds.append(Int32(wordIndices.count))
	}

	/// Points row `row`, of rows appended out of order, at the words appended last.
	fileprivate mutating func appendWords(ofRow row: Int, from accumulator: inout RowAccumulator) {
		rowBounds[2 * row] = Int32(wordIndices.count)
		accumulator.drain { word, bits in
			wordIndices.append(word)
			wordBits.append(bits)
		}
		rowBounds[2 * row + 1] = Int32(wordIndices.count)
	}

	/// Makes room for `count` rows appended out of order, keeping the storage this set already has.
	fileprivate mutating func reserveRows(_ count: Int) {
		rowBounds.removeAll(keepingCapacity: true)
		rowBounds.append(contentsOf: repeatElement(0, count: 2 * count))
	}

	fileprivate mutating func removeAllWords() {
		wordIndices.removeAll(keepingCapacity: true)
		wordBits.removeAll(keepingCapacity: true)
	}

	/// Each row's first word and the word after its last, in `wordIndices` and `wordBits`, two entries per row: one array
	/// rather than one of starts and one of ends, since a world builds a few dozen row sets and each array is an allocation.
	private var rowBounds = [Int32]()
	private var wordIndices = [Int32]()
	private var wordBits = [UInt64]()
}

/// The IDs of a table, such as the module's reads, that one world touches, each given a slot in increasing ID order, so a
/// fold over that world's rows of them is as wide as what the world touches, whatever the table holds. Made once per world
/// and shared by every fold whose rows it numbers. The order of the slots is the order of the IDs, which is the order the
/// module gave them in, build order; a reader of a row gets its IDs in that order, as it did before rows were numbered so.
struct BitColumnSpace: Sendable {
	init(ids: some Sequence<Int32>) {
		var ids = Array(ids)
		// IDs a world gives in increasing order, as it gives most, are already the slots' order, with no set or sort.
		if zip(ids, ids.dropFirst()).contains(where: { $0 >= $1 }) {
			ids = Array(Set(ids)).sorted()
		}
		self.ids = ids
		// A world's IDs mostly lie close together in its module's tables, so the slots are held by ID from the first, which
		// a lookup reads without hashing; IDs spread over more than a few times their number are looked up by hash, so the
		// space never holds more than a few entries per ID.
		let first = ids.first ?? 0
		let span = Int(ids.last ?? 0) - Int(first) + 1
		if span <= 4 * ids.count + 64 {
			var slotByOffset = [Int32](repeating: -1, count: span)
			for (slot, id) in ids.enumerated() {
				slotByOffset[Int(id - first)] = Int32(slot)
			}
			slots = .byOffset(first: first, slotByOffset)
		} else {
			var slotByID = [Int32: Int32](minimumCapacity: ids.count)
			for (slot, id) in ids.enumerated() {
				slotByID[id] = Int32(slot)
			}
			slots = .byID(slotByID)
		}
	}

	/// The IDs, in increasing order, one per slot.
	let ids: [Int32]

	/// The slot of `id`, where the space holds it.
	func slot(of id: Int32) -> Int32? {
		switch slots {
		case let .byOffset(first, slotByOffset):
			let offset = Int(id) - Int(first)
			guard offset >= 0, offset < slotByOffset.count, slotByOffset[offset] >= 0 else { return nil }
			return slotByOffset[offset]
		case let .byID(slotByID):
			return slotByID[id]
		}
	}

	/// The entries the space holds, for a test to count: each ID in its list and in its lookup.
	var entryCount: Int {
		2 * ids.count
	}

	private enum Slots {
		/// The slot of each ID from `first` on, by its offset from `first`, or -1 where the space holds no ID.
		case byOffset(first: Int32, [Int32])
		case byID([Int32: Int32])
	}

	private let slots: Slots
}

/// What a test watches of rows whose columns a `BitColumnSpace` numbers. Neither finding ever happens: a space's maker
/// numbers every ID its rows are given, and a fold's rows all share its own reads' columns. Each would drop or misplace a
/// read without a sign, so the test executors record an issue for each (`BitColumnSpaceChecks`), and the tool pays a
/// read of the task-local only where one happens or a fold starts.
public enum BitColumnSpaceObservation {
	public enum Finding: Sendable, Equatable {
		/// A row of a space was handed this ID, which the space does not hold, and left it out.
		case idOutsideSpace(Int32)
		/// `ReadsFromAbove` was handed hidden rows, or made-again calls' answered rows, whose columns are numbered otherwise
		/// than its own reads'.
		case foldOverRowsOfOtherSpaces
	}

	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (Finding) -> Void>?
}

/// One row being gathered: a word per 64 columns, allocated once for every row a fold gathers, and the words a bit was set
/// in, so emptying it costs what it held, never its width. A row of 64 columns or fewer, as every row of a small world is,
/// is held in one word of its own, which allocates nothing: a world builds a few dozen row sets, each with its accumulators.
private struct RowAccumulator {
	init(columnCount: Int) {
		let wordCount = (columnCount + 63) / 64
		words = wordCount > 1 ? [UInt64](repeating: 0, count: wordCount) : []
	}

	func bits(ofWord word: Int32) -> UInt64 {
		words.isEmpty ? onlyWord : words[Int(word)]
	}

	/// Sets `bits` in `word`, and returns whether any was not set.
	mutating func add(_ bits: UInt64, toWord word: Int32) -> Bool {
		let current = self.bits(ofWord: word)
		guard bits & ~current != 0 else {
			return false
		}
		if words.isEmpty {
			onlyWord = current | bits
		} else {
			if current == 0 {
				touchedWords.append(word)
			}
			words[Int(word)] = current | bits
		}
		return true
	}

	/// Hands each word that has a bit set to `body` in increasing order, then empties the accumulator.
	mutating func drain(_ body: (_ word: Int32, _ bits: UInt64) -> Void) {
		if words.isEmpty {
			if onlyWord != 0 {
				body(0, onlyWord)
				onlyWord = 0
			}
		} else {
			touchedWords.sort()
			for word in touchedWords {
				body(word, words[Int(word)])
				words[Int(word)] = 0
			}
			touchedWords.removeAll(keepingCapacity: true)
		}
	}

	/// Sets the words of `row` of `rows`, for a mask.
	mutating func load(row: Int, of rows: BitRows) {
		rows.add(row: row, to: &self)
	}

	/// The words of a row wider than one word; empty for a row of one word, which `onlyWord` holds.
	private var words: [UInt64]
	/// The row's one word, where it has no more.
	private var onlyWord: UInt64 = 0
	private var touchedWords = [Int32]()
}

extension BitRows {
	/// What several rows hold together, gathered row by row, for rows with no space, whose columns are their IDs.
	struct Union {
		/// - Parameter rows: Rows of the columns the union holds.
		init(columnsOf rows: BitRows) {
			accumulator = RowAccumulator(columnCount: rows.columnCount)
		}

		mutating func add(row: Int, of rows: BitRows) {
			accumulator.load(row: row, of: rows)
		}

		func contains(_ column: Int32) -> Bool {
			let (word, bit) = Int(column).quotientAndRemainder(dividingBy: 64)
			return accumulator.bits(ofWord: Int32(word)) & 1 << UInt64(bit) != 0
		}

		private var accumulator: RowAccumulator
	}
}

/// For each node of a graph, what its subtree reads from above it, as a row of read IDs: what the node reads itself, and
/// each read of a node it has an edge to that the node does not hide, which a node does for each read it binds what is
/// asked for. The least sets that satisfy that rule, so a node on a cycle reads what every node of its cycle reads and
/// none between hides. A world with loops of builders adds its made-again calls (`MadeAgainEdges`) as edges of the
/// closure: a node reads what each member it makes again reads, but for the labels it rebinds, and its components are
/// those of both columns.
///
/// Computed once, a component at a time, each after every component it reaches; a component on a cycle from a worklist of
/// its members, a member taken again only when a member it has an edge or a made-again call to gains a read, until none
/// does. It works on IDs and bit sets only: a read is the caller's dense ID, and the caller spells it. Its work is the
/// words of the rows its edges reach, summed over the edges (and, in a cycle's component, over each time a member is
/// taken), and it holds the words of its rows for as long as its owner keeps it.
struct ReadsFromAbove: Sendable {
	/// - Parameters:
	///   - own: The reads each node makes itself, a row per node in position order.
	///   - hidden: The reads each node hides from the nodes above it, of the same shape: made only where some node reads
	///     something, since a fold of no reads hides nothing, so a world's fold of what nothing in it reads makes no mask.
	///   - followsEdge: Whether a node takes what the target of an edge, by its position among the graph's edges, reads:
	///     every edge, unless a fold says otherwise. A re-entered fill (`OrderedGraph.isReenteredFill`) is never followed:
	///     the call passes the enclosing call's fill by name and reads nothing of it there, and the graph's components,
	///     whose order the fold takes a finished row by, leave the edge out, so following it would read a row not yet folded.
	///   - hiddenAtEdge: The reads each edge, a row per edge by its position, hides from its source beside what the source
	///     hides: what a fill's scope struct hands the fill along the call's fill edge. `nil` where no edge hides any.
	///   - madeAgain: The world's made-again calls, or `nil` for a world with no loop of builders.
	init(graph: OrderedGraph<some Hashable & Sendable>, own: BitRows, hidden makeHidden: @autoclosure () -> BitRows, followsEdge: (_ edgeIndex: Int) -> Bool = { _ in true }, hiddenAtEdge: BitRows? = nil, madeAgain: MadeAgainEdges? = nil) {
		// Every row is a union of nodes' own reads, so where no node reads anything every row is empty, and the fold reads no
		// word, nor makes its mask: the rows the walk below would leave, with none of its setup.
		let hidden = own.wordCount > 0 ? makeHidden() : nil
		if let observer = BitColumnSpaceObservation.observer, !((hidden.map { [$0] } ?? []) + (hiddenAtEdge.map { [$0] } ?? []) + (madeAgain.map { [$0.answered] } ?? [])).allSatisfy({ $0.sharesColumns(with: own) }) {
			observer(.foldOverRowsOfOtherSpaces)
		}
		var rows = BitRows(sharingColumnsOf: own)
		rows.reserveRows(graph.nodes.count)
		guard let hidden else {
			self.rows = rows
			work = 0
			return
		}
		var accumulator = RowAccumulator(columnCount: own.columnCount)
		var mask = RowAccumulator(columnCount: own.columnCount)
		// The source's mask with an edge's own hidings, for an edge that hides reads its source does not.
		var edgeMask = RowAccumulator(columnCount: own.columnCount)
		let componentByNode = madeAgain?.componentByNode ?? graph.componentByNode
		let componentCount = madeAgain?.componentCount ?? graph.componentCount
		var nodesByComponent = [Int32](repeating: 0, count: graph.nodes.count)
		var componentStarts = [Int32](repeating: 0, count: componentCount + 1)
		for index in graph.nodes.indices {
			componentStarts[Int(componentByNode[index]) + 1] += 1
		}
		for component in 0..<componentCount {
			componentStarts[component + 1] += componentStarts[component]
		}
		var nextSlotByComponent = componentStarts
		for index in graph.nodes.indices {
			let component = Int(componentByNode[index])
			nodesByComponent[Int(nextSlotByComponent[component])] = Int32(index)
			nextSlotByComponent[component] += 1
		}
		// A cycle's rows while it is folded, a row per member, each pointed at its words again whenever it gains a read.
		var memberRows = BitRows(sharingColumnsOf: own)
		// Made where the first component on a cycle is folded: a world with none, as most are, allocates none.
		var memberSlotByNode = [Int32]()
		var work = 0
		/// Adds the row of `target`, a node outside the component being folded, without what `exclusion` holds, and
		/// returns whether that set a bit the accumulator lacked.
		func addFinishedRow(of target: Int, excluding exclusion: RowAccumulator) -> Bool {
			work += rows.wordCount(ofRow: target)
			return rows.add(row: target, to: &accumulator, excluding: exclusion)
		}
		// A component's number is lower than that of every component that reaches it, so every target outside the
		// component is complete when the component starts.
		for component in 0..<componentCount {
			let members = nodesByComponent[Int(componentStarts[component])..<Int(componentStarts[component + 1])]
			if members.count == 1, let index = members.first.map(Int.init), !(madeAgain?.isOnReadCycle[index] ?? graph.isOnCycle(index)) {
				mask.load(row: index, of: hidden)
				own.add(row: index, to: &accumulator)
				for edgeIndex in graph.edgeIndices(from: index) where followsEdge(edgeIndex) && !graph.isReentered(edgeIndex) {
					let target = Int(graph.edgeTargets[edgeIndex])
					if let hiddenAtEdge, hiddenAtEdge.wordCount(ofRow: edgeIndex) > 0 {
						edgeMask.load(row: index, of: hidden)
						edgeMask.load(row: edgeIndex, of: hiddenAtEdge)
						_ = addFinishedRow(of: target, excluding: edgeMask)
						edgeMask.drain { _, _ in }
					} else {
						_ = addFinishedRow(of: target, excluding: mask)
					}
				}
				mask.drain { _, _ in }
				// A node off every read cycle makes nothing again (`MadeAgainEdges.isOnReadCycle`): a member makes again
				// only a member of its own loop, whose way back to the maker is an edge of the reads closure.
				rows.appendWords(ofRow: index, from: &accumulator)
			} else {
				if memberSlotByNode.isEmpty {
					memberSlotByNode = [Int32](repeating: -1, count: graph.nodes.count)
				}
				memberRows.reserveRows(members.count)
				memberRows.removeAllWords()
				for (slot, index) in members.enumerated() {
					memberSlotByNode[Int(index)] = Int32(slot)
					own.add(row: Int(index), to: &accumulator)
					memberRows.appendWords(ofRow: slot, from: &accumulator)
				}
				// The members whose rows a member's row is read into, along an edge or a made-again call, so that a member that
				// gains a read hands it on to those alone, rather than every member taking another pass: a ring of screens takes
				// two rounds, not one per screen.
				var predecessorSlotsBySlot = [[Int32]](repeating: [], count: members.count)
				for (slot, index) in members.enumerated() {
					for edgeIndex in graph.edgeIndices(from: Int(index)) where followsEdge(edgeIndex) && !graph.isReentered(edgeIndex) {
						let targetSlot = memberSlotByNode[Int(graph.edgeTargets[edgeIndex])]
						if targetSlot >= 0 {
							predecessorSlotsBySlot[Int(targetSlot)].append(Int32(slot))
						}
					}
					for target in madeAgain?.targets(of: Int(index)) ?? [] {
						let targetSlot = memberSlotByNode[Int(target)]
						if targetSlot >= 0 {
							predecessorSlotsBySlot[Int(targetSlot)].append(Int32(slot))
						}
					}
				}
				// Members in reverse position order, a member's targets before it where the component was entered along its
				// edges, each again whenever a target of it gains a read; any order reaches the same least rows.
				var queuedSlots = Array(stride(from: Int32(members.count - 1), through: 0, by: -1))
				var isQueued = [Bool](repeating: true, count: members.count)
				var nextQueued = 0
				while nextQueued < queuedSlots.count {
					let slot = Int(queuedSlots[nextQueued])
					nextQueued += 1
					isQueued[slot] = false
					let index = Int(members[members.startIndex + slot])
					var changed = false
					/// Adds the row of `target`, a member's as it stands or a finished one's, without what `exclusion` holds: the
					/// source's mask, or an edge's.
					func add(rowOf target: Int32, excluding exclusion: RowAccumulator) {
						let targetSlot = memberSlotByNode[Int(target)]
						if targetSlot >= 0 {
							work += memberRows.wordCount(ofRow: Int(targetSlot))
							if memberRows.add(row: Int(targetSlot), to: &accumulator, excluding: exclusion) {
								changed = true
							}
						} else if addFinishedRow(of: Int(target), excluding: exclusion) {
							changed = true
						}
					}
					mask.load(row: index, of: hidden)
					memberRows.add(row: slot, to: &accumulator)
					for edgeIndex in graph.edgeIndices(from: index) where followsEdge(edgeIndex) && !graph.isReentered(edgeIndex) {
						if let hiddenAtEdge, hiddenAtEdge.wordCount(ofRow: edgeIndex) > 0 {
							edgeMask.load(row: index, of: hidden)
							edgeMask.load(row: edgeIndex, of: hiddenAtEdge)
							add(rowOf: graph.edgeTargets[edgeIndex], excluding: edgeMask)
							edgeMask.drain { _, _ in }
						} else {
							add(rowOf: graph.edgeTargets[edgeIndex], excluding: mask)
						}
					}
					mask.drain { _, _ in }
					if let madeAgain {
						for (target, answered) in zip(madeAgain.targets(of: index), madeAgain.answeredRows(of: index)) {
							mask.load(row: Int(answered), of: madeAgain.answered)
							add(rowOf: target, excluding: mask)
							mask.drain { _, _ in }
						}
					}
					if changed {
						memberRows.appendWords(ofRow: slot, from: &accumulator)
						for predecessorSlot in predecessorSlotsBySlot[slot] where !isQueued[Int(predecessorSlot)] {
							isQueued[Int(predecessorSlot)] = true
							queuedSlots.append(predecessorSlot)
						}
					} else {
						accumulator.drain { _, _ in }
					}
				}
				for (slot, index) in members.enumerated() {
					memberRows.add(row: slot, to: &accumulator)
					rows.appendWords(ofRow: Int(index), from: &accumulator)
					memberSlotByNode[Int(index)] = -1
				}
			}
		}
		self.rows = rows
		self.work = work
	}

	/// The reads of each node's subtree from above it.
	let rows: BitRows

	/// The words the fold read from its edges' targets, summed over every pass, for a test to count how its work grows.
	let work: Int

	/// What the node's subtree reads from above it, in increasing ID order.
	func reads(of index: Int) -> [Int32] {
		rows.columns(inRow: index)
	}
}
