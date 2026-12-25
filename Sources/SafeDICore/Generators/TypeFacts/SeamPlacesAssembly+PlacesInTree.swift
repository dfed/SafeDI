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

// The places in each child's tree (`Places.Buildability.placesInTree`) as the assembled graph's case indices, folded once
// per variant and family from the cases beneath each edge: never a walk per declaration. Test only, until the assembled
// graph replaces the walk's under a test switch.

extension SeamPlacesCaseAssembly {
	/// The cases of the places in the tree of each edge's child, by the edge's level and the family its variant's body is
	/// built in there: the edge's own hole and the cases beneath a child it builds in line, each case once. A called seam's
	/// stored graph numbers no case of its own (`TypeFactsPassUp.calledCaseIndex` is always `-1`), so no place a call
	/// passes up is a case here. The variants a loop of in-line calls
	/// joins (where one variant's call builds in line on some routes and closes a cycle on others) reach the same places,
	/// so each strongly connected set of them is folded once, after the sets it reaches.
	struct PlacesInTreeFold {
		init(drafts: SeamPlacesDrafts, cases: SeamPlacesCaseAssembly) {
			self.drafts = drafts
			self.cases = cases
		}

		let drafts: SeamPlacesDrafts
		let cases: SeamPlacesCaseAssembly
		/// The cases beneath each variant of a folded set, so a variant with an index and no entry here stands on the stack.
		private var casesByVariant = TableByKey<VariantKey, [Int]>()
		private var discoveryIndex = TableByKey<VariantKey, Int>()
		private var lowLink = TableByKey<VariantKey, Int>()
		private var stack = [VariantKey]()

		private struct VariantKey: Hashable {
			let variant: VariantID
			let isSendable: Bool
		}

		/// The cases beneath the edge of `level`, in a body built in the `@Sendable` family where `isSendable`.
		mutating func cases(beneath level: SeamPlacesLevelID, isSendable: Bool) -> [Int] {
			let (local, successor) = edge(level, isSendable: isSendable)
			guard let successor else { return local }
			return (local + cases(in: successor)).uniqued()
		}

		/// The cases of the edge of `level` itself, its hole, and the body it builds in line, if any.
		private func edge(_ level: SeamPlacesLevelID, isSendable: Bool) -> (cases: [Int], successor: VariantKey?) {
			let world = drafts.world
			let declaration = world.declaration(of: level.variant)
			let targets = world.edges(from: declaration)
			let target = targets[targets.startIndex + Int(level.edge)]
			let edgeFacts = world.edgeFacts(from: declaration)
			let childIsSendable = isSendable || edgeFacts[edgeFacts.startIndex + Int(level.edge)].opens.opensSendableFunction
			let node = world.graph.nodes[Int(target)]
			var found = [Int]()
			switch node.key.leaf {
			case .hole:
				let isSendableHole = node.property?.propertyType.isSendable ?? false
				if let index = cases.ownCaseByKey[OwnKey(declaration: declaration, edge: level.edge, isSendable: isSendable || isSendableHole)] {
					found.append(index)
				}
				return (found, nil)
			case .alias:
				return (found, nil)
			case .none:
				guard drafts.buildsInLine(level) else { return (found, nil) }
				let callees = world.calls(of: level.variant)
				return (found, VariantKey(variant: callees[callees.startIndex + Int(level.edge)], isSendable: childIsSendable))
			}
		}

		/// The edges of `key`'s variant's body, as indices of its levels.
		private func edges(of key: VariantKey) -> Range<Int32> {
			0..<Int32(drafts.world.edges(from: drafts.world.declaration(of: key.variant)).count)
		}

		/// The cases beneath every edge of a variant's body, folded once per strongly connected set of variants and family.
		private mutating func cases(in key: VariantKey) -> [Int] {
			if let known = casesByVariant[key] {
				return known
			}
			connect(key)
			return casesByVariant[key] ?? []
		}

		/// Tarjan's walk from `start`: numbers each variant it reaches, follows its in-line calls, and folds each set it
		/// closes. An explicit stack keeps the recursive order, so a chain of in-line calls takes no frame per call.
		private mutating func connect(_ start: VariantKey) {
			var frames = [(key: VariantKey, edges: Range<Int32>)]()
			enter(start, frames: &frames)
			while let frame = frames.last {
				guard let edge = frame.edges.first else {
					frames.removeLast()
					foldSet(closedAt: frame.key)
					if let parent = frames.last {
						lowLink.setValue(min(lowLink[parent.key] ?? 0, lowLink[frame.key] ?? 0), for: parent.key)
					}
					continue
				}
				frames[frames.count - 1].edges = frame.edges.dropFirst()
				guard let successor = self.edge(SeamPlacesLevelID(variant: frame.key.variant, edge: edge), isSendable: frame.key.isSendable).successor else { continue }
				if let successorIndex = discoveryIndex[successor] {
					if casesByVariant[successor] == nil {
						lowLink.setValue(min(lowLink[frame.key] ?? successorIndex, successorIndex), for: frame.key)
					}
				} else {
					enter(successor, frames: &frames)
				}
			}
		}

		/// Numbers `key` and pushes its frame.
		private mutating func enter(_ key: VariantKey, frames: inout [(key: VariantKey, edges: Range<Int32>)]) {
			let index = discoveryIndex.keys.count
			discoveryIndex.setValue(index, for: key)
			lowLink.setValue(index, for: key)
			stack.append(key)
			frames.append((key, edges(of: key)))
		}

		/// Folds the set `key` closes, if it is the first of its set the walk reached: the cases beneath every edge of its
		/// members, and of the sets they reach, each case once.
		private mutating func foldSet(closedAt key: VariantKey) {
			guard lowLink[key] == discoveryIndex[key], let start = stack.lastIndex(of: key) else { return }
			let members = Array(stack[start...])
			stack.removeSubrange(start...)
			var found = [Int]()
			for member in members {
				for edge in edges(of: member) {
					let (local, successor) = self.edge(SeamPlacesLevelID(variant: member.variant, edge: edge), isSendable: member.isSendable)
					found += local
					if let successor {
						// A member of this set has none yet.
						found += casesByVariant[successor] ?? []
					}
				}
			}
			let unique = found.uniqued()
			for member in members {
				casesByVariant.setValue(unique, for: member)
			}
		}
	}
}
