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

import Foundation

/// The re-entries of a public mock's loops whose members are built two ways, in one mock root's world.
///
/// A function of such a loop is handed one builder value, but which value is right depends on which functions are open
/// around the call. So each function binds a wrapper that enters it again, its re-entry, and hands it down: a call tries
/// the re-entry it is handed before it enters the function afresh with a value of its own, as 2.4.6's nested functions
/// closed on the function around them. A function whose value the re-entries held leave unread gets a second function that
/// takes no value.
///
/// What each function takes and holds is the answer for the loop it is in (`LoopReentryAnswer`), which the module's roots
/// share; this reads the world's loops as the answers' keys (`LoopReentryShape`) and the answers back as its variants and
/// kinds.
///
/// A seam's own root over such a loop has none yet and makes its values by closures (`SeamPayloadMaker`), a known gap.
struct LoopReentryPlan {
	/// What a re-entry is of: the label and type of the property a function builds, a constant's or a wrapper's, as 2.4.6
	/// told its functions apart.
	struct Kind: Hashable {
		let label: String
		let type: TypeDescription

		init(_ property: Property) {
			label = property.label
			type = property.propertyType == .lazilyInstantiated && !ZZSeams.isOff ? property.typeDescription.lazilyInstantiatedInstanceType ?? property.typeDescription : property.typeDescription
		}
	}

	/// A call in a variant's body of a variant on a cycle.
	struct Call {
		let callee: VariantID
		/// The property the call builds, which another declaration of the callee's identity may build.
		let property: Property
		/// Whether the call binds a builder value for the callee.
		let bindsValue: Bool
		/// ZZ: how many bindings the call makes.
		var zzBindingCount = 0
		/// ZZ: whether it makes a value with no closure beside it, which no re-entry that is a `Sendable` wrapper captures.
		var zzHandsValueWithoutRoute = false
	}

	/// What a variant's body builds, as the plan reads it.
	struct Body {
		var calls = [Call]()
		/// The places of variants on no cycle.
		var places = [VariantID]()
	}

	/// Reads the loops of `world` from `bodies`, its variants' bodies.
	init(bodies: [Body], in world: some NodeRecordWholeWorld) {
		self.bodies = bodies
		GenerationWork.record(bodies.reduce(0) { $0 + $1.calls.count + $1.places.count }, by: .readingLoopReentries)
		isOnCycle = (0..<Int32(world.variantCount)).map { world.isOnCycle(world.declaration(of: $0)) }
		properties = (0..<Int32(world.variantCount)).map { world.property(of: world.declaration(of: $0)) }
		functionNames = Set(properties.compactMap(\.self).map { ScopeGenerator.functionName(toBuildPropertyNamed: $0.label) })
		kindByVariant = [Int?](repeating: nil, count: world.variantCount)
		readKinds(in: world)
		zzRewraps = [Bool](repeating: false, count: kinds.count)
		for kind in kinds.indices where !ZZSeams.isOff && zzIsMarked[kind] && !wrapperTypes[kind].propertyType.isSendable {
			zzRewraps[kind] = true
			let built = kinds[kind].type
			wrapperTypes[kind] = switch built {
			case let .simple(name, generics) where name == Dependency.erasedInstantiatorType: .simple(name: Dependency.sendableErasedInstantiatorType, generics: generics)
			case let .simple(name, generics) where name == Dependency.instantiatorType: .simple(name: Dependency.sendableInstantiatorType, generics: generics)
			default: .simple(name: Dependency.sendableErasedInstantiatorType, generics: [.void(.tuple), built])
			}
		}
		readLoops(in: world)
	}

	/// The bodies of `world` before its records walk it, from its calls: a call that closes a cycle on another declaration
	/// of its callee's identity is read here as a call of its callee, and one that leads to a hole as one that binds a
	/// value, but for a `Sendable` wrapper's, whose value is made inside the function it calls. Each call is read once, where
	/// the holes' own bindings (`SeamHoles.valuesBindings(onEdgeFrom:to:)`) would be read along every route to a hole.
	static func bodies(ofCallsOf world: some NodeRecordWholeWorld) -> [Body] {
		let variants = 0..<Int32(world.variantCount)
		var callers = [[Int]](repeating: [], count: variants.count)
		for variant in variants {
			for callee in world.calls(of: variant) {
				callers[Int(callee)].append(Int(variant))
			}
		}
		GenerationWork.record(callers.reduce(0) { $0 + $1.count }, by: .readingLoopReentries)
		let leadsToHole = spreading(variants.map { world.kind(of: world.declaration(of: $0)) == .hole }, along: callers)
		return variants.map { variant in
			var body = Body()
			for (child, callee) in zip(world.edges(from: world.declaration(of: variant)), world.calls(of: variant)) {
				guard world.isOnCycle(world.declaration(of: callee)) else {
					body.places.append(callee)
					continue
				}
				guard let property = world.property(of: child) else { continue }
				body.calls.append(Call(callee: callee, property: property, bindsValue: leadsToHole[Int(callee)]))
			}
			return body
		}
	}

