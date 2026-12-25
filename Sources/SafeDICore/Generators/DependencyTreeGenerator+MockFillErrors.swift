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

extension DependencyTreeGenerator {
	/// The errors of the mock roots `roots`, each refused because of a fill of a call of another module's public mock whose
	/// error its own world does not answer (`FillFindingsFromFacts.Decline`): what the fills' trees read in a loop that a
	/// call leads back to waits for the facts of that loop there. The declarations of all of `roots` are walked and judged
	/// at once, as a module's production roots are, where each call makes its own fills and nothing waits, so the work grows
	/// with the declarations the roots reach, never with the roots times them.
	///
	/// The findings of every root are one error, each finding reported once. A root without any can't be written for a
	/// reason SafeDI doesn't know, and says so.
	func fillErrors(
		ofMockRoots roots: [(instantiable: Instantiable, scope: ConstructionScope)],
		compilesGeneratedMocks: Bool,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) -> [DependencyTreeGeneratorError] {
		guard !roots.isEmpty else { return [] }
		let rootDeclarations = roots.map { TypeFactsDeclaration(scope: $0.scope, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }
		let world = ModuleFillJudgeWorld(walk: TypeFactsWalk(roots: rootDeclarations, frontierRows: { _ in nil }, recordFacts: &recordFacts), forMockGeneration: true)
		let judgements = FillFindingsFromFacts.reportedInPlaceOfTrees(
			ofRoots: rootDeclarations.compactMap(world.graph.index(of:)).map(DeclarationID.init),
			in: world,
			callerModule: seams.currentModule,
			compilesGeneratedMocks: compilesGeneratedMocks,
			declaredTypeNames: declaredTypeNames,
		)
		var errors = zip(roots, judgements).compactMap { root, judgement in
			judgement == nil ? DependencyTreeGeneratorError.notLaidOut(.mockKeepsTree(.treeCheck), root: root.instantiable) : nil
		}
		let findings = Self.fillFindings(
			of: judgements.compactMap(\.self).map(FillFindingsSource.facts),
			callerModule: seams.currentModule,
			compilesGeneratedMocks: compilesGeneratedMocks,
		)
		if !findings.isEmpty {
			errors.append(.fillFindings(findings))
		}
		return errors
	}
}
