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

/// Some of a list of things, by their positions in it, a bit for each.
struct PositionSet: Hashable, Sendable {
	init(count: Int, containing position: Int? = nil) {
		words = [UInt64](repeating: 0, count: (count + 63) / 64)
		if let position {
			insert(position)
		}
	}

	private(set) var words: [UInt64]

	var isEmpty: Bool {
		words.allSatisfy { $0 == 0 }
	}

	mutating func insert(_ position: Int) {
		words[position / 64] |= 1 << UInt64(position % 64)
	}

	/// The same positions in a list of `count` things, which begins with this one’s.
	func widened(toCount count: Int) -> PositionSet {
		var widened = PositionSet(count: count)
		widened.words.replaceSubrange(words.indices, with: words)
		return widened
	}

	mutating func formUnion(_ other: PositionSet) {
		for index in words.indices {
			words[index] |= other.words[index]
		}
	}

	func union(_ other: PositionSet) -> PositionSet {
		combined(with: other) { $0 | $1 }
	}

	func intersection(_ other: PositionSet) -> PositionSet {
		combined(with: other) { $0 & $1 }
	}

	func subtracting(_ other: PositionSet) -> PositionSet {
		combined(with: other) { $0 & ~$1 }
	}

	func contains(_ position: Int) -> Bool {
		words[position / 64] & (1 << UInt64(position % 64)) != 0
	}

	func intersects(_ other: PositionSet) -> Bool {
		zip(words, other.words).contains { $0 & $1 != 0 }
	}

	/// By node: the union of its own set in `sets` and those of every node that `arrows` lead to from it.
	static func unions(of sets: [PositionSet], reachedBy arrows: [Set<Int>], startingWith empty: PositionSet, countedAs step: GenerationWork.Step = .findingMockValuesAnsweredApart) -> [PositionSet] {
		GenerationWork.record(arrows.reduce(arrows.count) { $0 + $1.count } * empty.words.count, by: step)
		let componentByNode = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		// Tarjan’s algorithm finishes a component after every component it reaches.
		var sets = sets
		var nodesByComponent = [Int: [Int]]()
		for (node, component) in componentByNode.enumerated() {
			nodesByComponent[component, default: []].append(node)
		}
		for component in 0..<nodesByComponent.count {
			let nodes = nodesByComponent[component, default: []]
			var union = empty
			for node in nodes {
				union.formUnion(sets[node])
				for target in arrows[node] where componentByNode[target] != component {
					union.formUnion(sets[target])
				}
			}
			for node in nodes {
				sets[node] = union
			}
		}
		return sets
	}

	private func combined(with other: PositionSet, by combine: (UInt64, UInt64) -> UInt64) -> PositionSet {
		var combined = self
		for index in words.indices {
			combined.words[index] = combine(words[index], other.words[index])
		}
		return combined
	}
}
