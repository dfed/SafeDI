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

extension DependencyTreeGenerator {
	/// Whether a test compares a root's per-type plan with today's tree, which is then built for every root.
	static var observesPerTypePlan: Bool {
		PlanCallsObservation.observer != nil
			|| PlanSendableObservation.observer != nil
			|| PlanCaptureObservation.observer != nil
			|| UnpassableCycleLabelObservation.observer != nil
	}

	/// The per-type plan of the cycles of a production root, built with no tree of the root's built per path, for the type
	/// key to lay the root's code out of; or why the root's tree is built per path: it reaches no cycle
	/// (`nil`), its tree can hold a label no one parameter of a cycle's function can pass
	/// (`mayHaveUnpassableCycleLabel(inTreeOf:cache:)`, whose error only a tree per path reports), or the root has no
	/// plan. No call of a plan passes a member of a loop of builders made again at the call
	/// (`Answer.declaredMadeAgainAtCall`), which the layout cannot write yet: a root whose tree declares such a loop is
	/// refused for its shape (`declaresLoopOfBuilders`).
	static func perTypePlan(
		ofRoot scope: Scope,
		frozenScopeMap: FrozenScopeMap,
		declaredTypeNames: DeclaredTypeNames,
		cache: inout ReceivedPropertiesCache,
	) throws -> PerTypePlanChoice? {
		// A root refused for its shape builds no shadow: its copies cost a scope each.
		guard let shapeOutsidePlan = shapeOutsidePerTypePlan(inTreeOf: scope, cache: &cache) else { return nil }
		if let reason = shapeOutsidePlan.reason {
			return .perPath(reason)
		}
		guard !mayHaveUnpassableCycleLabel(inTreeOf: scope, cache: &cache) else { return .perPath(.mayHaveUnpassableCycleLabel) }
		var bodies = VariantBodies(frozenScopeMap: frozenScopeMap, declaredTypeNames: declaredTypeNames, sharesConstructionMemo: true)
		guard let shadow = CallPlaceShadow(root: scope, cache: &cache), let plan = try bodies.plan(ofRoot: scope, shadow: shadow, cache: &cache) else { return .perPath(.noPlan) }
		return .perType(WrittenVariantPlan.Unplanned(of: bodies, plan: plan))
	}

	/// What `perTypePlan(ofRoot:frozenScopeMap:declaredTypeNames:cache:)` decides of a root that reaches a cycle.
	enum PerTypePlanChoice {
		case perType(WrittenVariantPlan.Unplanned)
		case perPath(RootTreeChoiceObservation.PerPathReason)
	}

	/// Hands a test the calls of the bodies a root's plan builds with no tree of today's (`PlanCallsObservation`), and
	/// which of its bodies the plan and the layout mark `@Sendable` (`PlanSendableObservation`). Does nothing where no
	/// test observes either.
	///
	/// A tree with a label no one parameter can pass is rejected (`validateCycleLabelsArePassable`), and is not observed.
	///
	/// - Parameters:
	///   - scope: The root's scope, in the map `frozenScopeMap` froze.
	///   - todaysTree: The generator today's build made of `scope`.
	///   - frozenScopeMap: The frozen map of the world `scope` is of: each body is built against a table of it.
	///   - cache: The received properties of the scopes of that world.
	static func compareBodies(
		ofRoot scope: Scope,
		todaysTree: ScopeGenerator,
		frozenScopeMap: FrozenScopeMap,
		declaredTypeNames: DeclaredTypeNames,
		cache: inout ReceivedPropertiesCache,
	) throws {
		let planCallsObserver = PlanCallsObservation.observer
		let planSendableObserver = PlanSendableObservation.observer
		guard planCallsObserver != nil || planSendableObserver != nil,
		      todaysTree.unpassableCycleLabelsInTree.isEmpty,
		      let shadow = CallPlaceShadow(root: scope, cache: &cache)
		else { return }
		var bodies = VariantBodies(frozenScopeMap: frozenScopeMap, declaredTypeNames: declaredTypeNames)
		// The bodies the plan builds with no tree of today's: the root's, then the body of each call place a
		// body holds, beneath the answers that body's path gives it.
		if let plan = try bodies.plan(ofRoot: scope, shadow: shadow, cache: &cache) {
			planCallsObserver?(
				scope.instantiable.concreteInstantiable.asSource,
				([plan.rootBody] + plan.calledBodies).flatMap { bodies.callDescriptions(of: $0) },
			)
			if let planSendableObserver {
				let unplannedPlan = WrittenVariantPlan.Unplanned(of: bodies, plan: plan)
				// The plan's mark against the family the type key lays out, which reads no code of the bodies.
				planSendableObserver(
					scope.instantiable.concreteInstantiable.asSource,
					unplannedPlan.sendableMarks,
					WrittenVariantPlan.sendableFamily(of: unplannedPlan.generators, callsByBody: unplannedPlan.calls),
				)
			}
		}
	}
}
