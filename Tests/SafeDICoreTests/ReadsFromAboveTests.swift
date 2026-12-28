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

import Testing
@testable import SafeDICore

struct ReadsFromAboveTests {
	@Test
	func reads_foldsAsWideAsItsSpaceInIdOrder_whenRowsHoldFarApartIds() {
		// The same graph as `reads_hidesReadOnlyAtNodeThatHidesIt_whenTargetBeneathReadsIt`, its reads numbered 70000, 5 and
		// 1000 in a space of their own: the fold is three columns wide, and every row gives back the IDs in their order.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 2], 1: [2]][node, default: []]
		}
		let space = BitColumnSpace(ids: [1_000, 70_000, 5, 1_000])
		let own = BitRows(rowCount: 3, space: space) { row, insert in
			[[1_000], [], [5, 70_000, 5]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 3, space: space) { row, insert in
			[[], [70_000], []][row].forEach(insert)
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden)

		#expect(space.ids == [5, 1_000, 70_000])
		#expect(own.columnCount == 3)
		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[5, 1_000, 70_000], [5], [5, 70_000]])
		#expect(reads.rows.contains(70_000, inRow: 2))
		#expect(!reads.rows.contains(1_000, inRow: 2))
		#expect(reads.rows.rank(of: 70_000, inRow: 0) == 2)
		var ranked = [Int32: Int]()
		reads.rows.forEachColumn(inRow: 0) { id, rank in
			ranked[id] = rank
		}
		#expect(ranked == [5: 0, 1_000: 1, 70_000: 2])
	}

	@Test
	func bitRows_saysWhetherTheFirstIdLackedIsTheOnlyOne_whenARowSpansWords() {
		let rows = BitRows(rowCount: 3, columnCount: 130) { row, insert in
			[[3, 129], [3, 70], [70]][row].forEach(insert)
		}
		func answer(inRow row: Int, afterMeeting columns: [Int32]) -> String {
			var held = BitRows.HeldColumns(ofRows: [0, 1, 2], in: rows)
			for column in columns {
				_ = held.insert(column)
			}
			var passedWordCount = 0
			var readWordCount = 0
			let first = rows.firstColumn(inRow: row, lackedBy: held, passedWordCount: &passedWordCount, readWordCount: &readWordCount)
			return "\(first.map { "\($0.column) \($0.isOnlyOne)" } ?? "none"), passed \(passedWordCount), read \(readWordCount)"
		}

		#expect(answer(inRow: 0, afterMeeting: []) == "3 false, passed 0, read 2")
		#expect(answer(inRow: 0, afterMeeting: [3]) == "129 true, passed 1, read 2")
		#expect(answer(inRow: 1, afterMeeting: [70]) == "3 true, passed 0, read 2")
		#expect(answer(inRow: 2, afterMeeting: [70]) == "none, passed 1, read 1")
	}

	@Test
	func heldColumns_setsAsideOneWordForEachWordOfItsRows_whenTheRowsHoldFewOfManyColumns() {
		let rows = BitRows(rowCount: 3, columnCount: 100_000) { row, insert in
			[[99_999, 3, 5], [70], [70, 6_400]][row].forEach(insert)
		}
		var ofOneRow = BitRows.HeldColumns(ofRows: [0], in: rows)
		let ofTwoRows = BitRows.HeldColumns(ofRows: [2, 1], in: rows)

		#expect(ofOneRow.wordCount == 2)
		#expect(ofTwoRows.wordCount == 2)
		#expect([99_999, 3, 99_999, 70].map { ofOneRow.insert($0) } == [true, true, false, false])
		#expect([0, 1, 1_562].map { ofOneRow.bits(ofWord: $0) } == [1 << 3, 0, 1 << 31])
	}

	@Test
	func reads_takesNothingAlongReenteredFill_whenItsTargetReadsMore() {
		// 0 calls a seam and fills its place with 1; 2, inside that fill, passes the fill 0 takes by name (a re-entered fill,
		// which the components leave out), so 2 reads nothing of 1.
		var graph = OrderedGraph(root: 0) { node in
			[0: [1], 1: [2], 2: [1]][node, default: []]
		}
		graph.leaveReenteredFillsOutOfComponents(edgeFillKeys: [1, -1, 1])
		let own = BitRows(rowCount: 3, columnCount: 10) { row, insert in
			[[], [7], [5]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 3, columnCount: 10) { _, _ in }
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden)

		#expect(graph.isReenteredFill == [false, false, true])
		#expect(reads.reads(of: 2) == [5])
		#expect(reads.reads(of: 0) == [5, 7])
	}

	@Test
	func bitRows_tellsObserverOfIdItsSpaceLacks_whenGivenOne() async {
		let (findings, continuation) = AsyncStream.makeStream(of: BitColumnSpaceObservation.Finding.self)
		BitColumnSpaceObservation.$observer.withValueInItsOwnFrame(TaskLocalFunction { continuation.yield($0) }) {
			_ = BitRows(rowCount: 2, space: BitColumnSpace(ids: [3, 9])) { row, insert in
				[[9, 4], [3]][row].forEach(insert)
			}
		}
		continuation.finish()

		#expect(await findings.reduce(into: []) { $0.append($1) } == [.idOutsideSpace(4)])
	}

	@Test
	func readsFromAbove_tellsObserverOfHiddenRowsOfOtherColumns_whenOwnRowsHaveSpaceAndHiddenRowsNone() async {
		// The hidden rows are as wide as the own reads but number their columns by ID, with no space: masking one with the
		// other column by column would hide the wrong reads.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1]][node, default: []]
		}
		let space = BitColumnSpace(ids: [5, 1_000])
		let own = BitRows(rowCount: 2, space: space) { row, insert in
			[[], [5, 1_000]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 2, columnCount: 2) { _, _ in }
		let (findings, continuation) = AsyncStream.makeStream(of: BitColumnSpaceObservation.Finding.self)
		BitColumnSpaceObservation.$observer.withValueInItsOwnFrame(TaskLocalFunction { continuation.yield($0) }) {
			_ = ReadsFromAbove(graph: graph, own: own, hidden: hidden)
			_ = ReadsFromAbove(graph: graph, own: own, hidden: BitRows(rowCount: 2, columnsOf: own) { _, _ in })
		}
		continuation.finish()

		#expect(await findings.reduce(into: []) { $0.append($1) } == [.foldOverRowsOfOtherSpaces])
	}

	@Test
	func readsFromAbove_tellsObserverOfAnsweredRowsOfOtherColumns_whenMadeAgainCallsNumberReadsInAnotherSpace() async {
		// The made-again calls' answered rows are as wide as the own reads but number them in a space of other IDs: masking
		// one with the other column by column would answer the wrong reads.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1]][node, default: []]
		}
		let own = BitRows(rowCount: 2, space: BitColumnSpace(ids: 0..<3)) { row, insert in
			[[], [1]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 2, columnsOf: own) { _, _ in }
		let madeAgain = MadeAgainEdges(graph: graph, setsByEdge: [[(node: 1, label: 0, parentEdge: 0, reboundDeclaration: 1, memberLabel: 0)]], readSpace: BitColumnSpace(ids: [0, 1, 5])) { _, _ in [] }
		let (findings, continuation) = AsyncStream.makeStream(of: BitColumnSpaceObservation.Finding.self)
		BitColumnSpaceObservation.$observer.withValueInItsOwnFrame(TaskLocalFunction { continuation.yield($0) }) {
			_ = ReadsFromAbove(graph: graph, own: own, hidden: hidden, madeAgain: madeAgain)
		}
		continuation.finish()

		#expect(await findings.reduce(into: []) { $0.append($1) } == [.foldOverRowsOfOtherSpaces])
	}

	@Test
	func bitRows_holdsNothingOfIdItsSpaceLacks_whenGivenOne() {
		let space = BitColumnSpace(ids: [3, 9])
		let rows = BitRows(rowCount: 1, space: space) { _, insert in
			[9, 4].forEach(insert)
		}

		#expect(rows.columns(inRow: 0) == [9])
		#expect(!rows.contains(4, inRow: 0))
		#expect(rows.rank(of: 4, inRow: 0) == nil)
		#expect(space.entryCount == 4)
	}

	@Test
	func reads_hidesReadOnlyAtNodeThatHidesIt_whenTargetBeneathReadsIt() {
		// 0 builds 1 and 2, and 1 builds 2. 2 reads 0 and 1; 1 hides 0, so 0 reaches the root only straight from 2.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 2], 1: [2]][node, default: []]
		}
		let own = BitRows(rowCount: 3, columnCount: 3) { row, insert in
			[[2], [], [1, 0, 1]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 3, columnCount: 3) { row, insert in
			[[], [0], []][row].forEach(insert)
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden)

		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[0, 1, 2], [1], [0, 1]])
	}

	@Test
	func reads_givesEveryNodeOfCycleWhatTheCycleReads_whenNodesReachEachOther() {
		let graph = OrderedGraph(root: 0) { node in
			[0: [1], 1: [2], 2: [1]][node, default: []]
		}
		let own = BitRows(rowCount: 3, columnCount: 200) { row, insert in
			[[], [0], [199]][row].forEach(insert)
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: BitRows(rowCount: 3, columnCount: 200) { _, _ in })

		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[0, 199], [0, 199], [0, 199]])
		#expect(reads.rows.contains(199, inRow: 0))
		#expect(!reads.rows.contains(1, inRow: 0))
		#expect(!reads.rows.contains(64, inRow: 0))
		// Two of the four words a row of 200 columns spans hold a bit, in each of three rows.
		#expect(reads.rows.wordCount == 6)
	}

	@Test
	func reads_hidesWhatEachMemberOfCycleHides_whenCycleReachesCompleteComponent() {
		// 1 and 2 form a cycle beneath the root, and 2 builds 3, which reads 0 and 1. 2 hides 1, so 1 reaches 1 and the
		// root only through 2's own read of it; 1 hides 0, which reaches 2 from 3 and the root through 2 alone.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 2], 1: [2], 2: [1, 3]][node, default: []]
		}
		let own = BitRows(rowCount: 4, columnCount: 2) { row, insert in
			[[], [], [], [0, 1]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 4, columnCount: 2) { row, insert in
			[[], [0], [1], []][row].forEach(insert)
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden)

		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[0], [], [0], [0, 1]])
	}

	@Test
	func reads_hidesAlongOneEdgeOnly_whenEdgeHidesWhatItsSourceDoesNot() {
		// 0 builds 1 and 2, and 1 builds 2, which reads 0 and 1. 1 hides 0, and the edge from 0 to 2 hides 0 too, so 0 reaches
		// the root along neither; 2 still reads both.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 2], 1: [2]][node, default: []]
		}
		let own = BitRows(rowCount: 3, columnCount: 2) { row, insert in
			[[], [], [0, 1]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 3, columnCount: 2) { row, insert in
			[[], [0], []][row].forEach(insert)
		}
		let hiddenAtEdge = BitRows(rowCount: graph.edgeCount, columnCount: 2) { edge, insert in
			[[], [0], []][edge].forEach(insert)
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden, hiddenAtEdge: hiddenAtEdge)

		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[1], [1], [0, 1]])
	}

	@Test
	func reads_hidesAlongOneEdgeOfCycle_whenEdgeToMemberAndEdgeOutOfCycleHide() {
		// 1 and 2 form a cycle beneath the root, and 2 builds 3, which reads 0. 1 reads 1. The edge from 2 back to 1 hides
		// 1, and the edge from 2 to 3 hides 0, so 2 reads nothing and the cycle reads only 1's own read.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1], 1: [2], 2: [1, 3]][node, default: []]
		}
		let own = BitRows(rowCount: 4, columnCount: 2) { row, insert in
			[[], [1], [], [0]][row].forEach(insert)
		}
		let hiddenAtEdge = BitRows(rowCount: graph.edgeCount, columnCount: 2) { edge, insert in
			[[], [], [1], [0]][edge].forEach(insert)
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: BitRows(rowCount: 4, columnCount: 2) { _, _ in }, hiddenAtEdge: hiddenAtEdge)

		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[1], [1], [], [0]])
	}

	@Test
	func reads_settlesRingOfMadeAgainCalls_whenNoGraphEdgeClosesACycle() {
		// The root builds 1, 2 and 3, a ring: each makes the next again and rebinds its label (reads 0, 1, 2 are the
		// labels of 1, 2, 3), and each reads the next one's label. Only the made-again calls close the ring, so the graph
		// has no cycle while the closure settles it as one component. Each member reads only its own receive: what the
		// member it makes again reads, its parent answers at its edge.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 2, 3]][node, default: []]
		}
		let readSpace = BitColumnSpace(ids: 0..<3)
		let own = BitRows(rowCount: 4, space: readSpace) { row, insert in
			[[], [1], [2], [0]][row].forEach(insert)
		}
		let hidden = BitRows(rowCount: 4, space: readSpace) { row, insert in
			[[], [1], [2], [0]][row].forEach(insert)
		}
		// The root answers, at its edge to each member, the member's own label and the label it rebinds, so a call that
		// makes the member again hands it both.
		let answered: [Int32: [Int32]] = [1: [0, 1], 2: [1, 2], 3: [2, 0]]
		let madeAgain = MadeAgainEdges(graph: graph, setsByEdge: [[(node: 2, label: 1, parentEdge: 1, reboundDeclaration: 2, memberLabel: 1)], [(node: 3, label: 2, parentEdge: 2, reboundDeclaration: 3, memberLabel: 2)], [(node: 1, label: 0, parentEdge: 0, reboundDeclaration: 1, memberLabel: 0)]], readSpace: readSpace) { member, _ in
			answered[member, default: []]
		}
		let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden, madeAgain: madeAgain)

		#expect(graph.nodes.indices.map(graph.isOnCycle) == [false, false, false, false])
		#expect(madeAgain.isOnReadCycle == [false, true, true, true])
		#expect(graph.nodes.indices.map { reads.reads(of: $0) } == [[0, 1, 2], [1], [2], [0]])
	}

	@Test
	func reads_foldsRingWithWorkInProportionToWhatItHolds_whenEachNodeOfRingReadsValueOfItsOwn() {
		// The RG growth row's shape: the root builds the first of a ring of nodes, each building the next and the last the
		// first, each reading a value of its own, as each screen is a type the types beneath it hold. Every node then
		// reads every value. Folding the ring in whole passes until one adds nothing took a pass per node, each over every
		// row, so its work grew with the ring times what the rows hold.
		var workPerElement = [Double]()
		for ringLength in [200, 800] {
			let graph = OrderedGraph(root: 0) { node in
				node == 0 ? [1] : [node == ringLength ? 1 : node + 1]
			}
			let own = BitRows(rowCount: graph.nodes.count, columnCount: ringLength + 1) { row, insert in
				insert(Int32(graph.nodes[row]))
			}
			let reads = ReadsFromAbove(graph: graph, own: own, hidden: BitRows(rowCount: graph.nodes.count, columnCount: ringLength + 1) { _, _ in })

			let ringRow = graph.index(of: ringLength) ?? -1
			#expect(reads.reads(of: ringRow) == (1...ringLength).map(Int32.init))
			workPerElement.append(Double(reads.work) / Double(graph.nodes.count + reads.rows.wordCount))
		}

		#expect(workPerElement[1] <= workPerElement[0] * 1.1, "\(workPerElement)")
	}

	@Test
	func reads_givesTheLeastRowsTheRuleAllows_whenCyclesOfNodesHideReadsAtRandom() {
		// Two hundred seeded graphs of twelve nodes whose edges form cycles of every size, each node reading and hiding
		// columns of two words at random. Each must give every node what its rule asks, the least such rows: the fold's
		// order through a cycle decides only its work.
		var generator = SeededGenerator(seed: 20_261_128)
		for _ in 0..<200 {
			let nodeCount = 12
			let columnCount = 70
			var edgesByNode = [Int: [Int]]()
			for node in 0..<nodeCount {
				edgesByNode[node] = (0..<nodeCount).filter { _ in generator.next(below: 4) == 0 }
			}
			edgesByNode[0, default: []].append(contentsOf: 1..<nodeCount)
			let graph = OrderedGraph(root: 0) { edgesByNode[$0, default: []] }
			var ownColumns = [[Int32]]()
			var hiddenColumns = [[Int32]]()
			for _ in graph.nodes {
				ownColumns.append((0..<columnCount).filter { _ in generator.next(below: 10) == 0 }.map(Int32.init))
				hiddenColumns.append((0..<columnCount).filter { _ in generator.next(below: 5) == 0 }.map(Int32.init))
			}
			let own = BitRows(rowCount: graph.nodes.count, columnCount: columnCount) { row, insert in ownColumns[row].forEach(insert) }
			let hidden = BitRows(rowCount: graph.nodes.count, columnCount: columnCount) { row, insert in hiddenColumns[row].forEach(insert) }
			let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden)

			// The rule, applied to every node at once from each node's own reads until nothing changes.
			var expected = ownColumns.map(Set.init)
			var changed = true
			while changed {
				changed = false
				for row in graph.nodes.indices {
					var columns = expected[row]
					for target in edgesByNode[graph.nodes[row], default: []] {
						if let targetRow = graph.index(of: target) {
							columns.formUnion(expected[targetRow].subtracting(hiddenColumns[row]))
						}
					}
					if columns != expected[row] {
						expected[row] = columns
						changed = true
					}
				}
			}
			#expect(graph.nodes.indices.map { reads.reads(of: $0) } == expected.map { $0.sorted() })
		}
	}
}

/// A generator whose numbers follow from its seed alone, so a test's random graphs are the same on every run.
private struct SeededGenerator {
	init(seed: UInt64) {
		state = seed
	}

	/// A number in `0..<bound`.
	mutating func next(below bound: Int) -> Int {
		// SplitMix64.
		state &+= 0x9E3779B97F4A7C15
		var value = state
		value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
		value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
		value ^= value >> 31
		return Int(value % UInt64(bound))
	}

	private var state: UInt64
}
