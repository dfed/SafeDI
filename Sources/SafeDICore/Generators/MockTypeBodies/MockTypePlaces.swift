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


/// The places a module's mocks enter in the loops of its types (`MockEnteredSlot`), by the calls and bodies of the
/// module: a call that a path can close on returns to the place entered there, and so to its configuration.
///
/// The rules are those of `MockEnteredSlots`, asked once of the module's bodies rather than of each mock's world.
///
/// Cost: two passes over the calls, and four walks that each follow a call once.
struct MockTypePlaces: Sendable {
	init(of module: TypeBodies, cycleEdges: Set<ScopeGenerator.CycleEdge>) {
		let bodies = module.bodies
		takesPlaces = [Bool](repeating: false, count: bodies.count)
		mayBeLeftOut = [Bool](repeating: false, count: bodies.count)
		calls = bodies.map { [Call](repeating: Call(), count: $0.calls.count) }
		for (caller, body) in bodies.enumerated() where !body.isRoot && !cycleEdges.isEmpty {
			for (call, called) in body.calls.enumerated() {
				calls[caller][call].isCut = cycleEdges.contains(ScopeGenerator.CycleEdge(
					parent: body.scope.instantiable.concreteInstantiable.asSource,
					child: bodies[Int(called.body)].scope.instantiable.concreteInstantiable.asSource,
				))
			}
		}
		var closable = Set<Identity>()
		for body in bodies where body.isInLoopOfCalls {
			for call in body.calls where bodies[Int(call.body)].loopOfCalls == body.loopOfCalls {
				closable.insert(Identity(of: call, in: body, module: module))
			}
		}
		guard !closable.isEmpty else { return }
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var slotByIdentity = [Identity: Int32]()
		var bodiesBySlot = [[Int]]()
		var identitiesByConfiguration = [Configuration: Set<Identity>]()
		for (caller, body) in bodies.enumerated() {
			for (call, called) in body.calls.enumerated() {
				callers[Int(called.body)].append((caller, call))
				let identity = Identity(of: called, in: body, module: module)
				identitiesByConfiguration[Configuration(of: bodies[Int(called.body)]), default: []].insert(identity)
				guard closable.contains(identity) else { continue }
				let slot = slotByIdentity[identity] ?? Int32(bodiesBySlot.count)
				if Int(slot) == bodiesBySlot.count {
					slotByIdentity[identity] = slot
					bodiesBySlot.append([])
				}
				bodiesBySlot[Int(slot)].append(Int(called.body))
				calls[caller][call].slot = slot
			}
		}
		slotCount = bodiesBySlot.count
		// A configuration built under several identities, one of them a slot's, is looked up by its type too.
		let configurationsOfSlots = Set(bodiesBySlot.flatMap { $0.map { Configuration(of: bodies[$0]) } })
		func isLookedUpByType(_ body: Int) -> Bool {
			let configuration = Configuration(of: bodies[body])
			return configurationsOfSlots.contains(configuration) && identitiesByConfiguration[configuration, default: []].count > 1
		}
		var isAboveSlot = [Bool](repeating: false, count: bodies.count)
		var pending = calls.indices.filter { calls[$0].contains { $0.slot >= 0 } }
		while let body = pending.popLast() {
			guard !isAboveSlot[body] else { continue }
			isAboveSlot[body] = true
			pending += callers[body].map(\.body)
		}
		// What a call from outside every loop enters is handed on to each slot beneath it.
		var isBeneathEntry = [Bool](repeating: false, count: bodies.count)
		pending = []
		for (caller, body) in bodies.enumerated() {
			for (call, called) in body.calls.enumerated() {
				let isLookedUpByType = isLookedUpByType(Int(called.body))
				let slot = calls[caller][call].slot
				calls[caller][call].readsNearestOfType = slot >= 0 && isLookedUpByType
				calls[caller][call].entersNearestOfType = slot < 0 && isLookedUpByType && isAboveSlot[Int(called.body)]
				guard slot >= 0 || calls[caller][call].entersNearestOfType else { continue }
				takesPlaces[Int(called.body)] = true
				pending += bodies[Int(called.body)].calls.map { Int($0.body) }
			}
		}
		while let body = pending.popLast() {
			guard !isBeneathEntry[body] else { continue }
			isBeneathEntry[body] = true
			pending += bodies[body].calls.map { Int($0.body) }
		}
		findBodiesThatMayBeLeftOut(in: module, callers: callers, bodiesBySlot: bodiesBySlot)
		for (index, body) in bodies.enumerated() where !body.isRoot {
			takesPlaces[index] = takesPlaces[index] || body.isInLoopOfCalls || isBeneathEntry[index] && isAboveSlot[index] || mayBeLeftOut[index]
		}
		GenerationWork.record(calls.reduce(bodies.count) { $0 + $1.count }, by: .findingPlacesOfMockTypes)
	}

	/// What a call enters.
	struct Call: Sendable {
		/// The slot of the property the call builds, or -1 where no path closes on it.
		var slot: Int32 = -1
		/// Whether a new place of the slot takes the configuration of the nearest place of its type.
		var readsNearestOfType = false
		/// Whether the call, of no slot, enters a place that a slot beneath it finds by its type.
		var entersNearestOfType = false
		/// Whether the caller's configuration has no member for what the call builds.
		var isCut = false
	}

