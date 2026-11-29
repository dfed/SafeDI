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
/// (`SeamPlacesLevelID`), the variant that edge calls, which its own children step from, and whether it is built inside
/// a `@Sendable` function, as the facts place it (`SeamPlacesDrafts`' families): an edge on its route whose wrapper or
/// fill opens one, or a callee a cycle makes `@Sendable`.
struct SeamPlacesCursor: Hashable, Sendable {
	let level: SeamPlacesLevelID
	let variant: VariantID
	var isInSendableFunction = false
}

/// A seam's facts graph with each declaration's edges indexed by step, which steps a cursor down the seam's tree in
/// constant time per child: built once per pass of the seam, before the pass builds its tree.
struct SeamPlacesCursorWorld: Sendable {
	/// The seam's facts, which its place graph is drafted from.
	let view: SeamFactsView
	/// The world the seam's place graph is drafted from.
	var world: TypeFactsGraph {
		view.world
	}

	/// Each step's edge index among its declaration's edges, or `-1` where two of them take the step: two edges of one
	/// property, or two fills of one call named by one key.
	private let edgeByStep: [StepKey: Int32]
	/// Whether each edge, by its position among the graph's edges, opens a `@Sendable` function: its wrapper's, or a fill's
	/// that builds its tree in one.
	private let edgeOpensSendableFunction: [Bool]

	private struct StepKey: Hashable {
		let declaration: DeclarationID
		let step: SeamPlacesRouteStep
	}

	init(view: SeamFactsView) {
		self.view = view
		let world = view.world
		let fillKeyByEdge = Dictionary(world.fills.map { ($0.edge, world.fillKeyTexts[Int($0.key)]) }, uniquingKeysWith: { first, _ in first })
		let fillBuildsInSendableFunctionByEdge = Dictionary(world.fills.map { ($0.edge, $0.buildsInSendableFunction) }, uniquingKeysWith: { first, _ in first })
		var edgeByStep = [StepKey: Int32]()
		var edgeOpensSendableFunction = [Bool]()
		for declaration in 0..<Int32(world.graph.nodes.count) {
			let targets = world.edges(from: declaration)
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			for (index, edge) in world.edgeFacts(from: declaration).enumerated() {
				edgeOpensSendableFunction.append(edge.opens.opensSendableFunction || (edge.isFill && fillBuildsInSendableFunctionByEdge[Int32(edgeOffset + index)] == true))
			}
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
		self.edgeOpensSendableFunction = edgeOpensSendableFunction
	}

	/// The own case of the signature the tree is built from that holds each hole, by the hole's owner declaration, hole edge
	/// and family (`SeamPlacesCaseAssembly.OwnKey`): set only where the tree is built for its seam's emission with the
	/// places from facts (`assemblingOwnCases(parameters:)`), where an own case's index is the signature's.
	private(set) var ownCaseByKey: [SeamPlacesCaseAssembly.OwnKey: Int]?

	/// Assembles the own cases of the seam's place graph with `parameters`, those of the signature the tree is built from,
	/// so that a hole of the tree is read by its case (`ownCase(ofHole:at:)`) rather than by its path. Only for a tree built
	/// for its seam's emission with the places from facts (`NodeRecordsObservation.assemblesPlacesFromFacts`): there the
	/// signature's places are the facts', whose case indices these are, and the signature passes have reported their
	/// errors, so that every hole of a case emits as each of its sites does. The fills of the emitted trees are validated
	/// after (`DependencyTreeGenerator.validateFills`): where a fill's place is in a case both of a seam's root enums
	/// reach, a site the signature holds no hole for at its path reads its case's hole, and the error is the walk's.
	mutating func assemblingOwnCases(parameters: [SeamSignature.Parameter]) {
		let drafts = SeamPlacesDrafts(world: world)
		ownCaseByKey = drafts.assembledLevels(parameters: parameters, solvesCycleFunctionParameters: true).cases(of: drafts).ownCaseByKey
	}

	/// The index of the own case that holds the hole of `property` the generator at `cursor` builds, by the family the
	/// cursor carries or the hole's own `Sendable` wrapper, as the facts place a hole
	/// (`SeamPlacesCaseAssembly.PlacesInTreeFold`); `nil` where no own case was assembled for the tree.
	func ownCase(ofHole property: Property, at cursor: SeamPlacesCursor) -> Int? {
		ownCaseByKey?[SeamPlacesCaseAssembly.OwnKey(declaration: world.declaration(of: cursor.level.variant), edge: cursor.level.edge, isSendable: cursor.isInSendableFunction || property.propertyType.isSendable)]
	}

	/// The cursor of the seam's root.
	var rootCursor: SeamPlacesCursor {
		let root = world.rootVariant(0)
		return SeamPlacesCursor(level: SeamPlacesLevelID(variant: root, edge: SeamPlacesLevelID.seamRootTop), variant: root)
	}

	/// The cursor of the generator `step` builds from the one at `cursor`, or `nil` where no edge of `cursor`'s variant
	/// takes the step, or two do.
	func cursor(after step: SeamPlacesRouteStep, from cursor: SeamPlacesCursor) -> SeamPlacesCursor? {
		let declaration = world.declaration(of: cursor.variant)
		guard let edge = edgeByStep[StepKey(declaration: declaration, step: step)], edge >= 0 else { return nil }
		let callees = world.calls(of: cursor.variant)
		let callee = callees[callees.startIndex + Int(edge)]
		return SeamPlacesCursor(
			level: SeamPlacesLevelID(variant: cursor.variant, edge: edge),
			variant: callee,
			isInSendableFunction: cursor.isInSendableFunction
				|| edgeOpensSendableFunction[world.graph.edgeOffset(of: Int(declaration)) + Int(edge)]
				|| world.isMadeSendableByClosingCall(callee),
		)
	}
}