	/// The kinds, in the order of the variants that bind their re-entries.
	private(set) var kinds = [Kind]()
	/// The wrapper each kind's re-entry is of: the kind's type, or an `ErasedInstantiator` of a constant's, which need not be
	/// `Instantiable` as what an `Instantiator` builds must be.
	private(set) var wrapperTypes = [TypeDescription]()
	/// ZZ: kinds whose functions are all `@Sendable`, though the property's wrapper is not: the re-entry is a `Sendable` wrapper.
	private(set) var zzIsMarked = [Bool]()
	private(set) var zzRewraps = [Bool]()
	/// What each kind's re-entry is bound and taken as.
	private(set) var names = [String]()
	/// The kind whose re-entry each variant's function binds.
	private(set) var kindByVariant: [Int?]
	/// The keys of the world's loops.
	private(set) var shapes = [LoopReentryShape]()

	private let bodies: [Body]
	private let isOnCycle: [Bool]
	private let properties: [Property?]
	/// The names of the functions that build the world's variants, after the label of each.
	let functionNames: Set<String>
	/// Where each variant on a cycle is in `shapes`.
	private var places = [Place?]()
	/// The kinds of each loop, and those of them whose re-entries some call may use, by their numbers in its shape.
	private var kindsBuiltByLoop = [[Int]]()
	private var kindsByLoop = [[Int]]()
	/// Each kind's loop and number there, where some call may use its re-entry.
	private var placeByKind = [(loop: Int, number: Int)?]()
	/// By loop and form (`LoopReentryAnswer.index(of:)`), the kinds whose re-entries it takes, in order.
	private var kindsTakenByForm = [[[Int]]]()
	private var answers = [LoopReentryAnswer]()

	/// Whether a loop that would use re-entries enters again a function that takes a value and has no re-entry.
	private var leavesValueOfFunctionWithoutKind = false

	private struct Place {
		let loop: Int
		let function: Int
	}

	// MARK: Kinds

	/// The kind `property`'s function would bind a re-entry of, or `nil` where none is made: a lazy wrapper's, or an
	/// optional constant's, which no wrapper builds.
	private static func kind(of property: Property, isErased: Bool) -> (kind: Kind, wrapper: TypeDescription)? {
		switch property.propertyType {
		case .sendableLazilyInstantiated where ZZSeams.isOff, .lazilyInstantiated where ZZSeams.isOff:
			nil
		case .sendableLazilyInstantiated:
			property.typeDescription.lazilyInstantiatedInstanceType.map { (Kind(property), .simple(name: Dependency.sendableErasedInstantiatorType, generics: [.void(.tuple), $0])) }
		case .lazilyInstantiated:
			(Kind(property), .simple(name: Dependency.erasedInstantiatorType, generics: [.void(.tuple), Kind(property).type]))
		case .constant:
			isErased || property.typeDescription.isOptional ? nil : (Kind(property), .simple(name: Dependency.erasedInstantiatorType, generics: [.void(.tuple), property.typeDescription]))
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			(Kind(property), property.typeDescription)
		}
	}

	private mutating func readKinds(in world: some NodeRecordWholeWorld) {
		// A variant entered by calls of more than one kind holds none of its own: which it is depends on the call.
		var enteredAs = [Kind?](repeating: nil, count: bodies.count)
		var isEnteredAsTwoKinds = [Bool](repeating: false, count: bodies.count)
		for call in bodies.lazy.flatMap(\.calls) {
			let callee = Int(call.callee)
			let kind = Kind(call.property)
			isEnteredAsTwoKinds[callee] = isEnteredAsTwoKinds[callee] || enteredAs[callee].map { $0 != kind } ?? false
			enteredAs[callee] = kind
		}
		if ZZenvironment["ZZ"] != nil {
			for variant in bodies.indices where isOnCycle[variant] {
				let named = Set(bodies.flatMap(\.calls).filter { Int($0.callee) == variant }.map { "\($0.property.label):\($0.property.typeDescription.asSource)" }).sorted()
				let hasForwarded = world.scope(of: world.declaration(of: Int32(variant))).instantiable.dependencies.contains(where: { $0.source == .forwarded })
				FileHandle.standardError.write(Data("ZZ fn v\(variant) \(isEnteredAsTwoKinds[variant] ? "TWO" : "one") \(hasForwarded ? "FWD" : "") \(named)\n".utf8))
			}
		}
		var numberByKind = [Kind: Int]()
		for variant in bodies.indices where isOnCycle[variant] && !isEnteredAsTwoKinds[variant] {
			let declaration = world.declaration(of: Int32(variant))
			// A function that takes a forwarded property is handed it by each call, which a re-entry could not take.
			guard let property = properties[variant],
			      !world.scope(of: declaration).instantiable.dependencies.contains(where: { $0.source == .forwarded }),
			      let (kind, wrapper) = Self.kind(of: property, isErased: world.isErased(declaration))
			else { continue }
			let isMarked = world.wholeWorld?.sendableMarkOfOwnCalls(Int32(variant)) ?? false
			if let number = numberByKind[kind] {
				kindByVariant[variant] = number
				zzIsMarked[number] = zzIsMarked[number] && isMarked
			} else {
				numberByKind[kind] = kinds.count
				kindByVariant[variant] = kinds.count
				kinds.append(kind)
				wrapperTypes.append(wrapper)
				zzIsMarked.append(isMarked)
			}
		}
	}

	/// The kind a call that builds `property` tries before it enters `callee` afresh.
	private func kind(triedByCallBuilding property: Property, into callee: VariantID) -> Int? {
		kindByVariant[Int(callee)].flatMap { kinds[$0] == Kind(property) ? $0 : nil }
	}

	// MARK: Loops

