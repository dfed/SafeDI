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
	func leaveReenteredFillsOutOfComponents_leavesNoCycle_whenACallInsideAFillTakesTheEnclosingCallsFillAgain() {
		// 0 calls a seam and fills its place with 1; 1 calls a seam, 2, whose fill edge back to 1 takes the fill 0 already
		// takes beneath it: the tree passes that fill by name, so no node is on a cycle.
		var graph = OrderedGraph(root: 0) { node in
			[0: [1], 1: [2], 2: [1]][node, default: []]
		}
		let fills: Set<[Int]> = [[0, 1], [2, 1]]
		graph.leaveReenteredFillsOutOfComponents(edgeFillKeys: Self.edgeFillKeys(of: graph, fills: fills))

		#expect(graph.nodes.indices.map { graph.isOnCycle($0) } == [false, false, false])
		#expect(graph.isReenteredFill == [false, false, true])
		#expect(graph.componentByNode == [2, 1, 0])
	}

	@Test
	func leaveReenteredFillsOutOfComponents_keepsTheCycle_whenTheEdgeBackToTheFillIsNoFill() {
		// 2 builds 1's type again through an instantiator, an edge that is no fill: a cycle of the tree.
		var graph = OrderedGraph(root: 0) { node in
			[0: [1], 1: [2], 2: [1, 3], 3: []][node, default: []]
		}
		let fills: Set<[Int]> = [[0, 1], [2, 3]]
		graph.leaveReenteredFillsOutOfComponents(edgeFillKeys: Self.edgeFillKeys(of: graph, fills: fills))

		#expect(graph.nodes.indices.map { graph.isOnCycle($0) } == [false, true, true, false])
		#expect(graph.isReenteredFill.isEmpty)
	}

	@Test
	func leaveReenteredFillsOutOfComponents_keepsTheCycle_whenOneRouteToTheCallTakesTheFillAboveIt() {
		// 3 is reached beneath 0's fill 1, and straight from the root: on the second route no call above takes 1, so the
		// fill edge back to 1 is built there, and the cycle is the tree's.
		var graph = OrderedGraph(root: 0) { node in
			[0: [1, 3], 1: [3], 3: [1]][node, default: []]
		}
		let fills: Set<[Int]> = [[0, 1], [3, 1]]
		graph.leaveReenteredFillsOutOfComponents(edgeFillKeys: Self.edgeFillKeys(of: graph, fills: fills))

		#expect(graph.nodes.indices.map { graph.isOnCycle($0) } == [false, true, true])
		#expect(graph.isReenteredFill.isEmpty)
	}

	@Test
	func leaveReenteredFillsOutOfComponents_keepsTheCycle_whenTheCallInsideTheFillFillsAnotherPlaceWithTheSameType() {
		// 0 fills a place with 1, and 2, inside that fill, fills a place of another key with 1: the tree builds that fill,
		// so the cycle is the tree's.
		var graph = OrderedGraph(root: 0) { node in
			[0: [1], 1: [2], 2: [1]][node, default: []]
		}
		graph.leaveReenteredFillsOutOfComponents(edgeFillKeys: [0, -1, 1])

		#expect(graph.nodes.indices.map { graph.isOnCycle($0) } == [false, true, true])
		#expect(graph.isReenteredFill.isEmpty)
	}

	/// The key of each edge of `graph`, in edge order, that is one of `fills`, each a source and a target: its target, as
	/// where one key fills each type; -1 for any other edge.
	private static func edgeFillKeys(of graph: OrderedGraph<Int>, fills: Set<[Int]>) -> [Int32] {
		graph.nodes.indices.flatMap { source in
			graph.edges(from: source).map { fills.contains([graph.nodes[source], graph.nodes[Int($0)]]) ? $0 : -1 }
		}
	}
}
