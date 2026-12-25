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

/// The tier omission errors written from facts (item 6 of the 2.4.7 deletion plan): at each call of another
/// module's public mock's tier, each parameter the tier omits that the call's leaf would be handed a binding for
/// built inline, found from a root's world instead of a walk of its tree. A finding is the type the walk found, so the
/// message code that printed the walk's prints it (`DependencyTreeGeneratorError.publicMockTierOmitsProvidedValue`), and the text and order of the diagnostics stayed as they were.
///
/// Production roots are judged from the module's bodies (`TypeBodies.valuesTiersOmit`).
enum TierOmissionsFromFacts {
	/// Every value the mock tree `world` was built from holds for a parameter a tier of another module's public mock it
	/// calls omits, each once, beside the calls in the tree whose tiers omit a parameter, in the tree's order
	/// (`PublicMockTierOmissionsFromPlaces.omissionsAndOmittingCalls(ofTreeIn:)`), from which a public mock left unbuilt reads
	/// its parameters on no tier.
	static func publicMockTierOmissionsAndOmittingCalls(world: TypeFactsGraph) -> (omissions: [ScopeGenerator.PublicMockTierOmission], omittingCalls: [PublicMockCall]) {
		PublicMockTierOmissionsFromPlaces.omissionsAndOmittingCalls(ofTreeIn: world)
	}
}
