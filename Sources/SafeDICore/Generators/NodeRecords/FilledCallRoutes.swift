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
/// It holds one entry per variant, the keys each call declares, and a few nodes per key and call for the sets of keys
/// (`KeySets`), for as long as the world's filled calls' records are made (`FillReferencesMemo`).
struct FilledCallRoutes: Sendable {
	/// - Parameter callerSources: What knows the caller of each variant on the route its records are made along
	///   (`FillCallerSources.caller(of:)`).
	init(world: TypeFactsGraph, callerSources: FillCallerSources) {
		var work = world.declarationCount
		defer { GenerationWork.record(work, by: .findingRoutesOfFilledCalls) }
		// Only a call that lies in a fill of another has a call above it that declares functions.
		let isBuiltBeneathFill = FilledCallRecordsMemo.declarationsBuiltBeneathFill(in: world)
		guard (0..<DeclarationID(world.declarationCount)).contains(where: { declaration in
			NodeRecords.fillsAPlace(declaration, in: world) && (isBuiltBeneathFill[Int(declaration)] || world.construction(of: declaration) == .fill)
		}) else {
			(fillKeysDeclaredByCall, numberByKey, routesToVariant, halves) = ([:], [:], [], [])
			return
		}
		(fillKeysDeclaredByCall, numberByKey) = Self.fillKeysDeclaredByCall(in: world, callerSources: callerSources, work: &work)
		(routesToVariant, halves) = Self.routesToVariants(of: world, fillKeysDeclaredByCall: fillKeysDeclaredByCall, numberByKey: numberByKey, work: &work)
	}

	/// The keys of the fills each filled call declares, by the call's variant: those no call above it on the route its
	/// records are made along declares, which it names instead (`EnclosingFilledCalls`).
	let fillKeysDeclaredByCall: [VariantID: Set<String>]

	/// Whether every route to `variant` that passes a `@Sendable` function passes a call that declares the fills of `keys`.
	func passCallDeclaring(_ keys: Set<String>, beforeSendableFunctionReaches variant: VariantID) -> Bool {
		guard let routes = routes(to: variant), let keysAbove = routes.keysAboveOnEveryRouteThroughSendableFunction else { return true }
		GenerationWork.record(keys.count, by: .findingRoutesOfFilledCalls)
		return keys.allSatisfy { key in
			numberByKey[key].map { KeySets.holds($0, in: keysAbove, keyCount: numberByKey.count, halves: halves) } ?? false
		}
	}

