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

/// The mock roots of a module whose trees may hold a label no one parameter of a cycle's function can pass
/// (`UnpassableCycleLabel`), found in one graph that joins the roots' worlds, so that no world is built for a root that
/// holds none. The world of a root named here still names its labels, which the error reports.
struct MockRootsOfUnpassableCycleLabels {
	/// Whether the tree of the root at each position may hold such a label.
	let mayHoldLabel: [Bool]

	/// - Parameters:
	///   - worldRoots: The root of each mock's world.
	///   - asks: Whether the records of each root leave it open that its tree holds such a label. Nothing is built where they
	///     do so for none.
	///   - declarations: Every declaration the worlds of `worldRoots` hold (`MockParameterFacts.graph`). Nothing is built where
	///     none of them can close a cycle, since only a cycle's function holds such a label.
	init(worldRoots: [ConstructionScope], asks: [Bool], declarations: OrderedGraph<TypeFactsDeclaration>, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		guard asks.contains(true) else {
			mayHoldLabel = asks
			return
		}
		GenerationWork.record(declarations.nodes.count, by: .workingOutMockParameters)
		guard TypeFactsCycleFacts.hasCycleFacts(of: declarations) else {
			mayHoldLabel = [Bool](repeating: false, count: worldRoots.count)
			return
		}
		let reaches = TypeFactsGraph(joiningMockWorldsRootedAt: worldRoots, recordFacts: &recordFacts).reachUnpassableCycleLabel(worldRoots.map(TypeFactsDeclaration.init(mockWorldRoot:)))
		mayHoldLabel = zip(asks, reaches).map { $0 && $1 }
	}
}

extension TypeFactsGraph {
	/// Whether the tree of each of `roots`, those whose worlds this graph joins, reaches a function that a label no one
	/// parameter can pass belongs to.
	///
	/// Such a label is one of a group of declarations that close cycles on one another, and what the functions of a group
	/// receive depends on the declaration its tree enters the group by, not on what is above it. So the functions are
	/// solved once for each declaration some tree enters a group by, and only in groups the linear check cannot clear
	/// (`groupsThatMayHoldUnpassableCycleLabels(in:)`): the work grows with those declarations, each times what is beneath
	/// it, and never with the roots that reach them, so loops apart from one another add up.
	fileprivate func reachUnpassableCycleLabel(_ roots: [TypeFactsDeclaration]) -> [Bool] {
		let clear = [Bool](repeating: false, count: roots.count)
		GenerationWork.record(graph.nodes.count, by: .workingOutMockParameters)
		guard let cycleFacts else { return clear }
		let groups = groupsThatMayHoldUnpassableCycleLabels(in: cycleFacts)
		guard !groups.isEmpty, mayPassCycleFunctionParameter(in: cycleFacts) else { return clear }
		var holdsLabelByEntry = [Int32: Bool]()
		func holdsLabel(enteredBy entry: Int32) -> Bool {
			if let holdsLabel = holdsLabelByEntry[entry] {
				return holdsLabel
			} else {
				let holdsLabel = !cycleFunctionParameters(in: cycleFacts, beneath: entry).unpassableLabels.isEmpty
				holdsLabelByEntry[entry] = holdsLabel
				return holdsLabel
			}
		}
		// Components are numbered callees first, so what a component reaches is known before its callers ask.
		var reachesLabel = [Bool](repeating: false, count: graph.componentCount)
		for declaration in graph.nodes.indices.sorted(by: { graph.componentByNode[$0] < graph.componentByNode[$1] }) {
			let group = cycleFacts.cycleGroups[declaration]
			for target in graph.edges(from: declaration) {
				let targetGroup = cycleFacts.cycleGroups[Int(target)]
				if reachesLabel[Int(graph.componentByNode[Int(target)])]
					|| (targetGroup != group && groups.contains(targetGroup) && holdsLabel(enteredBy: target))
				{
					reachesLabel[Int(graph.componentByNode[declaration])] = true
					break
				}
			}
		}
		return roots.map { root in
			graph.index(of: root).map { index in
				reachesLabel[Int(graph.componentByNode[index])]
					|| (groups.contains(cycleFacts.cycleGroups[index]) && holdsLabel(enteredBy: Int32(index)))
			} ?? true
		}
	}
}
