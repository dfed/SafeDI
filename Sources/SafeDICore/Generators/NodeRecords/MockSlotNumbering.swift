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

/// The number each slot of a mock world's cycles is entered under (`entering(N, …)`), decided by the shape of what the
/// slot's component reaches alone, so that every world that reaches a component numbers its slots alike, and no type
/// name, label or file moves a number: the rename-invariance oracle reverses all three.
///
/// A component's slots take the numbers from its offset, which is past every number a component it reaches takes, so
/// that two components on one path never share a number, while two that no path joins may. Inside a component, the
/// slots are numbered in the order a depth-first walk first reaches them, taking each declaration's edges in the order
/// its type declares its properties, from the one declaration of the component whose shape no other declaration of it
/// shares, the first by rank where several do. A shape is read in rounds, each from the last: whether the declaration
/// holds a slot, where its edges lead, inside the component or to the extent of a component it reaches, and the shapes
/// of the declarations of the component that lead to it, ranked by comparing these, never by a name or a declaration's
/// place in the world. Where no declaration's shape is its own after `refinementRoundLimit` rounds, the component is
/// symmetric: its slots take the numbers of its range in the order the world's own walk reached them, which can differ
/// between worlds, while every other component keeps the numbers its shape gives it. A world one slot of which is held
/// by declarations of two components, such as a value twin off the cycle its lazy twin is on, keeps the numbers of its
/// own walk throughout (`numbers(slotCount:slotIndexByDeclaration:in:stepCount:)` returns `nil`): the component above
/// would enter a number of the one beneath, which a component beside that one can take too.
///
/// Work: per component that holds a slot, at most `refinementRoundLimit` rounds, each sorting its declarations' shapes,
/// which hold an entry per edge: the world's declarations and edges times a constant and a logarithm, counted in
/// `stepCount`. Memory: a few entries per declaration and per edge, until it returns.
enum MockSlotNumbering {
	/// The rounds a component's shapes are refined in before it counts as symmetric.
	static let refinementRoundLimit = 8

	/// The number of each slot, by its position in the world's slots, or `nil` where the world keeps the numbers of its
	/// own walk.
	static func numbers(slotCount: Int, slotIndexByDeclaration: [Int32], in world: some NodeRecordWorldCounts & NodeRecordVariantFacts & NodeRecordCycleFacts, stepCount: inout Int) -> [Int32]? {
		guard slotCount > 0 else { return [] }
		let declarations = 0..<Int32(world.declarationCount)
		var componentCount = 0
		for declaration in declarations {
			componentCount = max(componentCount, Int(world.component(of: declaration)) + 1)
		}
		var declarationsByComponent = [[Int32]](repeating: [], count: componentCount)
		for declaration in declarations {
			declarationsByComponent[Int(world.component(of: declaration))].append(declaration)
		}
		var componentBySlot = [Int32](repeating: -1, count: slotCount)
		for declaration in declarations where slotIndexByDeclaration[Int(declaration)] >= 0 {
			let slot = Int(slotIndexByDeclaration[Int(declaration)])
			let component = world.component(of: declaration)
			guard componentBySlot[slot] < 0 || componentBySlot[slot] == component else { return nil }
			componentBySlot[slot] = component
		}
		var numbers = [Int32](repeating: -1, count: slotCount)
		// Past every number of the component and of each component it reaches.
		var extentByComponent = [Int32](repeating: 0, count: componentCount)
		var positionByDeclaration = [Int32](repeating: -1, count: world.declarationCount)
		for (component, componentDeclarations) in declarationsByComponent.enumerated() {
			var offset: Int32 = 0
			// A component numbered after this one is reached only along a re-entered fill (`OrderedGraph.isReenteredFill`),
			// which builds nothing again, so enters no place.
			for declaration in componentDeclarations {
				for target in world.edges(from: declaration) where world.component(of: target) < component {
					stepCount += 1
					offset = max(offset, extentByComponent[Int(world.component(of: target))])
				}
			}
			let order = slotsInOrder(of: componentDeclarations, component: Int32(component), slotIndexByDeclaration: slotIndexByDeclaration, extentByComponent: extentByComponent, positionByDeclaration: &positionByDeclaration, in: world, stepCount: &stepCount)
			for (position, slot) in order.enumerated() {
				numbers[Int(slot)] = offset + Int32(position)
			}
			extentByComponent[component] = offset + Int32(order.count)
		}
		return numbers
	}

