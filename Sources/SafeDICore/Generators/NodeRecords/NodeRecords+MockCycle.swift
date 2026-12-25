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

/// A cycle of a mock root's world.
///
/// A mock's function on a cycle cannot tell from its text whether a call of it enters a new place or returns to one a
/// function above it entered: the builders that close the cycle are called when the mock runs, as often as the test
/// calls them. So each call of a function that a path can close on looks its slot up among the places entered above the
/// call (`ReservedName.mockEnteringFunctionName`, which `mock()` declares once: `MockEnteredSlot`'s declaration): a
/// place found there is the one entered before, whose configuration the function reads, as the mock's walk reads the
/// override of the nearest place on the path that builds the same property (`MockLowering.AncestorOverridePath`);
/// otherwise the call enters a new place with the configuration it hands. The function is handed that configuration
/// and the places entered, its own included, in one argument (`ReservedName.mockEnteredPlacesParameterName`), so it
/// begins with no statement of its own and is as long as a function on no cycle. No record of the form is a closer's
/// alone: a call that closes a cycle and a call that enters it hand the same argument
/// (`mockArgumentsHanded(to:labeled:by:in:slots:)`), and the node's record is the mock construction record with it.
///
/// A configuration has no field for a child along an edge the module's configurations leave out, which keeps a
/// configuration from holding itself (`DependencyTreeGenerator.computeCycleEdges(in:)`), so a call along such an edge
/// hands an empty configuration: the function called finds its place among those entered, or builds as a mock with no
/// override does, which is what the walk builds beneath such an edge.
extension NodeRecords {

	/// The configurations a mock's functions are handed with the places entered, where the places must be `Sendable`
	/// (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`).
	struct MockConfigurationTypeNamesThatMustBeSendable: Sendable {
		/// The concrete type of each function handed the places.
		let typeNames: Set<String>
		/// The kind the world is refused as where one of the types' configurations is not of the `Sendable` form.
		let refusalWhereOneIsNot: NodeRecordRefusal
		/// Whether `mock()` declares the `Sendable` places beside plain places of its other cycles
		/// (`MockEnteredPlacesDeclarationForm.sendableBesidePlain`).
		let declaresPlainPlacesBeside: Bool

	}
}