	/// Whether some route to `variant` passes a `@Sendable` function inside a fill of a call above it, the variant's own
	/// function included. The root keeps a plain function of such a call after the body of a fill around it, outside that
	/// `@Sendable` function, unless the call declares it where it is spelled.
	func isPastSendableFunctionInFill(_ variant: VariantID) -> Bool {
		routes(to: variant)?.passSendableFunctionInFill == true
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

	/// What the routes to one variant pass, taken together.
	private struct Routes: Equatable {
		/// The keys a call declares on every route that passes no `@Sendable` function; `nil` where every route passes one.
		var keysAboveOnEveryPlainRoute: KeySets.ID? = KeySets.empty
		/// The keys a call declares on every route that passes a `@Sendable` function; `nil` where none does.
		var keysAboveOnEveryRouteThroughSendableFunction: KeySets.ID?
		var passFill = false
		var passSendableFunctionInFill = false

		/// The routes to the callee of `step` that come through these.
		/// - Parameter keysDeclared: The keys of the fills the caller declares.
		func followed(by step: Step, keysDeclared: KeySets.ID, intoSendableFunction isInSendableFunctionOfItsOwn: Bool, keySets: inout KeySets) -> Routes {
			var routes = self
			if step.isFill {
				routes.keysAboveOnEveryPlainRoute = keysAboveOnEveryPlainRoute.map { keySets.union($0, keysDeclared) }
				routes.keysAboveOnEveryRouteThroughSendableFunction = keysAboveOnEveryRouteThroughSendableFunction.map { keySets.union($0, keysDeclared) }
				routes.passFill = true
			}
			if isInSendableFunctionOfItsOwn || step.isSendableFill {
				routes.keysAboveOnEveryRouteThroughSendableFunction = keySets.common(routes.keysAboveOnEveryRouteThroughSendableFunction, routes.keysAboveOnEveryPlainRoute)
				routes.keysAboveOnEveryPlainRoute = nil
				routes.passSendableFunctionInFill = passSendableFunctionInFill || passFill || isInSendableFunctionOfItsOwn && routes.passFill
			}
			return routes
		}

		/// These routes and `others`, which reach the same variant.
		func joined(with others: Routes, keySets: inout KeySets) -> Routes {
			Routes(
				keysAboveOnEveryPlainRoute: keySets.common(keysAboveOnEveryPlainRoute, others.keysAboveOnEveryPlainRoute),
				keysAboveOnEveryRouteThroughSendableFunction: keySets.common(keysAboveOnEveryRouteThroughSendableFunction, others.keysAboveOnEveryRouteThroughSendableFunction),
				passFill: passFill || others.passFill,
				passSendableFunctionInFill: passSendableFunctionInFill || others.passSendableFunctionInFill,
			)
		}
	}

	/// Sets of numbered keys, each kept once, so that equal sets have one ID. A set is a binary tree over the numbers whose
	/// halves are sets too, shared with every set that holds the same numbers there: a call adds its keys to the set above it,
	/// and two routes meet, in steps that grow with the logarithm of the keys, since the answer for each pair of halves is kept.
	private struct KeySets {
		init(keyCount: Int) {
			height = Self.height(keyCount: keyCount)
		}

		typealias ID = Int

		/// The empty set, at any height.
		static let empty: ID = 0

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
			var half = set
			for bit in (0..<height(keyCount: keyCount)).reversed() {
				half = number >> bit & 1 == 0 ? halves[half].lower : halves[half].upper
			}
			return half != empty
		}

		mutating func set(of numbers: [Int]) -> ID {
			numbers.reduce(Self.empty) { set, number in
				var half = Self.numberItself
				for bit in 0..<height {
					half = number >> bit & 1 == 0 ? self.set(of: Halves(lower: half, upper: Self.empty)) : self.set(of: Halves(lower: Self.empty, upper: half))
				}
				return union(set, half)
			}
		}

		mutating func union(_ set: ID, _ other: ID) -> ID {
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
			guard let set, let other else {
				return set ?? other
			}
			return intersection(set, other)
		}

		/// The set of the one number a tree of no height holds.
		private static let numberItself: ID = 1

		/// How many halvings lead from a set of `keyCount` numbers to one number.
		private static func height(keyCount: Int) -> Int {
			Int.bitWidth - max(0, keyCount - 1).leadingZeroBitCount
		}

		private let height: Int
		private var setByHalves = [Halves: ID]()
		private var unionByPair = [Halves: ID]()
		private var intersectionByPair = [Halves: ID]()

		/// The sets are of one height, so both are the set of the number itself where one is, and the recursion ends there; it is
		/// as deep as the tree is high.
		private mutating func intersection(_ set: ID, _ other: ID) -> ID {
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
			guard halves.lower != Self.empty || halves.upper != Self.empty else { return Self.empty }
			if let set = setByHalves[halves] {
				return set
			} else {
				let set = self.halves.count
				self.halves.append(halves)
				setByHalves[halves] = set
				return set
			}
		}
	}

	/// What the routes to each variant pass; `nil` for one no code is written for, a fill that only calls naming it hold. Empty
	/// where no call lies inside another's fill or no function is `@Sendable`.
	private let routesToVariant: [Routes?]
	/// A number for each fill key a call declares, in the order the calls are reached.
	private let numberByKey: [String: Int]
	/// The halves of the sets of keys `routesToVariant` names (`KeySets.halves`).
	private let halves: [KeySets.Halves]