	/// Reads the loops: the parts of the calls in which every function reaches every other, where the functions of one kind
	/// count as one, since a call of the kind may enter any of them.
	private mutating func readLoops(in world: some NodeRecordWholeWorld) {
		let kindCount = kinds.count
		func vertex(_ variant: Int) -> Int {
			kindByVariant[variant].map { bodies.count + $0 } ?? variant
		}
		var calleesByVertex = [[Int]](repeating: [], count: bodies.count + kindCount)
		for variant in bodies.indices where isOnCycle[variant] {
			calleesByVertex[vertex(variant)] += bodies[variant].calls.map { vertex(Int($0.callee)) }
		}
		let graph = OrderedGraph(roots: bodies.indices.filter { isOnCycle[$0] }.map(vertex)) { calleesByVertex[$0] }
		var loopByVertex = [Int?](repeating: nil, count: calleesByVertex.count)
		for (node, vertex) in graph.nodes.enumerated() {
			loopByVertex[vertex] = graph.component(of: node)
		}
		let loopByVariant = bodies.indices.map { isOnCycle[$0] ? loopByVertex[vertex($0)] : nil }
		let readsValueItself = variantsReadingValueThemselves(in: world)
		let leadsToRead = variantsLeadingToRead(among: readsValueItself)
		var takesValue = [Bool](repeating: false, count: bodies.count)
		var isEntered = takesValue
		for (caller, body) in bodies.enumerated() {
			for call in body.calls {
				takesValue[Int(call.callee)] = takesValue[Int(call.callee)] || call.bindsValue
				isEntered[Int(call.callee)] = isEntered[Int(call.callee)] || loopByVariant[caller] != loopByVariant[Int(call.callee)]
			}
		}
		var variantsByLoop = [[Int]](repeating: [], count: graph.componentCount)
		for variant in bodies.indices {
			if let loop = loopByVariant[variant] {
				variantsByLoop[loop].append(variant)
			}
		}
		places = [Place?](repeating: nil, count: bodies.count)
		placeByKind = [(loop: Int, number: Int)?](repeating: nil, count: kindCount)
		for variants in variantsByLoop {
			readLoop(of: variants, loopByVariant: loopByVariant, isEntered: isEntered, takesValue: takesValue, readsValueItself: readsValueItself, leadsToRead: leadsToRead)
		}
	}

	private mutating func readLoop(of variants: [Int], loopByVariant: [Int?], isEntered: [Bool], takesValue: [Bool], readsValueItself: [Bool], leadsToRead: [Bool]) {
		let loop = shapes.count
		// Numbered by a walk from the functions entered, in the order of what they build, so that roots that enter the loop
		// alike number it alike.
		var walked = variants.filter { isEntered[$0] }.map { (variant: $0, text: properties[$0]?.asSource ?? "") }.sorted { ($0.text, $0.variant) < ($1.text, $1.variant) }.map(\.variant)
		for (function, variant) in walked.enumerated() {
			places[variant] = Place(loop: loop, function: function)
		}
		var next = 0
		while next < walked.count {
			for call in bodies[walked[next]].calls where loopByVariant[Int(call.callee)] == loopByVariant[walked[next]] && places[Int(call.callee)] == nil {
				places[Int(call.callee)] = Place(loop: loop, function: walked.count)
				walked.append(Int(call.callee))
			}
			next += 1
		}
		// A function only a re-entry enters, since another of its kind is the one entered.
		for variant in variants where places[variant] == nil {
			places[variant] = Place(loop: loop, function: walked.count)
			walked.append(variant)
		}
		var kindsBuilt = [Int]()
		var numberByKind = [Int: Int]()
		for kind in walked.compactMap({ kindByVariant[$0] }) where numberByKind[kind] == nil {
			numberByKind[kind] = kindsBuilt.count
			kindsBuilt.append(kind)
		}
		kindsBuiltByLoop.append(kindsBuilt)
		let shape = LoopReentryShape(
			functions: walked.map { variant in
				LoopReentryShape.Function(
					ownKind: kindByVariant[variant].flatMap { numberByKind[$0] },
					calls: bodies[variant].calls.filter { loopByVariant[Int($0.callee)] == loopByVariant[variant] }.map { call in
						LoopReentryShape.Call(callee: places[Int(call.callee)]?.function ?? 0, kind: kind(triedByCallBuilding: call.property, into: call.callee).flatMap { numberByKind[$0] })
					},
					readsItsValue: readsValueItself[variant] || bodies[variant].calls.contains { call in
						loopByVariant[Int(call.callee)] != loopByVariant[variant] && leadsToRead[Int(call.callee)]
					},
					takesValue: takesValue[variant],
					isEntered: isEntered[variant],
					isSendable: properties[variant]?.propertyType.isSendable ?? false,
				)
			},
			kindCount: kindsBuilt.count,
			// A `@Sendable` function closes on no function outside it that is not, as 2.4.6 began a `@Sendable` function's
			// closing afresh.
			kindsNotSendable: kindsBuilt.indices.filter { !wrapperTypes[kindsBuilt[$0]].propertyType.isSendable },
		)
		// A re-entry no call may use is bound and then left out, as nothing reads it, and is no part of the answer, which is so
		// as large as what the loop's functions can take.
		let (kindsEnteredAgain, entersAgainWithoutKind) = shape.kindsEnteredAgain()
		leavesValueOfFunctionWithoutKind = leavesValueOfFunctionWithoutKind || entersAgainWithoutKind && !kindsEnteredAgain.isEmpty
		let loopKinds = kindsEnteredAgain.elements.map { kindsBuilt[$0] }
		for (number, kind) in loopKinds.enumerated() {
			placeByKind[kind] = (loop, number)
		}
		kindsByLoop.append(loopKinds)
		shapes.append(shape.keeping(kindsEnteredAgain))
	}

