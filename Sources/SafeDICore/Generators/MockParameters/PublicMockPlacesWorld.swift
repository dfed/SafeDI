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

/// The one world of a module's public mocks that take builders for places of their own trees, from which each mock's
/// builders are shaped (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:planParameters:)`).
///
/// It holds each type once for all the mocks that build it alike (`TypeFactsForms`), so it grows with the types and the
/// mocks, and in a loop with the ways into it. A mock reads its own tree of it, which holds what the mock itself writes.
struct PublicMockPlacesWorld {
	/// The world of the public mocks among `promotedRoots` that hold a place of their own, or `nil` where none does.
	init?(ofPublicMocksAmong promotedRoots: [DependencyTreeGenerator.PromotedMockRoot], recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		let positions = promotedRoots.indices.filter { promotedRoots[$0].instantiable.generateMock == .public && promotedRoots[$0].scopeTreeChecks.holdsOwnHoleSite }
		guard !positions.isEmpty else { return nil }
		let forms = TypeFactsForms(roots: positions.map { promotedRoots[$0].worldRoot }, recordFacts: &recordFacts)
		let walk = TypeFactsWalk(joining: forms, recordFacts: &recordFacts)
		world = TypeFactsGraph(walk: walk, forMockGeneration: true, mockRootNames: MockRootNames(), seeds: nil, recordFacts: &recordFacts)
		GenerationWork.record(world.variantCount, by: .holdingBodiesPublicMocksShare)
		cycleParameters = SeamPlacesCycleParameters(world: world, solvesCycleFunctionParameters: true)
		var treesByRoot = [Int: TypeFactsTree]()
		for (position, tree) in zip(positions, world.trees(ofRootsOf: forms)) {
			treesByRoot[position] = tree
		}
		self.treesByRoot = treesByRoot
		var startsAfterSiblingsByRoot = [Int: [Bool]]()
		for (position, startsAfterSiblings) in zip(positions, forms.startsAfterSiblingsAtRoots) {
			startsAfterSiblingsByRoot[position] = startsAfterSiblings
		}
		self.startsAfterSiblingsByRoot = startsAfterSiblingsByRoot
	}

	/// The world of the one public mock `world` is built for.
	init(ofPublicMockIn world: TypeFactsGraph) {
		self.world = world
		cycleParameters = SeamPlacesCycleParameters(world: world, solvesCycleFunctionParameters: true)
		treesByRoot = [0: world.tree(ofRoot: 0)]
		startsAfterSiblingsByRoot = [:]
	}

	let world: TypeFactsGraph
	/// Solved once, for every mock's nodes and the places its sites are read in.
	let cycleParameters: SeamPlacesCycleParameters
	/// The tree of each mock, by its position among the roots given.
	let treesByRoot: [Int: TypeFactsTree]
	/// Whether each child of the mocked type, in edge order, starts after its siblings that hold no place, by the mock's
	/// position among the roots given.
	let startsAfterSiblingsByRoot: [Int: [Bool]]
}
