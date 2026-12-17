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
/// and where a `@Sendable` function lies, which captures no plain function. It answers one question for every filled call
/// that names a function it does not declare itself: does a `@Sendable` function lie between the call and the one that
/// declares the function?
///
/// Made once for a world, the first time a filled call asks, and handed down with each call, so a call deep in a loop
/// searches nothing. Keyed by variant and by fill key, which names the place a fill fills (`ScopeGenerator.fillKey(of:)`),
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
		var work = 0
		for variant in 0..<VariantID(world.variantCount) {
			let callees = world.calls(of: variant)
			work += callees.count
			stepsFromVariant[Int(variant)] = callees.enumerated().compactMap { edge, callee in
				Self.step(from: variant, to: callee, edge: edge, fillKeysDeclaredByCall: fillKeysDeclaredByCall, in: world)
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
					let calleeRoutes = routes.followed(by: step, intoSendableFunction: isInSendableFunctionOfItsOwn[Int(step.callee)])
					work += 1
					if let known = routesToVariant[Int(step.callee)] {
						let joined = known.joined(with: calleeRoutes)
						guard joined != known else { continue }
						work += joined.keysAbove.count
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
		GenerationWork.record(work, by: .findingRoutesOfFilledCalls)
	}

	/// The keys of the fills each filled call declares, by the call's variant: those no call above it on the route its
	/// records are made along declares, which it names instead (`EnclosingFilledCalls`).
	let fillKeysDeclaredByCall: [VariantID: Set<String>]

	/// Whether a `@Sendable` function lies, on some route to `variant`, between it and the call that declares the fills of
	/// `keys`, or the root where none does: such a function captures a plain function of theirs that the code at `variant`
	/// names.
	func holdsSendableFunction(between variant: VariantID, andCallDeclaring keys: Set<String>) -> Bool {
		guard let routes = routesToVariant[Int(variant)] else { return false }
		return redeclaresPastSendableFunction(keys, at: variant) || routes.keysAboveOnEveryRouteThroughSendableFunction.map { !keys.isSubset(of: $0) } ?? false
	}

	/// Whether some route to `variant` passes a call that declares one of `keys` and then a `@Sendable` function: where the
	/// call at `variant` declares those fills itself on the route its records are made along, it names that call's functions
	/// on this one.
	func redeclaresPastSendableFunction(_ keys: Set<String>, at variant: VariantID) -> Bool {
		routesToVariant[Int(variant)].map { !$0.keysPastSendableFunction.isDisjoint(with: keys) } ?? false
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
		/// The keys of the fills declared by a call some route passes.
		var keysAbove = Set<String>()
		/// Those whose nearest call that declares them lies, on some route, above a `@Sendable` function.
		var keysPastSendableFunction = Set<String>()
		/// The keys a call declares on every route that passes no `@Sendable` function; `nil` where every route passes one.
		var keysAboveOnEveryPlainRoute: Set<String>? = []
		/// The keys a call declares on every route that passes a `@Sendable` function; `nil` where none does.
		var keysAboveOnEveryRouteThroughSendableFunction: Set<String>?
		var passFill = false
		var passSendableFunctionInFill = false

		/// The routes to the callee of `step` that come through these.
		func followed(by step: Step, intoSendableFunction isInSendableFunctionOfItsOwn: Bool) -> Routes {
			var routes = self
			if !step.keysDeclaredAroundCallee.isEmpty {
				routes.keysAbove.formUnion(step.keysDeclaredAroundCallee)
				routes.keysPastSendableFunction.subtract(step.keysDeclaredAroundCallee)
				routes.keysAboveOnEveryPlainRoute?.formUnion(step.keysDeclaredAroundCallee)
				routes.keysAboveOnEveryRouteThroughSendableFunction?.formUnion(step.keysDeclaredAroundCallee)
				routes.passFill = true
			}
			if isInSendableFunctionOfItsOwn || step.isSendableFill {
				routes.keysPastSendableFunction = routes.keysAbove
				routes.keysAboveOnEveryRouteThroughSendableFunction = Self.common(routes.keysAboveOnEveryRouteThroughSendableFunction, routes.keysAboveOnEveryPlainRoute)
				routes.keysAboveOnEveryPlainRoute = nil
				routes.passSendableFunctionInFill = passSendableFunctionInFill || passFill || isInSendableFunctionOfItsOwn && routes.passFill
			}
			return routes
		}

		/// These routes and `others`, which reach the same variant.
		func joined(with others: Routes) -> Routes {
			Routes(
				keysAbove: keysAbove.union(others.keysAbove),
				keysPastSendableFunction: keysPastSendableFunction.union(others.keysPastSendableFunction),
				keysAboveOnEveryPlainRoute: Self.common(keysAboveOnEveryPlainRoute, others.keysAboveOnEveryPlainRoute),
				keysAboveOnEveryRouteThroughSendableFunction: Self.common(keysAboveOnEveryRouteThroughSendableFunction, others.keysAboveOnEveryRouteThroughSendableFunction),
				passFill: passFill || others.passFill,
				passSendableFunctionInFill: passSendableFunctionInFill || others.passSendableFunctionInFill,
			)
		}

		/// The keys in both, where `nil` stands for no route and so leaves out none.
		private static func common(_ keys: Set<String>?, _ others: Set<String>?) -> Set<String>? {
			if let keys, let others {
				keys.intersection(others)
			} else {
				keys ?? others
			}
		}
	}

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
	private static func step(from caller: VariantID, to callee: VariantID, edge: Int, fillKeysDeclaredByCall: [VariantID: Set<String>], in world: TypeFactsGraph) -> Step? {
		let call = world.declaration(of: caller)
		guard world.construction(of: world.declaration(of: callee)) == .fill, NodeRecords.callsSeam(call, in: world) else {
			return Step(callee: callee, keysDeclaredAroundCallee: [], isSendableFill: false)
		}
		let holeArguments = world.scope(of: call).holeArguments
		let position = world.edges(from: call).startIndex + edge
		let keysDeclared = fillKeysDeclaredByCall[caller] ?? []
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
