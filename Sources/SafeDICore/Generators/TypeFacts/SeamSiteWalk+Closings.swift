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
			if let known = isClosedOnInSendableFunctionByKey[key] {
				known
			} else {
				findWhetherIsClosedOnInSendableFunction(key, building: world.cycle(of: world.declaration(of: callee)))
			}
		} else {
			false
		}
	}

	/// Goes down each child that leads on, as the walk of places does. A call that closes a loop on a scope that leads on
	/// does so too (`variantsLeadingOn(in:of:buildsInLine:)`), so no other child holds a call that anyone asks about. No
	/// visit of the walk stands for those: they have a key for each set of loop types above them, and layers of two builders
	/// double the sets with each layer. A call that closes on another type's scope beneath `key` goes on from there: where
	/// the call is inside a `@Sendable` function, that scope's function is `@Sendable`, and so what it holds. Each scope is
	/// met at most once in each of its `Position`s, in whatever order the types declare their properties, so the answer
	/// follows no order.
	private mutating func findWhetherIsClosedOnInSendableFunction(_ key: SeamRouteKey, building builtCycle: CycleID) -> Bool {
		var pending = [Position(key: key, isInSendableFunction: false, isBeneathAnotherScopeOfCycle: false)]
		var met = Set(pending)
		var positionsByCycle = [CycleID: [Position]]()
		var cyclesClosedInSendableFunction = Set<CycleID>()
		func meet(_ position: Position) {
			if met.insert(position).inserted {
				pending.append(position)
			}
		}
		var isClosedOn = false
		while !isClosedOn, let position = pending.popLast() {
			let children = children(of: position.key)
			GenerationWork.record(children.count, by: .findingSeamRouteChildren)
			for child in children {
				let step = child.step.step(after: nil)
				// A fill's step says whether the call that takes it calls it in a `@Sendable` function, where it is built.
				let isInSendableFunction = position.isInSendableFunction || (step.isFill ? step.opensSendableFunction : sitePathSegment(of: step).last?.propertyType.isSendable == true)
				let childKey = child.leadsOn ? child.childKey.map(keyVisited(for:)) : nil
				if step.isFill {
					// The fill's own child is what it builds.
					if let childKey {
						meet(Position(key: childKey, isInSendableFunction: isInSendableFunction, isBeneathAnotherScopeOfCycle: position.isBeneathAnotherScopeOfCycle))
					}
					continue
				}
				let cycle = world.cycle(of: world.declaration(of: child.step.callee))
				if cycle == builtCycle, child.closesCycle || childKey == key {
					// Beneath another scope of the cycle the call closes on that one.
					isClosedOn = isClosedOn || isInSendableFunction && !position.isBeneathAnotherScopeOfCycle
				} else if let childKey {
					let childPosition = Position(key: childKey, isInSendableFunction: isInSendableFunction || cyclesClosedInSendableFunction.contains(cycle), isBeneathAnotherScopeOfCycle: position.isBeneathAnotherScopeOfCycle || cycle == builtCycle)
					if !met.contains(childPosition) {
						positionsByCycle[cycle, default: []].append(childPosition)
					}
					meet(childPosition)
				} else if child.closesCycle, isInSendableFunction, cyclesClosedInSendableFunction.insert(cycle).inserted {
					for scope in positionsByCycle[cycle, default: []] {
						meet(Position(key: scope.key, isInSendableFunction: true, isBeneathAnotherScopeOfCycle: scope.isBeneathAnotherScopeOfCycle))
					}
				}
			}
		}
		isClosedOnInSendableFunctionByKey[key] = isClosedOn
		return isClosedOn
	}

	/// A scope beneath the one that is asked about, as a way there leads to it.
	private struct Position: Hashable {
		let key: SeamRouteKey
		let isInSendableFunction: Bool
		/// Whether the way builds the asked type once more, as a fill's way can: a call beneath closes on that scope.
		let isBeneathAnotherScopeOfCycle: Bool
	}
}
