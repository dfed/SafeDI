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
	/// call leads back to waits for the facts of that loop there. One world holds the declarations of all of `roots`, as a
	/// module's production roots have one, where each call makes its own fills and nothing waits. The roots are judged there
	/// as one, once more where a message leaves out types of a way, and never each alone
	/// (`FillFindingsFromFacts.reportedTogether(ofRoots:in:callerModule:compilesGeneratedMocks:declaredTypeNames:)`).
	///
	/// The findings of every root, with `recordedFindings`, those of the mock roots whose own worlds answered, are one error,
	/// each finding reported once. A root without any can't be written for a reason SafeDI doesn't know, and says so.
	///
	/// A cycle is named by the way to its place that the library's file tells, where production's error names the shortest
	/// (`FillFindingsFromFacts.Recorded.namingShortestWays(in:readFrom:)`): those ways are read from what the library's types
	/// instantiate, and a mock also builds what they receive.
	func fillErrors(
		ofMockRoots roots: [(instantiable: Instantiable, scope: ConstructionScope)],
		besides recordedFindings: [FillFindingsFromFacts.Recorded],
		compilesGeneratedMocks: Bool,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) -> [DependencyTreeGeneratorError] {
		guard !roots.isEmpty || !recordedFindings.isEmpty else { return [] }
		let (recorded, positionsOfRootsWithoutFindings) = fillJudgement(ofMockRoots: roots, compilesGeneratedMocks: compilesGeneratedMocks, recordFacts: &recordFacts)
		var errors = positionsOfRootsWithoutFindings.map { DependencyTreeGeneratorError.notLaidOut(.mockKeepsTree(.treeCheck), root: roots[$0].instantiable) }
		let findings = Self.fillFindings(
			of: (recordedFindings + [recorded].compactMap(\.self)).map(FillFindingsSource.facts),
			callerModule: seams.currentModule,
			compilesGeneratedMocks: compilesGeneratedMocks,
		)
		if !findings.isEmpty {
			errors.append(.fillFindings(findings))
		}
		return errors
	}

	/// What the fills of `roots` are found to do wrong, judged from one world of them all, and the positions of the roots
	/// without a finding.
	private func fillJudgement(
		ofMockRoots roots: [(instantiable: Instantiable, scope: ConstructionScope)],
		compilesGeneratedMocks: Bool,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) -> (recorded: FillFindingsFromFacts.Recorded?, positionsOfRootsWithoutFindings: [Int]) {
		guard !roots.isEmpty else { return (nil, []) }
		let rootDeclarations = roots.map { TypeFactsDeclaration(scope: $0.scope, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }
		let world = ModuleFillJudgeWorld(walk: TypeFactsWalk(roots: rootDeclarations, frontierRows: { _ in nil }, recordFacts: &recordFacts), forMockGeneration: true)
		return FillFindingsFromFacts.reportedTogether(
			ofRoots: rootDeclarations.compactMap(world.graph.index(of:)).map(DeclarationID.init),
			in: world,
			callerModule: seams.currentModule,
			compilesGeneratedMocks: compilesGeneratedMocks,
			declaredTypeNames: declaredTypeNames,
		)
	}
}
