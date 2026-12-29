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

/// Which builds every way from a declaration of a library's own tree to one of its open places goes through.
///
/// A property that leads to a place only through what fills another library's place, and there only through the type that
/// declares it, further around a cycle, is built before the places beside it (`SiblingOrder.Start.afterSiblings`).
/// `TypeFactsGraph.carrierEdges(of:forMockGeneration:edgeIsFill:builtTypes:nodeProperties:childProperties:)` asks, for the values
/// the library publishes with each place. The library's code builds in the same order (`TypeFactsGraph.propertiesStartingLast(in:)`),
/// so no place hands on a value that isn't built yet, or withholds one that is.
///
/// A property that leads back without a fill keeps its declared order beside the places, as in 2.4.6. The type declared at a
/// place above it may be read a round later, so building the property earlier would take a value away. A type that fills
/// another library’s place anywhere in the tree builds the property first on every way to it, so also where one way back to
/// it goes through no fill: its body builds in one order. A loop that a library enters as a lazily instantiated property, and
/// again as the constant it stands for, is the exception: 2.4.6 refuses a type at the place that reads the property there,
/// and both callers build the property before the places without asking here.
///
/// No mock asks: a public mock publishes the values built before a property to tests that read them, so its properties keep
/// the order 2.4.6 builds them in, also where the way goes through a fill (`TypeFactsGraph.declarationsByValue`).
///
/// The declarations that build one type for one property count as one build, since a call of a library builds a type of the
/// cycle under a declaration of its own. So do those that build it for two properties, where the library also enters the cycle
/// beyond that type: each entry then shows another part of the cycle, and only together do they show that every way comes back
/// to the type. 2.4.6 builds the property first there too, unless the library declares that entry before the others. Where the
/// library enters the cycle at that type alone, for another property than the cycle does, the property and the place keep
/// their declared order, as in 2.4.6.
///
/// It turns the ways around, so that they lead from the places, and finds the dominators of each build once. The work grows
/// with the declarations and the ways between them.
struct BuildsOnEveryWayToPlaces {
	/// What a declaration builds: a type, for a property.
	struct Build<BuiltType: Hashable, BuiltProperty: Hashable>: Hashable {
		let type: BuiltType
		let property: BuiltProperty
	}