	/// The component's slots in the order the walk from its declaration of a shape of its own first reaches them, or, where
	/// it has none, in the order the world's own walk reached them.
	private static func slotsInOrder(of declarations: [Int32], component: Int32, slotIndexByDeclaration: [Int32], extentByComponent: [Int32], positionByDeclaration: inout [Int32], in world: some NodeRecordVariantFacts & NodeRecordCycleFacts, stepCount: inout Int) -> [Int32] {
		guard declarations.contains(where: { slotIndexByDeclaration[Int($0)] >= 0 }) else { return [] }
		for (position, declaration) in declarations.enumerated() {
			positionByDeclaration[Int(declaration)] = Int32(position)
		}
		// Each edge as the position of its target inside the component, or, out of it, as `-1 - extent` of the component it
		// leads to, which no position is, or as `Int32.min` for a component numbered after this one, reached only along a
		// re-entered fill, which no extent's code is.
		let edges = declarations.map { declaration in
			world.edges(from: declaration).map { target in
				let targetComponent = world.component(of: target)
				guard targetComponent != component else { return positionByDeclaration[Int(target)] }
				return targetComponent < component ? -1 - extentByComponent[Int(targetComponent)] : Int32.min
			}
		}
		var sources = [[Int32]](repeating: [], count: declarations.count)
		for (position, targets) in edges.enumerated() {
			for target in targets where target >= 0 {
				sources[Int(target)].append(Int32(position))
			}
		}
		// The first round reads no position, which follows where the world entered the component: an edge inside it is
		// `Int32.max`, which no extent's code is.
		var shapes = declarations.indices.map { position in
			[slotIndexByDeclaration[Int(declarations[position])] >= 0 ? 1 : 0, Int32(sources[position].count)] + edges[position].map { $0 >= 0 ? Int32.max : $0 }
		}
		var ranks = ranked(shapes, stepCount: &stepCount)
		var rankCount = Set(ranks).count
		var round = 1
		while round < refinementRoundLimit, rankCount < declarations.count {
			shapes = declarations.indices.map { position in
				var shape = [ranks[position]]
				for target in edges[position] {
					shape.append(target >= 0 ? ranks[Int(target)] : target)
				}
				shape.append(contentsOf: sources[position].map { ranks[Int($0)] }.sorted())
				return shape
			}
			ranks = ranked(shapes, stepCount: &stepCount)
			let nextRankCount = Set(ranks).count
			guard nextRankCount > rankCount else { break }
			rankCount = nextRankCount
			round += 1
		}
		var declarationsByRank = [Int32: Int](minimumCapacity: rankCount)
		for rank in ranks {
			declarationsByRank[rank, default: 0] += 1
		}
		guard let start = ranks.indices.filter({ declarationsByRank[ranks[$0]] == 1 }).min(by: { ranks[$0] < ranks[$1] }) else {
			return Set(declarations.lazy.map { slotIndexByDeclaration[Int($0)] }.filter { $0 >= 0 }).sorted()
		}
		// A depth-first walk on an explicit stack, each declaration's edges in order.
		var order = [Int32]()
		var isOrdered = Set<Int32>()
		var isReached = [Bool](repeating: false, count: declarations.count)
		var stack = [(position: Int, nextEdge: Int)]()
		func reach(_ position: Int) {
			isReached[position] = true
			let slot = slotIndexByDeclaration[Int(declarations[position])]
			if slot >= 0, isOrdered.insert(slot).inserted {
				order.append(slot)
			}
			stack.append((position, 0))
		}
		reach(start)
		while let frame = stack.last {
			stepCount += 1
			if frame.nextEdge < edges[frame.position].count {
				stack[stack.count - 1].nextEdge += 1
				let target = edges[frame.position][frame.nextEdge]
				if target >= 0, !isReached[Int(target)] {
					reach(Int(target))
				}
			} else {
				stack.removeLast()
			}
		}
		return order
	}

	/// Each shape's rank among the distinct shapes, in the order arrays of integers compare.
	private static func ranked(_ shapes: [[Int32]], stepCount: inout Int) -> [Int32] {
		let sortedPositions = shapes.indices.sorted { shapes[$0].lexicographicallyPrecedes(shapes[$1]) }
		var ranks = [Int32](repeating: 0, count: shapes.count)
		var rank: Int32 = 0
		for (index, position) in sortedPositions.enumerated() {
			stepCount += shapes[position].count
			if index > 0, shapes[sortedPositions[index - 1]] != shapes[position] {
				rank += 1
			}
			ranks[position] = rank
		}
		return ranks
	}
}
