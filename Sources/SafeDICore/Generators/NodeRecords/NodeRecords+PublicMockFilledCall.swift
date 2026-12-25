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

/// What a call of another module's public mock that fills places of the mock it calls makes of the called mock and its
/// fills alone, beside what the root level functions read of the caller's scope (`callerSourcesOf`): its level functions,
/// its fills' functions and names, and the call of the root level function each builder it fills is passed. Every name is
/// the call's own: its fills and dispatchers claim them from one allocator that reserves nothing of the caller's
/// (`FillNames`).
/// What the calls whose fills enclose a call of another module's public mock declare: the fills and dispatchers, by key,
/// and each level function a case of the call re-enters, by its dispatcher's key
/// (`ScopeGeneratorUnderConstruction.enclosingLevelCalls`).
///
/// Read of the call's first route alone, where a seam's call is answered for all of its routes (`FilledCallRoutes`): a loop
/// through another module's public mock that some other route enters past a `@Sendable` function stays refused. A public
/// mock's functions take what they read of the caller's scope as parameters, so which function a call may name follows
/// other rules than a seam's, which `FilledCallRoutes` does not hold.
struct PublicMockEnclosingCalls: Sendable {
	let filledCalls: EnclosingFilledCalls
	/// The values each enclosing level function takes of the caller's scope, by its dispatcher's key, where it takes any
	/// (`PublicMockLevelFunctions.levelReentries(amongKeys:)`), as the tree's `enclosingLevelReentriesOfThisCall` holds them.
	let reentryParametersByKey: [String: [Property]]
	/// What the call hands each of those functions it re-enters, by the dispatcher's key: each value read of the call's own
	/// scope (`ScopeGeneratorUnderConstruction.enclosingLevelReentryArguments(ofDispatcherKeyed:)`).
	let reentryArgumentsByKey: [String: [String]]

}

struct PublicMockCallFillRecords: Sendable {
	/// One fill of the call: its facts, its function's record, and the names the call gives it.
	struct Fill: Sendable {
		let facts: FillFacts
		let signature: FillSignature
		let functionName: String
		let scopeParameterName: String
		/// The index of the fill's argument among the call's hole arguments, which a call of the same key
		/// (`PublicMockCallKey`, which lists the arguments in order) passes for the same place: `at(call:in:)` finds the
		/// fill's node in another world by it, spelling no fill key.
		let holeIndex: Int32
	}

	/// A fill an override closure is handed a function over, as `ScopeGenerator.PublicMockOverrideBuilder.fill` holds it.
	struct OverrideFill: Sendable {
		let functionName: String
		/// The labels of the values the fill takes, each of which the function hands it what the call passes the called
		/// mock's parameter of that label.
		let parameterLabels: [String]
		/// Whether the fill returns its place's wrapper's builder rather than the value (`FillFacts.takesPayloadFields`).
		let returnsWrapperBuilder: Bool
		/// Whether the fill's place forwards nothing, so that the called `mock()` takes a builder that takes nothing.
		let forwardsNothing: Bool
	}

	let levelFunctions: LevelFunctionRecords
	/// The call's fills that generate code, one per case, in the order of the call's fill arguments.
	let fills: [Fill]
	/// The keys of the fills a member of a level function holds the body of, which declare no function.
	let inlinedFillKeys: Set<String>
	/// The keys of the fills whose text is a function of what they are handed alone, whose function calls a shared body
	/// (`FillEmissionDecisions.rootFunctionFillKeys`, `ScopeGenerator.sharesFillBody(handedParameterFields:)`).
	let sharedBodyFillKeys: Set<String>
	/// The call of its root level function each builder the call fills is passed, by the builder's label.
	let rootCallsByLabel: [String: String]
	/// The fill an override closure of the call is handed a function over for each builder the call fills, by the builder's
	/// label; empty where the call has no such closure: the called mock takes overrides of its own, or the call cannot hand
	/// each builder as a function a person could write (`overrideFillKeys`).
	let overrideFillsByLabel: [String: OverrideFill]
	/// What a call inside one of the call's fills sees of the calls enclosing it: those enclosing this call, beneath this
	/// call's own fills and dispatchers.
	let enclosingOfCallsInside: PublicMockEnclosingCalls

}

