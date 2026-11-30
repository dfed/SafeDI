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

extension FillFindingsFromFacts {
	/// The findings of the cases nested by type that a seam call whose scope is `scope` fills, as the tree's check finds
	/// them at the call (`DependencyTreeGenerator.findingsOfCasesNestedByType(caseKeys:placesByCaseKey:emittingFillByCaseKey:calledBuilders:callerModule:)`):
	/// each case's places in the order of the call's arguments, a place whose fill the call builds with the hole that fill
	/// binds (`entries`, the call's built fills), and of the fill that generates the case's code, the labels its tree reads
	/// outside the fill (`labelsReceivedBySite`). The world finds no place inside a fill yet, so it reports no
	/// `placeInsideFillOfCaseOfBothRootEnums`, which `answeredKindNames` leaves out.
	static func findingsOfCasesNestedByType(
		filledBy scope: ConstructionScope,
		entries: [DependencyTreeGenerator.CaseJudgementEntry],
		labelsReceivedBySite: [SeamSignature.Hole.Site: Set<String>],
		callerModule: ModuleIdentity,
	) -> [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding] {
		// A call of a public mock judges no case nested by type, as the tree's check judges a seam call's alone.
		guard scope.seamCall != nil else { return [] }
		var entryByKey = [String: DependencyTreeGenerator.CaseJudgementEntry]()
		for entry in entries where entryByKey[ScopeGenerator.fillKey(of: entry.hole)] == nil {
			entryByKey[ScopeGenerator.fillKey(of: entry.hole)] = entry
		}
		var caseKeys = [String]()
		var placesByCaseKey = [String: [SeamSignature.Hole]]()
		var emittingFillByCaseKey = [String: DependencyTreeGenerator.EmittingFill]()
		for case let .fill(argumentHole, _, _) in scope.holeArguments where argumentHole.enumPlace != nil {
			let caseKey = ScopeGenerator.fillCaseKey(of: argumentHole)
			// A place another fill stands for keeps the hole the call passes; a built fill's place is the hole it binds.
			guard let entry = entryByKey[ScopeGenerator.fillKey(of: argumentHole)] else {
				placesByCaseKey[caseKey, default: []].append(argumentHole)
				continue
			}
			if placesByCaseKey[caseKey] == nil {
				caseKeys.append(caseKey)
			}
			placesByCaseKey[caseKey, default: []].append(entry.hole)
			if entry.fill.emitsCode {
				let labels = labelsReceivedBySite[entry.hole.site] ?? []
				emittingFillByCaseKey[caseKey] = DependencyTreeGenerator.EmittingFill(readsLabel: { labels.contains($0) }, firstPlaceBuilt: { nil })
			}
		}
		return DependencyTreeGenerator.findingsOfCasesNestedByType(
			caseKeys: caseKeys,
			placesByCaseKey: placesByCaseKey,
			emittingFillByCaseKey: emittingFillByCaseKey,
			calledBuilders: scope.calledBuilders,
			callerModule: callerModule,
		)
	}
}
