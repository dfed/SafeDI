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
/// never by the name of a function: two calls can declare functions of one name.
struct FilledCallRoutes: Sendable {
	/// - Parameter callerSources: What knows the caller of each variant on the route its records are made along
	///   (`FillCallerSources.caller(of:)`).
	init(world: TypeFactsGraph, callerSources: FillCallerSources) {
		let fillKeysDeclaredByCall = Self.fillKeysDeclaredByCall(in: world, callerSources: callerSources)
		let isInSendableFunctionOfItsOwn = (0..<VariantID(world.variantCount)).map { variant in
			let declaration = world.declaration(of: variant)
			// A `@Sendable` function that re-enters a filled call calls the functions of its fills, so it makes those `@Sendable`
			// (`Step.isSendableFill`), not the fill's node that is marked with them.
			return NodeRecords.isBuiltInSendableFunction(declaration, in: world) || world.isMadeSendableByClosingCall(variant) && !NodeRecords.fillsAPlace(declaration, in: world)
		}
		var stepsFromVariant = [[Step]](repeating: [], count: world.variantCount)
		var routesToVariant = [Routes?](repeating: nil, count: world.variantCount)
		routesToVariant[Int(world.rootVariant)] = Routes()
		var keysAbove = KeysAbove()
		for variant in 0..<VariantID(world.variantCount) {
			let callees = world.calls(of: variant)
			keysAbove.work += callees.count
			stepsFromVariant[Int(variant)] = callees.enumerated().compactMap { edge, callee in
				Self.step(from: variant, to: callee, edge: edge, keysDeclared: fillKeysDeclaredByCall[variant] ?? [], in: world)
			}
		}
		// Callers before their callees, so one pass hands every route down; a call that closes a loop hands its routes back up,
		// which the next pass hands on.
		let callersFirst = Self.variantsInOrderOfCalls(stepsFromVariant: stepsFromVariant, root: world.rootVariant)
		var isChanged = true
		while isChanged {
			isChanged = false
			for caller in callersFirst {
				guard let routes = routesToVariant[Int(caller)] else { continue }
				for step in stepsFromVariant[Int(caller)] {
					let calleeRoutes = routes.followed(by: step, from: caller, intoSendableFunction: isInSendableFunctionOfItsOwn[Int(step.callee)], keysAbove: &keysAbove)
					keysAbove.work += 1
					if let known = routesToVariant[Int(step.callee)] {
						let joined = known.joined(with: calleeRoutes, keysAbove: &keysAbove)
						guard joined != known else { continue }
						routesToVariant[Int(step.callee)] = joined
					} else {
						routesToVariant[Int(step.callee)] = calleeRoutes
					}
					isChanged = true
				}
			}
		}
		self.fillKeysDeclaredByCall = fillKeysDeclaredByCall
		self.routesToVariant = routesToVariant
		keysAboveIndex = KeysAboveIndex(keysAbove)
		GenerationWork.record(keysAbove.work, by: .findingRoutesOfFilledCalls)
	}

	/// The keys of the fills each filled call declares, by the call's variant: those no call above it on the route its
	/// records are made along declares, which it names instead (`EnclosingFilledCalls`).
	let fillKeysDeclaredByCall: [VariantID: Set<String>]

	/// Whether every route to `variant` that passes a `@Sendable` function passes a call that declares the fills of `keys`.
	func passCallDeclaring(_ keys: Set<String>, beforeSendableFunctionReaches variant: VariantID) -> Bool {
		routesToVariant[Int(variant)]?.keysAboveOnEveryRouteThroughSendableFunction.map { keysAbove in
			keys.allSatisfy { keysAboveIndex.holds($0, at: keysAbove) }
		} ?? true
	}

	/// Whether some route to `variant` passes a `@Sendable` function inside a fill of a call above it, the variant's own
	/// function included. The root keeps a plain function of such a call after the body of a fill around it, outside that
	/// `@Sendable` function, unless the call declares it where it is spelled.
	func isPastSendableFunctionInFill(_ variant: VariantID) -> Bool {
		routesToVariant[Int(variant)]?.passSendableFunctionInFill == true
	}

	// MARK: Private

	/// A call that writes its callee's code beneath its own: every call but that of a fill a call above already declares.
	private struct Step {
		let callee: VariantID
		/// The keys of every fill the caller declares, whose functions lie around the callee, one of those fills; empty for a
		/// callee that is no fill.
		let keysDeclaredAroundCallee: Set<String>
		/// Whether the caller declares that fill `@Sendable`: for a `@Sendable` builder, or since a `@Sendable` function re-enters
		/// the call and so calls it.
		let isSendableFill: Bool
	}

