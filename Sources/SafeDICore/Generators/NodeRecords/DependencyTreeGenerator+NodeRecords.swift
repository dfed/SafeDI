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

import Foundation

extension DependencyTreeGenerator {
	/// The labels `world`'s facts find no one parameter of a function a lazy cycle closes on can pass
	/// (`TypeFactsGraph.unpassableCycleLabelValues(of:)`), as the diagnostic reports each; none for a world without a
	/// cycle, and none, with no parameter computed, for a world the linear check finds no label in
	/// (`TypeFactsGraph.mayHoldUnpassableCycleLabel`), as a mock root asks it first, or none of whose labels is received in
	/// forms one parameter may not pass (`TypeFactsGraph.receivesSomeLabelInFormsOneParameterMayNotPass`), which a world
	/// with a twin can answer where the linear check cannot. Every root's error reads them, whatever
	/// its code is made from.
	static func unpassableCycleLabels(of world: TypeFactsGraph) -> [UnpassableCycleLabel] {
		solvedCycleFunctionParameters(of: world).map { world.unpassableCycleLabelValues(of: $0) } ?? []
	}

	/// The error of the first of `fillHoles`, fill edges of `graph` in edge order, whose hole is an erased instantiator
	/// that does not forward the properties of the type that fills it, seen through the modules of the library that holds the
	/// hole (`SeamSignature.Hole.declaringModuleNames`).
	static func erasedInstantiatorForwardedPropertiesMismatchAtHole(of fillHoles: [(edge: Int32, hole: SeamSignature.Hole)], in graph: OrderedGraph<TypeFactsDeclaration>, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		for (edge, hole) in fillHoles {
			let filler = graph.nodes[Int(graph.edgeTargets[Int(edge)])]
			guard let error = ErasedInstantiatorForwardedPropertiesMismatchError(
				property: hole.property,
				declarationLocation: hole.declarationLocation,
				parent: hole.ownerType,
				builtInstantiable: filler.scope.instantiable,
				declaringModuleNames: hole.declaringModuleNames,
				declaredTypeNames: declaredTypeNames,
			) else { continue }
			return error
		}
		return nil
	}

	/// The parameters of the functions `world`'s lazy cycles close on that `unpassableCycleLabels(of:)` reads its labels from
	/// (`TypeFactsGraph.cycleFunctionParameters(in:)`): `nil`, with none solved, for a world without a cycle or one the
	/// linear checks find no label in (`mayHoldUnpassableCycleLabel`, `receivesSomeLabelInFormsOneParameterMayNotPass`).
	/// The records of the same world read them (`NodeRecords.init(world:seamHoles:outerDeclarations:declaredTypeNames:solvedCycleFunctionParameters:)`)
	/// rather than solve them again.
	static func solvedCycleFunctionParameters(of world: TypeFactsGraph) -> TypeFactsCycleFunctionParameters? {
		guard let cycleFacts = world.cycleFacts, world.mayHoldUnpassableCycleLabel, world.receivesSomeLabelInFormsOneParameterMayNotPass else { return nil }
		return world.cycleFunctionParameters(in: cycleFacts)
	}

	/// The code of `rootInfo`, laid out from its world's facts.
	static func plannedRootCode(of rootInfo: RootScopeInfo) -> String {
		switch rootInfo.built {
		case let .nodeRecords(layout):
			layout.code
		}
	}
}
