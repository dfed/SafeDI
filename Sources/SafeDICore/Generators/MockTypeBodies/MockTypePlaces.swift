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

/// The types that a module's loops build under two property types, such as a type's own and a protocol it fulfills.
///
/// Whether one mock's loops do so for any type decides, for every type of the mock's loops and not only for the type built
/// as two, which override a type built again takes: beneath a place that no override reaches, it takes none in a mock whose
/// loops do, and its property's own in one whose loops don't. 2.4.6 decides it so, per mock, and tests that override a type
/// of a loop depend on it. Decided per type or per module instead, a mock would read other overrides than it does there.
struct TypesBuiltAsTwo: Sendable {
	/// Cost: one pass over the calls of the module's loops, once per module, and one over the types it finds.
	init(in module: TypeBodies) {
		var firstPropertyType = [TypeDescription: TypeDescription]()
		var builtAsTwo = Set<TypeDescription>()
		var builds = [(loop: Int32, build: Build)]()
		for body in module.bodies where body.isInLoopOfCalls && !body.isBuiltInFill {
			for call in body.calls where module.bodies[Int(call.body)].loopOfCalls == body.loopOfCalls {
				let build = Build(
					concreteType: module.bodies[Int(call.body)].scope.instantiable.concreteInstantiable,
					propertyType: body.items[Int(call.spot)].property.typeDescription.asInstantiatedType,
				)
				builds.append((body.loopOfCalls, build))
				if firstPropertyType[build.concreteType, default: build.propertyType] != build.propertyType {
					builtAsTwo.insert(build.concreteType)
				}
				firstPropertyType[build.concreteType] = build.propertyType
			}
		}
		for (loop, build) in builds where builtAsTwo.contains(build.concreteType) {
			buildsByLoop[loop, default: []].insert(build)
		}
	}

	/// Whether no mock of the module builds a type of its loops as two types.
	var isEmpty: Bool {
		buildsByLoop.isEmpty
	}

	/// Whether the loops of `loops`, those one mock's functions are in, build some type as two types.
	///
	/// The work grows with those loops and what they build of the types the module's loops build as two.
	func areBuilt(inLoops loops: Set<Int32>) -> Bool {
		var propertyTypeByConcreteType = [TypeDescription: TypeDescription]()
		for build in loops.lazy.flatMap({ buildsByLoop[$0, default: []] }) {
			guard propertyTypeByConcreteType[build.concreteType, default: build.propertyType] == build.propertyType else { return true }
			propertyTypeByConcreteType[build.concreteType] = build.propertyType
		}
		return false
	}

	private struct Build: Hashable {
		let concreteType: TypeDescription
		let propertyType: TypeDescription
	}

	/// By loop (`TypeBody.loopOfCalls`), what it builds of the types built as two.
	private var buildsByLoop = [Int32: Set<Build>]()
}

