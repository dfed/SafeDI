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
/// A call makes all its fills where it is, so inside any of them each is made already. The inside of a call's fills is
/// therefore a node of its own between the call and its fills, and the fill of a key one between the calls that pass it and
/// the type that fills the place. A fill encloses a declaration on every way where its node dominates the declaration, or
/// where the inside of one call that passes it does. A declaration that two calls lead to, each through other fills than
/// the other's, is not found: its call is then judged for a fill made already, which reads more and finds the same.
///
/// So no declaration holds a set of keys, which each call would copy from the call around it: the answer is a search among
/// the ranges of the calls that pass the key, in the tree of dominators. The dominators are found as Lengauer and Tarjan's
/// "A Fast Algorithm for Finding Dominators in a Flowgraph" finds them, in steps that grow with the edges times the
/// logarithm of the nodes, whatever the calls inside one another. It is held while the fills of one set of starts are
/// judged, and grows with the declarations and the fills their calls pass.
struct FillsEnclosingOnEveryWay {
	/// Walks what `starts` reach in `world`, each declaration, the inside of each call's fills and each fill's key once.
	init(from starts: [DeclarationID], in world: some FillJudgeWorld, work: inout Int) {
		// The nodes are numbered as a depth-first walk first meets them, the entry above every start being node 0.
		// Kept for the declarations met alone: a run that reports findings makes this once for each root of the module.
		var numberByDeclaration = [DeclarationID: Int]()
		var numberOfInsideByCall = [DeclarationID: Int]()
		var numberByFillTargetByKey = [String: [DeclarationID: Int]]()
		var parents = [0]
		var predecessors = [[Int]()]
		// The nodes that enclose what is built in the fill of a key: the fill's own, and the inside of each call that passes it.
		var enclosingNumbersByFillTargetByKey = [String: [DeclarationID: [Int]]]()
		var pending = starts.reversed().map { (node: Node.declaration($0), metFrom: 0) }
		while let (node, metFrom) = pending.popLast() {
			work += 1
			let numberMetBefore = switch node {
			case let .declaration(declaration):
				numberByDeclaration[declaration]
			case let .insideFills(call):
				numberOfInsideByCall[call]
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
				numberByDeclaration[declaration] = number
				let fillCount = world.fillIndices(ofEdgesIn: world.edges(from: declaration).indices).count
				targets = world.edges(from: declaration).dropLast(fillCount).filter { !world.isLeaf($0) }.map(Node.declaration)
					+ (fillCount > 0 ? [.insideFills(of: declaration)] : [])
			case let .insideFills(call):
				numberOfInsideByCall[call] = number
				let fills = world.reentryFillEdges(of: call)
				for fill in fills {
					enclosingNumbersByFillTargetByKey[fill.key, default: [:]][fill.target, default: []].append(number)
				}
				targets = fills.map { .fill(key: $0.key, target: $0.target) }
			case let .fill(key, target):
				numberByFillTargetByKey[key, default: [:]][target] = number
				enclosingNumbersByFillTargetByKey[key, default: [:]][target, default: []].append(number)
				targets = [.declaration(target)]
			}
			pending += targets.reversed().map { ($0, number) }
		}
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
		placeByDeclaration = numberByDeclaration.mapValues { firstPlace[$0] }
		// Two runs of places are apart or one holds the other, so those no other holds are apart, in the order they begin.
		placesInsideFillsByTargetByKey = enclosingNumbersByFillTargetByKey.mapValues { numbersByTarget in
			numbersByTarget.mapValues { numbers in
				numbers.map { firstPlace[$0]..<(firstPlace[$0] + countBeneath[$0]) }
					.sorted { $0.lowerBound < $1.lowerBound }
					.reduce(into: [Range<Int>]()) { outermost, places in
						if outermost.last.map({ $0.upperBound <= places.lowerBound }) ?? true {
							outermost.append(places)
						}
					}
			}
		}
	}

	/// Whether the fill of `key` whose type is `target` encloses `declaration` on every way to it.
	func fill(ofKey key: String, target: DeclarationID, encloses declaration: DeclarationID) -> Bool {
		guard let places = placesInsideFillsByTargetByKey[key]?[target], let place = placeByDeclaration[declaration] else { return false }
		// The last run that begins no later than the declaration's place is the only one that can hold it.
		var searched = places.startIndex..<places.endIndex
		while !searched.isEmpty {
			let middle = searched.lowerBound + searched.count / 2
			if places[middle].lowerBound <= place {
				searched = (middle + 1)..<searched.upperBound
			} else {
				searched = searched.lowerBound..<middle
			}
		}
		return searched.lowerBound > places.startIndex && places[searched.lowerBound - 1].contains(place)
	}

	private enum Node {
		case declaration(DeclarationID)
		/// What the call `call` builds in any of the fills it passes.
		case insideFills(of: DeclarationID)
		/// What fills the place of a key, by the key and the type that fills it.
		case fill(key: String, target: DeclarationID)
	}

	/// The place of each declaration of the world in a walk of the tree of dominators, `nil` for one the starts do not reach.
	private let placeByDeclaration: [DeclarationID: Int]
	/// The runs of places each fill encloses, by its key and the type that fills the place, each apart from the next, in the
	/// order they begin.
	private let placesInsideFillsByTargetByKey: [String: [DeclarationID: [Range<Int>]]]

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
			// The nodes on the way to the root of the node's tree, each with its ancestor, which is then drawn up to the root.
			var way = [(node: Int, ancestor: Int)]()
			var current = node
			while let ancestor = ancestors[current], ancestors[ancestor] != nil {
				way.append((node: current, ancestor: ancestor))
				current = ancestor
			}
			work += 1 + way.count
			for (lower, ancestor) in way.reversed() {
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
