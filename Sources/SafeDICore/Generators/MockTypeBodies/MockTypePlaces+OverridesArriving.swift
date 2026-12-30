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

extension MockTypePlaces {
	/// The bodies among the functions of `reads` that no override of the mock arrives at; `nil` where none is found so. A
	/// call that the configurations leave out (`Call.isCut`) hands its function a configuration without overrides, and so
	/// does every call beneath it, except where a call returns to a place entered above with one that may hold some: by its
	/// slot or by its type.
	///
	/// The work grows with the functions the mock itself writes and what each calls.
	func bodiesWithoutOverrides(ofMockWriting reads: RootReads, in module: TypeBodies) -> Set<Int>? {
		// Where calls read their own field first, a place may hold what several calls handed it.
		guard !readsFieldBeforeNearest else { return nil }
		let written = reads.functions.filter { $0.sharedName == nil }.map(\.body)
		GenerationWork.record(written.reduce(written.count) { $0 + calls[$1].count }, by: .findingFunctionsWithoutOverrides)
		guard written.contains(where: { calls[$0].contains(where: \.isCut) }) else { return nil }
		var calledBySlot = [Int32: [Int]]()
		var calledByType = [TypeDescription: [Int]]()
		func type(_ body: Int) -> TypeDescription {
			module.bodies[body].scope.instantiable.concreteInstantiable
		}
		for body in written {
			for (call, entered) in calls[body].enumerated() {
				let called = Int(module.bodies[body].calls[call].body)
				if entered.slot >= 0 {
					calledBySlot[entered.slot, default: []].append(called)
				}
				if entered.readsNearestOfType || entered.entersNearestOfType {
					calledByType[type(called), default: []].append(called)
				}
			}
		}
		var slotsByBody = [Int: [Int32]]()
		for (slot, bodies) in calledBySlot {
			for body in bodies {
				slotsByBody[body, default: []].append(slot)
			}
		}
		var withoutOverrides = Set(written)
		var pending = Array(written.prefix(1))
		while let body = pending.popLast() {
			guard withoutOverrides.remove(body) != nil else { continue }
			pending += calls[body].indices.filter { !calls[body][$0].isCut }.map { Int(module.bodies[body].calls[$0].body) }
			for slot in slotsByBody[body, default: []] {
				pending += calledBySlot.removeValue(forKey: slot) ?? []
			}
			pending += calledByType.removeValue(forKey: type(body)) ?? []
		}
		return withoutOverrides.isEmpty ? nil : withoutOverrides
	}

	/// The members whose calls the mock writing the functions of `reads` enters left out where the nearest place of the type
	/// built was, though they read their caller’s configuration (`MockEnteredPlacesUse.findsNearestLeftOut`), by slot.
	///
	/// The way there passes a call of another type that the configurations leave out, and that takes the configuration of the
	/// nearest place of its type nonetheless: a `Panel` built left out builds another `Service`, which takes the
	/// configuration of the `Service` above it, with the member that a test set for its `Panel`. In an internal mock that
	/// member is for that `Panel` too where every function building the member’s property is `@Sendable`, or none is, as in
	/// 2.4.6. Where a plain one builds it too, the `Panel` takes what the nearest `Panel` above it has: nothing. So it does in
	/// every public mock whose loop holds a `@Sendable` function. The property counts, not the type: another property may
	/// build a `Panel` in a plain function. 2.4.6 gives some of these mocks two answers, one for each order of the
	/// properties; this rule reads no order.
	///
	/// Cost: one look at each call of the functions the mock itself writes, asked only where some type is built left out.
	func slotsFollowingNearestLeftOut(ofMockWriting reads: RootReads, isPublic: Bool, in module: TypeBodies) -> Set<Int32> {
		guard use?.leavesOut == true, !readsFieldBeforeNearest else { return [] }
		let written = reads.functions.filter { $0.sharedName == nil && takesSendablePlaces[$0.body] }.map(\.body)
		GenerationWork.record(written.reduce(written.count) { $0 + calls[$1].count }, by: .findingPlacesOfMockTypes)
		var typesLeftOut = Set<Configuration>()
		var bodiesReadingOwnMember = [Int32: Set<Int>]()
		for caller in written {
			for (call, entered) in calls[caller].enumerated() where entered.readsNearestOfType {
				let called = Int(module.bodies[caller].calls[call].body)
				if entered.isCut {
					typesLeftOut.insert(Configuration(of: module.bodies[called]))
				} else {
					bodiesReadingOwnMember[entered.slot, default: []].insert(called)
				}
			}
		}
		return Set(bodiesReadingOwnMember.lazy.filter { _, bodies in
			(isPublic || bodies.contains { !module.bodies[$0].isSendable })
				&& bodies.contains { body in typesLeftOut.contains { $0 != Configuration(of: module.bodies[body]) } }
		}.map(\.key))
	}
}
