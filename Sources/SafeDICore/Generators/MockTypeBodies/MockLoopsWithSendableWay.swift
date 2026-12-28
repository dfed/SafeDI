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

/// The loops of the module's mocks that a `@Sendable` function starts somewhere on the way around. One function builds a type
/// of such a loop in every round, whether or not the round came through that function.
///
/// Made once per module, in one pass over its bodies and their calls, where a mock calls another module's public mock or
/// builds one inline.
struct MockLoopsWithSendableWay: Sendable {
	init(in module: TypeBodies, buildsPlacesInline: Bool) {
		guard buildsPlacesInline || module.bodies.contains(where: { $0.scope.publicMockCall != nil }) else { return }
		var typeByScope = [ObjectIdentifier: Int]()
		let types = module.bodies.map { body in
			typeByScope[ObjectIdentifier(body.scope.identity)] ?? {
				typeByScope[ObjectIdentifier(body.scope.identity)] = typeByScope.count
				return typeByScope.count - 1
			}()
		}
		var children = [Set<Int>](repeating: [], count: typeByScope.count)
		var childrenWithFills = children
		var sendableEdges = [(parent: Int, child: Int)]()
		var sendableEdgesWithFills = [(parent: Int, child: Int)]()
		let startedBySendableBuilderOfCalledMock = Self.bodiesStartedBySendableBuilderOfCalledMock(in: module, types: types)
		for (index, body) in module.bodies.enumerated() {
			let parent = types[index]
			for call in body.calls {
				let child = types[Int(call.body)]
				let isSendableProperty = body.items[Int(call.spot)].property.propertyType.isSendable
				if body.scope.calledBuilders == nil {
					children[parent].insert(child)
					if isSendableProperty {
						sendableEdges.append((parent, child))
					}
				}
				// The body that forms a call's builder is one of the called type's, so the step to it closes no loop.
				if body.scope.calledBuilders == nil || parent != child {
					childrenWithFills[parent].insert(child)
					if isSendableProperty || startedBySendableBuilderOfCalledMock.contains(index) {
						sendableEdgesWithFills.append((parent, child))
					}
				}
			}
		}
		// A loop that closes only where a caller fills a place is none: the called mock decides when to run a fill.
		loopByBody = Self.loopsWithSendableWay(among: children, sendableEdges: sendableEdges, types: types)
		let loopWithFillsByBody = Self.loopsWithSendableWay(among: childrenWithFills, sendableEdges: sendableEdgesWithFills, types: types)
		let bodiesOfLoops = module.bodies.indices.filter { [loopByBody] in
			loopByBody[$0] != nil || module.bodies[$0].isBuiltInFill && loopWithFillsByBody[$0] != nil
		}
		// One body can fill many places, and waits once for all of them.
		var waiting = (bodiesOfLoops + Self.plainFillsOfPlacesBuiltBothWays(in: module, types: types)).filter { bodiesBuiltBothWays.insert($0).inserted }
		var steps = module.bodies.count
		while let index = waiting.popLast() {
			let calls = module.bodies[index].calls
			steps += 1 + calls.count
			for call in calls where bodiesBuiltBothWays.insert(Int(call.body)).inserted {
				waiting.append(Int(call.body))
			}
		}
		GenerationWork.record(steps, by: .findingInlinePlacesOfMockTypes)
	}

	/// Whether one such loop holds the types of both bodies.
	func isLoop(around caller: Int, and called: Int) -> Bool {
		loopByBody.indices.contains(caller) && loopByBody[caller] != nil && loopByBody[caller] == loopByBody[called]
	}

	/// The bodies that one function writes both for a plain round and for one that a `@Sendable` function started: those of a
	/// type of such a loop, in a fill also of a loop that closes only through fills; the plain fills of a place that the called
	/// mock builds both ways; and every body beneath either.
	private(set) var bodiesBuiltBothWays = Set<Int>()

