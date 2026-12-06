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

/// What a mock root's decision reads of each shared declaration's subtree, the declaration included, folded once per
/// module over the mock worlds' shared graph (`MockWorldsSharedGraph`), so that a world joins its top graph with its
/// frontiers' entries (`MockWorldJoin`) rather than scanning its world built whole. One entry per declaration of the
/// shared graph, beside the graph's own columns (`MockWorldsSharedGraph.ownImports`), never copied into the rows each top
/// graph takes (`TypeFactsGraph.FrontierRows`).
///
/// Per declaration: whether its subtree holds a declaration held in or receiving a `Sendable` wrapper
/// (`holdsSendableWrapper(_:in:)`), which the
/// answer for a root's calls that fill builders reads (`MockWorldJoin.filledCallsNeedNoTree(answeredByCall:callParts:capturesClearedByFold:)`). A
/// declaration's own answer is a fact of the declaration, the same whichever world reaches it, and a subtree's is the OR of
/// its declarations', so a world's answer is its top declarations' and its frontiers' entries ORed: the declarations its
/// top graph holds and those beneath its frontiers are the declarations its world built whole holds.
///
/// Built once per module with the shared graph, before any mock root decides whether it keeps its tree
/// (`MockWorldsGraph`), on one task, in one pass over the graph's components, each after every component it reaches;
/// immutable and `Sendable`. It holds one bit per shared declaration for as long as its owner keeps it: one module's mock
/// generation.
struct MockWorldsSharedColumns: Sendable {
	/// - Parameter shared: The mock worlds' shared graph.
	init(shared: TypeFactsGraph) {
		let graph = shared.graph
		// A component's number is lower than that of every other component that reaches it, so each is folded after every
		// component it reaches. The shared graph is acyclic (`MockWorldsTable`), so each component is one declaration; a
		// component's members would share its answer all the same.
		var membersByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in graph.nodes.indices {
			membersByComponent[Int(graph.componentByNode[node])].append(node)
		}
		var holdsSendableWrapperByComponent = [Bool](repeating: false, count: graph.componentCount)
		for (component, members) in membersByComponent.enumerated() {
			let componentHoldsSendableWrapper = members.contains { node in
				Self.holdsSendableWrapper(DeclarationID(node), in: shared)
					|| graph.edges(from: node).contains { holdsSendableWrapperByComponent[Int(graph.componentByNode[Int($0)])] }
			}
			holdsSendableWrapperByComponent[component] = componentHoldsSendableWrapper
		}
		GenerationWork.record(graph.nodes.count, by: .foldingMockWorldColumns)
		holdsSendableWrapper = graph.componentByNode.map { holdsSendableWrapperByComponent[Int($0)] }
	}

	/// Whether the subtree of each declaration of the shared graph, the declaration included, holds a declaration held in
	/// or receiving a `Sendable` wrapper (`holdsSendableWrapper(_:in:)`).
	let holdsSendableWrapper: [Bool]

	/// Whether `declaration` of `world` is held in a `Sendable` wrapper, receives or instantiates one, or calls another
	/// module's public mock with a `@Sendable` builder (`takesSendableBuilder(_:in:)`): where no declaration of a world
	/// does, no function of its tree is `@Sendable` and none captures
	/// (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callParts:callerModule:compilesGeneratedMocks:)`).
	static func holdsSendableWrapper(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		guard world.property(of: declaration)?.propertyType.isSendable != true else { return true }
		return world.scope(of: declaration).instantiable.dependencies.contains(where: \.property.propertyType.isSendable)
			|| takesSendableBuilder(declaration, in: world)
	}

	/// Whether `declaration` of `world` calls another module's public mock with a `@Sendable` builder.
	static func takesSendableBuilder(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		world.scope(of: declaration).publicMockCall?.builders.contains(where: \.enumKey.isSendable) == true
	}
}

