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

/// What lies above each variant on the routes its code is written along: which calls declare the functions of fills there,
/// and whether a `@Sendable` function, which captures no plain one, lies on the way. A filled call asks it where its own plain
/// functions may be declared, and whether a plain function it names of a call above it is in its reach on every route.
///
/// Made once for a world, the first time a filled call asks, and handed down with each call, so a call deep in a loop
/// searches nothing above it. Keyed by variant and by fill key, which names the place a fill fills (`ScopeGenerator.fillKey(of:)`),
/// never by the name of a function: two calls can declare functions of one name, and two calls of one seam declare one key,
/// whose function each route finds in the nearer.
///
/// Answers for calls of seams only: a call of another module's public mock reads its first route alone
/// (`PublicMockEnclosingCalls`), and its loops past a `@Sendable` function stay refused.
///
/// A loop is answered once as a whole (`keysHandedDown(from:along:keySets:work:)`), so a call is looked at after all its callers.
/// Where the loop itself adds keys, each variant in it still takes one turn, and a loop that would need more is answered
/// with the keys above all of it, which refuses a call that names a function of another (`handKeysDown(inside:…)`).
///
/// It holds one entry per variant, the keys each call declares, and a few nodes per key and call for the sets of keys
/// (`KeySets`), for as long as the world's filled calls' records are made (`FillReferencesMemo`).
struct FilledCallRoutes: Sendable {
	/// - Parameter callerSources: What knows the caller of each variant on the route its records are made along
	///   (`FillCallerSources.caller(of:)`).
	init(world: TypeFactsGraph, callerSources: FillCallerSources) {
		OldAnswer.called("FilledCallRoutes:init:42")
		var work = world.declarationCount
		defer { GenerationWork.record(work, by: .findingRoutesOfFilledCalls) }
		// Only a call that lies in a fill of another has a call above it that declares functions.
		let isBuiltBeneathFill = FilledCallRecordsMemo.declarationsBuiltBeneathFill(in: world)
		guard (0..<DeclarationID(world.declarationCount)).contains(where: { declaration in
			NodeRecords.fillsAPlace(declaration, in: world) && (isBuiltBeneathFill[Int(declaration)] || world.construction(of: declaration) == .fill)
		}) else {
			(fillKeysDeclaredByCall, numberByKey, routes) = ([:], [:], Routes())
			return
		}
		(fillKeysDeclaredByCall, numberByKey) = Self.fillKeysDeclaredByCall(in: world, callerSources: callerSources, work: &work)
		routes = Self.routes(of: world, fillKeysDeclaredByCall: fillKeysDeclaredByCall, numberByKey: numberByKey, work: &work)
	}

	/// The keys of the fills each filled call declares, by the call's variant: those no call above it on the route its
	/// records are made along declares, which it names instead (`EnclosingFilledCalls`).
	let fillKeysDeclaredByCall: [VariantID: Set<String>]

	/// Whether every route to `variant` that passes a `@Sendable` function passes a call that declares the fills of `keys`.
	func passCallDeclaring(_ keys: Set<String>, beforeSendableFunctionReaches variant: VariantID) -> Bool {
		OldAnswer.called("FilledCallRoutes:passCallDeclaring:62")
		guard !routes.keysAbovePastSendableFunction.isEmpty, let keysAbove = routes.keysAbovePastSendableFunction[Int(variant)] else { return true }
		GenerationWork.record(keys.count, by: .findingRoutesOfFilledCalls)
		return keys.allSatisfy { key in
			numberByKey[key].map { KeySets.holds($0, in: keysAbove, keyCount: numberByKey.count, halves: routes.halves) } ?? false
		}
	}

	/// Whether some route to `variant` passes a `@Sendable` function inside a fill of a call above it, the variant's own
	/// function included. The root keeps a plain function of such a call after the body of a fill around it, outside that
	/// `@Sendable` function, unless the call declares it where it is spelled.
	func isPastSendableFunctionInFill(_ variant: VariantID) -> Bool {
		OldAnswer.called("FilledCallRoutes:isPastSendableFunctionInFill:73")
		return !routes.isPastSendableFunctionInFill.isEmpty && routes.isPastSendableFunctionInFill[Int(variant)]
	}

