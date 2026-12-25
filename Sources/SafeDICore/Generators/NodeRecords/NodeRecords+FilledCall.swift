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
struct FilledCallRecords: Sendable {
	/// One fill of the call: its facts, its function's record, and the names the call gives it. A class, so that a copy of
	/// a fill, which laying out a call's record makes of each of its fills, retains one reference rather than each of its
	/// facts' many fields.
	final class Fill: Sendable {
		init(facts: FillFacts, signature: FillSignature, functionName: String, scopeParameterName: String, callerDeclarations: [Property], callerDeclarationNamesApart: [String: String], variant: VariantID?) {
			self.facts = facts
			self.signature = signature
			self.functionName = functionName
			self.scopeParameterName = scopeParameterName
			self.callerDeclarations = callerDeclarations
			self.callerDeclarationNamesApart = callerDeclarationNamesApart
			self.variant = variant
		}

		let facts: FillFacts
		let signature: FillSignature
		let functionName: String
		let scopeParameterName: String
		/// The declaration visible where the call declares the fill of each label its tree reads from above it, as declared
		/// there, which the fill's function captures where it takes no parameter of the label.
		let callerDeclarations: [Property]
		/// The name a mock root binds each of `callerDeclarations` under apart from its label, by label
		/// (`FillCallerSources.rootBindingNamesApart(facts:call:variant:)`): the fill's function binds the label to it before
		/// its tree, where it captures the declaration.
		let callerDeclarationNamesApart: [String: String]
		/// The variant of the fill's node whose place the fill's function is laid out from: one the call reaches on an edge
		/// that carries the fill's case, and whose every case takes the caller's reads as this one does. Each is a callee of
		/// the call's variant, so its place is among the call's children. `nil` where the call is a public mock's.
		let variant: VariantID?
	}

	/// The call's node.
	let call: DeclarationID
	/// The call's fills that generate code, one per case, in the order of the call's fill arguments.
	let fills: [Fill]
	/// The call's dispatchers, in the order it declares them, each `@Sendable` as the call decides.
	let dispatchers: [DispatcherRecord]
	/// Each dispatcher's function, by key.
	let dispatcherNames: [String: String]
	/// The function of the fill of each place the call fills itself, by the place's key (`ScopeGenerator.fillKey(of:)`): a
	/// place of a case nested by type is filled by its case's fill. A call inside one of the call's fills names these.
	let fillNameByKey: [String: String]
	let decisions: FillEmissionDecisions
	let fields: FilledCallFields
	/// What the call passes each builder it fills, in the order of the called seam's builders.
	let closureArguments: [ClosureArgumentEntry]
	let builtClosures: [BuiltClosure]
	/// What the call hands each built closure's root dispatcher, by the closure's index in `builtClosures`: the binding of
	/// each struct it carries, in the order of the closure's `carriedStructs` (`BuiltClosure.spelled(dispatcherName:structNames:)`).
	let carriedStructNames: [[String]]

	/// What the call hands each builder of `closureArguments`, in its order, as the tree spells it.
	let spelledClosureArguments: [String]
	/// The dispatcher each of `builtClosures` calls, in its order, as `spelledClosureArguments` names it.
	let closureDispatcherNames: [String]
	/// The fills the root may declare once whose tree holds a seam call re-entering this call's levels or an enclosing
	/// call's (`holdsReenteringCall(beneath:in:)`), which names this call's dispatchers.
	let fillKeysHoldingReenteringCalls: Set<String>
	/// The function of an enclosing call's fill of the same node that each fill of the call its call places no tree of calls
	/// instead, by the fill's key: the fill builds its value as that function does, since the node reads nothing from above
	/// but its own label (`filledSeamCallRecord`).
	var enclosingFillFunctionByFillKey = [String: String]()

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

