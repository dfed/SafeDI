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

extension TypeFactsGraph {
	/// What each node of a loop takes as a parameter for the calls of other modules' public mocks beneath it: `received`,
	/// what only such calls receive, of a label that a type of the same loop declares, in another round. The loop's functions
	/// hand such a value on, so an internal mock binds an override of it although a call reads it inside a `@Sendable`
	/// function (`PublicMockCallReceiveRows.passedInsideSendableFunctions`): the function captures nothing.
	///
	/// A node counts where a round of the loop comes back to it past no declaration of the value, since the first round
	/// reads the mock's own.
	///
	/// Its work is one pass over the edges, one over a loop's types per value that its calls receive, and one over its edges
	/// per such value it declares.
	static func receivesOfCallsHandedOnInLoops(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		received: BitRows,
		hidden: BitRows,
		followsEdge: (_ edge: Int) -> Bool,
	) -> [Int: [Int32]] {
		guard graph.nodes.indices.contains(where: { !received.columns(inRow: $0).isEmpty }) else { return [:] }
		let arrows = graph.nodes.indices.map { node in
			Set(graph.edgeIndices(from: node).filter(followsEdge).map { Int(graph.edgeTargets[$0]) })
		}
		var visitCount = arrows.reduce(arrows.count) { $0 + $1.count }
		var handedOn = [Int: [Int32]]()
		for loop in loops(of: arrows) {
			var values = Set<Int32>()
			for node in loop {
				values.formUnion(received.columns(inRow: node))
			}
			// Looking whether a type of the loop declares the value.
			visitCount += values.count * loop.count
			for value in values.sorted() where loop.contains(where: { hidden.contains(value, inRow: $0) }) {
				// The part of the loop that a round passes without meeting a declaration of the value.
				let open = loop.filter { !hidden.contains(value, inRow: $0) }
				var positions = [Int: Int]()
				for (position, node) in open.enumerated() {
					positions[node] = position
				}
				let openArrows = open.map { node in Set(arrows[node].compactMap { positions[$0] }) }
				visitCount += openArrows.reduce(0) { $0 + $1.count }
				for part in loops(of: openArrows) {
					for node in part.map({ open[$0] }) where received.contains(value, inRow: node) {
						handedOn[node, default: []].append(value)
					}
				}
			}
		}
		GenerationWork.record(visitCount, by: .findingReceivesHandedOnInLoops)
		return handedOn
	}

	/// The nodes of each loop of the graph `arrows` describes, in increasing order, the loops by their first node.
	private static func loops(of arrows: [Set<Int>]) -> [[Int]] {
		var nodesByComponent = [[Int]](repeating: [], count: arrows.count)
		for (node, component) in ScopeGenerator.stronglyConnectedComponents(of: arrows).enumerated() {
			nodesByComponent[component].append(node)
		}
		return nodesByComponent
			.filter { nodes in nodes.count > 1 || nodes.contains { arrows[$0].contains($0) } }
			.sorted { $0.lexicographicallyPrecedes($1) }
	}
}
