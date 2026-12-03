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

/// The comparison of a seam's own root's world, as its layout builds it with the seam's parameters
/// (`DependencyTreeGenerator.ownSeamRootLayout`), with the same world built with no root declaration and then answered
/// with them (`TypeFactsGraph.answering(rootDeclarations:inputs:)`), handed to `comparesAnsweredWorld`, which only a test
/// sets: a run that sets none builds no second world and compares nothing. The second world is built here, and its work
/// is no step of the run's (`GenerationWork`). Read only where a test binds observers (`TestObservation`).
public enum SeamRootAnswersObservation {
	@TaskLocal public static var comparesAnsweredWorld: TaskLocalFunction<@Sendable (SeamRootAnswersComparison) -> Void>?

	/// The comparison of `world`, built from `walk` with `rootDeclarations`, with the world built from `walk` with none
	/// and answered with them, where a test observes it.
	static func compare(_ world: TypeFactsGraph, builtFrom walk: TypeFactsWalk, rootDeclarations: [Property], ofSeam seamType: TypeDescription) {
		guard TestObservation.bindsObservers, let observer = comparesAnsweredWorld else { return }
		let differences = GenerationWork.$observer.withValue(nil) {
			var recordFacts = TypeFactsRecordFacts.ByRecord()
			var inputs = TypeFactsGraph.SeedInputs()
			// Built as the signature pass builds it, making no outcomes, whose outcomes made when read are compared with
			// those of the world built from the same walk making them.
			let unanswered = TypeFactsGraph(walk: walk, forMockGeneration: false, mockRootNames: MockRootNames(), seeds: nil, rootDeclarations: [], makesOutcomes: false, recordFacts: &recordFacts, seedInputs: &inputs)
			var madeRecordFacts = TypeFactsRecordFacts.ByRecord()
			var madeInputs = TypeFactsGraph.SeedInputs()
			let made = TypeFactsGraph(walk: walk, forMockGeneration: false, mockRootNames: MockRootNames(), seeds: nil, rootDeclarations: [], recordFacts: &madeRecordFacts, seedInputs: &madeInputs)
			return unanswered.outcomeDifferences(from: made) + world.answerColumnDifferences(from: unanswered.answering(rootDeclarations: rootDeclarations, inputs: inputs))
		}
		observer(SeamRootAnswersComparison(seamType: seamType.asSource, differences: differences))
	}

	/// The comparison of `answered`, built from `walk` with no root declaration and answered with `rootDeclarations`, with
	/// the world built from `walk` with them, where a test observes it.
	static func compare(answered: TypeFactsGraph, builtFrom walk: TypeFactsWalk, rootDeclarations: [Property], ofSeam seamType: TypeDescription) {
		guard TestObservation.bindsObservers, let observer = comparesAnsweredWorld else { return }
		let differences = GenerationWork.$observer.withValue(nil) {
			TypeFactsGraph(walk: walk, forMockGeneration: false, rootDeclarations: rootDeclarations).answerColumnDifferences(from: answered)
		}
		observer(SeamRootAnswersComparison(seamType: seamType.asSource, differences: differences))
	}
}

/// What `SeamRootAnswersObservation` compared of one seam's own root: the columns that differ, empty where the world
/// answered after its build equals the world built with the seam's parameters.
public struct SeamRootAnswersComparison: Sendable {
	public let seamType: String
	public let differences: [String]
}