	/// What the routes to one variant pass, taken together.
	private struct Routes: Equatable {
		/// The keys a call declares on every route that passes no `@Sendable` function; `nil` where every route passes one.
		var keysAboveOnEveryPlainRoute: KeysAbove.Position? = KeysAbove.none
		/// The keys a call declares on every route that passes a `@Sendable` function; `nil` where none does.
		var keysAboveOnEveryRouteThroughSendableFunction: KeysAbove.Position?
		var passFill = false
		var passSendableFunctionInFill = false

		/// The routes to the callee of `step` that come through these.
		func followed(by step: Step, from caller: VariantID, intoSendableFunction isInSendableFunctionOfItsOwn: Bool, keysAbove: inout KeysAbove) -> Routes {
			var routes = self
			if !step.keysDeclaredAroundCallee.isEmpty {
				routes.keysAboveOnEveryPlainRoute = keysAboveOnEveryPlainRoute.map { keysAbove.adding(step.keysDeclaredAroundCallee, of: caller, to: $0) }
				routes.keysAboveOnEveryRouteThroughSendableFunction = keysAboveOnEveryRouteThroughSendableFunction.map { keysAbove.adding(step.keysDeclaredAroundCallee, of: caller, to: $0) }
				routes.passFill = true
			}
			if isInSendableFunctionOfItsOwn || step.isSendableFill {
				routes.keysAboveOnEveryRouteThroughSendableFunction = keysAbove.common(routes.keysAboveOnEveryRouteThroughSendableFunction, routes.keysAboveOnEveryPlainRoute)
				routes.keysAboveOnEveryPlainRoute = nil
				routes.passSendableFunctionInFill = passSendableFunctionInFill || passFill || isInSendableFunctionOfItsOwn && routes.passFill
			}
			return routes
		}

		/// These routes and `others`, which reach the same variant.
		func joined(with others: Routes, keysAbove: inout KeysAbove) -> Routes {
			Routes(
				keysAboveOnEveryPlainRoute: keysAbove.common(keysAboveOnEveryPlainRoute, others.keysAboveOnEveryPlainRoute),
				keysAboveOnEveryRouteThroughSendableFunction: keysAbove.common(keysAboveOnEveryRouteThroughSendableFunction, others.keysAboveOnEveryRouteThroughSendableFunction),
				passFill: passFill || others.passFill,
				passSendableFunctionInFill: passSendableFunctionInFill || others.passSendableFunctionInFill,
			)
		}
	}

	/// The sets of keys that calls declare above some place, each written as the set above its innermost call and the keys
	/// that call adds, so that a call hands its set down without a copy of it.
	private struct KeysAbove {
		/// The index of a set in `entries`.
		typealias Position = Int

		struct Entry {
			/// The set this one adds `keys` to, made before it; its own position for the empty set.
			let outer: Position
			let keys: Set<String>
		}

		/// The position of the empty set.
		static let none: Position = 0

		private(set) var entries = [Entry(outer: Self.none, keys: [])]

		/// How many calls, sets and keys were looked at.
		var work = 0

		/// The set at `outer` with the `keys` that `call` declares added: one set for all the fills of the call, however many hold
		/// code of their own.
		mutating func adding(_ keys: Set<String>, of call: VariantID, to outer: Position) -> Position {
			let addition = Addition(outer: outer, call: call)
			if let position = positionByAddition[addition] {
				return position
			} else {
				let position = adding(keys, to: outer)
				positionByAddition[addition] = position
				return position
			}
		}

		/// The keys in both sets, where `nil` stands for no route and so leaves out none: `position` itself where `other` holds
		/// all of its keys. Looks only at what each adds to the innermost set both are made from.
		mutating func common(_ position: Position?, _ other: Position?) -> Position? {
			guard let position, let other else {
				return position ?? other
			}
			guard !isMade(other, from: position) else {
				return position
			}
			var (outer, otherOuter) = (position, other)
			var (keys, otherKeys) = (Set<String>(), Set<String>())
			// A set is made after the one it adds to, so the later of two is never above the other.
			while outer != otherOuter {
				if outer > otherOuter {
					keys.formUnion(entries[outer].keys)
					work += 1 + entries[outer].keys.count
					outer = entries[outer].outer
				} else {
					otherKeys.formUnion(entries[otherOuter].keys)
					work += 1 + entries[otherOuter].keys.count
					otherOuter = entries[otherOuter].outer
				}
			}
			let commonKeys = keys.intersection(otherKeys)
			return if commonKeys.count == keys.count {
				position
			} else if commonKeys.isEmpty {
				outer
			} else {
				adding(commonKeys, to: outer)
			}
		}

		/// How many sets each set is made from, one from the other.
		private var heights = [0]
		/// For each set, one it is made from that lies further up, which a climb takes to leave out those between.
		private var leaps = [Self.none]
		private var positionByAddition = [Addition: Position]()

		private struct Addition: Hashable {
			let outer: Position
			let call: VariantID
		}

