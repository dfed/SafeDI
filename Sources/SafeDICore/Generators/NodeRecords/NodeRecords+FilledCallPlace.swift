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

extension NodeRecords {

	/// The hand-written mock that builds `declaration`, a fill in a mock root's world or a node a fill's tree builds there,
	/// where the walk builds it with its type's mock (`ScopeGenerator.constructsWithHandWrittenMock`): a node of a fill's
	/// tree the world says so of (`TypeFactsConstruction.handWrittenMock`), and a fill whose type's mock returns the type of
	/// the property it fills, as the world decides for every other node of a mock. `nil` where its initializer builds it.
	/// No override reaches a fill's tree, so the mock is handed only what its construction takes and leaves every default
	/// to the mock's own.
	static func fillTreeHandWrittenMock(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> (function: Initializer, target: ConstructionTarget)? {
		let instantiable = world.scope(of: declaration).instantiable
		guard world.isMockWorld, let mockInitializer = instantiable.mockInitializer else { return nil }
		let construction = world.construction(of: declaration)
		let isBuiltWithMock = construction == .handWrittenMock
			|| construction == .fill && world.property(of: declaration).map { instantiable.mockReturnTypeIsCompatible(withPropertyType: $0.typeDescription.asInstantiatedType) } == true
		guard isBuiltWithMock else { return nil }
		return (mockInitializer, .mock(instantiable.concreteInstantiable, name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName))
	}

}

