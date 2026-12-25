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

/// Which types every way from a declaration of a library's own tree to one of its open places goes through.
///
/// A property that leads to a place only through the type that declares it, further around a cycle, is built before the places
/// beside it (`SiblingOrder.Start.afterSiblings`). `WaysToPlaces` asks for the order the library's code builds in, and
/// `TypeFactsGraph.carrierEdges(of:edgeIsFill:builtTypes:nodeProperties:childProperties:)` for the values the library publishes
/// with each place. Both have to answer alike, or a place hands on a value that isn't built yet, or withholds one that is.
///
/// It turns the ways around, so that they lead from the places, and finds the dominators of each type once. The declarations of
/// one type count as one, since a call of a library builds a type of the cycle under a declaration of its own. The work grows
/// with the declarations and the ways between them.
struct TypesOnEveryWayToPlaces {
	/// - Parameters:
	///   - sources: For each declaration, those a way leads from, without the ways that close a cycle on every build.
	///   - builtType: The type a declaration builds; `nil` for an open place.
	init<BuiltType: Hashable>(sources: [[Int]], builtType: (Int) -> BuiltType?) {
		var typeIndices = [BuiltType: Int]()
		let indices = sources.indices.map { declaration in
			guard let type = builtType(declaration) else { return Self.places }
			let index = typeIndices[type] ?? typeIndices.count + 1
			typeIndices[type] = index
			return index
		}
		var turned = [[Int]](repeating: [], count: typeIndices.count + 1)
		for (target, sources) in sources.enumerated() {
			turned[indices[target]] += sources.map { indices[$0] }
		}
		self.indices = indices
		dominatorTree = DominatorTree(
			immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: turned.count, root: Self.places, successors: turned),
			root: Self.places,
		)
		GenerationWork.record(sources.count + turned.lazy.map(\.count).reduce(0, +), by: .findingTypesOnEveryWayToPlaces)
	}

	/// Whether `declaration` leads to a place, and every way there goes through the type `passed` builds.
	func everyWay(from declaration: Int, passesTypeOf passed: Int) -> Bool {
		dominatorTree.dominates(indices[passed], indices[declaration])
	}

	/// The index all open places share.
	private static let places = 0

	/// The index of the type each declaration builds.
	private let indices: [Int]
	/// The types on every way from the open places, by their indices.
	private let dominatorTree: DominatorTree
}
