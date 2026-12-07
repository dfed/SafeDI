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

extension MockWorldsTopGraphNaming {
	/// The mock root `promoted` holds, whose calls of other modules' public mocks that fill builders were left to its world
	/// (`MockRootTreeChecks.leavingFilledCallsToWorld()`), named from its world's top graph with no world built whole, or
	/// why it keeps its tree. `nil` where its world's join does not answer for its calls
	/// (`MockWorldJoin.filledCallsNeedNoTree(answeredByCall:callParts:capturesClearedByFold:)`), or its world is not one the pre-pass can decide clean
	/// before it is named (`named(_:flatParameterMockDefaults:foreignPublicMockTypes:graphs:)`): its world built whole then
	/// answers and names it (`UnbuiltMockRoot.namedFromWorld`), and nothing is read twice but the join's one pass over the
	/// top graph's declarations.
	///
	/// The answer and the names are what the world built whole gives: a root whose calls need the tree keeps it as a check
	/// of its tree, and one that binds a builder for the places its calls fill apart from its label keeps it for its
	/// names, since the walk writes that binding before the root's nodes (`RootSignature.bindsBuilderOfPlacesApart`).
	mutating func namedAnsweringFilledCalls(
		_ promoted: DependencyTreeGenerator.PromotedMockRoot,
		join: MockWorldJoin,
		answeredByCall: [PublicMockCallKey: Bool],
		capturesClearedByFold: Bool,
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		foreignPublicMockTypes: Set<TypeDescription>,
		graphs: inout MockWorldsGraph?,
		isolation _: isolated (any Actor)? = #isolation,
	) async -> UnbuiltMockRoot.Outcome? {
		// A world whose join does not answer for its calls is named from its world built whole, which judges its fills built
		// in `@Sendable` functions; one whose join answers is named here whatever its fills find, as no tree checks them.
		guard join.filledCallsNeedNoTree(answeredByCall: answeredByCall, callParts: graphs?.callParts ?? MockWorldsCallParts(), capturesClearedByFold: capturesClearedByFold) != nil else { return nil }
		GenerationWork.record(1, by: .askingMockRootWorld)
		let outcome = await named(promoted, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypes: foreignPublicMockTypes, graphs: &graphs)
		guard case let .leftUnbuilt(unbuilt)? = outcome, unbuilt.signature.bindsBuilderOfPlacesApart else { return outcome }
		return .keepsTree(.treeNames)
	}
}
