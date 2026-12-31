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
	/// them at the call (`DependencyTreeGenerator.findingsOfCasesNestedByType(caseKeys:placesByCaseKey:labelsReadByCaseKey:)`):
	/// each case's places in the order of the call's arguments (`holeArguments`), each with the hole its fill binds (`entries`, every fill of
	/// the call, where the tree builds some and lets another stand for the rest), and of the fill that generates the case's
	/// code, the labels its tree reads outside the fill (`labelsReceivedBySite`).
	static func findingsOfCasesNestedByType(
		filledBy scope: ConstructionScope,
		passing holeArguments: [ConstructionScope.HoleArgument],
		entries: [DependencyTreeGenerator.CaseJudgementEntry],
		labelsReceivedBySite: [SeamSignature.Hole.Site: Set<String>],
	) -> [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding] {
		// A call of a public mock judges no case nested by type, as the tree's check judges a seam call's alone.
		guard scope.seamCall != nil else { return [] }
		// One entry for each way to the case's place, the first way's first.
		var entriesByCaseKey = [String: [DependencyTreeGenerator.CaseJudgementEntry]]()
		for entry in entries {
			entriesByCaseKey[ScopeGenerator.fillCaseKey(of: entry.hole), default: []].append(entry)
		}
		var caseKeys = [String]()
		var placesByCaseKey = [String: [SeamSignature.Hole]]()
		var labelsReadByCaseKey = [String: Set<String>]()
		for case let .fill(argumentHole, _, _) in holeArguments where argumentHole.enumPlace != nil {
			// The world makes every fill the call passes (`judgedFills`), so each place has its fill's entry, whose place is the
			// hole the fill binds; it declines a call that passes an enclosing fill on, the one fill it would not make.
			let caseKey = ScopeGenerator.fillCaseKey(of: argumentHole)
			guard let entriesOfCase = entriesByCaseKey[caseKey], let entry = entriesOfCase.first else { continue }
			caseKeys.append(caseKey)
			placesByCaseKey[caseKey] = entriesOfCase.map(\.hole)
			if entry.fill.emitsCode {
				labelsReadByCaseKey[caseKey] = labelsReceivedBySite[entry.hole.site] ?? []
			}
		}
		return DependencyTreeGenerator.findingsOfCasesNestedByType(
			caseKeys: caseKeys,
			placesByCaseKey: placesByCaseKey,
			labelsReadByCaseKey: labelsReadByCaseKey,
		)
	}
}
