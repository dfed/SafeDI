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
		PlanCaptureObservation.observer != nil
			|| UnpassableCycleLabelObservation.detectorObserver != nil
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
}
