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

/// Where a generator of a seam's tree is built in the seam's place graph: the level of the edge that builds it
/// (`SeamPlacesLevelID`), and the variant that edge calls, which its own children step from.
struct SeamPlacesCursor: Hashable, Sendable {
	let level: SeamPlacesLevelID
	let variant: VariantID
}

/// A seam's facts graph with each declaration's edges indexed by step, which steps a cursor down the seam's tree in
/// constant time per child: built once per pass of the seam, before the pass builds its tree.
struct SeamPlacesCursorWorld: Sendable {
	/// The world the seam's place graph is drafted from.
	let world: TypeFactsGraph
	/// Each step's edge index among its declaration's edges, or `-1` where two of them take the step: two edges of one
	/// property, or two fills of one call named by one key.
	private let edgeByStep: [StepKey: Int32]

	private struct StepKey: Hashable {
		let declaration: DeclarationID
		let step: SeamPlacesRouteStep
	}

	init(world: TypeFactsGraph) {
		self.world = world
		let fillKeyByEdge = Dictionary(world.fills.map { ($0.edge, world.fillKeyTexts[Int($0.key)]) }, uniquingKeysWith: { first, _ in first })
		var edgeByStep = [StepKey: Int32]()
		for declaration in 0..<Int32(world.graph.nodes.count) {
			let targets = world.edges(from: declaration)
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			for edge in targets.indices {
				let target = world.graph.nodes[Int(targets[edge])]
				let edgeIndex = Int32(edge - targets.startIndex)
				let step: SeamPlacesRouteStep? = if target.key.isFill {
					fillKeyByEdge[Int32(edgeOffset) + edgeIndex].map { .fill(key: $0) }
				} else {
					target.property.map { .property($0) }
				}
				guard let step else { continue }
				let key = StepKey(declaration: declaration, step: step)
				edgeByStep[key] = edgeByStep[key] == nil ? edgeIndex : -1
			}
		}
		self.edgeByStep = edgeByStep
	}

	/// The cursor of the seam's root.
	var rootCursor: SeamPlacesCursor {
		let root = world.rootVariant(0)
		return SeamPlacesCursor(level: SeamPlacesLevelID(variant: root, edge: SeamPlacesLevelID.seamRootTop), variant: root)
	}

	/// The cursor of the generator `step` builds from the one at `cursor`, or `nil` where no edge of `cursor`'s variant
	/// takes the step, or two do.
	func cursor(after step: SeamPlacesRouteStep, from cursor: SeamPlacesCursor) -> SeamPlacesCursor? {
		guard let edge = edgeByStep[StepKey(declaration: world.declaration(of: cursor.variant), step: step)], edge >= 0 else { return nil }
		let callees = world.calls(of: cursor.variant)
		return SeamPlacesCursor(level: SeamPlacesLevelID(variant: cursor.variant, edge: edge), variant: callees[callees.startIndex + Int(edge)])
	}
}
