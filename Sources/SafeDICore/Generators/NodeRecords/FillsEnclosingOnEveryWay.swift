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

/// Which fills enclose a declaration on every way to it from the starts of a walk over a world whose calls each make their
/// own fills (`FillJudgeWorld.makesFillsAtEveryCall`): a fill a call passes is the call's own to judge where some way there
/// lies outside the fills of that key.
///
/// The fill of a key is a node of its own between the calls that pass it and the type that fills the place, so a fill
/// encloses a declaration on every way exactly where its node dominates the declaration. So no declaration holds a set of
/// keys, which each call would copy from the call around it: the answer is a look at two numbers in the tree of
/// dominators. The dominators are found as Lengauer and Tarjan's "A Fast Algorithm for Finding Dominators in a Flowgraph"
/// finds them, in steps that grow with the edges times the logarithm of the nodes, whatever the calls inside one another.
struct FillsEnclosingOnEveryWay {
	/// Walks what `starts` reach in `world`, each declaration and each fill's key once.
	init(from starts: [DeclarationID], in world: some FillJudgeWorld, work: inout Int) {
		// The nodes are numbered as a depth-first walk first meets them, the entry above every start being node 0.
		var numberByDeclaration = [Int?](repeating: nil, count: world.declarationCount)
		var numberByFillTargetByKey = [String: [DeclarationID: Int]]()
		var parents = [0]
		var predecessors = [[Int]()]
		var declarations = [DeclarationID]()
		var pending = starts.reversed().map { (node: Node.declaration($0), metFrom: 0) }
		while let (node, metFrom) = pending.popLast() {
			work += 1
			let numberMetBefore = switch node {
			case let .declaration(declaration):
				numberByDeclaration[Int(declaration)]
			case let .fill(key, target):
				numberByFillTargetByKey[key]?[target]
			}
			if let numberMetBefore {
				predecessors[numberMetBefore].append(metFrom)
				continue
			}
			let number = parents.count
			parents.append(metFrom)
			predecessors.append([metFrom])
			let targets: [Node]
			switch node {
			case let .declaration(declaration):
				numberByDeclaration[Int(declaration)] = number
				declarations.append(declaration)
				let fillEdges = world.reentryFillEdges(of: declaration)
				targets = world.edges(from: declaration).dropLast(fillEdges.count).filter { !world.isLeaf($0) }.map(Node.declaration)
					+ fillEdges.map { Node.fill(key: $0.key, target: $0.target) }
			case let .fill(key, target):
				numberByFillTargetByKey[key, default: [:]][target] = number
				targets = [.declaration(target)]
			}
			pending += targets.reversed().map { ($0, number) }
		}
		self.declarations = declarations
		self.numberByDeclaration = numberByDeclaration
		self.numberByFillTargetByKey = numberByFillTargetByKey
		let immediateDominators = Self.immediateDominators(parents: parents, predecessors: predecessors, work: &work)
		// A node's dominator is numbered before it, so the nodes beneath each are counted from the last, and each node's run of
		// places in the tree of dominators is dealt out from the first.
		var countBeneath = Array(repeating: 1, count: parents.count)
		for number in parents.indices.dropFirst().reversed() {
			countBeneath[immediateDominators[number]] += countBeneath[number]
		}
		var firstPlace = Array(repeating: 0, count: parents.count)
		var nextPlaceBeneath = Array(repeating: 1, count: parents.count)
		for number in parents.indices.dropFirst() {
			let dominator = immediateDominators[number]
			firstPlace[number] = nextPlaceBeneath[dominator]
			nextPlaceBeneath[dominator] += countBeneath[number]
			nextPlaceBeneath[number] = firstPlace[number] + 1
		}
		placesBeneath = zip(firstPlace, countBeneath).map { $0..<($0 + $1) }
	}

	/// The declarations the starts reach, as the walk first meets them.
	let declarations: [DeclarationID]

	/// Whether the fill of `key` whose type is `target` encloses `declaration` on every way to it.
	func fill(ofKey key: String, target: DeclarationID, encloses declaration: DeclarationID) -> Bool {
		guard let fill = numberByFillTargetByKey[key]?[target], let number = numberByDeclaration[Int(declaration)] else { return false }
		return placesBeneath[fill].contains(placesBeneath[number].lowerBound)
	}