/// The places a module's mocks enter in the loops of its types (`MockEnteredSlot`), by the calls and bodies of the
/// module: a call that a path can close on returns to the place entered there, and so to its configuration.
///
/// The rules are asked once of the module's bodies, not of each mock's.
///
/// Cost: four passes over the calls, and seven walks that each follow a call once, all of them once per module.
struct MockTypePlaces: Sendable {
	/// - Parameter readsFieldBeforeNearest: Whether the mocks that enter the places build a type of their loops as two types
	///   (`TypesBuiltAsTwo.areBuilt(inLoops:)`).
	/// - Parameter sendableConfigurationTypeNames: The types whose configurations are `Sendable`, among them every type that
	///   a `@Sendable` function or a builder sent to an actor builds, and all that such a type builds.
	init(of module: TypeBodies, cycleEdges: Set<ScopeGenerator.CycleEdge>, readsFieldBeforeNearest: Bool, sendableConfigurationTypeNames: Set<String>) {
		self.readsFieldBeforeNearest = readsFieldBeforeNearest
		let bodies = module.bodies
		takesPlaces = [Bool](repeating: false, count: bodies.count)
		mayBeLeftOut = [Bool](repeating: false, count: bodies.count)
		takesSendablePlaces = mayBeLeftOut
		readsNoConfiguration = mayBeLeftOut
		takesPlacesAlone = mayBeLeftOut
		declaresConfigurationUnread = mayBeLeftOut
		calls = bodies.map { [Call](repeating: Call(), count: $0.calls.count) }
		for (caller, body) in bodies.enumerated() where !body.isRoot && !body.isBuiltInFill && !cycleEdges.isEmpty {
			for (call, called) in body.calls.enumerated() {
				calls[caller][call].isCut = cycleEdges.contains(ScopeGenerator.CycleEdge(
					parent: body.scope.instantiable.concreteInstantiable.asSource,
					child: bodies[Int(called.body)].scope.instantiable.concreteInstantiable.asSource,
				))
			}
		}
		findBodiesReadingNoConfiguration(in: module)
		var closable = Set<Identity>()
		for body in bodies where body.isInLoopOfCalls && !body.isBuiltInFill {
			for call in body.calls where bodies[Int(call.body)].loopOfCalls == body.loopOfCalls {
				closable.insert(Identity(of: call, in: body, module: module))
			}
		}
		guard !closable.isEmpty else { return }
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var slotByIdentity = [Identity: Int32]()
		var bodiesBySlot = [[Int]]()
		var walkKeys = [WalkKey]()
		var identitiesByConfiguration = [Configuration: Set<Identity>]()
		for (caller, body) in bodies.enumerated() {
			for (call, called) in body.calls.enumerated() {
				callers[Int(called.body)].append((caller, call))
				// What a fill builds enters no place: no overrides reach it.
				guard !bodies[Int(called.body)].isBuiltInFill else { continue }
				let identity = Identity(of: called, in: body, module: module)
				identitiesByConfiguration[Configuration(of: bodies[Int(called.body)]), default: []].insert(identity)
				guard closable.contains(identity) else { continue }
				let slot = slotByIdentity[identity] ?? Int32(bodiesBySlot.count)
				if Int(slot) == bodiesBySlot.count {
					slotByIdentity[identity] = slot
					bodiesBySlot.append([])
					walkKeys.append(WalkKey(of: identity))
				}
				bodiesBySlot[Int(slot)].append(Int(called.body))
				calls[caller][call].slot = slot
			}
		}
		slotCount = bodiesBySlot.count
		if readsFieldBeforeNearest {
			sharedWalkKeyBySlot = MockEnteredSlot.numbersOfSharedWalkKeys(walkKeys)
			constructionBySlot = Self.constructions(bodiesBySlot: bodiesBySlot, in: module)
		} else {
			sharedWalkKeyBySlot = [Int?](repeating: nil, count: slotCount)
			constructionBySlot = sharedWalkKeyBySlot
		}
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
		var isEnteredUnderNoSlot = isBeneathEntry
		// Many calls may enter one body, whose own calls are the same for each of them.
		var areCallsHandedOn = isBeneathEntry
		var callsHandedOn = 0
		pending = []
		for (caller, body) in bodies.enumerated() {
			for (call, called) in body.calls.enumerated() {
				guard !bodies[Int(called.body)].isBuiltInFill else { continue }
				let isLookedUpByType = isLookedUpByType(Int(called.body))
				let slot = calls[caller][call].slot
				calls[caller][call].readsNearestOfType = slot >= 0 && isLookedUpByType
				calls[caller][call].entersNearestOfType = slot < 0 && isLookedUpByType && isAboveSlot[Int(called.body)]
				guard slot >= 0 || calls[caller][call].entersNearestOfType else { continue }
				takesPlaces[Int(called.body)] = true
				isEnteredUnderNoSlot[Int(called.body)] = isEnteredUnderNoSlot[Int(called.body)] || slot < 0
				guard !areCallsHandedOn[Int(called.body)] else { continue }
				areCallsHandedOn[Int(called.body)] = true
				callsHandedOn += bodies[Int(called.body)].calls.count
				pending += bodies[Int(called.body)].calls.map { Int($0.body) }
			}
		}
		bodiesEnteredUnderNoSlot = isEnteredUnderNoSlot.count { $0 }
		while let body = pending.popLast() {
			guard !isBeneathEntry[body] else { continue }
			isBeneathEntry[body] = true
			pending += bodies[body].calls.map { Int($0.body) }
		}
		findBodiesThatMayBeLeftOut(in: module, callers: callers, bodiesBySlot: bodiesBySlot)
		leavesRepeatsOut = readsFieldBeforeNearest && mayBeLeftOut.contains(true)
		for (index, body) in bodies.enumerated() where !body.isRoot && !body.isBuiltInFill {
			takesPlaces[index] = takesPlaces[index] || body.isInLoopOfCalls || body.rows.contains(where: \.isEnteredWithLoop) || isBeneathEntry[index] && isAboveSlot[index] || mayBeLeftOut[index]
		}
		findBodiesHandedSendablePlaces(in: module, callers: callers, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		GenerationWork.record(calls.reduce(bodies.count + callsHandedOn) { $0 + $1.count }, by: .findingPlacesOfMockTypes)
		use = use(in: module)
	}

	/// What a call enters.
	struct Call: Sendable {
		/// The slot of the property the call builds, or -1 where no path closes on it.
		var slot: Int32 = -1
		/// Whether a new place of the slot takes the configuration of the nearest place of its type.
		var readsNearestOfType = false
		/// Whether the call, of no slot, enters a place that a slot beneath it finds by its type.
		var entersNearestOfType = false
		/// Whether the call reads no member of the caller's configuration for what it builds.
		var isCut = false
		/// Whether the caller's configuration has a member for what the call builds that the call doesn't read
		/// (`declaresConfigurationUnread`).
		var hasUnreadMember = false
	}

	/// By body, then by call.
	private(set) var calls: [[Call]]
	/// What the functions the module declares for the places are asked, found once for every mock that enters them; `nil`
	/// where none does.
	private(set) var use: MockEnteredPlacesUse?
	/// By body: whether its function takes the places entered, with its configuration.
	private(set) var takesPlaces: [Bool]
	/// By body: whether a call may build the type beneath one its configurations leave out, where a construction reads a
	/// default of its own.
	private(set) var mayBeLeftOut: [Bool]
	/// Whether, where calls read their own field first, one may repeat a place above it that no override reaches: that call
	/// then reads none either, also where its caller’s configuration has a member for it.
	private(set) var leavesRepeatsOut = false
	/// By body: whether the places its function takes are the `Sendable` ones, which a `@Sendable` function may capture.
	private(set) var takesSendablePlaces: [Bool]
	/// By body: whether the type's configuration describes the type's other construction, with its initializer or with its
	/// hand-written mock method, and lacks what this one takes. Every such body is beneath a call the configurations leave
	/// out, or `configurationsBuiltTwoWays` refuses the module, so nothing overrides it: it is built with defaults.
	private(set) var readsNoConfiguration: [Bool]
	/// By body: whether its function is handed the places entered and no configuration with them. It reads none
	/// (`readsNoConfiguration`), its type's configuration is not `Sendable`, and the places it takes are, for a function
	/// beneath it to return to one entered above it.
	private(set) var takesPlacesAlone: [Bool]
	/// By body handed the places alone (`takesPlacesAlone`): whether its construction is the one that its type's
	/// configuration describes. The module still declares that configuration with its members, as 2.4.6 does: the construction
	/// reads defaults from one it makes, and a test may name it.
	private(set) var declaresConfigurationUnread: [Bool]
	private(set) var slotCount = 0
	/// How many bodies some call enters as the nearest place of its type alone.
	private(set) var bodiesEnteredUnderNoSlot = 0
	/// Whether the mocks that enter these places build a type of their loops as two types (`TypesBuiltAsTwo.areBuilt(inLoops:)`). A
	/// call then reads its own field before the nearest place of its type.
	let readsFieldBeforeNearest: Bool
	/// By slot, where calls read their own field first: the number that the slot has in common with every other that builds
	/// the same type under the same property type and another label (`MockEnteredSlot.numbersOfSharedWalkKeys(_:)`). `nil`
	/// where no other does.
	private(set) var sharedWalkKeyBySlot = [Int?]()

	/// By slot, where calls read their own field first and loops build the slot's type both with its initializer and with its
	/// hand-written mock method: the first slot that builds it the slot's way, which stands for that construction. `nil`
	/// where they build it one way.
	private(set) var constructionBySlot = [Int?]()

	/// Finds the bodies of types built both ways whose configuration describes the other way, and leaves out their calls:
	/// the configuration has no member for them. A configuration describes a construction that no call left out is above:
	/// one with the initializer, else one with the mock method (`MockLowering.recordsReadingConfiguration`).
	private mutating func findBodiesReadingNoConfiguration(in module: TypeBodies) {
		let bodies = module.bodies
		let configured = bodies.indices.filter { !bodies[$0].isRoot && bodies[$0].mockConstruction.hasConfiguration }
		// By configuration: the first of its bodies, which all take the same.
		let bodyByConfiguration = Dictionary(configured.map { (Configuration(of: bodies[$0]), $0) }, uniquingKeysWith: { first, _ in first })
		guard bodyByConfiguration.keys.contains(where: { bodyByConfiguration[$0.builtTheOtherWay] != nil }) else { return }
		let isReached = bodiesReachedByConfigurations(in: module)
		let reached = Set(configured.filter { isReached[$0] }.map { Configuration(of: bodies[$0]) })
		for index in configured {
			let configuration = Configuration(of: bodies[index])
			guard let other = bodyByConfiguration[configuration.builtTheOtherWay], !reached.contains(configuration),
			      reached.contains(configuration.builtTheOtherWay) || configuration.usesHandWrittenMock,
			      MockTypeConfigurations.requirements(of: bodies[index]) != MockTypeConfigurations.requirements(of: bodies[other])
			else { continue }
			leaveConfigurationOut(of: index)
		}
	}

	/// By body: whether some path from a root reaches it along calls that the configurations keep.
	private func bodiesReachedByConfigurations(in module: TypeBodies) -> [Bool] {
		var isReached = [Bool](repeating: false, count: module.bodies.count)
		var pending = module.roots
		var steps = 0
		while let body = pending.popLast() {
			guard !isReached[body] else { continue }
			isReached[body] = true
			steps += 1 + calls[body].count
			pending += module.bodies[body].calls.indices.filter { !calls[body][$0].isCut }.map { Int(module.bodies[body].calls[$0].body) }
		}
		GenerationWork.record(steps, by: .findingPlacesOfMockTypes)
		return isReached
	}

	private mutating func leaveConfigurationOut(of body: Int) {
		readsNoConfiguration[body] = true
		for call in calls[body].indices {
			calls[body][call].isCut = true
		}
	}

	/// By slot: the first slot of its configuration, where its type has another.
	private static func constructions(bodiesBySlot: [[Int]], in module: TypeBodies) -> [Int?] {
		let configurations = bodiesBySlot.map { Configuration(of: module.bodies[$0[0]]) }
		let firstSlotByConfiguration = Dictionary(zip(configurations, configurations.indices), uniquingKeysWith: { first, _ in first })
		return configurations.map { firstSlotByConfiguration[$0.builtTheOtherWay] == nil ? nil : firstSlotByConfiguration[$0] }
	}

	/// Finds the bodies beneath a call the configurations leave out in which, or beneath which, a construction takes a
	/// field of its configuration. The bodies of one slot are left out together, since a call of the slot returns to any.
	/// Where calls read their own field first, so are the bodies there of a type whose configuration leaves a call out: a
	/// loop entered again beneath that call reads the configuration it was entered with.
	private mutating func findBodiesThatMayBeLeftOut(in module: TypeBodies, callers: [[(body: Int, call: Int)]], bodiesBySlot: [[Int]]) {
		let bodies = module.bodies
		var isBeneathCut = [Bool](repeating: false, count: bodies.count)
		var pending = [Int]()
		var typesLeavingOut = Set<TypeDescription>()
		for (caller, body) in bodies.enumerated() {
			let cut = body.calls.indices.filter { calls[caller][$0].isCut }.map { Int(body.calls[$0].body) }
			pending += cut
			if readsFieldBeforeNearest, !cut.isEmpty {
				typesLeavingOut.insert(body.scope.instantiable.concreteInstantiable)
			}
		}
		while let body = pending.popLast() {
			guard !isBeneathCut[body] else { continue }
			isBeneathCut[body] = true
			pending += bodies[body].calls.map { Int($0.body) }
		}
		var bodiesOfSlot = bodiesBySlot
		pending = bodies.indices.filter { isBeneathCut[$0] && !bodies[$0].isBuiltInFill && (!bodies[$0].mockConstruction.fieldArguments.isEmpty || typesLeavingOut.contains(bodies[$0].scope.instantiable.concreteInstantiable)) }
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

	/// Finds the bodies whose places some function captures as `Sendable`, and those that hand them theirs or are handed
	/// them: the functions of one group hand on one value, so they take it in one form.
	///
	/// A body whose configuration is not `Sendable` takes plain places, which cannot be handed on as `Sendable`, and so do
	/// those above it. It hands a `Sendable` function beneath it no place entered, which loses nothing: a place that the
	/// function's calls could return to, or read as the nearest of its type, builds this body's type beneath it, and in the
	/// function too, which makes this body's configuration `Sendable`.
	///
	/// Where the configurations leave a call out, a body whose configuration is not `Sendable` can also be built beneath one
	/// whose is, and so be handed `Sendable` places. Where every path to it leaves some call out, nothing overrides it: it is
	/// built with defaults, and handed the places alone. Where a path keeps every call, the places have to hold its
	/// configuration for later rounds, so it takes plain ones, and so do all that build it. None of those is a `Sendable`
	/// function, which would make its configuration `Sendable`: they take `Sendable` places only for what an actor's
	/// initializer is sent, which 2.4.6's functions capture that configuration beside too.
	private mutating func findBodiesHandedSendablePlaces(in module: TypeBodies, callers: [[(body: Int, call: Int)]], sendableConfigurationTypeNames: Set<String>) {
		let hasSendableConfiguration = module.bodies.map { sendableConfigurationTypeNames.contains($0.scope.instantiable.concreteInstantiable.asSource) }
		var pending = [Int]()
		let buildsForActor = bodiesBuildingForActor(in: module)
		for (caller, body) in module.bodies.enumerated() {
			for call in body.calls where takesPlaces[Int(call.body)] && (body.isSendable || buildsForActor[caller] || call.isInSendableFunction) {
				pending.append(Int(call.body))
				if hasSendableConfiguration[caller] {
					pending.append(caller)
				}
			}
		}
		while let body = pending.popLast() {
			guard takesPlaces[body], !takesSendablePlaces[body] else { continue }
			takesSendablePlaces[body] = true
			pending += callers[body].map(\.body).filter { hasSendableConfiguration[$0] } + module.bodies[body].calls.map { Int($0.body) }
		}
		let beneathSendable = module.bodies.indices.filter { takesSendablePlaces[$0] && !hasSendableConfiguration[$0] }
		guard !beneathSendable.isEmpty else { return }
		let isReached = bodiesReachedByConfigurations(in: module)
		pending = beneathSendable.filter { isReached[$0] }
		var steps = 0
		while let body = pending.popLast() {
			guard takesSendablePlaces[body] else { continue }
			takesSendablePlaces[body] = false
			steps += 1 + callers[body].count
			pending += callers[body].map(\.body)
		}
		GenerationWork.record(steps, by: .findingPlacesOfMockTypes)
		for body in beneathSendable where takesSendablePlaces[body] {
			if !readsNoConfiguration[body] {
				declaresConfigurationUnread[body] = true
				for call in calls[body].indices {
					calls[body][call].hasUnreadMember = !calls[body][call].isCut
				}
			}
			leaveConfigurationOut(of: body)
			takesPlacesAlone[body] = true
		}
	}

	/// The bodies that build what an actor’s initializer is sent and are handed no places: the actor’s own, and those it reaches
	/// through no function that takes places. What such a body builds in a loop starts from the value that `mock()` declares,
	/// so its function captures that value, and Swift 6.2 refuses the actor’s argument unless the value is `Sendable`
	/// (“sending 'screenBuilder' risks causing data races”).
	///
	/// Cost: one look at each call of a body it finds.
	private func bodiesBuildingForActor(in module: TypeBodies) -> [Bool] {
		var buildsForActor = module.bodies.map(\.sendsArgumentsToActor)
		var pending = buildsForActor.indices.filter { buildsForActor[$0] }
		var steps = 0
		while let body = pending.popLast() {
			steps += module.bodies[body].calls.count
			for call in module.bodies[body].calls {
				let called = Int(call.body)
				guard !takesPlaces[called], !buildsForActor[called] else { continue }
				buildsForActor[called] = true
				pending.append(called)
			}
		}
		GenerationWork.record(steps, by: .findingPlacesOfMockTypes)
		return buildsForActor
	}

	/// What the functions the module declares for the places are asked (`MockEnteredPlacesUse`): one look at each call.
	private func use(in module: TypeBodies) -> MockEnteredPlacesUse {
		GenerationWork.record(calls.reduce(0) { $0 + $1.count }, by: .findingPlacesOfMockTypes)
		return MockEnteredPlacesUse(
			entersNearest: calls.contains { $0.contains(where: \.entersNearestOfType) },
			passes: module.bodies.indices.contains { caller in
				module.bodies[caller].calls.indices.contains { call in
					let called = calls[caller][call]
					return called.slot < 0 && !called.entersNearestOfType && takesPlaces[Int(module.bodies[caller].calls[call].body)]
				}
			},
			leavesOut: mayBeLeftOut.contains(true),
			findsNearestLeftOut: mayBeLeftOut.contains(true) && !readsFieldBeforeNearest && mayFindNearestLeftOut(in: module),
			leavesRepeatsOut: leavesRepeatsOut,
			readsFieldBeforeNearest: readsFieldBeforeNearest,
			sharesWalkKeys: sharedWalkKeyBySlot.contains { $0 != nil },
			tellsConstructionsApart: constructionBySlot.contains { $0 != nil },
			hidesValues: module.bodies.contains { $0.rows.contains(where: \.isEnteredWithLoop) },
			slotCount: MockEnteredSlot.numberCount(slotCount: slotCount, sharedWalkKeys: sharedWalkKeyBySlot),
			readsNearestOfType: calls.contains { $0.contains(where: \.readsNearestOfType) },
			mostPlacesOnPath: slotCount + bodiesEnteredUnderNoSlot,
		)
	}

	/// Whether a call can read its caller's configuration while the nearest place of its type was entered left out. The way
	/// there passes a call of another type that the configurations leave out, and that takes the configuration of the nearest
	/// place of its type nonetheless.
	private func mayFindNearestLeftOut(in module: TypeBodies) -> Bool {
		var typesLeftOut = Set<Configuration>()
		var typesRead = Set<Configuration>()
		for (caller, body) in module.bodies.enumerated() {
			for (call, called) in body.calls.enumerated() where calls[caller][call].readsNearestOfType {
				let type = Configuration(of: module.bodies[Int(called.body)])
				if calls[caller][call].isCut {
					typesLeftOut.insert(type)
				} else {
					typesRead.insert(type)
				}
			}
		}
		GenerationWork.record(calls.reduce(0) { $0 + $1.count }, by: .findingPlacesOfMockTypes)
		return typesLeftOut.count > 1 ? !typesRead.isEmpty : !typesLeftOut.isEmpty && !typesRead.subtracting(typesLeftOut).isEmpty
	}

	/// The form of the places the function of the body of the index `index` takes.
	func form(ofBody index: Int) -> MockEnteredPlacesDeclarationForm {
		takesSendablePlaces[index] ? .sendableBesidePlain : .plain
	}

	/// Whether `call` of the body at `caller` starts the `Sendable` places of a loop: the caller's are plain.
	func startsSendablePlaces(at call: Int, of caller: Int, in module: TypeBodies) -> Bool {
		takesPlaces[caller] && !takesSendablePlaces[caller] && takesSendablePlaces[Int(module.bodies[caller].calls[call].body)]
	}

	/// What a path closes on: the property a call builds, as cycle validation reads it, and the type.
	struct Identity: Hashable {
		init(of call: TypeBody.Call, in body: TypeBody, module: TypeBodies) {
			property = body.items[Int(call.spot)].property.asValidatedForDependencyCycles
			instantiatedType = body.items[Int(call.spot)].property.typeDescription.asInstantiatedType
			spelledType = instantiatedType.asSource
			concreteType = module.bodies[Int(call.body)].scope.instantiable.concreteInstantiable
		}

		let property: Property
		/// The type of the property, without what wraps it.
		let instantiatedType: TypeDescription
		/// The type of the property as its source spells it, without what wraps it: a slot answers for one. An erased builder
		/// keeps the `any` that a constant’s type is read without, so the two build a type under two property types.
		let spelledType: String
		let concreteType: TypeDescription
	}

	/// What a call repeats one above it by: the spelled property type and the concrete type.
	private struct WalkKey: Hashable {
		init(of identity: Identity) {
			spelledType = identity.spelledType
			concreteType = identity.concreteType
		}

		let spelledType: String
		let concreteType: TypeDescription
	}

	/// A configuration a place holds: a type's, built the one way.
	private struct Configuration: Hashable {
		init(of body: TypeBody) {
			type = body.scope.instantiable.concreteInstantiable
			usesHandWrittenMock = body.usesHandWrittenMock
		}

		let type: TypeDescription
		private(set) var usesHandWrittenMock: Bool

		var builtTheOtherWay: Self {
			var other = self
			other.usesHandWrittenMock.toggle()
			return other
		}
	}
}

extension TypeBody {
	/// Whether the type is an actor built with its initializer, which is sent each argument. A call of its public mock isn't
	/// sent any: the called mock's function is no member of the actor's.
	var sendsArgumentsToActor: Bool {
		scope.instantiable.declarationType == .actorType && !usesHandWrittenMock && scope.publicMockCall == nil
	}
}
