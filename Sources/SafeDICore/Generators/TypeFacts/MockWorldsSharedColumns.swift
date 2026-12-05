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
/// Per declaration: whether its subtree holds an erased instantiator whose first generic argument is not the forwarded
/// properties of the type it builds (`isErasedInstantiatorForwardingOtherProperties(_:in:declaredTypeNames:)`). A
/// declaration's own answer is a fact of the declaration, the same whichever world reaches it, and a subtree's is the OR of
/// its declarations', so a world's answer is its top declarations' and its frontiers' entries ORed: the declarations its
/// top graph holds and those beneath its frontiers are the declarations its world built whole holds.
///
/// Built once per module with the shared graph, before any mock root decides whether it keeps its tree
/// (`MockWorldsGraph`), on one task, in one pass over the graph's components, each after every component it reaches;
/// immutable and `Sendable`. It holds one bit per shared declaration for as long as its owner keeps it: one module's mock
/// generation.
struct MockWorldsSharedColumns: Sendable {
	/// - Parameters:
	///   - shared: The mock worlds' shared graph.
	///   - declaredTypeNames: The names of the types the module sees, through which an erased instantiator's first generic
	///     argument is compared with the forwarded properties of the type it builds.
	init(shared: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) {
		self.declaredTypeNames = declaredTypeNames
		let graph = shared.graph
		// A component's number is lower than that of every other component that reaches it, so each is folded after every
		// component it reaches. The shared graph is acyclic (`MockWorldsTable`), so each component is one declaration; a
		// component's members would share its answer all the same.
		var membersByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in graph.nodes.indices {
			membersByComponent[Int(graph.componentByNode[node])].append(node)
		}
		var holdsErasedByComponent = [Bool](repeating: false, count: graph.componentCount)
		for (component, members) in membersByComponent.enumerated() {
			let componentHoldsErased = members.contains { node in
				Self.isErasedInstantiatorForwardingOtherProperties(DeclarationID(node), in: shared, declaredTypeNames: declaredTypeNames)
					|| graph.edges(from: node).contains { holdsErasedByComponent[Int(graph.componentByNode[Int($0)])] }
			}
			holdsErasedByComponent[component] = componentHoldsErased
		}
		GenerationWork.record(graph.nodes.count, by: .foldingMockWorldColumns)
		holdsErased = graph.componentByNode.map { holdsErasedByComponent[Int($0)] }
	}

	/// The names of the types the module sees, through which a top declaration's erased instantiator is checked too.
	let declaredTypeNames: DeclaredTypeNames
	/// Whether the subtree of each declaration of the shared graph, the declaration included, holds an erased instantiator
	/// whose first generic argument is not the forwarded properties of the type it builds.
	let holdsErased: [Bool]

