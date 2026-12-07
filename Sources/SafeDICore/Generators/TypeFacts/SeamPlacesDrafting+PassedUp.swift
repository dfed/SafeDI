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

// The cases a seam's place graph holds for the places its calls pass up, read off its facts world: one per call edge of a
// variant and case of the called signature, a reference to that case, never a copy of its levels.

/// A case a call of a seam's drafts passes up, with the called case it refers to and the builders the call passes.
struct SeamPlacesPassedUpCaseDraft {
	let draft: SeamPlacesCaseDraft
	let calledCase: SeamSignature.Places.CalledCase
	let calledBuilders: CalledBuilders
}

extension SeamPlacesDrafts {
	/// One case per (call level, family, called case) the seam's drafts pass up, in the order of the levels, each call's
	/// cases in the order of the called signature's holes, a called case once per call. The owner is the level before
	/// the call's edge. The case is built in each family the caller's body is built in, or only in the `@Sendable` one
	/// where the call's edge opens a `@Sendable` function or is a fill whose function is `@Sendable`, the fill's root being
	/// the call, as a call made there captures the builder; its site opens one where the call's edge does.
	func passedUpCases() -> [SeamPlacesPassedUpCaseDraft] {
		var drafts = [SeamPlacesPassedUpCaseDraft]()
		var firstDraftByCalledCase = [SeamSignature.Places.CalledCase: Int]()
		for level in levels {
			let targets = world.edges(from: world.declaration(of: level.id.variant))
			let call = Int(targets[targets.startIndex + Int(level.id.edge)])
			// Only a call of a seam's builders passes places up (`TypeFactsGraph.passUps(of:)`).
			guard let calledBuilders = world.graph.nodes[call].scope.calledBuilders else { continue }
			let opensSendableFunction = level.opens.opensSendableFunction
			let callFamilies = opensSendableFunction || Self.edgeFillsInSendableFunction(level.id, in: world) ? .sendable : families[Int(level.id.variant)]
			var casesOfCall = Set<Int32>()
			for passUp in world.passUps(of: call) where casesOfCall.insert(passUp.calledCaseIndex).inserted {
				let calledCase = SeamSignature.Places.CalledCase(
					seamType: world.typeTable[Int(world.builtTypes[call])],
					isPublicMock: world.constructions[call] == .publicMockCall,
					caseIndex: Int(passUp.calledCaseIndex),
				)
				for (family, isSendable) in [(SeamPlacesFamilies.plain, false), (.sendable, true)] where callFamilies.contains(family) {
					let first = firstDraftByCalledCase[calledCase]
					if first == nil {
						firstDraftByCalledCase[calledCase] = drafts.count
					}
					drafts.append(SeamPlacesPassedUpCaseDraft(
						draft: SeamPlacesCaseDraft(
							owner: level.id,
							isBuiltInSendableFunction: isSendable,
							siteOpensSendableFunction: opensSendableFunction,
							sites: [],
							passedUp: calledCase,
							firstCasePresentingSamePlaces: first,
							namingRoute: [],
						),
						calledCase: calledCase,
						calledBuilders: calledBuilders,
					))
				}
			}
		}
		return drafts
	}
}