	/// The variants whose bodies, with the places of variants on no cycle beneath them, hold a hole, or a call on a cycle
	/// that a place beneath them binds a value for.
	private func variantsReadingValueThemselves(in world: some NodeRecordWholeWorld) -> [Bool] {
		var isHeldBy = [[Int]](repeating: [], count: bodies.count)
		var readsValue = [Bool](repeating: false, count: bodies.count)
		for (variant, body) in bodies.enumerated() {
			for place in body.places {
				isHeldBy[Int(place)].append(variant)
			}
			readsValue[variant] = world.kind(of: world.declaration(of: Int32(variant))) == .hole || !world.isMockWorld && world.scope(of: world.declaration(of: Int32(variant))).seamCall != nil || !isOnCycle[variant] && body.calls.contains(where: \.bindsValue)
		}
		return Self.spreading(readsValue, along: isHeldBy)
	}

	/// The variants that read a value or call one that may.
	private func variantsLeadingToRead(among readsValue: [Bool]) -> [Bool] {
		var callers = [[Int]](repeating: [], count: bodies.count)
		for (variant, body) in bodies.enumerated() {
			for call in body.calls {
				callers[Int(call.callee)].append(variant)
			}
		}
		return Self.spreading(readsValue, along: callers)
	}

	private static func spreading(_ marks: [Bool], along edges: [[Int]]) -> [Bool] {
		var marks = marks
		var open = marks.indices.filter { marks[$0] }
		while let node = open.popLast() {
			GenerationWork.record(edges[node].count, by: .readingLoopReentries)
			for target in edges[node] where !marks[target] {
				marks[target] = true
				open.append(target)
			}
		}
		return marks
	}

	// MARK: Answers

	/// Takes each loop's answer from `answers`, the module's, and the labels each re-entry is handed. Returns whether the
	/// loops can be written with re-entries.
	mutating func take(_ moduleAnswers: LoopReentryAnswers, in world: some NodeRecordWholeWorld, zzLevelWitnesses: [Int: Set<Int>] = [:]) -> Bool {
		// Each root's shapes were folded before any root was lowered (`MockLowering.loopReentryShapes(recordFacts:)`), from
		// the calls its records walk here. A shape the records number another way is folded here, and counted as a fold is.
		answers = shapes.enumerated().map { loop, shape in
			var forced = [Int: LoopReentryKinds]()
			for (variant, kinds) in zzLevelWitnesses {
				guard let place = places[variant], place.loop == loop else { continue }
				forced[place.function] = LoopReentryKinds(kinds.compactMap { number(of: $0, inLoopOf: VariantID(variant)) })
			}
			return forced.isEmpty ? moduleAnswers.answer(for: shape) ?? LoopReentryFold.answer(for: shape) : LoopReentryFold.answer(for: shape, zzLevelWitnesses: forced)
		}
		if let ZZ = ZZenvironment["ZZ"], !ZZ.isEmpty {
			FileHandle.standardError.write(Data("ZZ take noKind=\(leavesValueOfFunctionWithoutKind) twoWays=\(answers.contains(where: \.leavesTwoWaysToNeedNoValue)) labels=\(labelsHandedByKind(in: world) == nil) shapes=\(shapes.count)\n".utf8))
		}
		guard !leavesValueOfFunctionWithoutKind, !answers.contains(where: \.leavesTwoWaysToNeedNoValue), let labels = labelsHandedByKind(in: world) else { return false }
		labelsHanded = labels
		nameKinds()
		kindsTakenByForm = answers.enumerated().map { loop, answer in
			answer.forms.map { form in
				let taken = form.taken.elements.map { kindsByLoop[loop][$0] }.sorted()
				GenerationWork.record(taken.count + 1, by: .readingLoopReentries)
				return taken
			}
		}
		for variant in bodies.indices where isReached(Int32(variant), takingNoValue: true) {
			positionOfSecondFunction[Int32(variant)] = secondFunctions.count
			secondFunctions.append(Int32(variant))
		}
		return true
	}

	func zzKind(_ property: Property, into callee: Int) -> Int? {
		kind(triedByCallBuilding: property, into: VariantID(callee))
	}

	func zzHeld(inBodyOf variant: VariantID, takingNoValue: Bool) -> (certain: Set<Int>, all: Set<Int>) {
		let own = Set([kindByVariant[Int(variant)]].compactMap(\.self))
		let taken = kindsTaken(by: variant, takingNoValue: takingNoValue)
		return (own.union(taken.filter { alwaysHolds($0, inBodyOf: variant, takingNoValue: takingNoValue) }), own.union(taken))
	}

	/// ZZ: whether `variant` has a second function, and whether that one takes every level but some.
	func zzSecondFunction(of variant: VariantID) -> (exists: Bool, takesOtherLevels: Bool) {
		guard let place = places[Int(variant)] else { return (false, false) }
		return (answers[place.loop].witnesses[place.function] != nil, answers[place.loop].zzTakesOtherLevels.contains(place.function))
	}

	func zzLeadsToLoop(_ variant: VariantID) -> Bool {
		!bodies[Int(variant)].calls.isEmpty
	}

