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
	/// What another module's public mock omits of what it receives, as every declaration's subtree holds it.
	struct OmittedReads {
		/// Each omitted property, unwrapped, by its column in `rows`.
		let properties: [Property]
		let columns: [Property: Int32]
		/// The columns of what the calls beneath each declaration omit, in fills too, whatever a declaration between binds.
		let rows: BitRows
	}

	/// The positions of the roots in whose trees a declaration above a call of another module's public mock may bind a value
	/// that the call's tier omits, every root judged at once.
	///
	/// A declaration that binds such a value may build the call only where a nearer one hides the value, or after its own
	/// call is made. So a root in none of these positions omits nothing its tree provides, and for one that is in them its own
	/// world says so (`TierOmissionsFromFacts.publicMockTierOmissionsAndOmittingCalls(world:)`).
	static func rootsThatMayOmitProvidedValues(
		_ roots: [Int],
		in graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		fillHoles: [(edge: Int32, hole: SeamSignature.Hole)],
		omittedReads: OmittedReads,
	) -> Set<Int> {
		guard !omittedReads.properties.isEmpty else { return [] }
		/// Whether a read of an omitted value beneath `node` may resolve to a declaration of `property`, or to the instance it
		/// offers where it is a lazy wrapper (`TierOmissionLevels.provides(_:_:)`).
		func providesOmittedValue(_ property: Property, beneath node: Int) -> Bool {
			[property, property.asLazilyInstantiatedInstanceProperty, property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding].contains { form in
				form.flatMap { omittedReads.columns[$0.asUnwrappedProperty] }.map { omittedReads.rows.contains($0, inRow: node) } ?? false
			}
		}
		var mayProvide = graph.nodes.indices.map { node in
			guard omittedReads.rows.wordCount(ofRow: node) > 0 else { return false }
			// What a declaration binds is what `TypeFactsGraph.worldBindings(of:)` lists of it.
			let scope = graph.nodes[node].scope
			return scope.instantiable.dependencies.contains { $0.source == .forwarded && providesOmittedValue($0.property, beneath: node) }
				|| scope.instantiatedDependenciesNotGenerated.contains { providesOmittedValue($0.property, beneath: node) }
				|| graph.edgeIndices(from: node).contains { edge in
					!edgeIsFill[edge] && graph.nodes[Int(graph.edgeTargets[edge])].property.map { providesOmittedValue($0, beneath: node) } == true
				}
		}
		// A fill reads the fields of its place's struct before it reads its caller.
		for (edge, hole) in fillHoles {
			let fill = Int(graph.edgeTargets[Int(edge)])
			if omittedReads.rows.wordCount(ofRow: fill) > 0, hole.fields.contains(where: { providesOmittedValue($0.property, beneath: fill) }) {
				mayProvide[fill] = true
			}
		}
		guard mayProvide.contains(true) else { return [] }
		let reachesProvider = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: graph.nodes.count, columnCount: 1) { node, insert in
				if mayProvide[node] {
					insert(0)
				}
			},
			hidden: BitRows(rowCount: graph.nodes.count, columnCount: 1) { _, _ in },
		).rowsCountedForMockParameters
		return Set(roots.indices.filter { reachesProvider.contains(0, inRow: roots[$0]) })
	}
}
