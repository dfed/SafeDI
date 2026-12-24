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

/// The ways that lead through a library's types to the places a call of the library passes builders for, worked out from
/// the types' own declarations. A library's file lists each place once, by the first way its tree reaches it, so what names
/// or draws the other ways reads them here: an error, which names the shortest, and the DOT graph, which draws every one.
struct SeamPlaceWays {
	/// - Parameters:
	///   - instantiables: The declarations the calling module sees, by each type they fulfill.
	///   - viewInstantiablesByModuleName: The declarations it reads only through another module's view, by module, which a
	///     way may lead through.
	init(instantiables: [TypeDescription: Instantiable], viewInstantiablesByModuleName: [String: [Instantiable]]) {
		self.instantiables = instantiables
		var viewInstantiableByType = [TypeDescription: Instantiable]()
		for instantiable in viewInstantiablesByModuleName.sorted(by: { $0.key < $1.key }).flatMap(\.value) where !instantiable.mockOnly {
			for type in instantiable.instantiableTypes where viewInstantiableByType[type] == nil {
				viewInstantiableByType[type] = instantiable
			}
		}
		self.viewInstantiableByType = viewInstantiableByType
	}

	/// The types on the shortest way from `seamType` to the place of `hole`, `seamType` left out and the place's owner last,
	/// the first in declaration order among equally short ones, and whether another way leads there; `nil` where the types
	/// the module reads lead to no such place. A loop that leads from the owner back up the way is no other way. Work: each
	/// type once, and each once more for the question whether there is another way.
	func shortestWay(from seamType: TypeDescription, to hole: SeamSignature.Hole) -> (types: [TypeDescription], isOnlyWay: Bool)? {
		let start = Stop(type: seamType, seamType: seamType)
		let end = Stop(type: hole.ownerType, seamType: hole.scopeSeamType)
		var stepBefore = [Stop: Stop]()
		var stepsByStop = [Stop: [Stop]]()
		var visited: Set = [start]
		var pending = [start]
		var next = 0
		while next < pending.count {
			let stop = pending[next]
			next += 1
			let steps = steps(from: stop).compactMap { $0.isPlace(of: hole) ? nil : $0.stop }
			stepsByStop[stop] = steps
			for step in steps where visited.insert(step).inserted {
				stepBefore[step] = stop
				pending.append(step)
			}
		}
		guard visited.contains(end) else { return nil }
		var way = [end]
		while let before = way.last.flatMap({ stepBefore[$0] }) {
			way.append(before)
		}
		way.reverse()
		return (way.dropFirst().map(\.type), !leavesAndComesBack(way, stepsByStop: stepsByStop))
	}

	/// How many ways lead from `seamType` to the place of each of `holes`, none of which builds a declaration again inside
	/// itself, where the types the module reads show one, and 1 for a place they don't lead to. One step for each stop of
	/// each way, which grows with the ways: only the DOT graph, which draws a line for each, asks for them.
	func wayCounts(from seamType: TypeDescription, to holes: [SeamSignature.Hole]) -> [Int] {
		var indexByPlace = [Place: Int]()
		for (index, hole) in holes.enumerated() {
			let place = Place(owner: Stop(type: hole.ownerType, seamType: hole.scopeSeamType), property: hole.property)
			if indexByPlace[place] == nil {
				indexByPlace[place] = index
			}
		}
		var counts = [Int](repeating: 0, count: holes.count)
		var pending = [(stop: Stop(type: seamType, seamType: seamType), builtAbove: Set<ScopeGenerator.BuiltDeclaration>())]
		while let (stop, builtAbove) = pending.popLast() {
			for step in steps(from: stop) {
				if let index = indexByPlace[Place(owner: stop, property: step.property)] {
					counts[index] += 1
				} else if let next = step.stop {
					let built = ScopeGenerator.BuiltDeclaration(property: step.property.asValidatedForDependencyCycles, concreteType: next.type)
					if !builtAbove.contains(built) {
						pending.append((next, builtAbove.union([built])))
					}
				}
			}
		}
		return counts.map { max($0, 1) }
	}

	// MARK: Private

	/// A type a way leads through, and the library whose generated initializer builds it.
	private struct Stop: Hashable {
		let type: TypeDescription
		let seamType: TypeDescription
	}

	private struct Place: Hashable {
		let owner: Stop
		let property: Property
	}

	/// One property a type instantiates: the stop it leads to, or `nil` where no type the module reads fulfills it.
	private struct Step {
		let owner: Stop
		let property: Property
		let stop: Stop?

		/// Whether the property is the place `hole` stands for, which the library's caller fills.
		func isPlace(of hole: SeamSignature.Hole) -> Bool {
			property == hole.property && owner.type == hole.ownerType && owner.seamType == hole.scopeSeamType
		}
	}

	private let instantiables: [TypeDescription: Instantiable]
	private let viewInstantiableByType: [TypeDescription: Instantiable]

	private func instantiable(fulfilling type: TypeDescription) -> Instantiable? {
		DependencyTreeGenerator.productionInstantiable(fulfilling: type, in: instantiables) ?? viewInstantiableByType[type]
	}

	/// The properties the type at `stop` instantiates, in declaration order.
	private func steps(from stop: Stop) -> [Step] {
		(instantiable(fulfilling: stop.type)?.dependencies ?? []).compactMap { dependency in
			guard case .instantiated = dependency.source else { return nil }
			return Step(owner: stop, property: dependency.property, stop: instantiable(fulfilling: dependency.asInstantiatedType).map { fulfilling in
				Stop(type: fulfilling.concreteInstantiable, seamType: fulfilling.generatesDependencyTree ? fulfilling.concreteInstantiable : stop.seamType)
			})
		}
	}

	/// Whether a way leaves `way` at one of its stops and comes back to it farther down.
	private func leavesAndComesBack(_ way: [Stop], stepsByStop: [Stop: [Stop]]) -> Bool {
		let positionByStop = Dictionary(way.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
		var visited = Set<Stop>()
		for (position, stop) in way.enumerated() {
			var steps = stepsByStop[stop] ?? []
			// One of the steps to the next stop is the way itself: a second property of its type is another way.
			if position + 1 < way.count, let ownStep = steps.firstIndex(of: way[position + 1]) {
				steps.remove(at: ownStep)
			}
			var pending = steps
			while let next = pending.popLast() {
				if let positionOfNext = positionByStop[next] {
					if positionOfNext > position {
						return true
					}
				} else if visited.insert(next).inserted {
					pending += stepsByStop[next] ?? []
				}
			}
		}
		return false
	}
}