	/// ZZ: whether a `Sendable` function not yet open closes on `entered`, entered where `held` are held.
	func closesInSendableFunction(_ entered: Int, holding held: Set<Int>) -> Bool {
		guard let enteredKind = kindByVariant[entered] else { return false }
		var seen = Set<[Int]>([[entered, 0]])
		var open = [[entered, 0]]
		while let next = open.popLast() {
			for call in bodies[next[0]].calls {
				let callee = Int(call.callee)
				let kind = kind(triedByCallBuilding: call.property, into: call.callee)
				if kind == enteredKind {
					if next[1] == 1 {
						return true
					}
					continue
				}
				if let kind, held.contains(kind) {
					continue
				}
				let state = [callee, next[1] == 1 || call.property.propertyType.isSendable ? 1 : 0]
				if seen.insert(state).inserted {
					open.append(state)
				}
			}
		}
		return false
	}

	/// ZZ: whether 2.4.6 makes the function that `property`'s call in `caller`'s body enters `@Sendable`.
	func zzEntersSendableFunction(_ property: Property, _ callee: VariantID, inBodyOf caller: VariantID) -> Bool {
		property.propertyType.isSendable || closesInSendableFunction(Int(callee), holding: zzHeld(inBodyOf: caller, takingNoValue: false).certain)
	}

	/// ZZ: whether a call of a loop hands over a builder value.
	var zzHandsValue: Bool {
		bodies.contains { body in body.calls.contains(where: \.bindsValue) }
	}

	/// ZZ: the first call into a function whose wrapper is not `Sendable` that 2.4.6 would make `@Sendable` on some routes
	/// only, or other than its one function is: `@Sendable` where a `Sendable` function not yet open closes on it.
	func zzCallSendableOnSomeRoutes(in world: some NodeRecordWholeWorld) -> String? {
		func isMarked(_ variant: Int) -> Bool {
			world.wholeWorld?.sendableMarkOfOwnCalls(Int32(variant)) ?? false
		}
		guard !ZZSeams.isOff else { return nil }
		for call in bodies.lazy.flatMap(\.calls) where call.zzHandsValueWithoutRoute {
			if let kind = kindByVariant[Int(call.callee)], zzRewraps[kind], isReached(call.callee, takingNoValue: false) {
				return "value of v\(call.callee) without a closure"
			}
		}
		for caller in bodies.indices {
			for call in bodies[caller].calls where !call.property.propertyType.isSendable && call.zzBindingCount > 1 {
				let callee = Int(call.callee)
				ZZtext("COND2? v\(caller) -> v\(callee) \(call.property.asSource) marked \(isMarked(callee))")
				for takingNoValue in [false, true] where isWritten(Int32(caller), takingNoValue: takingNoValue) {
					if let kind = kind(triedByCallBuilding: call.property, into: call.callee), kindByVariant[caller] == kind || alwaysHolds(kind, inBodyOf: Int32(caller), takingNoValue: takingNoValue) {
						continue
					}
					if case .withoutValue = target(ofCallBuilding: call.property, into: call.callee, inBodyOf: Int32(caller), takingNoValue: takingNoValue) {
						continue
					}
					let own = Set([kindByVariant[caller]].compactMap(\.self))
					let mayHold = own.union(kindsTaken(by: Int32(caller), takingNoValue: takingNoValue))
					let holds = own.union(mayHold.filter { alwaysHolds($0, inBodyOf: Int32(caller), takingNoValue: takingNoValue) })
					let (most, least) = (closesInSendableFunction(callee, holding: holds), closesInSendableFunction(callee, holding: mayHold))
					ZZtext("COND2 v\(caller) -> v\(callee) \(call.property.asSource) most \(most) least \(least) is \(isMarked(callee)) bindings \(call.zzBindingCount)")
					if most != least || most != isMarked(callee) {
						return "v\(caller)\(takingNoValue ? " second" : "") -> v\(callee) \(call.property.asSource) most \(most) least \(least) is \(isMarked(callee))"
					}
				}
			}
		}
		return nil
	}

	/// The variants with a second function, which takes no value, in order.
	private(set) var secondFunctions = [VariantID]()
	private var positionOfSecondFunction = [VariantID: Int]()
	/// By kind, the labels its function reads from above that another function of its loop declares: its re-entry is handed
	/// them where it is used, as 2.4.6's nested functions took them.
	private(set) var labelsHanded = [[Property]]()

	/// A re-entry is named after its kind's label, and where another kind of its loop shares the label, after its type too,
	/// never by the order the kinds are met in.
	private mutating func nameKinds() {
		names = [String](repeating: "", count: kinds.count)
		for loopKinds in kindsBuiltByLoop {
			let kindsByLabel = Dictionary(grouping: loopKinds) { kinds[$0].label }
			for kind in loopKinds {
				names[kind] = nameApartFromFunctions(builtAs: kinds[kind].type, sharesLabel: kindsByLabel[kinds[kind].label, default: []].count > 1) { ReservedName.reentryName(ofLabel: kinds[kind].label, typeIdentifier: $0) }
			}
		}
	}

	/// `name` without a type, or with that of what is built, where another kind shares the label or a label of the world is
	/// spelled so that the function that builds it has the name already: a local of that name would hide the function.
	private func nameApartFromFunctions(builtAs type: TypeDescription, sharesLabel: Bool = false, _ name: (_ typeIdentifier: String?) -> String) -> String {
		let nameWithoutType = name(nil)
		return sharesLabel || functionNames.contains(nameWithoutType) ? name(type.asIdentifier) : nameWithoutType
	}