	private func routes(to variant: VariantID) -> Routes? {
		routesToVariant.isEmpty ? nil : routesToVariant[Int(variant)]
	}

	/// What the routes to each variant of `world` pass, and the halves of the sets of keys they name (`KeySets.halves`); both
	/// empty where no function is `@Sendable`, so every plain one is in reach of what it encloses.
	/// - Parameter work: How many declarations, calls, keys and sets were looked at, to which this adds its own.
	private static func routesToVariants(of world: TypeFactsGraph, fillKeysDeclaredByCall: [VariantID: Set<String>], numberByKey: [String: Int], work: inout Int) -> (routes: [Routes?], halves: [KeySets.Halves]) {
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
		guard isInSendableFunctionOfItsOwn.contains(true) || stepsFromVariant.contains(where: { $0.contains(where: \.isSendableFill) }) else { return ([], []) }
		var keySets = KeySets(keyCount: numberByKey.count)
		let keysDeclared = (0..<VariantID(world.variantCount)).map { call in
			keySets.set(of: (fillKeysDeclaredByCall[call] ?? []).compactMap { numberByKey[$0] }.sorted())
		}
		var routesToVariant = [Routes?](repeating: nil, count: world.variantCount)
		routesToVariant[Int(world.rootVariant)] = Routes()
		// Callers before their callees, so one pass hands every route down. A call that closes a loop hands its routes back up;
		// a variant whose routes pass less than they did waits for its turn again, and no other does.
		var pending = variantsInOrderOfCalls(stepsFromVariant: stepsFromVariant, root: world.rootVariant)
		var isPending = [Bool](repeating: false, count: world.variantCount)
		for variant in pending {
			isPending[Int(variant)] = true
		}
		var next = 0
		while next < pending.count {
			let caller = pending[next]
			next += 1
			isPending[Int(caller)] = false
			guard let routes = routesToVariant[Int(caller)] else { continue }
			for step in stepsFromVariant[Int(caller)] {
				let callee = Int(step.callee)
				work += 1
				let calleeRoutes = routes.followed(by: step, keysDeclared: keysDeclared[Int(caller)], intoSendableFunction: isInSendableFunctionOfItsOwn[callee], keySets: &keySets)
				let joined = routesToVariant[callee]?.joined(with: calleeRoutes, keySets: &keySets) ?? calleeRoutes
				guard joined != routesToVariant[callee] else { continue }
				routesToVariant[callee] = joined
				if !isPending[callee] {
					isPending[callee] = true
					pending.append(step.callee)
				}
			}
		}
		work += keySets.work
		return (routesToVariant, keySets.halves)
	}

	/// The variants the root's calls reach, each before those it calls but where a call closes a loop: the reverse of the
	/// order in which a depth-first walk leaves them.
	private static func variantsInOrderOfCalls(stepsFromVariant: [[Step]], root: VariantID) -> [VariantID] {
		var left = [VariantID]()
		var isReached = [Bool](repeating: false, count: stepsFromVariant.count)
		var pending = [(variant: root, isLeft: false)]
		while let (variant, isLeft) = pending.popLast() {
			if isLeft {
				left.append(variant)
			} else if !isReached[Int(variant)] {
				isReached[Int(variant)] = true
				pending.append((variant, true))
				for step in stepsFromVariant[Int(variant)] where !isReached[Int(step.callee)] {
					pending.append((step.callee, false))
				}
			}
		}
		return left.reversed()
	}

	/// The call from `caller` to `callee` on its edge at `edge`, or `nil` for a fill that a call above `caller` declares, which
	/// `caller` names.
	private static func step(from caller: VariantID, to callee: VariantID, edge: Int, keysDeclared: Set<String>, in world: TypeFactsGraph) -> Step? {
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
