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

struct OrderedGraphTests {
	@Test
	func init_ordersNodesAsDepthFirstWalkFirstReachesThem_whenLaterEdgesReachNodesAgain() {
		// 0 reaches 5 before 3, and 5 reaches 8 before the root's second edge would: positions follow the walk, and each
		// node's edges keep the order and the duplicates they were given.
		let graph = OrderedGraph(root: 0) { node in
			[0: [5, 3, 5], 5: [8], 3: [8, 5]][node, default: []]
		}

		#expect(graph.nodes == [0, 5, 8, 3])
		#expect(graph.index(of: 3) == 3)
		#expect(graph.index(of: 4) == nil)
		#expect(graph.nodes.indices.map { Array(graph.edges(from: $0)) } == [[1, 3, 1], [2], [], [2, 1]])
		#expect(graph.nodes.indices.map { graph.isOnCycle($0) } == [false, false, false, false])
		#expect(graph.componentByNode == [3, 1, 0, 2])
	}

	@Test
	func componentByNode_groupsNodesThatReachEachOther_whenCyclesNestAndShareNodes() {
		// 1, 2 and 3 reach each other through two cycles that share 1; 4 and 5 form a cycle the first reaches; 6 has an edge
		// to itself; 0 and 7 are on no cycle.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 6], 1: [2], 2: [3, 1], 3: [1, 4], 4: [5], 5: [4, 7], 6: [6]][node, default: []]
		}

		#expect(graph.nodes == [0, 1, 2, 3, 4, 5, 7, 6])
		#expect(graph.componentByNode == [4, 2, 2, 2, 1, 1, 0, 3])
		#expect(graph.nodes.indices.map { graph.isOnCycle($0) } == [false, true, true, true, true, true, false, true])
	}

	@Test
	func componentByNode_isTheSameForEveryOrderOfEachNodesEdges_whenGraphIsOneOfSixPermutations() {
		// The root's three edges in each of their six orders: positions move with the order, and which nodes share a
		// component never does.
		let edges = [1: [2], 2: [1, 3], 3: [4], 4: [3]]
		for rootEdges in [[1, 3, 5], [1, 5, 3], [3, 1, 5], [3, 5, 1], [5, 1, 3], [5, 3, 1]] {
			let graph = OrderedGraph(root: 0) { node in
				node == 0 ? rootEdges : edges[node, default: []]
			}
			var nodesByComponent = [Int32: [Int]]()
			for (index, node) in graph.nodes.enumerated() {
				nodesByComponent[graph.componentByNode[index], default: []].append(node)
			}

			#expect(Set(nodesByComponent.values.map { $0.sorted() }) == [[0], [1, 2], [3, 4], [5]], "\(rootEdges)")
		}
	}

	@Test
	func firstRoute_followsTheChainTheWalkFirstReachedTheNodeBy_whenAShorterChainComesLater() {
		// 9 is reached first through 1 and 2, and again straight from the root.
		let graph = OrderedGraph(root: 0) { node in
			[0: [1, 9], 1: [2], 2: [9]][node, default: []]
		}

		#expect(graph.firstRoute(to: 3).map { graph.nodes[$0] } == [0, 1, 2, 9])
		#expect(graph.firstRoute(to: 0) == [0])
	}

	@Test
	func init_walksAChainDeeperThanAnyRecursionCouldGo_whenGraphIsOneLongCycle() {
		let length = 200_000
		let graph = OrderedGraph(root: 0) { node in
			[(node + 1) % length]
		}

		#expect(graph.nodes.count == length)
		#expect(Set(graph.componentByNode) == [0])
		#expect(graph.isOnCycle(length - 1))
	}

	@Test
	func index_findsEveryNodesPositionAndNoAbsentNode_whenThousandsOfNodesShareHashValues() {
		// The even values below 6,000 form a chain whose every node also has an edge back to the root, so the walk looks up
		// nodes it reached before as well as new ones. Four consecutive values hash alike, so each node shares its hash with
		// another node and with an absent odd value, and the table grows many times while it is filled.
		let length = 3_000
		let graph = OrderedGraph(root: SharedHashNode(value: 0)) { node in
			node.value / 2 + 1 < length ? [SharedHashNode(value: node.value + 2), SharedHashNode(value: 0)] : [SharedHashNode(value: 0)]
		}

		#expect(graph.nodes.map(\.value) == Array(stride(from: 0, to: 2 * length, by: 2)))
		#expect((0..<length).map { graph.index(of: SharedHashNode(value: 2 * $0)) } == Array(0..<length))
		#expect((0..<length).map { graph.index(of: SharedHashNode(value: 2 * $0 + 1)) }.allSatisfy { $0 == nil })
		#expect(graph.index(of: SharedHashNode(value: 2 * length)) == nil)
	}
}

/// A node whose hash ignores the value's two lowest bits, so that four consecutive values hash alike.
private struct SharedHashNode: Hashable, Sendable {
	let value: Int

	func hash(into hasher: inout Hasher) {
		hasher.combine(value / 4)
	}
}