	private static func isLazy(_ property: Property) -> Bool {
		switch property.propertyType {
		case .lazilyInstantiated, .sendableLazilyInstantiated: true
		case .constant, .erasedInstantiator, .instantiator, .sendableErasedInstantiator, .sendableInstantiator: false
		}
	}

	private func labelsHandedByKind(in world: some NodeRecordWholeWorld) -> [[Property]]? {
		var readLabels = [Set<String>](repeating: [], count: kinds.count)
		var requiredLabels = readLabels
		// The labels the kind's own wrappers are built under, each of which its re-entry is.
		var ownLabels = kinds.map { Set([$0.label]) }
		for body in bodies {
			for call in body.calls {
				if let kind = kindByVariant[Int(call.callee)] {
					ownLabels[kind].insert(call.property.label)
				}
			}
		}
		for variant in bodies.indices {
			guard let kind = kindByVariant[variant] else { continue }
			let declaration = world.declaration(of: Int32(variant))
			let declared = Set(NodeRecords.labelsDeclared(by: declaration, in: world))
			for position in world.reads(of: declaration) {
				let read = world.read(position)
				let label = world.text(ofLabel: read.label)
				guard read.channel.readsValueOfLabel, !declared.contains(label) else { continue }
				readLabels[kind].insert(label)
				if case .value = read.channel {
					requiredLabels[kind].insert(label)
				}
			}
		}
		// By label, the ways the loops' functions declare it, each with the kind whose functions declare it so, or `nil` where
		// those of more than one kind do, or one of none.
		var declarationsByLabel = [String: [(property: Property, onlyKind: Int?)]]()
		var positionByDeclaration = [Property: Int]()
		for variant in bodies.indices where isOnCycle[variant] {
			for dependency in world.scope(of: world.declaration(of: Int32(variant))).instantiable.dependencies {
				GenerationWork.record(1, by: .readingLoopReentries)
				let property = dependency.property
				if case .received = dependency.source {
					continue
				} else if let position = positionByDeclaration[property] {
					if declarationsByLabel[property.label]?[position].onlyKind != kindByVariant[variant] {
						declarationsByLabel[property.label]?[position].onlyKind = nil
					}
				} else {
					positionByDeclaration[property] = declarationsByLabel[property.label, default: []].count
					declarationsByLabel[property.label, default: []].append((property, kindByVariant[variant]))
				}
			}
		}
		var handed = [[String: TypeDescription]](repeating: [:], count: kinds.count)
		for kind in kinds.indices {
			for label in readLabels[kind] where !ownLabels[kind].contains(label) {
				// Two types beside the kind's own can't both be handed, so this stops at the second.
				for (property, onlyKind) in declarationsByLabel[label, default: []] where onlyKind == nil || onlyKind != kind {
					GenerationWork.record(1, by: .readingLoopReentries)
					let type = property.typeDescription.unwrapped
					// A wrapper whose instance is made where it is read can't be handed as the value, nor one label as two types, nor
					// an optional, or a closure a wrapper keeps, as a value that is there.
					guard !Self.isLazy(property), !(requiredLabels[kind].contains(label) && (property.typeDescription.isOptional || type.asFunctionParameter != type)), handed[kind][label].map({ $0 == type }) ?? true else { return nil }
					handed[kind][label] = type
				}
			}
		}
		return kinds.indices.map { kind in
			handed[kind].sorted { $0.key < $1.key }.map { label, type in
				Property(label: label, typeDescription: requiredLabels[kind].contains(label) ? type : .optional(type))
			}
		}
	}

	// MARK: Reading the answers

	/// What a call in a variant's body is, with kinds as the plan numbers them.
	typealias Target = LoopReentryAnswer.Target

	/// Whether any call reaches the function of `variant` that takes its value, or the second, which takes none.
	func isReached(_ variant: VariantID, takingNoValue: Bool) -> Bool {
		answer(of: variant, takingNoValue: takingNoValue)?.isReached ?? false
	}

	/// Whether `variant`'s function, or its second, is written: the second, and the function of a variant on a cycle, only
	/// where a call reaches it.
	func isWritten(_ variant: VariantID, takingNoValue: Bool) -> Bool {
		places[Int(variant)] == nil ? !takingNoValue : isReached(variant, takingNoValue: takingNoValue)
	}

	/// The index of `variant`'s second function among the functions the layout is handed, which follow the `count` first
	/// functions, or `nil` for a first function, whose index is its variant's.
	func index(ofFunctionOf variant: VariantID, takingNoValue: Bool, after count: Int) -> Int? {
		takingNoValue ? positionOfSecondFunction[variant].map { count + $0 } : nil
	}

	/// What the call that builds `property` in `caller`'s body, or its second function's, is.
	func target(ofCallBuilding property: Property, into callee: VariantID, inBodyOf caller: VariantID, takingNoValue: Bool) -> Target {
		guard let place = places[Int(callee)] else { return .withValue }
		let answer = answers[place.loop]
		guard let callerPlace = places[Int(caller)], callerPlace.loop == place.loop else {
			return answer.witnesses[place.function]?.isEmpty ?? false ? .withoutValue : .withValue
		}
		let call = LoopReentryShape.Call(callee: place.function, kind: kind(triedByCallBuilding: property, into: callee).flatMap { number(of: $0, inLoopOf: callee) })
		let target = answer.target(of: call, in: LoopReentryAnswer.Form(function: callerPlace.function, takesNoValue: takingNoValue))
		return if case let .withoutValueWhereHeld(needed) = target {
			.withoutValueWhereHeld(needed.map { kindsByLoop[place.loop][$0] }.sorted())
		} else {
			target
		}
	}

