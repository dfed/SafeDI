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

/// Which builds every way from a declaration of a library's or a public mock's own tree to one of its open places goes through.
///
/// A property that leads to a place only through what fills another library's place, and there only through the type that
/// declares it, further around a cycle, is built before the places beside it (`SiblingOrder.Start.afterSiblings`).
/// `WaysToPlaces` asks for the order the library's code builds in, and
/// `TypeFactsGraph.carrierEdges(of:edgeIsFill:builtTypes:nodeProperties:childProperties:)` for the values the library publishes
/// with each place. Both have to answer alike, or a place hands on a value that isn't built yet, or withholds one that is.
///
/// A property that leads back without a fill keeps its declared order beside the places, as in 2.4.6. The type declared at a
/// place above it may be read a round later, and a public mock publishes the values built before the property to tests that
/// read them, so building the property earlier would take a value away from either. A loop entered as a lazily instantiated
/// property, and again as the constant it stands for, is the exception: 2.4.6 refuses a type at the place that reads the
/// property there, and both callers build the property before the places without asking here.
///
/// It turns the ways around, so that they lead from the places, and finds the dominators of each build once. The declarations
/// that build one type for one property count as one build, since a call of a library builds a type of the cycle under a
/// declaration of its own. The builds of one type for two properties stay apart: a type that opens itself again, beside a place
/// of its own, reaches that place without the first build, so its builder and the place keep their declared order. The work
/// grows with the declarations and the ways between them.
struct BuildsOnEveryWayToPlaces {
	/// - Parameters:
	///   - sources: For each declaration, those a way leads from, without the ways that close a cycle on every build.
	///   - sourcesOutsideFills: The same without the ways to what fills a place of another library.
	///   - build: The type a declaration builds and the property it builds it for; `nil` for an open place.
	init<Build: Hashable>(sources: [[Int]], sourcesOutsideFills: [[Int]], build: (Int) -> Build?) {
		// Without a fill, no property is built before the places beside it.
		guard zip(sources, sourcesOutsideFills).contains(where: { $0.count > $1.count }) else {
			indices = []
			leadsToPlaceOutsideFills = []
			dominatorTree = nil
			return
		}
		var buildIndices = [Build: Int]()
		let indices = sources.indices.map { declaration in
			guard let build = build(declaration) else { return Self.places }
			let index = buildIndices[build] ?? buildIndices.count + 1
			buildIndices[build] = index
			return index
		}
		var turned = [[Int]](repeating: [], count: buildIndices.count + 1)
		for (target, sources) in sources.enumerated() {
			turned[indices[target]] += sources.map { indices[$0] }
		}
		var leadsToPlaceOutsideFills = [Bool](repeating: false, count: sources.count)
		var toVisit = indices.indices.filter { indices[$0] == Self.places }
		while let declaration = toVisit.popLast() {
			if !leadsToPlaceOutsideFills[declaration] {
				leadsToPlaceOutsideFills[declaration] = true
				toVisit += sourcesOutsideFills[declaration]
			}
		}
		self.indices = indices
		self.leadsToPlaceOutsideFills = leadsToPlaceOutsideFills
		dominatorTree = DominatorTree(
			immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: turned.count, root: Self.places, successors: turned),
			root: Self.places,
		)
		GenerationWork.record(sources.count + turned.lazy.map(\.count).reduce(0, +), by: .findingBuildsOnEveryWayToPlaces)
	}

	/// Whether `declaration` leads to a place, only through a fill, and every way there goes through the build of `passed`.
	func everyWay(from declaration: Int, passes passed: Int) -> Bool {
		guard let dominatorTree, !leadsToPlaceOutsideFills[declaration] else { return false }
		return dominatorTree.dominates(indices[passed], indices[declaration])
	}

	/// The index all open places share.
	private static let places = 0

	/// The index of the build each declaration is.
	private let indices: [Int]
	/// Whether each declaration is a place or leads to one without a fill.
	private let leadsToPlaceOutsideFills: [Bool]
	/// The builds on every way from the open places, by their indices; `nil` without a fill.
	private let dominatorTree: DominatorTree?
}
