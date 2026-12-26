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

/// The module's type facts for its production roots, made in the driver's serial phase: what each record gives
/// (`TypeFactsRecordFacts`) is made once for the module, however many roots reach the record, and so are the module's
/// tables and columns (`TypeFactsModuleTables`).
///
/// The rooted initializers of `TypeFactsGraph` (`init(root:…)`, `init(roots:…)`, `init(walk:…)`, `init(topOf:…)`) are
/// called only from this file: `SourceRuleTests`' `typeFactsRootedInitializer` fails on a call anywhere else, but in the
/// files it lists as pending, each with the lane that moves it onto the set.
struct TypeFactsModuleSet {
	/// Every declaration `roots`, the production roots of a module that holds no library type or, where `forMockGeneration`,
	/// its mock roots, reach, built once for all of them.
	mutating func declarations(of roots: [ConstructionScope], forMockGeneration: Bool) -> TypeFactsModuleDeclarations {
		TypeFactsModuleDeclarations(roots: roots, forMockGeneration: forMockGeneration, recordFacts: &recordFacts)
	}

	/// The world `scope` roots, built now and held by no one here: only the tier omission check, of a module with seams, asks
	/// for one.
	mutating func world(rootedAt scope: ConstructionScope) -> TypeFactsGraph {
		TypeFactsGraph(
			walk: TypeFactsWalk(root: scope),
			forMockGeneration: false,
			mockRootNames: MockRootNames(),
			hasRoot: true,
			recordFacts: &recordFacts,
		)
	}

	private var recordFacts = TypeFactsRecordFacts.ByRecord()
}

extension TypeFactsGraph {
	/// The worlds of the mock roots `roots`, joined into one graph with each declaration once, however many of them reach
	/// it. It answers what a world holds beneath one root (`cycleFunctionParameters(in:beneath:)`), and lays no root out.
	init(joiningMockWorldsRootedAt roots: [ConstructionScope], recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		// A graph reads its records' IDs in the table of its first root. A mock root's table holds a snapshot of the module's
		// IDs taken once what its promotion respells was interned, so the root whose snapshot was taken last comes first.
		let newest = roots.indices.max { roots[$0].interner.internedCount < roots[$1].interner.internedCount }
		let newestFirst = (newest.map { [roots[$0]] } ?? []) + roots.indices.filter { $0 != newest }.map { roots[$0] }
		self.init(
			roots: newestFirst.map(TypeFactsDeclaration.init(mockWorldRoot:)),
			forMockGeneration: true,
			mockRootNames: MockRootNames(),
			hasRoot: false,
			recordFacts: &recordFacts,
		)
	}
}

extension TypeFactsDeclaration {
	/// The declaration at the root of a mock's world, which no property names.
	init(mockWorldRoot root: ConstructionScope) {
		self.init(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)
	}
}