	/// - Parameters:
	///   - roots: The declarations no way leads to, which a tree starts with.
	///   - sources: For each declaration, those a way leads from, without the ways that close a cycle on every build.
	///   - sourcesOutsideFills: The same without the ways to what fills a place of another library.
	///   - build: The type a declaration builds and the property it builds it for; `nil` for an open place.
	init(
		roots: [Int],
		sources: [[Int]],
		sourcesOutsideFills: [[Int]],
		build: (Int) -> Build<some Hashable, some Hashable>?,
	) {
		// Without a fill, no property is built before the places beside it.
		guard zip(sources, sourcesOutsideFills).contains(where: { $0.count > $1.count }) else {
			leadsToPlaceOutsideFills = []
			buildsFillingType = []
			waysByProperty = nil
			waysByType = nil
			return
		}
		let builds = sources.indices.map(build)
		var leadsToPlaceOutsideFills = [Bool](repeating: false, count: sources.count)
		var toVisit = builds.indices.filter { builds[$0] == nil }
		while let declaration = toVisit.popLast() {
			if !leadsToPlaceOutsideFills[declaration] {
				leadsToPlaceOutsideFills[declaration] = true
				toVisit += sourcesOutsideFills[declaration]
			}
		}
		self.leadsToPlaceOutsideFills = leadsToPlaceOutsideFills
		let fillingTypes = Set(sources.indices.lazy.filter { sources[$0].count > sourcesOutsideFills[$0].count }.compactMap { builds[$0]?.type })
		buildsFillingType = builds.map { build in build.map { fillingTypes.contains($0.type) } == true }
		let propertyIndices = Self.indices(of: builds)
		let typeIndices = Self.indices(of: builds.map { $0?.type })
		let waysByProperty = WaysFromPlaces(sources: sources, indices: propertyIndices.byDeclaration, count: propertyIndices.count)
		self.waysByProperty = waysByProperty
		if typeIndices.count == propertyIndices.count {
			// No type is built for two properties.
			waysByType = nil
		} else {
			var successors = [[Int]](repeating: [], count: typeIndices.count)
			successors[Self.places] = roots.map { typeIndices.byDeclaration[$0] }
			for (target, sources) in sources.enumerated() where builds[target] != nil {
				for source in sources {
					successors[typeIndices.byDeclaration[source]].append(typeIndices.byDeclaration[target])
				}
			}
			GenerationWork.record(roots.count + successors.lazy.map(\.count).reduce(0, +), by: .findingBuildsOnEveryWayToPlaces)
			waysByType = (
				fromPlaces: WaysFromPlaces(sources: sources, indices: typeIndices.byDeclaration, count: typeIndices.count),
				// The index that stands for the places in the ways turned around stands here for what is above the roots.
				fromRoots: DominatorTree(
					immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: successors.count, root: Self.places, successors: successors),
					root: Self.places,
				),
			)
		}
	}

	/// Whether every way from `declaration` to a place goes through the build of `passed`, and `declaration` leads to a place
	/// only through a fill, or `passed` builds a type that fills a place of another library somewhere.
	func everyWay(from declaration: Int, passes passed: Int) -> Bool {
		guard let waysByProperty, !leadsToPlaceOutsideFills[declaration] || buildsFillingType[passed] else { return false }
		if waysByProperty.everyWay(from: declaration, passes: passed) {
			return true
		} else if let waysByType {
			let indices = waysByType.fromPlaces.indices
			return waysByType.fromPlaces.everyWay(from: declaration, passes: passed)
				&& !waysByType.fromRoots.dominates(indices[passed], indices[declaration])
		} else {
			return false
		}
	}

	/// The ways turned around, and the builds on every way from the open places.
	private struct WaysFromPlaces {
		init(sources: [[Int]], indices: [Int], count: Int) {
			var turned = [[Int]](repeating: [], count: count)
			for (target, sources) in sources.enumerated() {
				turned[indices[target]] += sources.map { indices[$0] }
			}
			self.indices = indices
			dominatorTree = DominatorTree(
				immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: count, root: places, successors: turned),
				root: places,
			)
			GenerationWork.record(sources.count + turned.lazy.map(\.count).reduce(0, +), by: .findingBuildsOnEveryWayToPlaces)
		}

		/// The index of the build each declaration is.
		let indices: [Int]
		private let dominatorTree: DominatorTree

		func everyWay(from declaration: Int, passes passed: Int) -> Bool {
			dominatorTree.dominates(indices[passed], indices[declaration])
		}
	}

	/// The index of the build each declaration is, `places` for an open place, and how many indices there are.
	private static func indices<Key: Hashable>(of keys: [Key?]) -> (byDeclaration: [Int], count: Int) {
		var indicesByKey = [Key: Int]()
		let byDeclaration = keys.map { key in
			guard let key else { return places }
			let index = indicesByKey[key] ?? indicesByKey.count + 1
			indicesByKey[key] = index
			return index
		}
		return (byDeclaration, indicesByKey.count + 1)
	}

	/// The index all open places share.
	private static let places = 0

	/// Whether each declaration is a place or leads to one without a fill.
	private let leadsToPlaceOutsideFills: [Bool]
	/// Whether each declaration builds a type that fills a place of another library, there or elsewhere in the tree.
	private let buildsFillingType: [Bool]
	/// The ways with the declarations of one type for one property as one build; `nil` without a fill.
	private let waysByProperty: WaysFromPlaces?
	/// The ways with all declarations of one type as one build, turned around and as they lead from the roots; `nil` where no
	/// type is built for two properties.
	private let waysByType: (fromPlaces: WaysFromPlaces, fromRoots: DominatorTree)?
}

extension BuildsOnEveryWayToPlaces.Build: Sendable where BuiltType: Sendable, BuiltProperty: Sendable {}
