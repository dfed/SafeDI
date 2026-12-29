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

/// What a file generated for a root needs imported for the types its tree builds: the modules
/// `FulfillerImports.Fulfiller.fulfillers(building:forPropertyOfType:callingHandWrittenMock:)` names for building each
/// declaration's type as its property. The body of a type holds the union over what it builds (`TypeBody.fulfillers`), and a
/// root's file the union over the bodies it reaches, so a type's facts are read once however many roots reach it.
///
/// A mock world's declaration builds its type with its hand-written mock where the mock's return type fits the property
/// (`buildingMock`), so its fact also names the module that writes that mock, as the mock's tree builds it. A mock
/// root's file adds what lies outside its world's declarations: the mocked type's own module and its `mock()`'s
/// defaults (`ScopeGenerator.fulfillersOfMockOutsideTree(mockDefaults:)`).
enum TypeFactsImports {
	/// The fact of one declaration that builds its type, which a root's union is of: the modules
	/// `FulfillerImports.Fulfiller.fulfillers(building:forPropertyOfType:callingHandWrittenMock:)` names for building its type
	/// as its property, calling its hand-written mock where `buildingMock` and the mock's return type fits the property.
	/// The root is built as no property, so it has no fact of its own: it alone has none.
	static func fulfillers(of declaration: TypeFactsDeclaration, buildingMock: Bool) -> Set<FulfillerImports.Fulfiller> {
		guard let property = declaration.property else { return [] }
		let instantiatedType = property.typeDescription.asInstantiatedType
		return FulfillerImports.Fulfiller.fulfillers(
			building: declaration.scope.instantiable,
			forPropertyOfType: instantiatedType,
			callingHandWrittenMock: buildingMock && declaration.scope.instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiatedType),
		)
	}
}