	// MARK: Private

	/// A call that writes its callee's code beneath its own: every call but that of a fill a call above already declares.
	private struct Step {
		let callee: VariantID
		/// Whether the callee is a fill the caller declares, around which the functions of all the caller's fills lie.
		let isFill: Bool
		/// Whether the caller declares that fill `@Sendable`: for a `@Sendable` builder, or since a `@Sendable` function re-enters
		/// the call and so calls it.
		let isSendableFill: Bool
	}

	/// What the routes to each variant pass, taken together. Empty where no call lies inside another's fill or no function is
	/// `@Sendable`, so every plain one is in reach of what it encloses.
	private struct Routes {
		/// By variant, the keys a call declares on every route that passes a `@Sendable` function; `nil` where none does.
		var keysAbovePastSendableFunction = [KeySets.ID?]()
		/// By variant, whether some route passes a `@Sendable` function inside a fill.
		var isPastSendableFunctionInFill = [Bool]()
		/// The halves of the sets of keys (`KeySets.halves`).
		var halves = [KeySets.Halves]()
	}

	/// A step of the routes, with the keys it adds to those above it: the caller's, where the callee is a fill it declares.
	private struct Descent {
		let callee: Int
		let keysAdded: KeySets.ID
	}

	/// Sets of numbered keys, each kept once, so that equal sets have one ID. A set is a binary tree over the numbers whose
	/// halves are sets too, shared with every set that holds the same numbers there: a call adds its keys to the set above it,
	/// and two routes meet, in steps that grow with the logarithm of the keys, since the answer for each pair of halves is kept.
	private struct KeySets {
		init(keyCount: Int) {
			OldAnswer.called("FilledCallRoutes:init:110")
			height = Self.height(keyCount: keyCount)
		}

		typealias ID = Int

		/// The empty set, at any height.
		static let empty: ID = 0

		/// How many numbers each set holds.
		private(set) var counts = [0, 1]

		/// The lower and the upper half of each set; the first two are the empty set and the set of one number, which have none.
		private(set) var halves = [Halves(lower: Self.empty, upper: Self.empty), Halves(lower: Self.empty, upper: Self.empty)]

		/// How many sets were looked at.
		private(set) var work = 0

		struct Halves: Hashable {
			let lower: ID
			let upper: ID
		}

		/// Whether the set holds `number`, where `halves` are those of sets of `keyCount` numbers.
		static func holds(_ number: Int, in set: ID, keyCount: Int, halves: [Halves]) -> Bool {
			OldAnswer.called("FilledCallRoutes:holds:134")
			var half = set
			for bit in (0..<height(keyCount: keyCount)).reversed() {
				half = number >> bit & 1 == 0 ? halves[half].lower : halves[half].upper
			}
			return half != empty
		}

		mutating func set(of numbers: [Int]) -> ID {
			OldAnswer.called("FilledCallRoutes:set:142")
			return numbers.reduce(Self.empty) { set, number in
				var half = Self.numberItself
				for bit in 0..<height {
					half = number >> bit & 1 == 0 ? self.set(of: Halves(lower: half, upper: Self.empty)) : self.set(of: Halves(lower: Self.empty, upper: half))
				}
				return union(set, half)
			}
		}

		mutating func union(_ set: ID, _ other: ID) -> ID {
			OldAnswer.called("FilledCallRoutes:union:152")
			work += 1
			guard set != other, other != Self.empty else { return set }
			guard set != Self.empty else { return other }
			let pair = Halves(lower: min(set, other), upper: max(set, other))
			if let union = unionByPair[pair] {
				return union
			} else {
				let (halves, otherHalves) = (halves[set], halves[other])
				let made = self.set(of: Halves(lower: union(halves.lower, otherHalves.lower), upper: union(halves.upper, otherHalves.upper)))
				unionByPair[pair] = made
				return made
			}
		}

		/// The keys in both sets, where `nil` stands for no route and so leaves out none.
		mutating func common(_ set: ID?, _ other: ID?) -> ID? {
			OldAnswer.called("FilledCallRoutes:common:168")
			guard let set, let other else {
				return set ?? other
			}
			return intersection(set, other)
		}

