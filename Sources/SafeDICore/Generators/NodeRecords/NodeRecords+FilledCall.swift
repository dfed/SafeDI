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

/// The records of a root's seam call that fills places of the seam it calls (step 3, row 6 of
/// `lanes/node-records-fills/step3-interface.md`), made from the world alone: each fill's function, the call's dispatchers,
/// what the call passes each builder it fills, what the root dispatcher hands of the caller's scope, and the call's names.
/// Each fill is laid out once per case, whatever the paths that reach it. The engine spells the call in place from these.
enum FilledCallRecords {
	/// Whether the tree beneath `fillNode`, a fill's node, holds a seam call.
	static func holdsSeamCall(beneath fillNode: DeclarationID, in world: TypeFactsGraph) -> Bool {
		var pending = Array(world.edges(from: fillNode))
		var visited = Set(pending)
		while let declaration = pending.popLast() {
			guard world.scope(of: declaration).seamCall == nil else { return true }
			for target in world.edges(from: declaration) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return false
	}

	/// Whether the tree of `fill`, a fill of `call`, calls `call`'s seam again beneath a declaration of a label in `labels`,
	/// labels the fill's tree reads from above it: the fill, one function, reads the outer declaration where the call
	/// inside sees its own, so the tree, which reads the field the call inside hands it, is kept. Each declaration beneath
	/// the fill is read at most twice, once beneath such a declaration and once not.
	/// - Parameter reenteringCalls: The calls of `world` that re-enter an enclosing call (`reenteringCalls(in:memo:)`): one of
	///   another seam names that call's functions, declared where that call is, so the walk does not go beneath it.
	static func callsItsSeamAgainBeneathDeclaration(of labels: Set<String>, inTreeOf fill: DeclarationID, call: DeclarationID, in world: TypeFactsGraph, reenteringCalls: Set<DeclarationID>) -> Bool {
		guard !labels.isEmpty else { return false }
		let seamType = world.scope(of: call).instantiable.concreteInstantiable
		var pending = [(declaration: fill, isBeneathDeclaration: false)]
		var visited: Set = [[Int32(fill), 0]]
		while let (declaration, isBeneathDeclaration) = pending.popLast() {
			let children = world.edges(from: declaration)
			let declaresLabel = isBeneathDeclaration || children.contains { world.property(of: $0).map { labels.contains($0.label) } ?? false }
			for child in children where visited.insert([Int32(child), declaresLabel ? 1 : 0]).inserted {
				guard !declaresLabel || world.scope(of: child).seamCall == nil || world.scope(of: child).instantiable.concreteInstantiable != seamType else { return true }
				// A call of another seam that re-enters an enclosing call names that call's functions, laid out where it is
				// declared, so the seam calls of its fills are not laid out again here.
				if !reenteringCalls.contains(child) || world.scope(of: child).instantiable.concreteInstantiable == seamType {
					pending.append((child, declaresLabel))
				}
			}
		}
		return false
	}
}

/// What the filled calls enclosing a call declare, which the call names rather than declares again, as the tree hands a call
/// inside a fill its enclosing calls' fills and dispatchers (`ScopeGeneratorUnderConstruction.callFills`): a call inside a
/// fill that reaches a level an enclosing call reaches passes that call's fill of each place both fill, and calls its
/// dispatcher of each level both reach.
struct EnclosingFilledCalls: Sendable {
	init() {}

	/// The function of each fill and dispatcher an enclosing call declares, by key, the nearest call's where two declare one.
	private(set) var functionNameByKey = [String: String]()
	/// The nearest enclosing call that declares each fill and dispatcher whose function is not `@Sendable`
	/// (`FillEmissionDecisions.sendableKeys`), which a call inside a `@Sendable` function may not name, by key, as the variant
	/// the route reaches it as: which call it is, since two calls can declare functions of one name. Empty beneath calls of
	/// public mocks.
	private(set) var declaringCallOfPlainFunctionByKey = [String: VariantID]()
	/// The function of each fill an enclosing call declares that takes no parameter and that no dispatcher's case holds in
	/// place, and the type it returns, by the fill's node, the nearest call's where two declare one
	/// (`FilledCallRecords.fillFunctionsTakingNoParameterByNode`).
	private(set) var fillFunctionsTakingNoParameterByNode = [DeclarationID: (name: String, returnType: TypeDescription)]()
	/// The structs each enclosing dispatcher's level functions take, by the dispatcher's key, where it takes any.
	private(set) var carriedInnerScopesByKey = [String: [ScopeGenerator.FillDispatcher.CarriedInnerScope]]()
	/// The keys of the fills and dispatchers the nearest enclosing call that declares each declares in its body, rather than
	/// as a root function the root declares at its top (`FillEmissionDecisions.rootFunctionFillKeys`, `rootFunctionDispatcherKeys`).
	private(set) var keysDeclaredInPlace = Set<String>()

	/// The names of the enclosing calls' functions, which no function of the call takes, in name order.
	var names: [String] {
		Set(functionNameByKey.values).sorted()
	}

	/// The seam calls whose fills enclose `call` along its first route, outermost first: each node of the route that is a
	/// seam call and builds the next node of the route as one of its fills.
	static func calls(enclosing call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordRouteFacts) -> [DeclarationID] {
		let route = world.firstRoute(to: call)
		var calls = [DeclarationID]()
		for (caller, child) in zip(route, route.dropFirst()) where NodeRecords.callsSeam(caller, in: world) && world.construction(of: child) == .fill {
			calls.append(caller)
		}
		return calls
	}
}

