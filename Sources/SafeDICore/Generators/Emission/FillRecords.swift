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

// The records of what a seam call passes for a builder it fills, and of each fill: what the engine spells and hoists by
// record identity, with no text and no allocated name (`lanes/node-records-fills/field-map.md`). A call's record
// (`BuiltPlaceRecord`, with the call's guard and closure arguments) refers to a `BuiltClosure` by a `BuiltClosureID`, its
// index in the record's built closures, and to each fill by the index of the fill's place among its children.

/// What the tree a fill builds reads from above it, which decides the values the fill binds and takes
/// (`ScopeGenerator.FillFieldSelection`, `ScopeGeneratorUnderConstruction.callerReads(of:child:)`):
/// the tree's from its generator, node records' from the world's facts.
struct FillTreeReadFacts: Sendable {
	/// The properties the tree receives from above it.
	let received: Set<Property>
	/// Those of `received` some receive requires.
	let required: Set<Property>
	/// Whether the tree reads the scope values the fill is handed (`ScopeGenerator.readsFillInnerScopes`).
	let readsInnerScopes: Bool
	/// The fields a site inside the fill carries (`ScopeGenerator.fieldsCarriedBySites`).
	let fieldsCarriedBySites: Set<Property>

	/// Whether the tree reads `field`: its form, its optional, or the instance of the wrapper it declares.
	func reads(_ field: Property) -> Bool {
		Self.reads(field, among: received)
	}

	/// Whether `received` holds a read of `field` (`reads(_:)`).
	static func reads(_ field: Property, among received: Set<Property>) -> Bool {
		received.contains(field)
			|| received.contains(field.asOptionalProperty)
			// An alias only if available that names its fulfilling type unwrapped (`ofType: X.self`) receives the field
			// unwrapped.
			|| received.contains(field.asUnwrappedProperty)
			|| field.asLazilyInstantiatedInstancePropertyOfDeclaredBinding.map { received.contains($0) || received.contains($0.asOptionalProperty) } == true
	}
}