	private enum Node {
		case declaration(DeclarationID)
		case fill(key: String, target: DeclarationID)
	}

	/// The number of each declaration of the world, `nil` for one the starts do not reach.
	private let numberByDeclaration: [Int?]
	/// The number of each fill the walk met, by its key and the declaration it builds.
	private let numberByFillTargetByKey: [String: [DeclarationID: Int]]
	/// The places of the nodes each node dominates in a walk of the tree of dominators, its own first, by its number.
	private let placesBeneath: [Range<Int>]

	/// The immediate dominator of each node, numbered as a depth-first walk from node 0 met them, node 0's being itself.
	/// `parents` holds the node the walk met each from.
	private static func immediateDominators(parents: [Int], predecessors: [[Int]], work: inout Int) -> [Int] {
		var semidominators = Array(parents.indices)
		var immediateDominators = Array(repeating: 0, count: parents.count)
		var nodesBySemidominator = Array(repeating: [Int](), count: parents.count)
		// The forest of the nodes handled so far: a node's ancestor in it, `nil` for a root, and the node of the least
		// semidominator on the way there.
		var ancestors = [Int?](repeating: nil, count: parents.count)
		var leastBelowRoot = Array(parents.indices)
		func leastSemidominated(above node: Int) -> Int {
			// The nodes on the way to the root of the node's tree, whose ancestors are then drawn up to it.
			var way = [Int]()
			var current = node
			while let ancestor = ancestors[current], ancestors[ancestor] != nil {
				way.append(current)
				current = ancestor
			}
			work += 1 + way.count
			for lower in way.reversed() {
				guard let ancestor = ancestors[lower] else { continue }
				if semidominators[leastBelowRoot[ancestor]] < semidominators[leastBelowRoot[lower]] {
					leastBelowRoot[lower] = leastBelowRoot[ancestor]
				}
				ancestors[lower] = ancestors[ancestor]
			}
			return leastBelowRoot[node]
		}
		for node in parents.indices.dropFirst().reversed() {
			for predecessor in predecessors[node] {
				semidominators[node] = min(semidominators[node], semidominators[leastSemidominated(above: predecessor)])
			}
			nodesBySemidominator[semidominators[node]].append(node)
			let parent = parents[node]
			ancestors[node] = parent
			for semidominated in nodesBySemidominator[parent] {
				let least = leastSemidominated(above: semidominated)
				immediateDominators[semidominated] = semidominators[least] < semidominators[semidominated] ? least : parent
			}
			nodesBySemidominator[parent] = []
		}
		for node in parents.indices.dropFirst() where immediateDominators[node] != semidominators[node] {
			immediateDominators[node] = immediateDominators[immediateDominators[node]]
		}
		return immediateDominators
	}
}

/// The keys of the fills that enclose a step of the fill judge's walk.
struct EnclosingFillKeys: Equatable {
	/// The keys the walk lists itself.
	var listed = Set<String>()
	/// The fills that enclose a declaration on every way to it, referred to and never listed.
	var onEveryWay: (fills: FillsEnclosingOnEveryWay, declaration: DeclarationID)?

	/// Whether the fill `fillEdge` leads to is among them.
	func contains(_ fillEdge: TypeFactsGraph.ReentryFillEdge) -> Bool {
		listed.contains(fillEdge.key) || onEveryWay.map { $0.fills.fill(ofKey: fillEdge.key, target: fillEdge.target, encloses: $0.declaration) } == true
	}

	/// These and the keys of `fillEdges`, a call's.
	func inside(_ fillEdges: [TypeFactsGraph.ReentryFillEdge]) -> EnclosingFillKeys {
		EnclosingFillKeys(listed: listed.union(fillEdges.map(\.key)), onEveryWay: onEveryWay)
	}

	static func == (first: EnclosingFillKeys, second: EnclosingFillKeys) -> Bool {
		first.onEveryWay?.declaration == second.onEveryWay?.declaration && first.listed == second.listed
	}
}
