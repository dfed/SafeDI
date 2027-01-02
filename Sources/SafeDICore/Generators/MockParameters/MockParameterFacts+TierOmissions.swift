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
		/// The columns of what each declaration's own call omits.
		let own: BitRows
	}

	/// The positions of the roots in whose trees a declaration above a call of another module's public mock may bind a value
	/// that the call's tier omits, every root judged at once.
	///
	/// A read of an omitted value looks above the call for the nearest declaration of its label, and a value bound only after
	/// what leads to the call is built is no value for it. A root in none of these positions omits nothing its tree provides.
	/// For one that is in them its own world says so (`TierOmissionsFromFacts.publicMockTierOmissionsAndOmittingCalls(world:)`),
	/// which is nearly always an error: only a loop, whose order the way to the call decides, and a fill, which reads its
	/// place before its caller, are left to it without one.
	/// - Parameters:
	///   - positions: Where each edge's child is built among its siblings.
	///   - loops: By edge, the position of the first member of the loop of builders the child is on, or -1.
	static func rootsThatMayOmitProvidedValues(
		_ roots: [Int],
		in graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		fillHoles: [(edge: Int32, hole: SeamSignature.Hole)],
		omittedReads: OmittedReads,
		positions: [Int32],
		loops: [Int32],
	) -> Set<Int> {
		guard !omittedReads.properties.isEmpty else { return [] }
		var columnsByLabel = [String: [Int32]]()
		for (column, property) in omittedReads.properties.enumerated() {
			columnsByLabel[property.label, default: []].append(Int32(column))
		}
		/// The omitted values that a declaration of `property` may answer a read of, or the instance it offers where it is a lazy
		/// wrapper (`TierOmissionLevels.provides(_:_:)`).
		func columns(providedBy property: Property) -> [Int32] {
			[property, property.asLazilyInstantiatedInstanceProperty, property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding].compactMap { form in
				form.flatMap { omittedReads.columns[$0.asUnwrappedProperty] }
			}
		}
		/// What a type binds before it builds anything.
		func propertiesBoundFirst(at node: Int) -> [Property] {
			let scope = graph.nodes[node].scope
			return scope.instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property) + scope.instantiatedDependenciesNotGenerated.map(\.property)
		}
		// What the calls beneath each declaration read from above it: a declaration of the label on no loop answers the read, or
		// leaves it without a value, whichever type it has.
		let readsFromAbove = ReadsFromAbove(
			graph: graph,
			own: omittedReads.own,
			hidden: BitRows(rowCount: graph.nodes.count, columnsOf: omittedReads.rows) { node, insert in
				guard omittedReads.rows.wordCount(ofRow: node) > 0, !graph.isOnCycle(node), graph.nodes[node].scope.publicMockCall == nil else { return }
				let built = graph.edgeIndices(from: node).filter { !edgeIsFill[$0] }.map { graph.nodes[Int(graph.edgeTargets[$0])] }.filter { $0.key.leaf != .alias }.compactMap(\.property)
				for property in propertiesBoundFirst(at: node) + built {
					columnsByLabel[property.label]?.forEach(insert)
				}
			},
		).rowsCountedForMockParameters
		var mayProvide = graph.nodes.indices.map { node in
			guard omittedReads.rows.wordCount(ofRow: node) > 0 else { return false }
			// What a declaration binds is what `TypeFactsGraph.worldBindings(of:)` lists of it.
			var bound = propertiesBoundFirst(at: node).flatMap(columns(providedBy:)).map { (column: $0, position: Int32(-1)) }
			let edges = graph.edgeIndices(from: node)
			for edge in edges where !edgeIsFill[edge] {
				if let property = graph.nodes[Int(graph.edgeTargets[edge])].property {
					// What a member of a loop binds is there for the members built before it on the next round.
					bound += columns(providedBy: property).map { (column: $0, position: loops[edge] >= 0 ? loops[edge] - 1 : positions[edge]) }
				}
			}
			guard !bound.isEmpty else { return false }
			// What is read by the children from the last built to the first, asked by each value of those built after it.
			bound.sort { ($0.position, $0.column) > ($1.position, $1.column) }
			var children = edges.sorted { (edgeIsFill[$0] ? Int32.max : positions[$0], $0) < (edgeIsFill[$1] ? Int32.max : positions[$1], $1) }
			var read = BitRows.Union(columnsOf: readsFromAbove)
			return bound.contains { column, position in
				while let child = children.last, edgeIsFill[child] || positions[child] > position {
					read.add(row: Int(graph.edgeTargets[child]), of: readsFromAbove)
					children.removeLast()
				}
				return read.contains(column)
			}
		}
		// A fill reads the fields of its place's struct before it reads its caller.
		for (edge, hole) in fillHoles {
			let fill = Int(graph.edgeTargets[Int(edge)])
			if readsFromAbove.wordCount(ofRow: fill) > 0, hole.fields.contains(where: { columns(providedBy: $0.property).contains { readsFromAbove.contains($0, inRow: fill) } }) {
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
