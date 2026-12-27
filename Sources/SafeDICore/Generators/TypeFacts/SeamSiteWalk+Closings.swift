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

extension SeamSiteWalk {
	/// Whether a call inside a `@Sendable` function closes a loop on what a fill builds, the scope `key` of the variant
	/// `callee`, so that its builder function is `@Sendable`.
	mutating func isMadeSendableByClosingCall(_ callee: VariantID, building key: SeamRouteKey) -> Bool {
		if tree.isMadeSendableByClosingCall(callee, in: world) {
			// The world says it of the type wherever it is built. On this route the loop may lead through the library whose
			// place is filled: that calls the library again, and its new levels hold what that round binds.
			closings(of: key).insideSendableFunction.contains(world.cycle(of: world.declaration(of: callee)))
		} else {
			false
		}
	}

	/// What the calls beneath the scope of `key` close on above it, found once per key.
	mutating func closings(of key: SeamRouteKey) -> Closings {
		if let known = closingsByKey[key] {
			known
		} else {
			findClosings(of: key)
		}
	}

	/// Goes down each child that leads on, as the walk of places does. A call that closes a loop on a scope that leads on does
	/// so too (`variantsLeadingOn(in:of:buildsInLine:)`), so no other child holds a call that anyone asks about. No visit of
	/// the walk stands for those: they have a key for each set of loop types above them, and layers of two builders double
	/// the sets with each layer. A loop over a stack, as in `children(of:)`.
	private mutating func findClosings(of key: SeamRouteKey) -> Closings {
		var frames = [ClosingsFrame(key: key, routeChildren: children(of: key))]
		var openKeys: Set = [key]
		var closings = Closings()
		while let top = frames.indices.last {
			guard frames[top].nextChild < frames[top].routeChildren.count else {
				let frame = frames.removeLast()
				openKeys.remove(frame.key)
				closings = frame.closings
				closingsByKey[frame.key] = closings
				continue
			}
			let child = frames[top].routeChildren[frames[top].nextChild]
			let cycle = world.cycle(of: world.declaration(of: child.step.callee))
			let step = child.step.step(after: nil)
			let isSendableWrapper = !step.isFill && sitePathSegment(of: step).last?.propertyType.isSendable == true
			let childKey = child.leadsOn ? child.childKey.map(keyVisited(for:)) : nil
			if let childKey, !openKeys.contains(childKey) {
				guard let closingsOfChild = closingsByKey[childKey] else {
					frames.append(ClosingsFrame(key: childKey, routeChildren: children(of: childKey)))
					openKeys.insert(childKey)
					continue
				}
				frames[top].closings.add(closingsOfChild, ofScopeBuilding: step.isFill ? nil : cycle, inSendableFunction: isSendableWrapper)
			} else if child.closesCycle || childKey != nil, !step.isFill {
				frames[top].closings.close(cycle, inSendableFunction: isSendableWrapper)
			}
			frames[top].nextChild += 1
		}
		// The last frame done is `key`'s own.
		return closings
	}

	/// The cycle identities above a scope that calls beneath it close on.
	struct Closings {
		private(set) var all = Set<CycleID>()
		/// Those that a call inside a `@Sendable` function beneath the scope closes on.
		private(set) var insideSendableFunction = Set<CycleID>()

		mutating func close(_ cycle: CycleID, inSendableFunction: Bool) {
			all.insert(cycle)
			if inSendableFunction {
				insideSendableFunction.insert(cycle)
			}
		}

		/// Adds what the calls beneath a child close on. Loops on `builtCycle`, what the child builds, end there; `nil` for a
		/// fill, whose own child is what it builds.
		mutating func add(_ closings: Closings, ofScopeBuilding builtCycle: CycleID?, inSendableFunction isSendableWrapper: Bool) {
			GenerationWork.record(closings.all.count, by: .findingSeamRouteChildren)
			let opensSendableFunction = isSendableWrapper || builtCycle.map(closings.insideSendableFunction.contains) ?? false
			for cycle in closings.all where cycle != builtCycle {
				close(cycle, inSendableFunction: opensSendableFunction || closings.insideSendableFunction.contains(cycle))
			}
		}
	}

	/// A scope whose closings are being found: the walk's children of its key, the next to visit, and those found so far.
	private struct ClosingsFrame {
		let key: SeamRouteKey
		let routeChildren: [SeamRouteChild]
		var nextChild = 0
		var closings = Closings()
	}
}
