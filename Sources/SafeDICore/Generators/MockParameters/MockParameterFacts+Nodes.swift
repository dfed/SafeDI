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

extension MockParameterFacts {
	/// A declaration a mock root's tree builds as one property.
	struct BuiltNode {
		let edge: Edge
		let property: Property
		/// Whether the root's own level builds it.
		let isRootLevel: Bool

		/// The declaration's position in `graph`.
		var node: Int {
			edge.child
		}
	}

	/// A declaration and one it builds, by their positions in `graph`.
	struct Edge {
		let parent: Int
		let child: Int

		/// Both positions in one number.
		var key: Int64 {
			Int64(parent) << 32 | Int64(child)
		}
	}

	/// What the tree of the root at `index` of `roots` builds beneath it: each before its children, depth first in build
	/// order. What a declaration builds is listed where it is first met, and the declaration again wherever it is built.
	func builtNodes(ofRoot index: Int) -> [BuiltNode] {
		var nodes = [BuiltNode]()
		var entered = Set([roots[index]])
		// Each child before the next, so the last pushed is visited first.
		func built(by parent: Int, areRootLevel: Bool) -> [BuiltNode] {
			children[parent].built.reversed().map { BuiltNode(edge: Edge(parent: parent, child: $0.node), property: $0.property, isRootLevel: areRootLevel) }
		}
		var pending = built(by: roots[index], areRootLevel: true)
		while let node = pending.popLast() {
			nodes.append(node)
			if entered.insert(node.node).inserted {
				pending.append(contentsOf: built(by: node.node, areRootLevel: false))
			}
		}
		GenerationWork.record(nodes.count, by: .readingMockRootBuiltNodes)
		return nodes
	}

	/// Whether the module's declarations find something of the fills of each root's calls, every root judged at once.
	///
	/// The declarations hold the routes of every root at once, so a read that one root's route to a call leaves unbound is
	/// found for each root that reaches the call: a root without findings here holds none, and one that has findings holds
	/// them where its own world says so.
	func haveFillFindings(callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> [Bool] {
		guard let fillJudgeWorld else { return roots.map { _ in false } }
		return FillFindingsFromFacts.haveFindings(roots: roots.map(DeclarationID.init), in: fillJudgeWorld, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, declaredTypeNames: declaredTypeNames)
	}

	/// The error of each edge along which `graph` builds a type for an erased instantiator whose first generic argument is not
	/// the `@Forwarded` properties of that type, by the edge's `Edge.key`: a declaration's own property, or a place of another
	/// module's public mock or library, which a fill of the call builds.
	func erasedInstantiatorForwardedPropertiesMismatches(declaredTypeNames: DeclaredTypeNames) -> [Int64: ErasedInstantiatorForwardedPropertiesMismatchError] {
		var errors = [Int64: ErasedInstantiatorForwardedPropertiesMismatchError]()
		// The fill edges, in the order of the declarations they leave.
		var fillHoles = (fillJudgeWorld?.fillHoles ?? [])[...]
		for (node, declaration) in graph.nodes.enumerated() {
			let parent = declaration.scope.instantiable
			for child in children[node].built {
				// A declaration that builds a type as several properties reports the first, in build order.
				let edge = Edge(parent: node, child: child.node).key
				errors[edge] = errors[edge] ?? ErasedInstantiatorForwardedPropertiesMismatchError(
					property: child.property,
					declarationLocation: parent.dependencies.first { $0.property == child.property }?.declarationLocation,
					parent: parent.concreteInstantiable,
					builtInstantiable: graph.nodes[child.node].scope.instantiable,
					declaringModuleNames: [],
					declaredTypeNames: declaredTypeNames,
				)
			}
			let edges = graph.edgeIndices(from: node)
			while let (fillEdge, hole) = fillHoles.first, Int(fillEdge) < edges.upperBound {
				fillHoles.removeFirst()
				let filler = Int(graph.edgeTargets[Int(fillEdge)])
				let edge = Edge(parent: node, child: filler).key
				errors[edge] = errors[edge] ?? ErasedInstantiatorForwardedPropertiesMismatchError(
					property: hole.property,
					declarationLocation: hole.declarationLocation,
					parent: hole.ownerType,
					builtInstantiable: graph.nodes[filler].scope.instantiable,
					declaringModuleNames: hole.declaringModuleNames,
					declaredTypeNames: declaredTypeNames,
				)
			}
		}
		return errors
	}

	/// The first of `errors`, each held by its edge's `Edge.key`, that the mock of the root at `index` of `roots` meets, depth
	/// first in build order: what the fills of its calls build is read too, each fill where the call it belongs to is built.
	func firstErasedInstantiatorError(ofRoot index: Int, among errors: [Int64: ErasedInstantiatorForwardedPropertiesMismatchError]) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		guard !errors.isEmpty else { return nil }
		var visitedEdgeCount = 0
		defer { GenerationWork.record(visitedEdgeCount, by: .readingMockRootBuiltNodes) }
		var entered = Set([roots[index]])
		// Each child before the next, so the last pushed is visited first.
		func built(by parent: Int) -> [Edge] {
			(children[parent].built.map(\.node) + fills.fillTargets(ofCallAt: parent).map(Int.init)).reversed().map { Edge(parent: parent, child: $0) }
		}
		var pending = built(by: roots[index])
		while let edge = pending.popLast() {
			visitedEdgeCount += 1
			if let error = errors[edge.key] {
				return error
			}
			if entered.insert(edge.child).inserted {
				pending.append(contentsOf: built(by: edge.child))
			}
		}
		return nil
	}
}