/// One mock world's answers to its root's decision, joined from its top graph (`MockWorldsSharedGraph.World.topGraph`) and
/// its frontiers' entries of the mock worlds' columns (`MockWorldsSharedColumns`), with no world built whole. What a root's
/// level reads, its inputs, the nodes of its level and its loop members bound nowhere, is the top graph's own: the root's
/// children are its own declarations or its frontiers' leaves, and a loop member is never shared (`MockWorldsTable`).
/// Made per root from the module's graph (`MockWorldsGraph.join(ofMockedType:)`), it refers to the top graph and the
/// columns, and holds a position per top declaration, for as long as the root's decision keeps it.
struct MockWorldJoin: Sendable {
	/// The world's top graph, whose root's level is the world's.
	let topGraph: TypeFactsGraph
	let columns: MockWorldsSharedColumns
	/// The shared declaration each top declaration is a frontier of, by its position in the shared graph, or `-1` for a
	/// declaration of the world's own.
	let sharedNodeByTopNode: [Int32]

	init(world: MockWorldsSharedGraph.World, columns: MockWorldsSharedColumns) {
		topGraph = world.topGraph
		self.columns = columns
		var sharedNodeByTopNode = [Int32](repeating: -1, count: world.topGraph.declarationCount)
		for frontier in world.frontiers {
			sharedNodeByTopNode[Int(frontier.topNode)] = frontier.sharedNode
		}
		self.sharedNodeByTopNode = sharedNodeByTopNode
	}

	/// Whether the world's calls that fill builders need no tree, answered as its world built whole answers it
	/// (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callParts:callerModule:compilesGeneratedMocks:)`) with no world built:
	/// `nil` where `answeredByCall` lacks a call of the world's that passes fills, whose fills only the world built whole
	/// judges, and where a declaration, or a frontier's subtree, holds a `Sendable`
	/// wrapper, beneath which only the world built whole judges whether a fill is built in a `@Sendable` function its edge
	/// does not open, unless the module's fold, which reads the fills' trees, cleared the root's `Sendable` captures
	/// (`capturesClearedByFold`). A call inside a fill is asked as any other: the answer for the call
	/// that passes its fill covers it, so one answered apart agrees, and one the module did not answer leaves the world built
	/// whole to skip it.
	///
	/// A fill, a call of another module's public mock and every declaration that reaches one are the world's own
	/// (`MockWorldsTable`), so the top graph holds each call with every route to it; a frontier's entry
	/// stands for whether its subtree holds a `Sendable` wrapper. The work is the top graph's declarations, never a
	/// frontier's subtree nor a fill's tree.
	func filledCallsNeedNoTree(answeredByCall: [PublicMockCallKey: Bool], callParts: MockWorldsCallParts, capturesClearedByFold: Bool) -> Bool? {
		var callsPassingFills = [DeclarationID]()
		var holdsSendableWrapper = false
		for declaration in 0..<Int32(topGraph.declarationCount) {
			let sharedNode = sharedNodeByTopNode[Int(declaration)]
			if sharedNode >= 0 {
				if columns.holdsSendableWrapper[Int(sharedNode)] {
					holdsSendableWrapper = true
				}
			} else {
				if MockWorldsSharedColumns.holdsSendableWrapper(declaration, in: topGraph) {
					holdsSendableWrapper = true
				}
				if topGraph.edges(from: declaration).contains(where: { topGraph.construction(of: $0) == .fill }) {
					callsPassingFills.append(declaration)
				}
			}
		}
		GenerationWork.record(topGraph.declarationCount, by: .answeringFilledCalls)
		guard !holdsSendableWrapper || capturesClearedByFold else { return nil }
		let routeCounts = FillFacts.routeCounts(in: topGraph)
		for call in callsPassingFills {
			guard routeCounts[Int(call)] <= 1 else { return false }
			guard let key = callParts.key(ofCallOf: topGraph.scope(of: call)), let findsNothing = answeredByCall[key] else { return nil }
			guard findsNothing else { return false }
		}
		return true
	}
}