		/// The set of the one number a tree of no height holds.
		private static let numberItself: ID = 1

		/// How many halvings lead from a set of `keyCount` numbers to one number.
		private static func height(keyCount: Int) -> Int {
			OldAnswer.called("FilledCallRoutes:height:179")
			return Int.bitWidth - max(0, keyCount - 1).leadingZeroBitCount
		}

		private let height: Int
		private var setByHalves = [Halves: ID]()
		private var unionByPair = [Halves: ID]()
		private var intersectionByPair = [Halves: ID]()

		/// The sets are of one height, so both are the set of the number itself where one is, and the recursion ends there; it is
		/// as deep as the tree is high.
		mutating func intersection(_ set: ID, _ other: ID) -> ID {
			OldAnswer.called("FilledCallRoutes:intersection:190")
			work += 1
			guard set != other else { return set }
			guard set != Self.empty, other != Self.empty else { return Self.empty }
			let pair = Halves(lower: min(set, other), upper: max(set, other))
			if let intersection = intersectionByPair[pair] {
				return intersection
			} else {
				let (halves, otherHalves) = (halves[set], halves[other])
				let made = self.set(of: Halves(lower: intersection(halves.lower, otherHalves.lower), upper: intersection(halves.upper, otherHalves.upper)))
				intersectionByPair[pair] = made
				return made
			}
		}

		private mutating func set(of halves: Halves) -> ID {
			OldAnswer.called("FilledCallRoutes:set:205")
			guard halves.lower != Self.empty || halves.upper != Self.empty else { return Self.empty }
			if let set = setByHalves[halves] {
				return set
			} else {
				let set = self.halves.count
				self.halves.append(halves)
				counts.append(counts[halves.lower] + counts[halves.upper])
				setByHalves[halves] = set
				return set
			}
		}
	}

	private let routes: Routes
	/// A number for each fill key a call declares, in the order the calls are reached.
	private let numberByKey: [String: Int]

