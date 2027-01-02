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

/// Which declarations of a world read from above what they read in every world of the module: those whose subtrees
/// follow only the edges their records declare. A declaration's declared edges are the same in every world that reaches
/// it (`TypeFactsDeclaration.Key`), so what its subtree reads and receives from above is the same in every one, and the
/// module holds its edges once (`TypeFactsModuleEdges`). A declaration is not clean where its world decides what it reads:
/// - the world's root, which binds what it declares at the root (`TypeFactsRecordFacts.declaredAtRoot`), and which a
///   seam expands in its own world alone;
/// - a fill and a call's edge to one, whose fields come from the caller;
/// - a member of a loop of builders that makes other members again, whose fold reads what they read, and its parent's
///   edge to it;
/// - a frontier of a top graph, which reads the rows it is seeded with;
/// - and every declaration whose subtree reaches one of those. A cycle is clean or not as a whole.
enum TypeFactsCleanDeclarations {
	/// Whether each node of `graph` is clean, by position. `isEdgeWorldBound` holds for a fill edge and for an edge to a
	/// member that makes others again; `isNodeWorldBound` for the root, a frontier and such a member.
	static func clean(
		in graph: OrderedGraph<TypeFactsDeclaration>,
		isNodeWorldBound: (_ node: Int) -> Bool,
		isEdgeWorldBound: (_ edge: Int) -> Bool,
	) -> [Bool] {
		var nodesByComponent = [[Int32]](repeating: [], count: graph.componentCount)
		for index in graph.nodes.indices {
			nodesByComponent[graph.component(of: index)].append(Int32(index))
		}
		var isComponentClean = [Bool](repeating: true, count: graph.componentCount)
		// A component's number is lower than that of every other component that reaches it, so every target outside the
		// component is judged when the component is.
		for component in 0..<graph.componentCount {
			isComponentClean[component] = nodesByComponent[component].allSatisfy { member in
				!isNodeWorldBound(Int(member)) && graph.edgeIndices(from: Int(member)).allSatisfy { edge in
					!isEdgeWorldBound(edge) && isComponentClean[graph.component(of: Int(graph.edgeTargets[edge]))]
				}
			}
		}
		return graph.nodes.indices.map { isComponentClean[graph.component(of: $0)] }
	}
}