	/// The kind whose re-entry the call that builds `property` in `caller`'s body tries first: one the body binds or takes.
	func kindTried(byCallBuilding property: Property, into callee: VariantID, inBodyOf caller: VariantID, takingNoValue: Bool) -> Int? {
		kind(triedByCallBuilding: property, into: callee).flatMap { has($0, inBodyOf: caller, takingNoValue: takingNoValue) ? $0 : nil }
	}

	/// Whether `variant`'s function binds `kind`'s re-entry or takes it.
	func has(_ kind: Int, inBodyOf variant: VariantID, takingNoValue: Bool) -> Bool {
		guard let number = number(of: kind, inLoopOf: variant) else { return false }
		return kindByVariant[Int(variant)] == kind || answer(of: variant, takingNoValue: takingNoValue)?.taken.contains(number) ?? false
	}

	/// The number of `kind` in the loop `variant` is in, or `nil` where it is no kind of that loop.
	private func number(of kind: Int, inLoopOf variant: VariantID) -> Int? {
		placeByKind[kind].flatMap { $0.loop == places[Int(variant)]?.loop ? $0.number : nil }
	}

	/// The kinds whose re-entries `variant`'s function takes, in order.
	func kindsTaken(by variant: VariantID, takingNoValue: Bool) -> [Int] {
		places[Int(variant)].map { kindsTakenByForm[$0.loop][LoopReentryAnswer.index(of: LoopReentryAnswer.Form(function: $0.function, takesNoValue: takingNoValue))] } ?? []
	}

	/// Whether every route into `variant`'s function holds `kind`'s re-entry, which it then takes as a value that is there.
	func alwaysHolds(_ kind: Int, inBodyOf variant: VariantID, takingNoValue: Bool) -> Bool {
		guard let number = number(of: kind, inLoopOf: variant) else { return false }
		return answer(of: variant, takingNoValue: takingNoValue)?.held.contains(number) ?? false
	}

	/// The re-entry of `kind` as `variant`'s function takes it.
	func parameter(of kind: Int, inBodyOf variant: VariantID, takingNoValue: Bool) -> Property {
		let type = reentryType(of: kind)
		return Property(label: names[kind], typeDescription: alwaysHolds(kind, inBodyOf: variant, takingNoValue: takingNoValue) ? type : .optional(type))
	}

	/// The re-entries `variant`'s function takes, as its parameters.
	func parameters(of variant: VariantID, takingNoValue: Bool) -> [TypeFactsParameter] {
		kindsTaken(by: variant, takingNoValue: takingNoValue).map { TypeFactsParameter(property: parameter(of: $0, inBodyOf: variant, takingNoValue: takingNoValue), readsInstanceOfWrapper: false) }
	}

	/// A wrapper, or where the re-entry is handed labels, a closure of them that makes it, which a `@Sendable` function that
	/// makes a `Sendable` wrapper captures, as it does the wrapper.
	func reentryType(of kind: Int) -> TypeDescription {
		guard !labelsHanded[kind].isEmpty else { return wrapperTypes[kind] }
		let closure = TypeDescription.closure(arguments: labelsHanded[kind].map(\.typeDescription), isAsync: false, doesThrow: false, returnType: wrapperTypes[kind])
		return wrapperTypes[kind].propertyType.isSendable ? .attributed(closure, specifiers: [], attributes: ["Sendable"]) : closure
	}

	/// What a call of `callee`'s function from `caller`'s passes a re-entry it takes.
	enum Argument {
		/// The re-entry, if the body has it.
		case reentry
		/// `nil`: the caller always holds a re-entry beside which it is unneeded.
		case unneeded
		/// The re-entry where none of these kinds, as their loop numbers them, each of which the caller may hold, is held.
		/// `extending` is the kind whose own condition, for the same call, is all of these but that kind.
		case unneededBeside(LoopReentryKinds, extending: Int?)
	}

	func argument(for kind: Int, ofCallOf callee: VariantID, takingNoValue: Bool, inBodyOf caller: VariantID, callerTakingNoValue: Bool) -> Argument {
		GenerationWork.record(1, by: .readingLoopReentries)
		guard let place = places[Int(callee)], places[Int(caller)]?.loop == place.loop, let number = number(of: kind, inLoopOf: callee),
		      let answer = answer(of: callee, takingNoValue: takingNoValue),
		      let unneeded = answer.unneeded[number], !unneeded.beside.isEmpty,
		      !(takingNoValue && answers[place.loop].witnesses[place.function]?.contains(number) ?? false),
		      let held = self.answer(of: caller, takingNoValue: callerTakingNoValue)
		else { return .reentry }
		guard unneeded.beside.isDisjoint(with: held.held) else { return .unneeded }
		let own = kindByVariant[Int(caller)].flatMap { self.number(of: $0, inLoopOf: caller) }
		let kindsHeld = held.taken.union(LoopReentryKinds(own.map { [$0] } ?? []))
		let beside = unneeded.beside.intersection(kindsHeld)
		guard !beside.isEmpty else { return .reentry }
		let extended = unneeded.last.flatMap { last in
			answer.unneeded[last].map { $0.beside.intersection(kindsHeld) }.flatMap { $0 == beside.subtracting(LoopReentryKinds([last])) && !$0.isEmpty ? kindsByLoop[place.loop][last] : nil }
		}
		return .unneededBeside(beside, extending: extended)
	}