	/// What the routes to each variant of `world` pass.
	/// - Parameter work: How many declarations, calls, keys and sets were looked at, to which this adds its own.
	private static func routes(of world: TypeFactsGraph, fillKeysDeclaredByCall: [VariantID: Set<String>], numberByKey: [String: Int], work: inout Int) -> Routes {
		OldAnswer.called("FilledCallRoutes:routes:225")
		let isInSendableFunctionOfItsOwn = (0..<VariantID(world.variantCount)).map { variant in
			let declaration = world.declaration(of: variant)
			// A `@Sendable` function that re-enters a filled call calls the functions of its fills, so it makes those `@Sendable`
			// (`Step.isSendableFill`), not the fill's node that is marked with them.
			return NodeRecords.isBuiltInSendableFunction(declaration, in: world) || world.isMadeSendableByClosingCall(variant) && !NodeRecords.fillsAPlace(declaration, in: world)
		}
		let stepsFromVariant = (0..<VariantID(world.variantCount)).map { variant in
			world.calls(of: variant).enumerated().compactMap { edge, callee in
				step(from: variant, to: callee, edge: edge, keysDeclared: fillKeysDeclaredByCall[variant] ?? [], in: world)
			}
		}
		work += world.variantCount + stepsFromVariant.reduce(0) { $0 + $1.count }
		/// Whether the callee of `step`, or the fill it is, lies in a `@Sendable` function its caller does not.
		func entersSendableFunction(_ step: Step) -> Bool {
			isInSendableFunctionOfItsOwn[Int(step.callee)] || step.isSendableFill
		}
		guard stepsFromVariant.contains(where: { $0.contains(where: entersSendableFunction) }) else { return Routes() }
		var keySets = KeySets(keyCount: numberByKey.count)
		let descentsFromVariant = stepsFromVariant.enumerated().map { caller, steps in
			let keysDeclared = keySets.set(of: (fillKeysDeclaredByCall[VariantID(caller)] ?? []).compactMap { numberByKey[$0] }.sorted())
			return steps.map { Descent(callee: Int($0.callee), keysAdded: $0.isFill ? keysDeclared : KeySets.empty) }
		}
		// First the routes that pass no `@Sendable` function, from the root on. Each step into one then begins a route that does.
		var keysAtRoot = [KeySets.ID?](repeating: nil, count: world.variantCount)
		keysAtRoot[Int(world.rootVariant)] = KeySets.empty
		let keysAboveOnPlainRoutes = keysHandedDown(from: keysAtRoot, along: zip(stepsFromVariant, descentsFromVariant).map { steps, descents in
			zip(steps, descents).filter { !entersSendableFunction($0.0) }.map(\.1)
		}, keySets: &keySets, work: &work)
		var keysWhereSendableFunctionIsEntered = [KeySets.ID?](repeating: nil, count: world.variantCount)
		for (caller, keysAbove) in keysAboveOnPlainRoutes.enumerated() {
			guard let keysAbove else { continue }
			for (step, descent) in zip(stepsFromVariant[caller], descentsFromVariant[caller]) where entersSendableFunction(step) {
				keysWhereSendableFunctionIsEntered[descent.callee] = keySets.common(keysWhereSendableFunctionIsEntered[descent.callee], keySets.union(keysAbove, descent.keysAdded))
			}
		}
		let keysAbovePastSendableFunction = keysHandedDown(from: keysWhereSendableFunctionIsEntered, along: descentsFromVariant, keySets: &keySets, work: &work)

		let isWritten = zip(keysAboveOnPlainRoutes, keysAbovePastSendableFunction).map { $0 != nil || $1 != nil }
		/// The variants the routes reach by a step `isTaken` holds for, and all those beneath them.
		func variantsReached(byStepsWhere isTaken: (_ caller: Int, _ step: Step) -> Bool) -> [Bool] {
			var isReached = [Bool](repeating: false, count: world.variantCount)
			var pending = [Int]()
			for (caller, steps) in stepsFromVariant.enumerated() where isWritten[caller] {
				pending += steps.filter { isTaken(caller, $0) }.map { Int($0.callee) }
			}
			while let variant = pending.popLast() {
				guard !isReached[variant] else { continue }
				isReached[variant] = true
				work += 1 + stepsFromVariant[variant].count
				pending += stepsFromVariant[variant].map { Int($0.callee) }
			}
			return isReached
		}
		let isInFill = variantsReached { _, step in step.isFill }
		let isPastSendableFunctionInFill = variantsReached { caller, step in
			entersSendableFunction(step) && (isInFill[caller] || step.isFill && isInSendableFunctionOfItsOwn[Int(step.callee)])
		}
		work += keySets.work
		return Routes(keysAbovePastSendableFunction: keysAbovePastSendableFunction, isPastSendableFunctionInFill: isPastSendableFunctionInFill, halves: keySets.halves)
	}

