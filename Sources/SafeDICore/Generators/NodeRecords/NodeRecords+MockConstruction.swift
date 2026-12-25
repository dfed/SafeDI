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

	/// The function that builds a node of `instantiable` built by `construction` in a mock, as
	/// `mockConstructionFunction(of:in:)` finds it.
	static func mockConstructionFunction(of instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> Initializer? {
		(construction == .handWrittenMock ? instantiable.mockInitializer : nil) ?? instantiable.initializer
	}

	/// Whether one of the children `world`'s edges give `declaration` has an override of its own.
	static func buildsMockChildWithOverride(amongEdgesOf declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		world.edges(from: declaration).contains { isChildWithOverride(kind: world.kind(of: $0), scope: world.scope(of: $0)) }
	}

	/// Whether a child of `kind`, built for `scope`, has an override of its own: neither a rename, nor a property nothing
	/// fulfills, nor a public mock's place, which its builder builds.
	static func isChildWithOverride(kind: TypeFactsKind, scope: ConstructionScope) -> Bool {
		kind != .alias && kind != .hole && !scope.isUnavailableDependency
	}

	/// The same of a node of `instantiable`, from no world.
	static func mockFieldArgumentsReadAfresh(of instantiable: Instantiable, usesHandWrittenMock: Bool, among fieldArguments: [(position: Int, argument: Initializer.Argument)]) -> [(position: Int, argument: Initializer.Argument)] {
		guard !usesHandWrittenMock, let mockInitializer = instantiable.mockInitializer else { return [] }
		let handWrittenDefaults = ScopeGenerator.DefaultParameter.defaultParameters(of: mockInitializer, dependencies: instantiable.dependencies)
		return fieldArguments.filter { _, argument in
			handWrittenDefaults.contains { $0.isDefault(forParameterLabeled: argument.label, ofType: argument.typeDescription.strippingEscaping) }
		}
	}

}