	/// The bodies of a public mock’s call that a `Sendable` builder of the called mock’s own starts: the fills they hand are
	/// built in a `@Sendable` function, though no property of the calling module says so.
	private static func bodiesStartedBySendableBuilderOfCalledMock(in module: TypeBodies, types: [Int]) -> Set<Int> {
		var started = Set<Int>()
		var waiting = [Int]()
		func startBodies(calledBy index: Int, startedBySendableBuilder: Bool) {
			let body = module.bodies[index]
			for call in body.calls where types[Int(call.body)] == types[index] {
				if startedBySendableBuilder || body.items[Int(call.spot)].property.propertyType.isSendable, started.insert(Int(call.body)).inserted {
					waiting.append(Int(call.body))
				}
			}
		}
		for (index, body) in module.bodies.enumerated() where body.scope.calledBuilders != nil {
			startBodies(calledBy: index, startedBySendableBuilder: false)
		}
		while let index = waiting.popLast() {
			startBodies(calledBy: index, startedBySendableBuilder: true)
		}
		GenerationWork.record(started.count, by: .findingInlinePlacesOfMockTypes)
		return started
	}

	/// The fills that a plain call of a public mock hands for a place that a loop of the called mock's own builds in a
	/// `@Sendable` function too, for which the call hands a second fill. Two types that the
	/// called mock builds can each declare a place of one label and type, one built plainly and one in a `@Sendable` function,
	/// and those are two places (`Place`).
	private static func plainFillsOfPlacesBuiltBothWays(in module: TypeBodies, types: [Int]) -> [Int] {
		var plainFills = [(calledType: Int, place: Place, fill: Int)]()
		var placesBuiltInSendableFunctions = [Set<Place>](repeating: [], count: (types.max() ?? -1) + 1)
		// The bodies that form a call's builders are of the called type, and lead from one to the next up to the fills.
		var waiting = module.bodies.indices.filter { module.bodies[$0].scope.calledBuilders != nil && !module.bodies[$0].isSendable }
		var reached = Set(waiting)
		while let index = waiting.popLast() {
			let body = module.bodies[index]
			for call in body.calls {
				let called = Int(call.body)
				if types[called] == types[index] {
					if reached.insert(called).inserted {
						waiting.append(called)
					}
				} else if case let .level(key) = body.kind,
				          let calledBuilders = body.scope.calledBuilders,
				          let level = calledBuilders.enumsByKey[key],
				          level.cases.indices.contains(Int(call.spot)),
				          // All sites of a case are the same property of the type the level describes.
				          let site = level.cases[Int(call.spot)].placeSites.first,
				          let hole = calledBuilders.holeBySite[site]
				{
					let place = Place(holdingType: hole.scopeSeamType, holdingModule: hole.scopeSeamModule, declaringType: hole.ownerType, property: body.items[Int(call.spot)].property)
					if body.isSendable {
						placesBuiltInSendableFunctions[types[index]].insert(place)
					} else {
						plainFills.append((types[index], place, called))
					}
				}
			}
		}
		GenerationWork.record(reached.count, by: .findingInlinePlacesOfMockTypes)
		return plainFills.filter { placesBuiltInSendableFunctions[$0.calledType].contains($0.place) }.map(\.fill)
	}

	/// A place of a called mock: the property of the type that declares it, in the tree of the public mock whose extension
	/// declares what the place's builder takes. The mocks that a called mock calls have places of their own, also where they
	/// build the same type, and their module tells apart types of one name.
	private struct Place: Hashable {
		let holdingType: TypeDescription
		let holdingModule: ModuleIdentity
		let declaringType: TypeDescription
		let property: Property
	}

	/// By body: its type's loop, where one of `sendableEdges` lies on it.
	private static func loopsWithSendableWay(among children: [Set<Int>], sendableEdges: [(parent: Int, child: Int)], types: [Int]) -> [Int?] {
		let loops = ScopeGenerator.stronglyConnectedComponents(of: children)
		let withSendableWay = Set(sendableEdges.lazy.filter { loops[$0.parent] == loops[$0.child] }.map { loops[$0.parent] })
		return types.map { withSendableWay.contains(loops[$0]) ? loops[$0] : nil }
	}

	/// By body: the loop its type is in, by a number that every body of a type of the loop has.
	private var loopByBody = [Int?]()
}