	/// Whether `declaration` of `world` is an erased instantiator whose first generic argument is not the forwarded
	/// properties of the type it builds, an error the tree's build reports, so that a root whose world holds one keeps its
	/// tree to report it. The world's places are the tree's, each checked as the tree checks a child it builds, through no
	/// other module's names (`ScopeGenerator.validateForwardedProperties(ofChildBuilding:as:)`); a hole's fill, which the tree
	/// checks through its hole's modules, is no place of a mock root's world.
	static func isErasedInstantiatorForwardingOtherProperties(_ declaration: DeclarationID, in world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> Bool {
		isErasedInstantiatorForwardingOtherProperties(world.graph.nodes[Int(declaration)], declaredTypeNames: declaredTypeNames)
	}

	/// The same, of `declaration` read by itself, in no graph: what a declaration of the mock worlds' table answers
	/// (`MockWorldsTable.declaration(ofID:)`).
	static func isErasedInstantiatorForwardingOtherProperties(_ declaration: TypeFactsDeclaration, declaredTypeNames: DeclaredTypeNames) -> Bool {
		switch TypeFactsGraph.kind(of: declaration) {
		case .erasedInstantiator, .sendableErasedInstantiator:
			!(declaration.property?.firstGenericMatchesForwardedProperties(of: declaration.scope.instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames) ?? true)
		case .constant, .alias, .hole, .instantiator, .sendableInstantiator, .lazy, .sendableLazy:
			false
		}
	}

	/// Whether `world`, a mock root's world built whole, holds an erased instantiator whose first generic argument is not the
	/// forwarded properties of the type it builds (`isErasedInstantiatorForwardingOtherProperties(_:in:declaredTypeNames:)`):
	/// each declaration scanned counts (`GenerationWork.Step.scanningMockWorldForErased`).
	static func holdsErasedInstantiatorForwardingOtherProperties(inWorld world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> Bool {
		var declarationsScanned = 0
		let holdsOne = (0..<Int32(world.declarationCount)).contains { declaration in
			declarationsScanned += 1
			return isErasedInstantiatorForwardingOtherProperties(declaration, in: world, declaredTypeNames: declaredTypeNames)
		}
		GenerationWork.record(declarationsScanned, by: .scanningMockWorldForErased)
		return holdsOne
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

	/// Whether the world holds an erased instantiator whose first generic argument is not the forwarded properties of the
	/// type it builds: a top declaration's own, or a frontier's entry, which stands for the frontier and its subtree. Each
	/// top declaration scanned counts (`GenerationWork.Step.scanningMockWorldForErased`), never the subtree a frontier holds.
	var holdsErasedInstantiatorForwardingOtherProperties: Bool {
		var declarationsScanned = 0
		let holdsOne = (0..<Int32(topGraph.declarationCount)).contains { declaration in
			declarationsScanned += 1
			let sharedNode = sharedNodeByTopNode[Int(declaration)]
			return if sharedNode >= 0 {
				columns.holdsErased[Int(sharedNode)]
			} else {
				MockWorldsSharedColumns.isErasedInstantiatorForwardingOtherProperties(declaration, in: topGraph, declaredTypeNames: columns.declaredTypeNames)
			}
		}
		GenerationWork.record(declarationsScanned, by: .scanningMockWorldForErased)
		return holdsOne
	}

	/// Whether the world's calls that fill builders need no tree, answered as its world built whole answers it
	/// (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callerModule:compilesGeneratedMocks:)`) with no world built:
	/// `nil` where `answeredByCall` lacks a call of the world's that passes fills, whose fills only the world built whole
	/// judges, and `nil` where the world holds a cycle, whether a function the cycle closes on can be handed a label it
	/// cannot pass being read of every declaration's receives, a frontier's subtree's included, which only the world built
	/// whole holds (`TypeFactsGraph.mayHoldUnpassableCycleLabel`). A call inside a fill is asked as any other: the answer for
	/// the call that passes its fill covers it, so one answered apart agrees, and one the module did not answer leaves the
	/// world built whole to skip it.
	///
	/// A cycle, a fill, a call of another module's public mock and every declaration that reaches one are the world's own
	/// (`MockWorldsTable`), so the top graph holds each call with every route to it, and each cycle. The work is the top
	/// graph's declarations, never a frontier's subtree nor a fill's tree.
	func filledCallsNeedNoTree(answeredByCall: [PublicMockCallKey: Bool], callParts: MockWorldsCallParts) -> Bool? {
		var callsPassingFills = [DeclarationID]()
		for declaration in 0..<Int32(topGraph.declarationCount) where sharedNodeByTopNode[Int(declaration)] < 0 {
			guard !topGraph.isOnCycle(declaration) else { return nil }
			if topGraph.edges(from: declaration).contains(where: { topGraph.construction(of: $0) == .fill }) {
				callsPassingFills.append(declaration)
			}
		}
		GenerationWork.record(topGraph.declarationCount, by: .answeringFilledCalls)
		let routeCounts = FillFacts.routeCounts(in: topGraph)
		for call in callsPassingFills {
			guard routeCounts[Int(call)] <= 1 else { return false }
			guard let key = callParts.key(ofCallOf: topGraph.scope(of: call)), let findsNothing = answeredByCall[key] else { return nil }
			guard findsNothing else { return false }
		}
		return true
	}
}
