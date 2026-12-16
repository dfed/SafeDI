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

/// By vertex of a graph, the last vertex before it that every path from a root to it passes, read for one graph after
/// another over the same vertices: each costs what its edges do, whatever the number of vertices (Lengauer and Tarjan, "A
/// fast algorithm for finding dominators in a flowgraph", 1979, with path compression). Every walk keeps its own stack, so
/// a graph's depth deepens no thread's.
struct NearestDominators {
	init(vertexCount: Int) {
		placeByVertex = [Int](repeating: -1, count: vertexCount)
	}

	/// The vertices some path reaches, in the order a depth first walk from the root reaches them, the root first.
	private(set) var vertices = [Int]()
	/// By the place of each in `vertices`, the place of the last vertex before it on every path, which is an earlier one; the
	/// root's is its own.
	private(set) var placeOfNearest = [Int]()
	/// The steps taken over every graph read.
	private(set) var steps = 0
	/// By vertex, its place in `vertices`, or -1.
	private var placeByVertex: [Int]

	/// The place of `vertex` in `vertices`, or `nil` where no path reaches it.
	func place(of vertex: Int) -> Int? {
		placeByVertex[vertex] < 0 ? nil : placeByVertex[vertex]
	}

	/// The last vertex before `vertex` that every path passes, or `nil` for the root and where no path reaches it.
	func nearest(of vertex: Int) -> Int? {
		place(of: vertex).flatMap { $0 == 0 ? nil : vertices[placeOfNearest[$0]] }
	}

	/// Reads the graph of `edges` from `root`, in place of the last one read.
	mutating func read(from root: Int, along edges: [(from: Int, to: Int)]) {
		for vertex in vertices {
			placeByVertex[vertex] = -1
		}
		steps += vertices.count + edges.count
		// The vertices the edges name, numbered as they are first named, so that nothing here is as long as the graph's
		// vertices.
		var named = [root]
		placeByVertex[root] = 0
		func number(_ vertex: Int) -> Int {
			if placeByVertex[vertex] < 0 {
				placeByVertex[vertex] = named.count
				named.append(vertex)
			}
			return placeByVertex[vertex]
		}
		let numbered = edges.map { (from: number($0.from), to: number($0.to)) }
		for vertex in named {
			placeByVertex[vertex] = -1
		}
		var targets = [[Int]](repeating: [], count: named.count)
		var sources = targets
		for (from, to) in numbered {
			targets[from].append(to)
			sources[to].append(from)
		}
		var placeByNumber = [Int](repeating: -1, count: named.count)
		var reached = [0]
		var parents = [0]
		placeByNumber[0] = 0
		var open = [(number: 0, next: 0)]
		while let (number, next) = open.last {
			guard next < targets[number].count else {
				open.removeLast()
				continue
			}
			open[open.count - 1].next += 1
			let target = targets[number][next]
			guard placeByNumber[target] < 0 else { continue }
			placeByNumber[target] = reached.count
			parents.append(placeByNumber[number])
			reached.append(target)
			open.append((number: target, next: 0))
		}
		var forest = Forest(count: reached.count)
		var nearest = [Int](repeating: 0, count: reached.count)
		var waiting = [[Int]](repeating: [], count: reached.count)
		for place in reached.indices.dropFirst().reversed() {
			for source in sources[reached[place]] where placeByNumber[source] >= 0 {
				steps += 1
				forest.semidominators[place] = min(forest.semidominators[place], forest.semidominators[forest.least(above: placeByNumber[source], steps: &steps)])
			}
			waiting[forest.semidominators[place]].append(place)
			forest.ancestors[place] = parents[place]
			for other in waiting[parents[place]] {
				let least = forest.least(above: other, steps: &steps)
				nearest[other] = forest.semidominators[least] < forest.semidominators[other] ? least : parents[place]
			}
			waiting[parents[place]] = []
		}
		for place in reached.indices.dropFirst() where nearest[place] != forest.semidominators[place] {
			nearest[place] = nearest[nearest[place]]
		}
		vertices = reached.map { named[$0] }
		placeOfNearest = nearest
		for (place, vertex) in vertices.enumerated() {
			placeByVertex[vertex] = place
		}
	}

	/// The forest of vertices already handled, by place (`read(from:along:)`).
	private struct Forest {
		init(count: Int) {
			semidominators = Array(0..<count)
			leasts = semidominators
			ancestors = [Int](repeating: -1, count: count)
		}

		var semidominators: [Int]
		var ancestors: [Int]
		private var leasts: [Int]

		/// The vertex of the least semidominator on the way from `number` up to its tree's root, that root left out.
		mutating func least(above number: Int, steps: inout Int) -> Int {
			var path = [Int]()
			var at = number
			while ancestors[at] >= 0 {
				path.append(at)
				at = ancestors[at]
				steps += 1
			}
			let root = at
			for (position, vertex) in path.enumerated().reversed().dropFirst() {
				let above = path[position + 1]
				if semidominators[leasts[above]] < semidominators[leasts[vertex]] {
					leasts[vertex] = leasts[above]
				}
				ancestors[vertex] = root
			}
			return leasts[number]
		}
	}
}