	/// The keys above each variant on every route that begins at a variant with keys in `start`, with those, and follows
	/// `descents`; `nil` for a variant no such route reaches.
	///
	/// A route only adds keys, so one that comes back to a variant leaves out none that were above it. The variants of a loop
	/// are therefore answered together, after every caller outside it: a key that no step inside the loop adds is above all of
	/// them or none, since each reaches every other, so what the callers hand the loop is met once for all, and where the
	/// loop declares no key that is the answer for each. Only the keys the loop itself adds differ inside it
	/// (`handKeysDown(inside:keysAboveEach:…)`).
	private static func keysHandedDown(from start: [KeySets.ID?], along descents: [[Descent]], keySets: inout KeySets, work: inout Int) -> [KeySets.ID?] {
		OldAnswer.called("FilledCallRoutes:keysHandedDown:295")
		var keysAbove = start
		let loopByVariant = ScopeGenerator.stronglyConnectedComponents(of: descents.map { Set($0.map(\.callee)) })
		var variantsByLoop = [[Int]](repeating: [], count: (loopByVariant.max() ?? -1) + 1)
		for (variant, loop) in loopByVariant.enumerated() {
			variantsByLoop[loop].append(variant)
		}
		work += descents.count + descents.reduce(0) { $0 + $1.count }
		// A component is numbered after those it reaches, so callers come first in the reverse of the numbers' order.
		for (loop, variants) in variantsByLoop.enumerated().reversed() {
			if variants.count > 1 {
				var keysHandedToLoop: KeySets.ID?
				var keysAddedInLoop = KeySets.empty
				for variant in variants {
					keysHandedToLoop = keySets.common(keysHandedToLoop, keysAbove[variant])
					for descent in descents[variant] where loopByVariant[descent.callee] == loop {
						keysAddedInLoop = keySets.union(keysAddedInLoop, descent.keysAdded)
					}
				}
				guard let keysHandedToLoop else { continue }
				if keysAddedInLoop == KeySets.empty {
					for variant in variants {
						keysAbove[variant] = keysHandedToLoop
					}
				} else {
					for variant in variants {
						keysAbove[variant] = keysAbove[variant].map { keySets.union(keysHandedToLoop, keySets.intersection($0, keysAddedInLoop)) }
					}
					handKeysDown(inside: variants, keysAboveEach: keysHandedToLoop, along: descents, isInside: { loopByVariant[$0] == loop }, keysAbove: &keysAbove, keySets: &keySets, work: &work)
				}
			}
			for variant in variants {
				guard let keys = keysAbove[variant] else { continue }
				for descent in descents[variant] where loopByVariant[descent.callee] != loop {
					keysAbove[descent.callee] = keySets.common(keysAbove[descent.callee], keySets.union(keys, descent.keysAdded))
				}
			}
		}
		return keysAbove
	}

	/// Answers the variants of a loop whose own calls add keys, each once: the keys of the route that passes the fewest calls,
	/// which are those above the variant on every route wherever some route passes no other call than every route does.
	///
	/// The variant with the fewest keys is answered first. A step only adds keys, so none answered later hands it fewer, and
	/// it takes no second turn. One look at every step then tells whether each answer is right: no route comes to a variant
	/// without a key its answer holds. If one does, each of the routes to some variant passes a call another leaves out, and
	/// the keys above every variant of the loop are the answer for all of them, so a call that names a function of any
	/// other is refused. Which of the two holds doesn't depend on the order of the variants: where the keys of every
	/// route are those of one route, no other route has as few.
	/// - Parameter keysAboveEach: Keys that are above every variant of the loop.
	private static func handKeysDown(inside variants: [Int], keysAboveEach: KeySets.ID, along descents: [[Descent]], isInside: (Int) -> Bool, keysAbove: inout [KeySets.ID?], keySets: inout KeySets, work: inout Int) {
		OldAnswer.called("FilledCallRoutes:handKeysDown:346")
		// Counted without the keys above every variant, so that no loop goes through the counts of a deep one's callers.
		let leastKeyCount = keySets.counts[keysAboveEach]
		let keysHandedIn = variants.map { keysAbove[$0] }
		var variantsByKeyCount = [[Int]]()
		/// Gives `variant` its turn among those with as many keys.
		func wait(_ variant: Int, keys: KeySets.ID) {
			let keyCount = keySets.counts[keys] - leastKeyCount
			while variantsByKeyCount.count <= keyCount {
				variantsByKeyCount.append([])
			}
			variantsByKeyCount[keyCount].append(variant)
		}
		for variant in variants {
			if let keys = keysAbove[variant] {
				wait(variant, keys: keys)
			}
		}
		var answered = Set<Int>()
		var fewestKeys = 0
		while fewestKeys < variantsByKeyCount.count {
			work += 1
			guard let variant = variantsByKeyCount[fewestKeys].popLast() else {
				fewestKeys += 1
				continue
			}
			// One that was handed fewer keys while it waited had its turn with those.
			guard answered.insert(variant).inserted, let keys = keysAbove[variant] else { continue }
			for descent in descents[variant] where isInside(descent.callee) {
				work += 1
				let keysOfCallee = keySets.union(keys, descent.keysAdded)
				let isFewest = keysAbove[descent.callee].map { keySets.counts[keysOfCallee] < keySets.counts[$0] } ?? true
				if isFewest {
					keysAbove[descent.callee] = keysOfCallee
					wait(descent.callee, keys: keysOfCallee)
				}
			}
		}
		var isAboveOnEveryRoute = zip(variants, keysHandedIn).allSatisfy { variant, keys in
			keySets.common(keysAbove[variant], keys) == keysAbove[variant]
		}
		for variant in variants {
			for descent in descents[variant] where isInside(descent.callee) {
				work += 1
				let keysOfCallee = keysAbove[variant].map { keySets.union($0, descent.keysAdded) }
				isAboveOnEveryRoute = isAboveOnEveryRoute && keySets.common(keysAbove[descent.callee], keysOfCallee) == keysAbove[descent.callee]
			}
		}
		for variant in variants {
			keysAbove[variant] = isAboveOnEveryRoute ? keysAbove[variant] : keysAboveEach
		}
	}