	/// By body, then by call.
	private(set) var calls: [[Call]]
	/// By body: whether its function takes the places entered, with its configuration.
	private(set) var takesPlaces: [Bool]
	/// By body: whether a call may build the type beneath one its configurations leave out, where a construction reads a
	/// default of its own.
	private(set) var mayBeLeftOut: [Bool]
	private(set) var slotCount = 0

	/// Finds the bodies beneath a call the configurations leave out in which, or beneath which, a construction takes a
	/// field of its configuration. The bodies of one slot are left out together, since a call of the slot returns to any.
	private mutating func findBodiesThatMayBeLeftOut(in module: TypeBodies, callers: [[(body: Int, call: Int)]], bodiesBySlot: [[Int]]) {
		let bodies = module.bodies
		var isBeneathCut = [Bool](repeating: false, count: bodies.count)
		var pending = [Int]()
		for (caller, body) in bodies.enumerated() {
			pending += body.calls.indices.filter { calls[caller][$0].isCut }.map { Int(body.calls[$0].body) }
		}
		while let body = pending.popLast() {
			guard !isBeneathCut[body] else { continue }
			isBeneathCut[body] = true
			pending += bodies[body].calls.map { Int($0.body) }
		}
		var bodiesOfSlot = bodiesBySlot
		pending = bodies.indices.filter { isBeneathCut[$0] && !bodies[$0].mockConstruction.fieldArguments.isEmpty }
		while let body = pending.popLast() {
			guard !mayBeLeftOut[body] else { continue }
			mayBeLeftOut[body] = true
			for (caller, call) in callers[body] {
				if isBeneathCut[caller] {
					pending.append(caller)
				}
				let slot = Int(calls[caller][call].slot)
				if slot >= 0 {
					pending += bodiesOfSlot[slot]
					bodiesOfSlot[slot] = []
				}
			}
		}
	}

	/// What the functions the module declares for the places are asked (`MockEnteredPlacesUse`).
	func use(in module: TypeBodies) -> MockEnteredPlacesUse {
		MockEnteredPlacesUse(
			entersNearest: calls.contains { $0.contains(where: \.entersNearestOfType) },
			passes: module.bodies.indices.contains { caller in
				module.bodies[caller].calls.indices.contains { call in
					let called = calls[caller][call]
					return called.slot < 0 && !called.entersNearestOfType && takesPlaces[Int(module.bodies[caller].calls[call].body)]
				}
			},
			leavesOut: mayBeLeftOut.contains(true),
			readsFieldBeforeNearest: false,
			sharesWalkKeys: false,
			slotCount: slotCount,
		)
	}

	/// Whether a call of the body of the index `caller` hands the places inside a `@Sendable` function, or for a value sent
	/// to an actor.
	func areCapturedAsSendable(by caller: Int, in module: TypeBodies) -> Bool {
		let body = module.bodies[caller]
		return body.calls.contains { takesPlaces[Int($0.body)] && (body.isSendable || body.sendsArgumentsToActor || $0.isInSendableFunction) }
	}

	/// Whether every configuration handed with the places can be: where a `@Sendable` function hands them on, each must be
	/// `Sendable`, and each type a loop builds is looked up as one type.
	func canBeHanded(in module: TypeBodies, sendableConfigurationTypeNames: Set<String>) -> Bool {
		var propertyTypeByConcreteType = [TypeDescription: TypeDescription]()
		for body in module.bodies where body.isInLoopOfCalls {
			for call in body.calls where module.bodies[Int(call.body)].loopOfCalls == body.loopOfCalls {
				let concreteType = module.bodies[Int(call.body)].scope.instantiable.concreteInstantiable
				let type = body.items[Int(call.spot)].property.typeDescription.asInstantiatedType
				guard propertyTypeByConcreteType[concreteType, default: type] == type else { return false }
				propertyTypeByConcreteType[concreteType] = type
			}
		}
		guard module.bodies.indices.contains(where: { areCapturedAsSendable(by: $0, in: module) }) else { return true }
		return module.bodies.indices.allSatisfy { !takesPlaces[$0] || sendableConfigurationTypeNames.contains(module.bodies[$0].scope.instantiable.concreteInstantiable.asSource) }
	}

	/// What a path closes on: the property a call builds, as cycle validation reads it, and the type.
	private struct Identity: Hashable {
		init(of call: TypeBody.Call, in body: TypeBody, module: TypeBodies) {
			property = body.items[Int(call.spot)].property.asValidatedForDependencyCycles
			concreteType = module.bodies[Int(call.body)].scope.instantiable.concreteInstantiable
		}

		let property: Property
		let concreteType: TypeDescription
	}

	/// A configuration a place holds: a type's, built the one way.
	private struct Configuration: Hashable {
		init(of body: TypeBody) {
			type = body.scope.instantiable.concreteInstantiable
			usesHandWrittenMock = body.usesHandWrittenMock
		}

		let type: TypeDescription
		let usesHandWrittenMock: Bool
	}
}

extension TypeBody {
	/// Whether the type is an actor built with its initializer, which is sent each argument.
	var sendsArgumentsToActor: Bool {
		scope.instantiable.declarationType == .actorType && !usesHandWrittenMock
	}
}
