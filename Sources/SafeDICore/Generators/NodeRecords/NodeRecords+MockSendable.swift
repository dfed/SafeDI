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

/// A mock root's node built in a `@Sendable` function of its own: a `SendableInstantiator`, erased or not, or a
/// `SendableLazilyInstantiated`. The function cannot capture the overrides, which are not `Sendable`, nor be handed them,
/// so its override is read into a local bound just before the function, which the function captures, as the walk writes
/// it (`ScopeGenerator.SendableOverrideExtractor`): the node's whole configuration, `<function>__overrides`, whose
/// fields its children read, or, for a node with no configuration, its override closure, `<function>__safeDIBuilder`.
/// A configuration of a type built in a `@Sendable` function takes the `Sendable` form, as does each configuration
/// beneath it, so the local can cross into the function.
///
/// A wrapper an actor is sent that is not `@Sendable` (an `Instantiator`, erased or not, or a `LazilyInstantiated` the
/// actor builds) reads its override so too: its closure is sent with it, so it captures
/// the local, and hands it to the wrapper's function.
///
/// A node on a cycle reads no local: its function takes the places the mock's cycles enter, and is handed its
/// configuration with them (`MockEnteredSlot`). The closure that calls it is `@Sendable` too, so a body that
/// takes no places, whose own overrides that closure could not capture, binds the configuration it hands to the same
/// local before the node's place.
///
/// The node's record is `mockConstruction`'s, marked `@Sendable` as the production kind's is
/// (`NodeRecords+Sendable.swift`); the local is a place of its parent's body, built in place before the node's.
extension NodeRecords {
	/// The type of the configuration of a node of `instantiable`'s type.
	static func mockConfigurationType(of instantiable: Instantiable) -> TypeDescription {
		.nested(name: ScopeGenerator.mockConfigurationStructName, parentType: instantiable.concreteInstantiable, generics: [])
	}
}