	/// The call from `caller` to `callee` on its edge at `edge`, or `nil` for a fill that a call above `caller` declares, which
	/// `caller` names.
	private static func step(from caller: VariantID, to callee: VariantID, edge: Int, keysDeclared: Set<String>, in world: TypeFactsGraph) -> Step? {
		OldAnswer.called("FilledCallRoutes:step:401")
		let call = world.declaration(of: caller)
		guard world.construction(of: world.declaration(of: callee)) == .fill, NodeRecords.callsSeam(call, in: world) else {
			return Step(callee: callee, isFill: false, isSendableFill: false)
		}
		let holeArguments = world.scope(of: call).holeArguments
		let position = world.edges(from: call).startIndex + edge
		var declaresFill = false
		var isSendableFill = world.isMadeSendableByClosingCall(caller)
		for index in world.fillIndices(ofEdgesIn: position..<(position + 1)) {
			// The world makes a fill of each `.fill` among the call's `holeArguments`, recording its index there as `holeIndex`
			// (`TypeFactsGraph`), so the subscript cannot trap.
			guard case let .fill(hole, _, _) = holeArguments[Int(world.fill(index).holeIndex)] else { continue }
			declaresFill = declaresFill || keysDeclared.contains(ScopeGenerator.fillKey(of: hole))
			isSendableFill = isSendableFill || hole.isSendable
		}
		return declaresFill ? Step(callee: callee, isFill: true, isSendableFill: isSendableFill) : nil
	}

	/// The keys of the fills each filled call declares (`fillKeysDeclaredByCall`), by one walk down the routes the variants'
	/// first callers make, with the keys the calls above declare, and a number for each key.
	private static func fillKeysDeclaredByCall(in world: TypeFactsGraph, callerSources: FillCallerSources, work: inout Int) -> (keys: [VariantID: Set<String>], numberByKey: [String: Int]) {
		OldAnswer.called("FilledCallRoutes:fillKeysDeclaredByCall:422")
		var calleesOnRoutes = [[VariantID]](repeating: [], count: world.variantCount)
		for variant in 0..<VariantID(world.variantCount) where variant != world.rootVariant {
			if let caller = callerSources.caller(of: variant) {
				calleesOnRoutes[Int(caller)].append(variant)
			}
		}
		var declaredKeys = [VariantID: Set<String>]()
		var numberByKey = [String: Int]()
		var keysAbove = Set<String>()
		var pending = [(variant: world.rootVariant, isFinished: false)]
		while let (variant, isFinished) = pending.popLast() {
			if isFinished {
				keysAbove.subtract(declaredKeys[variant] ?? [])
			} else {
				var keys = Set<String>()
				work += 1 + world.scope(of: world.declaration(of: variant)).holeArguments.count
				for case let .fill(hole, _, _) in world.scope(of: world.declaration(of: variant)).holeArguments {
					let key = ScopeGenerator.fillKey(of: hole)
					if keysAbove.insert(key).inserted {
						keys.insert(key)
						if numberByKey[key] == nil {
							numberByKey[key] = numberByKey.count
						}
					}
				}
				if !keys.isEmpty {
					declaredKeys[variant] = keys
				}
				pending.append((variant, true))
				for callee in calleesOnRoutes[Int(variant)] {
					pending.append((callee, false))
				}
			}
		}
		return (declaredKeys, numberByKey)
	}
}