	private func answer(of variant: VariantID, takingNoValue: Bool) -> LoopReentryAnswer.FormAnswer? {
		places[Int(variant)].map { answers[$0.loop][LoopReentryAnswer.Form(function: $0.function, takesNoValue: takingNoValue)] }
	}

	// MARK: Handing re-entries on

	/// Has `call`, a call of `callee`'s function in `caller`'s body, hand each re-entry the function takes: `nil` for one the
	/// body lacks or that is unneeded beside one it always holds, and one unneeded beside others the body may hold only where
	/// it lacks those. Returns the places the call reads its conditions from, which stand before it.
	func hand(to call: inout ClosingPlaceRecord, of callee: VariantID, takingNoValue: Bool, inBodyOf caller: VariantID, callerTakingNoValue: Bool) -> [GeneratedCode] {
		var arguments = call.cycleArguments
		var positionByLabel = [String: Int]()
		for (position, argument) in arguments.enumerated() {
			positionByLabel[argument.argumentLabel] = position
		}
		func passNil(_ label: String) {
			guard let position = positionByLabel[label] else { return }
			arguments[position] = PlaceRead(argumentLabel: label, label: arguments[position].label, property: arguments[position].property, source: .nil)
		}
		var use = call.reentryUse ?? ReentryUse()
		var neededBeside = [(kind: Int, beside: LoopReentryKinds, count: Int, extending: Int?)]()
		for kind in kindsTaken(by: callee, takingNoValue: takingNoValue) {
			let isHeld = has(kind, inBodyOf: caller, takingNoValue: callerTakingNoValue)
			switch argument(for: kind, ofCallOf: callee, takingNoValue: takingNoValue, inBodyOf: caller, callerTakingNoValue: callerTakingNoValue) {
			case .unneeded:
				passNil(names[kind])
				use.labelsUnneeded.insert(names[kind])
			case .reentry where !isHeld, .unneededBeside where !isHeld:
				passNil(names[kind])
			case .reentry:
				break
			case let .unneededBeside(beside, extending):
				neededBeside.append((kind, beside, beside.count, extending))
			}
		}
		call.cycleArguments = arguments
		// Each condition made of another's follows it, so that a chain of them is as long as its kinds.
		var places = [GeneratedCode]()
		var nameByKind = [Int: String]()
		func besideNames(of beside: LoopReentryKinds) -> [String] {
			(self.places[Int(callee)].map { place in beside.elements.map { kindsByLoop[place.loop][$0] } } ?? []).sorted().map { names[$0] }
		}
		for (kind, beside, count, extending) in neededBeside.sorted(by: { ($0.count, $0.kind) < ($1.count, $1.kind) }) {
			guard count > 1 else {
				use.conditions[names[kind]] = besideNames(of: beside).first.map { .missing($0) }
				continue
			}
			let name = nameApartFromFunctions(builtAs: call.property.typeDescription) { ReservedName.reentryNeedName(of: names[kind], byCallBuilding: call.property.label, typeIdentifier: $0, takingNoValue: takingNoValue) }
			let (conditions, reads): ([String], [String]) = if let extending, let extended = nameByKind[extending] {
				([extended, "\(names[extending]) == nil"], [extended, names[extending]])
			} else {
				(besideNames(of: beside).map { "\($0) == nil" }, besideNames(of: beside))
			}
			GenerationWork.record(reads.count, by: .readingLoopReentries)
			nameByKind[kind] = name
			use.conditions[names[kind]] = .holds(name)
			places.append(.place(PlacePlan(code: .empty, record: .alias(AliasPlaceRecord(
				property: Property(label: name, typeDescription: .simple(name: "Bool")),
				fulfillingProperty: nil,
				text: "let \(name) = \(conditions.joined(separator: " && "))",
				reads: reads.map(PlaceRead.init(reentryValueNamed:)),
			)))))
		}
		if !use.conditions.isEmpty || !use.labelsUnneeded.isEmpty {
			call.reentryUse = use
		}
		return places
	}

	/// Has `call`, of `callee`'s second function in `caller`'s body, bind what the function builds under a name of its own,
	/// which it returns, where the body has the re-entries of `kinds`, which the function takes as values that are there, and
	/// `nil` elsewhere. A constant is built as it is bound, so one a re-entry the body may hold builds is bound to `nil` where
	/// the body has that re-entry.
	func bindWhereHeld(_ kinds: [Int], _ call: inout ClosingPlaceRecord, into callee: VariantID, inBodyOf caller: VariantID, callerTakingNoValue: Bool) -> String {
		let name = nameApartFromFunctions(builtAs: call.property.typeDescription) { ReservedName.valueOfSecondFunctionName(ofLabel: call.property.label, typeIdentifier: $0) }
		call.rebindsRenameAs = Property(label: name, typeDescription: .optional(call.property.typeDescription.unwrapped))
		var use = call.reentryUse ?? ReentryUse()
		use.bindsWhereHeld = kinds.map { names[$0] }
		if call.property.propertyType.isConstant {
			use.bindsWhereMissing = kindTried(byCallBuilding: call.property, into: callee, inBodyOf: caller, takingNoValue: callerTakingNoValue).map { names[$0] }
		}
		call.reentryUse = use
		return name
	}
}