		private mutating func adding(_ keys: Set<String>, to outer: Position) -> Position {
			work += keys.count
			let position = entries.count
			let leap = leaps[outer]
			// A leap is as long as the two before it together where those are of one length, so that a climb takes steps in the
			// logarithm of its height.
			let leapsAreOfOneLength = heights[outer] - heights[leap] == heights[leap] - heights[leaps[leap]]
			leaps.append(leapsAreOfOneLength ? leaps[leap] : outer)
			heights.append(heights[outer] + 1)
			entries.append(Entry(outer: outer, keys: keys))
			return position
		}

		/// Whether the set at `position` is the one at `outer` or that one with more keys added.
		private mutating func isMade(_ position: Position, from outer: Position) -> Bool {
			var climbed = position
			while heights[climbed] > heights[outer] {
				work += 1
				climbed = heights[leaps[climbed]] >= heights[outer] ? leaps[climbed] : entries[climbed].outer
			}
			return climbed == outer
		}
	}

	/// Tells whether a set of `KeysAbove` holds a key without climbing the sets it is made from.
	private struct KeysAboveIndex {
		init(_ keysAbove: KeysAbove) {
			// Numbers the sets so that each is followed by all those made from it. A set is made after its outer one, so one pass
			// back counts those and one pass on hands the numbers out; the empty set, the first, is its own outer one.
			var sizes = [Int](repeating: 1, count: keysAbove.entries.count)
			for (position, entry) in keysAbove.entries.enumerated().dropFirst().reversed() {
				sizes[entry.outer] += sizes[position]
			}
			var numbers = [Int](repeating: 0, count: keysAbove.entries.count)
			var nextNumbers = [Int](repeating: 1, count: keysAbove.entries.count)
			for (position, entry) in keysAbove.entries.enumerated().dropFirst() {
				numbers[position] = nextNumbers[entry.outer]
				nextNumbers[entry.outer] += sizes[position]
				nextNumbers[position] = numbers[position] + 1
			}
			var numbersByKey = [String: [Range<Int>]]()
			for position in keysAbove.entries.indices.sorted(by: { numbers[$0] < numbers[$1] }) {
				let numbersBeneath = numbers[position]..<(numbers[position] + sizes[position])
				for key in keysAbove.entries[position].keys where numbersByKey[key]?.last?.contains(numbersBeneath.lowerBound) != true {
					numbersByKey[key, default: []].append(numbersBeneath)
				}
			}
			self.numbers = numbers
			self.numbersByKey = numbersByKey
		}

		func holds(_ key: String, at position: KeysAbove.Position) -> Bool {
			let ranges = numbersByKey[key] ?? []
			let number = numbers[position]
			// The first range that ends past the number, by halves: the ranges are in order and share no number.
			var (start, end) = (0, ranges.count)
			while start < end {
				let middle = (start + end) / 2
				if ranges[middle].upperBound <= number {
					start = middle + 1
				} else {
					end = middle
				}
			}
			return start < ranges.count && ranges[start].contains(number)
		}

		private let numbers: [Int]
		/// The numbers of the sets that hold each key, in order.
		private let numbersByKey: [String: [Range<Int>]]
	}

	private let keysAboveIndex: KeysAboveIndex

	/// What the routes to each variant pass; `nil` for one no code is written for, a fill that only calls naming it hold.
	private let routesToVariant: [Routes?]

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
			return Step(callee: callee, keysDeclaredAroundCallee: [], isSendableFill: false)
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
		return declaresFill ? Step(callee: callee, keysDeclaredAroundCallee: keysDeclared, isSendableFill: isSendableFill) : nil
	}

	/// The keys of the fills each filled call declares (`fillKeysDeclaredByCall`), by one walk down the routes the variants'
	/// first callers make, with the keys the calls above declare.
	private static func fillKeysDeclaredByCall(in world: TypeFactsGraph, callerSources: FillCallerSources) -> [VariantID: Set<String>] {
		var calleesOnRoutes = [[VariantID]](repeating: [], count: world.variantCount)
		for variant in 0..<VariantID(world.variantCount) where variant != world.rootVariant {
			if let caller = callerSources.caller(of: variant) {
				calleesOnRoutes[Int(caller)].append(variant)
			}
		}
		var declaredKeys = [VariantID: Set<String>]()
		var keysAbove = Set<String>()
		var pending = [(variant: world.rootVariant, isFinished: false)]
		while let (variant, isFinished) = pending.popLast() {
			if isFinished {
				keysAbove.subtract(declaredKeys[variant] ?? [])
			} else {
				var keys = Set<String>()
				for case let .fill(hole, _, _) in world.scope(of: world.declaration(of: variant)).holeArguments {
					let key = ScopeGenerator.fillKey(of: hole)
					if keysAbove.insert(key).inserted {
						keys.insert(key)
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
		return declaredKeys
	}
}
