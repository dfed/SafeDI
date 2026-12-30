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

import Foundation
import Testing
@testable import SafeDIToolTestSupport

struct SafeDIToolReleaseAcceptanceTests {
	// MARK: Known breaks

	/// A seed whose break from an older release is expected: a release-noted behavior change (a known break), a defect of
	/// the older release this tree fixed (an exemption), or, of the matrix corpora alone, a defect of this tree that
	/// isn't fixed yet (an open defect).
	struct ListedSeed {
		enum Kind: String {
			case knownBreak = "known-break"
			case exemption = "exempted"
			/// A difference from the older release that no rule covers and the maintainer hasn’t accepted or rejected yet. Its
			/// shard reports it as listed, so that a new difference stands out, and release acceptance as a whole fails as long
			/// as one is listed (`combine-release-acceptance-reports.py`).
			case awaitingDecision = "awaiting-decision"
			/// A graph whose probe spends even `DifferentialValueLimits.isolatedFuzzerGraph`'s traversals on both releases,
			/// so the comparator describes none of its values beneath that node: class X, as the corpus's own known issue
			/// lists the seed; or a graph no probe compares a value of.
			case beyondComparator = "beyond-comparator"
			/// A defect of this tree that isn't fixed yet. The fix removes the seed from the list, and fails as stale until
			/// it does.
			case openDefect = "open-defect"
		}

		let corpus: GraphFuzzerReleaseAcceptanceCorpus
		let seed: UInt64
		let kind: Kind
		let verdictClass: GraphFuzzerReleaseAcceptanceClass
		let reason: String
		/// The whole text of the break's details, where the seed is accepted for this one cause: another text fails as a break
		/// that isn't listed. `nil` accepts any break of the class.
		var expectedDetails: String?
		/// `GraphFuzzerReleaseVerdict.detailsDigest` of the break the seed is accepted for, where its text is too long to
		/// write out: another text fails, as with `expectedDetails`. A digest changes only after the seed’s finished app was
		/// compared with the older release again, object by object and in both property orders.
		var expectedDetailsDigest: String?

		/// Whether the seed is listed for what `verdict` shows.
		func accounts(for verdict: GraphFuzzerReleaseVerdict) -> Bool {
			verdictClass == verdict.verdictClass
				&& (expectedDetails.map { $0 == verdict.details } ?? true)
				&& (expectedDetailsDigest.map { $0 == verdict.detailsDigest } ?? true)
		}

		/// A known break, an exemption and a difference that awaits a decision are breaks, a graph beyond the comparator is
		/// class X, and an open defect is either: a probe that crashes leaves its graph's values uncompared.
		var classFitsKind: Bool {
			switch kind {
			case .knownBreak, .exemption, .awaitingDecision:
				verdictClass.isBreak
			case .beyondComparator:
				verdictClass == .valuesNotCompared
			case .openDefect:
				verdictClass.isBreak || verdictClass == .valuesNotCompared
			}
		}
	}

	/// The seeds whose break from each older release is expected, by the release's name, each of its corpus. A seed of
	/// another class, or one that no longer breaks, fails the run as stale. Each is attributed, never listed to make a
	/// run pass: a break is release-noted, or a defect of the older release this tree fixed, and lists the seed in the
	/// change that makes it. The matrix corpora came after the defects they found, so they list those too, each as an
	/// open defect.
	static let listedSeedsByRelease: [String: [ListedSeed]] = [
		"2.3.0": [
			ListedSeed(corpus: .base, seed: 8, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 9, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 16, kind: .knownBreak, verdictClass: .valuesDiffer, reason: lazyValueCreatedAtFirstReadInSharedBuilderReason),
			ListedSeed(corpus: .base, seed: 91, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 116, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 133, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 141, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 165, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 175, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 195, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 206, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 207, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 210, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 227, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 252, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 290, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 295, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 296, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 352, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 362, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 515, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 531, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 556, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 565, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 576, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 626, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 635, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 711, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 881, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 928, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 976, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 1_180, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 1_248, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 1_269, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 1_283, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 1_307, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 1_401, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 1_738, kind: .knownBreak, verdictClass: .valuesDiffer, reason: lazyValueCreatedAtFirstReadInSharedBuilderReason),
			ListedSeed(corpus: .base, seed: 1_746, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 1_938, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_016, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_157, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_254, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_270, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_298, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_388, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_413, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_420, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_611, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_618, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_637, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_674, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 2_675, kind: .knownBreak, verdictClass: .valuesDiffer, reason: freshOrSharedInstantiatorOfOneFunctionReason),
			ListedSeed(corpus: .base, seed: 2_706, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_735, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_790, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_824, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_832, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_837, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_881, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 2_891, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_012, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_042, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 3_102, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_225, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_269, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_286, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_288, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_302, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 3_344, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_405, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 3_434, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_608, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 3_854, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 3_924, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_085, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_169, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_179, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_204, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_207, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_211, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_212, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_227, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_358, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_365, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_387, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_418, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_420, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_522, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_548, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_549, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_551, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_664, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_692, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_732, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_738, kind: .knownBreak, verdictClass: .valuesDiffer, reason: freshOrSharedInstantiatorOfOneFunctionReason),
			ListedSeed(corpus: .base, seed: 4_746, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_803, kind: .knownBreak, verdictClass: .valuesDiffer, reason: mockPassesNilAsProductionDoesReason),
			ListedSeed(corpus: .base, seed: 4_875, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_883, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_885, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .base, seed: 4_890, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 19, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 68, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 69, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 151, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 155, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 162, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 222, kind: .knownBreak, verdictClass: .currentRejects, reason: fillReadsLabelNestedCyclesDeclareAgainReason),
			ListedSeed(corpus: .seam, seed: 227, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 300, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 341, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 391, kind: .beyondComparator, verdictClass: .valuesNotCompared, reason: beyondComparatorReason),
			ListedSeed(corpus: .seam, seed: 471, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 484, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 500, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 742, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 787, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 819, kind: .knownBreak, verdictClass: .currentRejects, reason: fillReadsLabelNestedCyclesDeclareAgainReason),
			ListedSeed(corpus: .seam, seed: 905, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 934, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 967, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 990, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_050, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_059, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_149, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_168, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_311, kind: .beyondComparator, verdictClass: .valuesNotCompared, reason: beyondComparatorReason),
			ListedSeed(corpus: .seam, seed: 1_501, kind: .knownBreak, verdictClass: .currentRejects, reason: fillReadsLabelNestedCyclesDeclareAgainReason),
			ListedSeed(corpus: .seam, seed: 1_536, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_560, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_637, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_773, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_788, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_921, kind: .knownBreak, verdictClass: .currentRejects, reason: fillReadsLabelNestedCyclesDeclareAgainReason),
			ListedSeed(corpus: .seam, seed: 1_954, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
			ListedSeed(corpus: .seam, seed: 1_986, kind: .exemption, verdictClass: .valuesDiffer, reason: nearestDeclarationInNestedCycleReason),
		],
		"2.4.1": [
			ListedSeed(corpus: .seam, seed: 1_849, kind: .exemption, verdictClass: .valuesDiffer, reason: callersNearestDeclarationReason),
		],
		"2.4.6": ([
			// The test matrix's connect-320 and connect-380.
			ListedSeed(corpus: .crossModuleConnect, seed: 1_197, kind: .awaitingDecision, verdictClass: .valuesDiffer, reason: usesSuppliedBuilderTheLastReleaseIgnoresReason),
			ListedSeed(corpus: .crossModuleConnect, seed: 1_241, kind: .awaitingDecision, verdictClass: .valuesDiffer, reason: usesSuppliedBuilderTheLastReleaseIgnoresReason),
		] + lazyValuesCapturedBySendableBuilders + loopMatrixOpenDefects + crossModuleOpenDefects + crossModuleGraphsWithoutProbes).sorted { ($0.corpus.rawValue, $0.seed) < ($1.corpus.rawValue, $1.seed) },
	]

	/// The matrix graphs whose code no longer compiles because a `@Sendable` builder in a loop captures a plain lazy value,
	/// which 2.4.6 created early instead. The lead accepted these five by name on 2026-12-26; with a
	/// `SendableLazilyInstantiated` each compiles. Each is listed with the compiler's whole text, so that another cause in
	/// the same graph fails.
	static let lazyValuesCapturedBySendableBuilders: [ListedSeed] = {
		func capture(_ corpus: GraphFuzzerReleaseAcceptanceCorpus, _ seed: UInt64, of typeName: String, alsoInAnIsolatedClosure: Bool) -> ListedSeed {
			let capture = "capture of 'leaf' with non-Sendable type 'LazilyInstantiated<\(typeName)>' in"
			let inSendableClosure = "\(capture) a '@Sendable' closure [#SendableClosureCaptures]"
			return ListedSeed(
				corpus: corpus,
				seed: seed,
				kind: .knownBreak,
				verdictClass: .currentDoesNotCompile,
				reason: lazyValueStaysLazyBeneathSendableBuilderReason,
				expectedDetails: alsoInAnIsolatedClosure ? "\(inSendableClosure)\n\(capture) an isolated closure" : inSendableClosure,
			)
		}
		return [
			capture(.crossModuleAbove, 205, of: "S205_Leaf", alsoInAnIsolatedClosure: true),
			capture(.crossModuleAbove, 1_002, of: "S1002_YLeaf", alsoInAnIsolatedClosure: true),
			capture(.crossModuleTypes, 232, of: "S232_Leaf?", alsoInAnIsolatedClosure: false),
			capture(.crossModuleTypes, 235, of: "S235_Leaf?", alsoInAnIsolatedClosure: false),
			capture(.crossModuleTypes, 237, of: "S237_Leaf", alsoInAnIsolatedClosure: true),
		]
	}()

	/// The open defects the loop matrix found against 2.4.6, by class and what each graph shows. The fix that removes one
	/// removes its seed here.
	static let loopMatrixOpenDefects: [ListedSeed] = {
		let defectsByReason: [[ListedSeed]] = [
			openDefects(.valuesDiffer, reason: createdAtAnotherTimeReason, seeds: [
				76, 78, 87, 88, 99,
			]),
			openDefects(.valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				674, 675,
			]),
		]
		return defectsByReason.flatMap(\.self).sorted { $0.seed < $1.seed }
	}()

	/// The cross-module matrix's graphs both releases build of which no probe compares a value. A probe that comes to compare
	/// one makes its seed stale.
	static let crossModuleGraphsWithoutProbes: [ListedSeed] = {
		let seedsByCorpus: [(corpus: GraphFuzzerReleaseAcceptanceCorpus, seeds: [UInt64], reason: String)] = [
			(.crossModuleConnect, [838, 3_003, 3_028], requiresValueWithoutSampleReason),
			(.crossModuleManual, [376, 380, 381], requiresValueWithoutSampleReason),
			(.crossModuleLandings, [1_122, 1_125, 1_129, 1_131, 1_134], sharesNoEntryReason),
			(.crossModuleFormerTests, [7, 14], generatesNothingReason),
		]
		return seedsByCorpus.flatMap { corpus, seeds, reason in
			seeds.map { ListedSeed(corpus: corpus, seed: $0, kind: .beyondComparator, verdictClass: .valuesNotCompared, reason: reason) }
		}
	}()

	/// The open defects the cross-module matrix found against 2.4.6, by corpus, class and what each graph shows. The fix
	/// that removes one removes its seed here.
	static let crossModuleOpenDefects: [ListedSeed] = {
		let defectsByReason: [[ListedSeed]] = [
			openDefects(.crossModuleFilled, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				166, 447, 573, 614, 633, 647, 654, 687, 719, 727, 737, 749, 755, 765, 773, 784, 822, 883, 892, 896, 909,
				923, 938, 1_022, 1_034, 1_073, 1_078, 1_109, 1_134, 1_195, 1_213, 1_224, 1_235, 1_258, 1_266, 1_279,
				1_282, 1_305, 1_322, 1_364,
			]),
			openDefects(.crossModuleFilled, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				111, 128, 131, 181, 235, 236, 255, 373, 411, 430, 442, 454, 522, 825, 847, 1_009, 1_014, 1_044, 1_065,
				1_083, 1_103, 1_203, 1_208,
			]),
			openDefects(.crossModuleFilled, .currentDrawsNewGeneratedWarning, reason: generatedValueIsUnusedReason, seeds: [
				112, 153, 223, 264, 299, 302, 323, 342, 429, 440, 483, 513, 524, 631,
			]),
			openDefects(.crossModuleFilled, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				374,
			]),
			openDefects(.crossModuleFills, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				422, 425, 434, 505, 506, 549, 553, 558, 584, 600, 641, 732, 757, 776, 786, 807, 828, 917, 987, 1_277,
				1_397, 1_777, 1_804, 2_008, 2_268, 2_410,
			]),
			awaitingDecision(.crossModuleFills, .valuesDiffer, reason: laterRoundReadsFirstRoundsValueReason, seeds: [
				209,
			]),
			openDefects(.crossModuleConnect, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				1_183, 1_188, 1_189, 1_198, 1_199, 1_214, 1_220, 1_222, 1_225, 1_234, 1_235, 1_237, 1_240, 1_245, 1_246,
				1_248, 1_250, 1_252, 1_254, 1_255, 1_258, 1_261, 1_264, 1_265, 1_267, 1_270, 1_271, 1_272, 1_273, 1_408,
				1_409, 1_410, 1_411, 1_412, 1_413, 1_414, 1_415, 1_416, 1_417, 1_418, 1_419, 1_420, 1_421, 1_422, 1_423,
				1_424, 1_425, 1_426, 1_427, 1_428, 1_429, 1_430, 1_432, 1_433, 1_434, 1_435, 1_436, 1_437, 1_438, 1_439,
				1_440, 1_441, 1_442, 1_443, 1_444, 1_446, 1_447, 1_448, 1_449, 1_450, 1_451, 1_452, 1_453, 1_454, 1_455,
				1_456, 1_457, 1_458, 1_459, 1_460, 1_461, 1_462, 1_463, 1_464, 1_465, 1_466, 1_467, 1_468, 1_469, 1_470,
				1_471, 1_472, 1_833, 1_834, 1_840, 1_841, 1_842, 1_843, 1_845, 1_846, 1_847, 1_849, 1_852, 1_853, 1_858,
				1_859, 1_860, 1_862, 1_868, 1_871, 1_873, 1_878, 1_879, 1_881, 1_885, 1_888, 1_889, 1_890, 1_895, 1_897,
				1_898, 1_902, 1_903, 1_904, 1_906, 1_911, 1_915, 1_918, 1_920, 1_922, 1_927, 1_931, 1_932, 1_935, 1_938,
				1_939, 1_940, 1_946, 1_948, 1_949, 1_952, 1_954, 1_956, 1_957, 1_959, 3_052, 3_057, 3_058, 3_063, 3_071,
				3_081, 3_086, 3_088, 3_091, 3_097, 3_100, 3_102, 3_106, 3_118, 3_195, 3_203, 3_204, 3_206, 3_219, 3_223,
			]),
			openDefects(.crossModuleConnect, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				1_181, 1_186, 1_187, 1_196, 1_205, 1_208, 1_213, 1_216, 1_218, 1_224, 1_226, 1_239, 1_275, 1_382, 1_384,
				1_388, 1_390, 1_399, 1_401, 1_445, 1_631, 1_681, 1_838, 1_848, 1_851, 1_854, 1_861, 1_864, 1_867, 1_870,
				1_872, 1_874, 1_876, 1_877, 1_892, 1_896, 1_908, 1_912, 1_921, 1_923, 1_925, 1_926, 1_928, 1_929, 1_950,
				1_951, 1_958, 3_084,
			]),
			openDefects(.crossModuleConnect, .valuesDiffer, reason: ignoresSuppliedBuilderReason, seeds: [
				1_886, 1_905, 1_953,
			]),
			openDefects(.crossModuleConnect, .currentRejects, reason: rejectsReadInSendableFunctionReason, seeds: [
				3_080, 3_116,
			]),
			openDefects(.crossModuleAbove, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				571, 579, 588, 598, 603, 607, 611, 617, 620, 621, 637, 657, 667, 672, 1_323,
			]),
			openDefects(.crossModuleAbove, .currentRejects, reason: rejectsReadInSendableFunctionReason, seeds: [
				572, 619, 649, 658,
			]),
			openDefects(.crossModuleAbove, .valuesDiffer, reason: createdAtAnotherTimeReason, seeds: [
				216, 1_052, 1_057, 1_196, 1_206, 1_403, 2_429, 2_572,
			]),
			openDefects(.crossModuleAbove, .valuesDiffer, reason: onlyIfAvailableAnsweredOtherwiseReason, seeds: [
				414, 454, 482, 483, 492, 511, 533, 537,
			]),
			awaitingDecision(.crossModuleAbove, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				1_534, 1_566, 1_665, 2_462, 2_809, 2_829, 2_903, 2_907, 3_044,
			]),
			openDefects(.crossModuleAbove, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				73, 304, 397, 446, 771, 866, 918, 998, 1_070, 1_214, 1_279, 1_470, 2_491, 2_496, 2_504, 2_516, 2_579,
				2_646, 2_701, 2_759, 2_808, 2_833, 2_840,
			]),
			openDefects(.crossModuleOpenApp, .valuesDiffer, reason: onlyIfAvailableAnsweredOtherwiseReason, seeds: [
				4, 5, 23, 53, 65, 95, 119, 205, 231, 272, 278, 312, 329, 342, 346, 384, 401, 423, 487, 504, 526, 534,
				546,
			]),
			openDefects(.crossModuleOpenApp, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				107, 212, 229, 274, 281, 327, 328, 394, 431, 470, 529, 541, 552,
			]),
			openDefects(.crossModuleTypes, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				597, 782, 803, 832, 973, 1_006,
			]),
			openDefects(.crossModuleTypes, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				580, 596, 598, 618, 632, 678, 687, 706, 716, 725, 740, 741, 769, 787, 798, 799, 840, 844, 849, 859, 865,
				909, 961, 962, 964, 965, 991, 1_000,
			]),
			openDefects(.crossModuleTypes, .valuesDiffer, reason: createdAtAnotherTimeReason, seeds: [
				243, 248, 249, 1_054, 1_056, 1_059, 1_060, 1_062, 1_064, 1_066, 1_068, 1_131, 1_133, 1_136, 1_137,
				1_139, 1_141, 1_143, 1_145, 2_024, 2_040, 2_055, 2_058,
			]),
			openDefects(.crossModuleTypes, .valuesDiffer, reason: onlyIfAvailableAnsweredOtherwiseReason, seeds: [
				233, 234, 236, 244, 245, 246, 1_058, 1_135, 2_009, 2_012, 2_015, 2_018, 2_021, 2_043, 2_046, 2_049,
			]),
			openDefects(.crossModuleTypes, .valuesDiffer, reason: readsAnotherDeclarationReason, seeds: [
				115,
			]),
			openDefects(.crossModuleTypes, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				474, 640, 949,
			]),
			openDefects(.crossModuleManual, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				791,
			]),
			openDefects(.crossModuleManual, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				483, 504, 512, 524, 562, 585, 588, 645,
			]),
			openDefects(.crossModuleManual, .valuesDiffer, reason: createdAtAnotherTimeReason, seeds: [
				322,
			]),
			openDefects(.crossModuleManual, .valuesDiffer, reason: ignoresSuppliedBuilderReason, seeds: [
				634,
			]),
			openDefects(.crossModuleManual, .valuesDiffer, reason: onlyIfAvailableAnsweredOtherwiseReason, seeds: [
				488,
			]),
			awaitingDecision(.crossModuleManual, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				126, 181, 224,
			]),
			awaitingDecision(.crossModuleManual, .valuesDiffer, reason: usesSuppliedBuilderTheLastReleaseIgnoresReason, seeds: [
				133, 637,
			]),
			openDefects(.crossModuleManual, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				109, 179, 202, 662, 793,
			]),
			openDefects(.crossModuleClosures, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				0, 2, 7, 16, 19, 21, 34, 36, 53, 59, 89,
			]),
			openDefects(.crossModuleReentry, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				228, 472, 664,
			]),
			openDefects(.crossModuleReentry, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				115, 118, 121, 122, 128, 129, 137, 138, 143, 144, 151, 152, 162, 163, 171, 172, 177, 182, 191, 195, 202,
				203, 207, 211, 219, 220, 223, 226, 227, 232, 233, 239, 240, 247, 248, 255, 256, 264, 265, 273, 280, 301,
				302, 304, 375, 385, 392, 395, 455, 463, 474, 497, 523, 529, 536, 545, 561, 582, 604, 615, 632, 633, 649,
			]),
			openDefects(.crossModuleReentry, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				17, 35, 45, 62, 71, 108, 112, 167, 215, 284, 293, 319, 327, 346, 366, 376, 449, 469, 487, 494, 530, 531,
				540, 546, 558, 571, 579, 588, 634, 662, 668, 669,
			]),
			awaitingDecision(.crossModuleReentry, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 19, 21, 22, 23, 24, 25, 26, 27, 28, 29,
				30, 31, 32, 33, 34, 36, 37, 39, 40, 41, 42, 43, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59,
				60, 61, 63, 64, 65, 66, 67, 68, 69, 70, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87,
				88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 109, 110, 111,
				113, 114, 133, 158, 245, 260, 270, 271, 272, 274, 275, 278, 281, 283, 285, 286, 288, 289, 290, 291, 294,
				295, 296, 297, 299, 300, 303, 305, 306, 307, 308, 309, 310, 311, 312, 314, 318, 320, 321, 322, 323, 324,
				328, 329, 330, 331, 332, 333, 335, 336, 337, 339, 341, 342, 350, 351, 354, 355, 356, 357, 358, 359, 360,
				362, 365, 368, 370, 371, 373, 374, 378, 380, 382, 383, 384, 387, 388, 389, 390, 393, 394, 396, 398, 401,
				402, 403, 404, 405, 407, 408, 409, 410, 413, 415, 416, 417, 418, 419, 423, 424, 426, 427, 428, 433, 435,
				436, 437, 438, 442, 443, 444, 446, 447, 448, 452, 453, 454, 457, 460, 461, 467, 468, 470, 471, 475, 476,
				478, 479, 480, 481, 482, 483, 484, 485, 488, 492, 493, 495, 499, 501, 503, 504, 505, 507, 508, 509, 512,
				513, 514, 515, 516, 517, 521, 522, 526, 528, 532, 533, 534, 535, 537, 539, 541, 542, 543, 544, 548, 549,
				550, 551, 552, 553, 554, 555, 556, 557, 559, 560, 562, 564, 565, 566, 568, 569, 570, 572, 574, 575, 576,
				577, 578, 580, 583, 593, 595, 596, 597, 598, 599, 602, 603, 606, 607, 609, 610, 611, 612, 613, 614, 617,
				618, 619, 620, 621, 623, 624, 625, 626, 627, 628, 630, 631, 636, 637, 638, 640, 642, 644, 646, 647, 650,
				651, 652, 653, 654, 656, 657, 658, 659, 660, 661, 666, 667, 673, 674,
			]),
			openDefects(.crossModuleReceived, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				585,
			]),
			openDefects(.crossModuleReceived, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				281, 283, 312, 319, 340, 341, 376, 378, 379, 392, 412, 414, 416, 422, 423, 428, 429, 433, 440, 446, 464,
				466, 470, 474, 485, 486, 493, 504, 505, 512, 517, 519, 522, 564, 566, 572, 573, 592, 604, 605, 610, 625,
				628, 640, 641, 644, 645, 650, 656, 661, 670, 676, 698, 715, 716, 718, 723, 724, 729, 730, 731, 736, 738,
				744, 789, 810, 819, 867, 886, 895, 901, 904, 908, 909, 910, 917, 922, 927, 937, 959, 968, 971, 1_000,
				1_016, 1_039, 1_040, 1_042, 1_069, 1_105, 1_109, 1_128, 1_133, 1_144, 1_148, 1_151, 1_161, 1_162, 1_184,
				1_187, 1_192, 1_203, 1_227, 1_232, 1_236, 1_243, 1_267, 1_278, 1_281, 1_284, 1_285, 1_303, 1_323, 1_340,
				1_341, 1_342, 1_356, 1_358, 1_362, 1_388, 1_406, 1_407, 1_410, 1_413, 1_418, 1_420, 1_429, 1_431, 1_442,
				1_443, 1_447, 1_450, 1_462, 1_467, 1_469, 1_474, 1_481, 1_491,
			]),
			openDefects(.crossModuleLandings, .currentDoesNotCompile, reason: generatedCodeDoesNotCompileReason, seeds: [
				914, 946,
			]),
			openDefects(.crossModuleLandings, .currentRejects, reason: cannotGenerateYetReason, seeds: [
				885, 892, 936,
			]),
			openDefects(.crossModuleLandings, .valuesDiffer, reason: createdAtAnotherTimeReason, seeds: [
				280, 404,
			]),
			openDefects(.crossModuleLandings, .valuesDiffer, reason: suppliedBuilderOfAnotherPlaceReason, seeds: [
				108, 175, 180, 195, 696, 709, 854, 856, 908, 924, 929, 950,
			]),
			exemptions(.crossModuleLandings, .valuesDiffer, reason: lastReleaseBuildsATestFakeReason, seeds: [
				213, 214, 215, 216, 219, 220, 951, 952, 953, 954, 955, 956, 957, 958, 961, 962, 963, 964, 965, 966, 969,
				970, 972, 973, 974, 975, 976, 977, 978, 979, 980, 981, 982, 983, 984, 985, 988, 989, 990, 991, 992, 993,
				994, 998, 999, 1_001, 1_002, 1_003, 1_004, 1_005, 1_006, 1_007, 1_008, 1_009, 1_011, 1_012, 1_013,
				1_014, 1_015, 1_016, 1_017, 1_018, 1_019, 1_020, 1_021, 1_022, 1_025, 1_026, 1_027, 1_031, 1_032, 1_033,
				1_037, 1_038, 1_041, 1_042, 1_043, 1_044, 1_045, 1_046, 1_047, 1_049, 1_052, 1_053, 1_056, 1_057, 1_058,
				1_059, 1_061, 1_062, 1_063, 1_064, 1_065, 1_066, 1_067, 1_068, 1_069, 1_070, 1_071, 1_072, 1_073, 1_074,
				1_075, 1_076, 1_077, 1_078, 1_079, 1_080, 1_082, 1_083, 1_084, 1_085, 1_087, 1_088, 1_089, 1_090, 1_095,
				1_096, 1_099, 1_100, 1_101, 1_103, 1_104, 1_105, 1_106, 1_107, 1_108, 1_109, 1_112, 1_113, 1_114, 1_115,
				1_116, 1_117, 1_118, 1_119, 1_120, 1_121,
			]),
			awaitingDecision(.crossModuleLandings, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				24, 30, 45, 47, 50, 51, 52, 95, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 109, 110, 111, 112,
				113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 178, 179, 181, 182, 183, 184, 186, 187, 188, 189,
				190, 191, 192, 193, 194, 197, 199, 200, 202, 203, 204, 206, 207, 209, 210, 211, 927,
			]),
			awaitingDecision(.crossModuleFills, .valuesDiffer, reason: onlyIfAvailableGetsValueWhereLastReleasePassesNilReason, seeds: [
				225,
			]),
			awaitingDecision(.crossModuleOpenApp, .valuesDiffer, reason: onlyIfAvailableGetsValueWhereLastReleasePassesNilReason, seeds: [
				114,
			]),
			awaitingDecision(.loopMatrix, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				17, 70, 620, 630, 632, 633, 639, 648, 658, 660, 664, 667,
			]),
			awaitingDecision(.crossModuleTypes, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				67, 155, 414, 425, 450, 477, 506, 559, 2_053, 2_054,
			]),
			awaitingDecision(.crossModuleAbove, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				0, 3, 49, 54, 57, 61, 63, 76, 84, 85, 86, 90, 125, 130, 133, 146, 149, 154, 155, 160, 170, 172, 179,
				191, 193, 208, 214, 218, 242, 251, 253, 255, 266, 268, 285, 295, 321, 322, 327, 333, 334, 341, 348, 350,
				357, 362, 365, 395, 399, 404, 409, 413, 431, 432, 433, 441, 444, 447, 450, 456, 461, 462, 463, 464, 465,
				473, 474, 475, 477, 479, 480, 481, 487, 493, 503, 504, 507, 508, 516, 517, 523, 524, 527, 528, 531, 534,
				535, 540, 542, 543, 544, 545, 551, 552, 555, 557, 559, 560, 561, 566, 568, 687, 700, 702, 704, 706, 708,
				711, 715, 717, 736, 739, 742, 759, 763, 767, 775, 783, 802, 813, 829, 875, 877, 881, 883, 886, 892, 904,
				909, 910, 927, 938, 951, 956, 959, 960, 994, 997, 1_019, 1_020, 1_072, 1_076, 1_080, 1_086, 1_087,
				1_088, 1_092, 1_104, 1_123, 1_126, 1_127, 1_129, 1_137, 1_152, 1_155, 1_159, 1_161, 1_175, 1_191, 1_207,
				1_224, 1_227, 1_228, 1_229, 1_232, 1_236, 1_250, 1_262, 1_264, 1_268, 1_276, 1_278, 1_296, 1_304, 1_315,
				1_322, 1_334, 1_337, 1_346, 1_359, 1_369, 1_386, 1_389, 1_399, 1_407, 1_414, 1_420, 1_431, 1_441, 1_451,
				1_453, 1_459, 1_492, 1_512, 1_545, 1_576, 1_594, 1_601, 1_621, 1_625, 1_626, 1_631, 1_637, 1_646, 1_650,
				1_651, 1_668, 1_669, 1_675, 2_035, 2_076, 2_083, 2_096, 2_110, 2_129, 2_181, 2_216, 2_218, 2_227, 2_231,
				2_255, 2_371, 2_376, 2_377, 2_378, 2_381, 2_388, 2_391, 2_392, 2_395, 2_406, 2_415, 2_418, 2_420, 2_421,
				2_431, 2_434, 2_441, 2_442, 2_449, 2_464, 2_466, 2_467, 2_472, 2_474, 2_475, 2_476, 2_485, 2_486, 2_490,
				2_493, 2_500, 2_502, 2_509, 2_519, 2_521, 2_526, 2_537, 2_538, 2_540, 2_557, 2_559, 2_565, 2_567, 2_568,
				2_574, 2_580, 2_582, 2_588, 2_591, 2_594, 2_603, 2_604, 2_613, 2_617, 2_619, 2_627, 2_643, 2_650, 2_671,
				2_678, 2_686, 2_687, 2_692, 2_694, 2_698, 2_754, 2_757, 2_785, 2_792, 2_794, 2_799, 2_800, 2_801, 2_802,
				2_810, 2_812, 2_813, 2_815, 2_825, 2_827, 2_830, 2_831, 2_832, 2_842, 2_852, 2_857, 2_860, 2_863, 2_864,
				2_867, 2_868, 2_870, 2_876, 2_881, 2_887, 2_889, 2_891, 2_893, 2_894, 2_897, 2_901, 2_908, 2_910, 2_912,
				2_916, 2_920, 2_921, 2_926, 2_927, 2_934, 2_935, 2_941, 2_947, 2_956, 2_962, 2_963, 2_965, 2_966, 2_973,
				2_974, 2_989, 2_992, 2_994, 3_004, 3_007, 3_016, 3_018, 3_021, 3_022, 3_024, 3_026, 3_031, 3_036, 3_038,
				3_042, 3_045, 3_051, 3_053, 3_055, 3_057, 3_061, 3_065,
			]),
			awaitingDecision(.crossModuleOpenApp, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				8, 12, 26, 27, 29, 31, 41, 49, 51, 54, 57, 58, 61, 62, 64, 67, 72, 74, 75, 77, 78, 80, 81, 88, 89, 92,
				94, 97, 106, 108, 109, 110, 112, 122, 128, 129, 131, 133, 138, 142, 147, 150, 153, 157, 158, 163, 164,
				165, 166, 168, 171, 174, 180, 194, 196, 204, 211, 216, 223, 227, 230, 232, 235, 236, 237, 239, 241, 245,
				250, 251, 254, 261, 262, 267, 269, 273, 279, 287, 289, 295, 303, 305, 307, 309, 313, 315, 318, 321, 324,
				326, 331, 334, 336, 337, 339, 340, 341, 347, 348, 350, 351, 354, 356, 357, 359, 364, 365, 366, 373, 380,
				383, 392, 393, 396, 397, 398, 408, 411, 413, 414, 415, 418, 420, 424, 429, 434, 435, 436, 439, 440, 451,
				452, 456, 458, 462, 464, 473, 474, 475, 476, 477, 479, 482, 485, 490, 492, 509, 512, 518, 519, 520, 521,
				523, 525, 537, 544, 548, 549, 553, 554, 561, 562, 563, 564,
			]),
			awaitingDecision(.crossModuleManual, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				76, 89, 92, 93, 101, 103, 108, 111, 175, 383, 437, 450, 464, 471, 473,
			]),
			awaitingDecision(.crossModuleFilled, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				22, 25, 26, 89,
			]),
			exemptions(.loopMatrix, .valuesDiffer, reason: lazyValueCreatedLaterReason, seeds: [
				15, 16, 109,
			]),
			exemptions(.crossModuleTypes, .valuesDiffer, reason: lazyValueCreatedLaterReason, seeds: [
				247, 2_052,
			]),
			exemptions(.crossModuleAbove, .valuesDiffer, reason: lazyValueCreatedLaterReason, seeds: [
				60, 196, 198, 200, 203, 204, 207, 221, 224, 225, 226, 227, 230, 232, 236, 237, 695, 727, 747, 824, 878,
				897, 907, 914, 944, 976, 983, 1_073, 1_120, 1_132, 1_235, 1_260, 1_273, 1_283, 1_319, 1_332,
				1_355, 1_404, 1_475, 1_547, 1_575, 1_630, 2_384, 2_389, 2_400, 2_402, 2_407, 2_409, 2_414, 2_416, 2_422,
				2_426, 2_437, 2_444, 2_446, 2_453, 2_456, 2_458, 2_463, 2_722, 2_804, 2_858,
			]),
			awaitingDecision(.crossModuleAbove, .valuesDiffer, reason: plainBuilderOutsideSendableCodeReason, seeds: [
				89, 282, 299, 368, 412, 933, 984, 1_144, 1_595, 2_399, 2_578, 2_664, 2_859, 2_937,
			]),
			awaitingDecision(.crossModuleOpenApp, .valuesDiffer, reason: plainBuilderOutsideSendableCodeReason, seeds: [
				24, 86, 507,
			]),
			awaitingDecision(.crossModuleAbove, .valuesDiffer, reason: placeIsHandedOtherValuesReason, seeds: [
				74, 257, 302, 303, 369, 781, 1_003, 1_204, 2_593, 2_928, 3_052,
			]),
			awaitingDecision(.crossModuleManual, .valuesDiffer, reason: placeIsHandedOtherValuesReason, seeds: [
				88, 128,
			]),
			// The comparison of either graph doesn't end within its limit.
			openDefects(.crossModuleAbove, .valuesNotCompared, reason: beyondComparatorReason, seeds: [
				123, 2_922,
			]),
			awaitingDecision(.crossModuleAbove, .valuesDiffer, reason: oneOrderWhereLastReleaseHasTwoReason, seeds: [
				915, 1_479, 2_561,
			]),
			awaitingDecision(.crossModuleAbove, .valuesDiffer, reason: lastReleaseHandsFartherValueReason, seeds: [
				180, 495, 539, 1_134, 1_499, 1_619, 2_294, 2_305, 2_348, 2_844,
			]),
			awaitingDecision(.crossModuleOpenApp, .valuesDiffer, reason: lastReleaseHandsFartherValueReason, seeds: [
				3, 214, 406, 471,
			]),
			exemptions(.crossModuleFormerTests, .valuesDiffer, reason: usesSuppliedBuilderTheLastReleaseIgnoresReason, seeds: [
				3, 116,
			]),
			exemptions(.crossModuleFormerTests, .valuesDiffer, reason: opensLoopLevelsInEachRoundReason, seeds: [
				25, 26, 144, 176, 177, 512, 514, 535,
			]),
			exemptions(.crossModuleFormerTests, .valuesDiffer, reason: opensLoopLevelsGivenNothingInEachRoundReason, seeds: [
				499,
			]),
			exemptions(.crossModuleFormerTests, .valuesDiffer, reason: onlyIfAvailableGetsNearestValueReason, seeds: [
				553, 570, 572, 575, 581, 583, 584, 586, 587, 588, 590, 591,
			]),
			exemptions(.crossModuleFormerTests, .valuesDiffer, reason: buildsPropertiesWithoutAPlaceFirstReason, seeds: [
				682,
			]),
			awaitingDecision(.crossModuleClosures, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				1, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13, 14, 15, 17, 18, 20, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33,
				35, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 55, 56, 57, 58, 60, 62, 63, 64, 65,
				66, 67, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 80, 81, 82, 83, 84, 85, 86, 88, 90, 91, 92, 93, 94, 95,
				96,
			]),
			awaitingDecision(.crossModuleConnect, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				32, 37, 40, 42, 44, 46, 52, 55, 56, 57, 58, 60, 61, 63, 65, 100, 902,
			]),
			awaitingDecision(.crossModuleFilled, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				49, 66,
			]),
			awaitingDecision(.crossModuleTypes, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				70, 72, 88, 93, 94, 127, 129, 130, 133, 141, 147, 149, 154, 156, 169, 175, 177, 187, 188, 189, 213,
			]),
			awaitingDecision(.loopMatrix, .valuesDiffer, reason: suppliedBuilderOfItsOwnPlaceReason, seeds: [
				21, 22, 45, 48, 52, 56, 58, 59, 60, 63, 69, 85, 94, 105, 108, 138, 155, 162, 168, 194, 237, 271, 289,
				300, 473, 525, 541, 571, 614, 615, 618, 621, 666, 668, 669, 676,
			]),
			awaitingDecision(.crossModuleLandings, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				53,
			]),
			awaitingDecision(.crossModuleReentry, .valuesDiffer, reason: placeIsReachedAnotherWayReason, seeds: [
				20, 38,
			]),
			awaitingDecision(.crossModuleManual, .valuesDiffer, reason: plainBuilderOutsideSendableCodeReason, seeds: [
				122,
			]),
			awaitingDecision(.crossModuleTypes, .valuesDiffer, reason: plainBuilderOutsideSendableCodeReason, seeds: [
				35,
			]),
			awaitingDecision(.base, .valuesDiffer, reason: valueIsMadeAnewInEachRoundReason, seeds: [
				786, 4_156, 4_215,
			]),
			awaitingDecision(.baseLarge, .valuesDiffer, reason: valueIsMadeAnewInEachRoundReason, seeds: [
				87,
			]),
			awaitingDecision(.seam, .valuesDiffer, reason: valueIsMadeAnewInEachRoundReason, seeds: [
				836,
			]),
			awaitingDecision(.crossModuleConnect, .valuesDiffer, reason: usesSuppliedBuilderTheLastReleaseIgnoresReason, seeds: [
				38, 59, 526, 527, 529,
			]),
			awaitingDecision(.crossModuleFills, .currentRejects, reason: refusesFillThatReadsEarlierRoundReason, seeds: [
				52,
			]),
		]
		return defectsByReason.flatMap(\.self).sorted { ($0.corpus.rawValue, $0.seed) < ($1.corpus.rawValue, $1.seed) }
	}()

	/// The seeds whose mocks or generated initializers don't take every parameter each older release's took, by the
	/// release's name, each with why. A lost parameter is a break beside the seed's class, which this list doesn't alter: a
	/// seed's values may agree. A listed seed that loses none fails the run as stale.
	static let seedsThatLoseParametersByRelease: [String: [GraphFuzzerReleaseAcceptanceCorpus: [UInt64: String]]] = [
		"2.4.6": [
			.crossModuleConnect: seeds([1_431, 1_445, 1_864, 1_874, 1_884, 1_894], losingFor: overrideIsGoneReason),
			.crossModuleLandings: seeds([224, 225] + Array(1_122...1_134), losingFor: openPlaceIsFilledReason)
				.merging([893: overrideIsGoneReason]) { _, reason in reason },
		],
	]

	private static func seeds(_ seeds: [UInt64], losingFor reason: String) -> [UInt64: String] {
		Dictionary(uniqueKeysWithValues: seeds.map { ($0, reason) })
	}

	private static func openDefects(_ corpus: GraphFuzzerReleaseAcceptanceCorpus, _ verdictClass: GraphFuzzerReleaseAcceptanceClass, reason: String, seeds: [UInt64]) -> [ListedSeed] {
		seeds.map { ListedSeed(corpus: corpus, seed: $0, kind: .openDefect, verdictClass: verdictClass, reason: reason) }
	}

	private static func exemptions(_ corpus: GraphFuzzerReleaseAcceptanceCorpus, _ verdictClass: GraphFuzzerReleaseAcceptanceClass, reason: String, seeds: [UInt64]) -> [ListedSeed] {
		listedSeeds(corpus, verdictClass, kind: .exemption, reason: reason, seeds: seeds)
	}

	private static func awaitingDecision(_ corpus: GraphFuzzerReleaseAcceptanceCorpus, _ verdictClass: GraphFuzzerReleaseAcceptanceClass, reason: String, seeds: [UInt64]) -> [ListedSeed] {
		listedSeeds(corpus, verdictClass, kind: .awaitingDecision, reason: reason, seeds: seeds)
	}

	/// How many of `listedSeeds` await a decision, a report line for each reason. A run judges a part of a corpus, so its
	/// report counts the whole list, and how many of the list accept any difference of their class, since no digest ties
	/// them to one.
	private static func awaitingDecisionLines(of listedSeeds: [ListedSeed]) -> [String] {
		let awaitingSeeds = listedSeeds.filter { $0.kind == .awaitingDecision }
		return Dictionary(grouping: awaitingSeeds, by: \.reason)
			.sorted { $0.key < $1.key }
			.map { reason, seeds in "awaiting-decision-count \(seeds.count) \(reason)" }
			+ ["awaiting-decision-without-digest \(awaitingSeeds.count { $0.expectedDetails == nil && $0.expectedDetailsDigest == nil })"]
	}

	private static func listedSeeds(_ corpus: GraphFuzzerReleaseAcceptanceCorpus, _ verdictClass: GraphFuzzerReleaseAcceptanceClass, kind: ListedSeed.Kind, reason: String, seeds: [UInt64]) -> [ListedSeed] {
		seeds.map { seed in
			ListedSeed(
				corpus: corpus,
				seed: seed,
				kind: kind,
				verdictClass: verdictClass,
				reason: reason,
				expectedDetailsDigest: GraphFuzzerAcceptedDifferences.detailsDigestsByCorpus[corpus]?[seed],
			)
		}
	}

	private static func openDefects(_ verdictClass: GraphFuzzerReleaseAcceptanceClass, reason: String, seeds: [UInt64]) -> [ListedSeed] {
		seeds.map { ListedSeed(corpus: .loopMatrix, seed: $0, kind: .openDefect, verdictClass: verdictClass, reason: reason) }
	}

	/// The tool reports “SafeDI cannot yet generate code for” a root, seam or mock of the graph.
	static let cannotGenerateYetReason = "this tree can’t generate the graph yet"
	/// The tool reports a read inside a `@Sendable` function that 2.4.6 generated code for.
	static let rejectsReadInSendableFunctionReason = "this tree rejects a read of a value that isn’t `Sendable` inside a `@Sendable` function, which 2.4.6 generated"
	/// The compiler reports an error in the generated code, or stops without one.
	static let lazyValueStaysLazyBeneathSendableBuilderReason = "release-noted: a plain lazy value a `Sendable` builder in a loop captures stays lazy, and the compiler refuses the capture, where 2.4.6 created the value early"
	static let generatedCodeDoesNotCompileReason = "the generated code does not compile"
	static let overrideIsGoneReason = "a mock’s `SafeDIOverrides` no longer takes a builder that 2.4.6’s takes"
	static let openPlaceIsFilledReason = "2.4.6’s plain initializer requires a builder of a type its own module builds, which this tree fills"
	static let generatedValueIsUnusedReason = "the generated code binds a value it never uses"
	/// A mock builds the value a builder it is handed builds, as the manual promises, where 2.4.6 ignores the builder deeper in
	/// a loop and builds its own: 2.4.6’s defect, which this tree fixed.
	/// The connect graphs 38, 59, 526, 527 and 529 written as one module call the builder at the same places as this tree, in
	/// both property orders.
	static let usesSuppliedBuilderTheLastReleaseIgnoresReason = "a mock uses a builder it is handed, as the manual promises, where 2.4.6 ignores it"
	/// A loop of a library type or of a public mock opens the builder levels that generated code hands on in each of its
	/// rounds, since a level may be handed a value that changes with the round, where 2.4.6 hands the first round's levels
	/// on. The probe's builder tells the levels it was reached through, so only that text differs: every instance and every
	/// other value is equal, and the closure that builds the value runs as often as with 2.4.6.
	///
	/// In 177, ten types around a hub, the levels of `hub` and `t0` take nothing of the round. With 3, 5 and 10 types a round
	/// opens at most two levels more than on 2.4.6, and no closure a test writes is called more often. Not counted: rounds that
	/// go by another type each time, and one builder called twice in a round.
	static let opensLoopLevelsInEachRoundReason = "a loop opens its builder levels anew in each round, for values that change with the round, where 2.4.6 reuses the first round’s"
	/// Every value and object is equal, and no closure a test writes is called more often. The levels of the loop take
	/// nothing of the round, and still each round opens the first of them anew where 2.4.6 hands the first round's on.
	static let opensLoopLevelsGivenNothingInEachRoundReason = "a loop opens its first builder level once a round, though it takes nothing of the round, where 2.4.6 reuses the first round’s"
	/// A type a mock builds deep in a loop through another module's public mock receives a label only if available. 2.4.6 hands
	/// it a farther declaration's value or `nil`, by the order of the properties, where the nearest declaration's is
	/// available: 2.4.6’s defect, which this tree fixed. As one module's production tree 2.4.6 hands on the nearest too.
	static let onlyIfAvailableGetsNearestValueReason = "a receive only if available gets the nearest declaration’s value, where 2.4.6 passes a farther one’s or nil"
	/// Every value is equal. A type that fills a library's place declares a property whose tree holds an open place before one
	/// whose tree holds none, and neither receives the other. This tree builds the one without a place first, as the manual
	/// says (“Trees a seam builds differently”), and 2.4.6 builds them as declared.
	static let buildsPropertiesWithoutAPlaceFirstReason = "a fill’s property without an open place is built before one that holds a place, as the manual says, where 2.4.6 builds them as declared"
	/// A mock ignores a builder it is handed and builds its own value, where 2.4.6 calls the builder.
	static let ignoresSuppliedBuilderReason = "a mock ignores a builder it is handed, which 2.4.6 calls"
	/// Each seed's values are equal, but some are created earlier or later than 2.4.6 creates them, lazy values above all.
	static let createdAtAnotherTimeReason = "values equal, but created in another order than by 2.4.6"
	/// A library enters a loop at the type that holds an open place and at another type of the loop. 2.4.6 builds the place’s
	/// value before or after the property that leads back into the loop, whichever entry stands first in the library. This tree
	/// builds what leads back first in both property orders. The objects and their values are the same.
	static let oneOrderWhereLastReleaseHasTwoReason = "the same objects and values, created in one order where 2.4.6’s order depends on which entry of a loop a library declares first"
	/// The error names the cure. 2.4.6 builds the app and hands the fill an earlier round’s value from the second round on.
	static let refusesFillThatReadsEarlierRoundReason = "refuses a fill whose value the library makes after it, where 2.4.6 silently hands it an earlier round’s"
	static let onlyIfAvailableAnsweredOtherwiseReason = "a receive only if available gets nil where 2.4.6 passes a value"
	static let onlyIfAvailableGetsValueWhereLastReleasePassesNilReason = "a receive only if available gets a value where 2.4.6 passes nil"
	/// A type an app fills a library's place with reads, under another name, the value a loop forwards through the library.
	/// In a later round 2.4.6 hands it the first round’s value, and this tree the current round’s, as the manual says and as
	/// both do where one module holds all the types: 2.4.6’s defect, which this tree fixed.
	static let laterRoundReadsFirstRoundsValueReason = "a fill reads the current round’s forwarded value under another name, where 2.4.6 hands it the first round’s"
	/// `__safeDI_mock` and a library’s initializer for generated code take a builder for each place, and a probe’s builders
	/// write into the value they build the levels they were opened through. This tree opens other levels on the way than
	/// 2.4.6, so that text differs; compared object by object, with what each builder is handed, the values are equal.
	/// No app can build the root of `above` seed 2934, where a type receives a label nothing provides, so there the objects
	/// are equal in everything an app can build.
	/// Loop-matrix 17, 664 and 667 also call the nearest place’s builder in some rounds, where 2.4.6 leaves out more rounds.
	static let placeIsReachedAnotherWayReason = "generated code reaches a place’s builder through other levels than in 2.4.6; the objects are equal"
	/// A loop makes the value itself, so each round’s types get their own round’s, as both releases hand them when the rounds
	/// are written as types of their own.
	static let valueIsMadeAnewInEachRoundReason = "a value that a loop makes is made anew in each round, where 2.4.6 hands on another round’s"
	/// Every object is the same, and only a lazily instantiated one, or one an initializer for generated code takes as a
	/// closure, is created later than by 2.4.6, at its first read. More lazy is what the wrapper promises.
	/// A graph that differs in nothing but such lazy instances needs no entry (`differsOnlyInLaterLazyInstances`). In these
	/// 2.4.6 also builds objects that nothing ever holds, or a lazy value’s own objects or a closure’s come later with it.
	static let lazyValueCreatedLaterReason = "values equal, and only a lazy value is created later than by 2.4.6"
	/// Where a caller passes both builders of a place, code that is itself `Sendable` calls the `Sendable` one and all other
	/// code the plain one, where 2.4.6 calls the `Sendable` one from both.
	static let plainBuilderOutsideSendableCodeReason = "code that isn’t `Sendable` calls the plain builder of a place, where 2.4.6 calls the `Sendable` one"
	/// A builder that only generated code passes is handed other values of the levels above its place than by 2.4.6. A
	/// finished app, whose fills read every label the libraries declare, holds the same objects on both in both property
	/// orders.
	static let placeIsHandedOtherValuesReason = "a place’s builder is handed other values than by 2.4.6, which no app can read"
	/// In a later round of a loop, or beneath a type that builds the value again, 2.4.6 hands what an app fills a library’s
	/// place with the app’s value of a label or an earlier round’s. This tree hands it the nearest one, as both do where one
	/// module holds all the types: 2.4.6’s defect, which this tree fixed.
	static let lastReleaseHandsFartherValueReason = "a fill reads the nearest declaration of a label, where 2.4.6 hands it one farther out"
	static let readsAnotherDeclarationReason = "a type built in a loop is handed another declaration of the label than by 2.4.6"
	static let suppliedBuilderOfAnotherPlaceReason = "generated code calls the builder supplied for another place than 2.4.6 calls"
	/// `__safeDI_mock` takes one builder for each place, and only code SafeDI generates calls it. In a loop that comes round
	/// again, this tree calls the builder of the nearest place, as both releases do when each round’s types are declared
	/// apart, where 2.4.6 calls another round’s: 2.4.6’s defect, which this tree fixed.
	/// The lead accepted CI’s mocks of this kind on 2026-12-27, after a script had shown for each that the way of the builder
	/// it calls is the way to the place it is in.
	static let suppliedBuilderOfItsOwnPlaceReason = "generated code in a loop calls the builder supplied for the place it is in, where 2.4.6 calls another round’s"

	/// 2.4.6 builds a class only mocks may use, `mockOnly: true`, in a production root whose dependency it fulfills beside the
	/// production class, whichever comes first by name; this tree builds the production class.
	static let lastReleaseBuildsATestFakeReason = "a production root builds the production class, where 2.4.6 builds the test fake that fulfills the same type"

	/// #892: a mock passes `nil`, as production does, to a receive only if available of the other `LazilyInstantiated`
	/// kind beside a required wrapper of the same instance, where 2.3.0's mock handed it a wrapper it made.
	/// Seam seeds 391 and 1311, whose `Root0()` spends even a graph's own traversals through chains of hole draws that
	/// re-enter `HoleSeam` (`HoleLoop`, `HoleDeep`, and `HoleInner2` or `HoleRelay` and `HolePing`) on both releases, as the
	/// seam corpus's known issue of them says. Listed against 2.4.6 only once the value harness kit, whose probes walk
	/// each value a bounded number of times, found both graphs' values and creation order equal to 2.4.5's in both of its
	/// modes, 63 to 70 probes each.
	static let requiresValueWithoutSampleReason = "the graph’s only root or mock requires a value no sample stands for"
	static let sharesNoEntryReason = "the graph’s only initializer takes another parameter with each release, so no call compiles on both"
	static let generatesNothingReason = "neither release generates a root or a mock for the graph"
	static let beyondComparatorReason = "the comparator cannot describe the graph's values within its isolated traversal budget"

	static let mockPassesNilAsProductionDoesReason = "#892, a 2.3.0 mock defect fixed and release-noted"

	/// A type built again through a second lazy cycle received the outer declaration of a label where the nearest one is in scope. Each seed draws that shape (`S<seed>_NestRoot`), and its only difference is that label’s value.
	static let nearestDeclarationInNestedCycleReason = "#1065, a 2.3.0 defect fixed: a type a second lazy cycle builds again received the outer declaration of a label"

	/// 2.3.0 accepted the graph and handed the fill the same values at every level of the nested cycle, so the type the
	/// cycle builds again was built with the outer declaration of the label; this tree reports the read instead.
	static let fillReadsLabelNestedCyclesDeclareAgainReason = "#1115, release-noted under Fixes: a seam fill’s read of a label that nested lazy cycles declare again, which 2.3.0 built with the outer declaration, is now an error"

	/// 2.4.1 declared a seam call's root dispatcher, which hands a fill the caller's value, once at the root's top, so a
	/// fill beneath a type that declares the value again read the root's declaration; this tree reads the nearest, as the
	/// inline build and 2.3.0 do (`HolePaneScreenA` and `HolePaneScreenB`).
	/// Since #945 (2.3.4) a builder function that several places share is handed a `LazilyInstantiated` value and reads its
	/// instance inside, so the value is created at its first read there, where 2.3.0 read the instance at each call and
	/// created it before the call. Each seed's values are equal and only their creation order differs; the generated code of
	/// 2.3.4 through 2.4.5 and this tree is the same. Whether the call or the first read is the contract is not decided yet.
	static let lazyValueCreatedAtFirstReadInSharedBuilderReason = "#945 (2.3.4), not release-noted: a lazy value a shared builder function reads is created at its first read there, where 2.3.0 created it at the call; values equal, creation order only"

	/// Base seeds 2675 and 4738 build an `Instantiator` of one type under a label and its alias. This tree makes a new
	/// `Instantiator` where 2.3.0 and 2.4.6 hand on the root's (2675, `t1BuilderAlias`), or hands on one where they make
	/// another (4738, `t5BuilderAlias`). Both wrap the same function over the same captures, so every value they build is
	/// equal; each seed's only difference is that builder's identity.
	/// Against 2.4.6 neither is listed: which builder object a type holds is no longer compared.
	static let freshOrSharedInstantiatorOfOneFunctionReason = "a new or a shared Instantiator over the same function and captures, where 2.3.0 and 2.4.6 share or make another; values equal, builder identity only"

	static let callersNearestDeclarationReason = "a 2.4.1 defect fixed: a seam call’s fill read the root’s declaration of a value the caller declares again"

	@Test(arguments: GraphFuzzerReleaseAcceptanceCorpus.drawnCorpora)
	func releaseAcceptanceFixture_drawsTheCorpusGraphWithoutShapesLastReleaseRejects_whenDrawnForComparison(corpus: GraphFuzzerReleaseAcceptanceCorpus) {
		// Every release rejects the shapes `addingPlaceStoodForShapes` draws, and every release before the fix, 2.4.6 among
		// them, rejects the ring `addingSeamRingShapes` draws, so a graph drawing either would be class A, compared by
		// nothing. `@Instantiated(onlyIfAvailable: true)` and `@Instantiable` actors, which the last release accepts, are drawn.
		func drawsShapeLastReleaseRejects(_ fixture: GraphFuzzerFixture) -> Bool {
			let text = fixture.swiftFileContent.joined(separator: "\n")
			return text.contains("_StoodForHome: Instantiable") || text.contains("_RingSeamA: Instantiable")
		}
		func drawsOnlyIfAvailableOrActor(_ fixture: GraphFuzzerFixture) -> Bool {
			let text = fixture.swiftFileContent.joined(separator: "\n")
			return text.range(of: #"@Instantiated\([^)]*onlyIfAvailable: true"#, options: .regularExpression) != nil || text.range(of: #"actor \w+: Instantiable"#, options: .regularExpression) != nil
		}
		var comparedGraphsDrawingOnlyIfAvailableOrActor = 0
		for seed in UInt64(0)..<300 {
			let corpusFixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: corpus.features, storingEveryParameter: true)
			let comparedFixture = GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: corpus.features, drawsLargeGraphs: corpus.drawsLargeGraphs)
			#expect(!drawsShapeLastReleaseRejects(comparedFixture), "seed \(seed)")
			if drawsOnlyIfAvailableOrActor(comparedFixture) {
				comparedGraphsDrawingOnlyIfAvailableOrActor += 1
			}
			if !corpus.drawsLargeGraphs, !drawsShapeLastReleaseRejects(corpusFixture) {
				// Each left-out draw has a stream of its own, so a graph that draws none of them is the corpus's.
				#expect(comparedFixture.swiftFileContent == corpusFixture.swiftFileContent, "seed \(seed)")
			}
		}
		#expect(comparedGraphsDrawingOnlyIfAvailableOrActor >= 10, "\(corpus)")
	}

	@Test
	func releaseAcceptanceFixture_drawsSixOrSevenTypes_whenCorpusDrawsLargeGraphs() {
		// The type count is the generator's first roll of types `T0` onward, so a graph of six or more declares `T5`.
		func declaresSixthType(_ fixture: GraphFuzzerFixture) -> Bool {
			fixture.swiftFileContent.joined(separator: "\n").contains("S\(fixture.seed)_T5: Instantiable")
		}
		var baseGraphsWithFewerTypes = 0
		for seed in UInt64(0)..<300 {
			#expect(declaresSixthType(GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: [], drawsLargeGraphs: true)), "seed \(seed)")
			if !declaresSixthType(GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: [])) {
				baseGraphsWithFewerTypes += 1
			}
		}
		#expect(baseGraphsWithFewerTypes >= 50)
	}

	@Test
	func releaseAcceptanceFixture_drawsAGraphTheBaseCorpusDoesNotDrawAtTheSameSeed_whenCorpusDrawsLargeGraphs() {
		// The type count takes the same roll in both corpora, so drawing from one stream would repeat each base graph of six
		// or seven types whose roll lands in both ranges alike.
		for seed in UInt64(0)..<300 {
			let largeFixture = GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: [], drawsLargeGraphs: true)
			let baseFixture = GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: [])
			#expect(largeFixture.swiftFileContent != baseFixture.swiftFileContent, "seed \(seed)")
		}
	}

	@Test
	func listedSeeds_listEachSeedOnceAsABreak_forEachRelease() {
		for (release, listedSeeds) in Self.listedSeedsByRelease {
			for corpus in GraphFuzzerReleaseAcceptanceCorpus.allCases {
				let seeds = listedSeeds.filter { $0.corpus == corpus }.map(\.seed)
				#expect(seeds == seeds.sorted(), "\(release) \(corpus)")
				#expect(Set(seeds).count == seeds.count, "\(release) \(corpus)")
			}
			#expect(listedSeeds.allSatisfy { $0.classFitsKind && $0.seed < UInt64(ReleaseAcceptanceLongRunConfiguration.seedCount(of: $0.corpus)) }, "\(release)")
		}
	}

	@Test
	func isolatedTraversalContextLength_isShorter_whenBothReleasesGenerateTheSameCode() {
		#expect(GraphFuzzerReleaseAcceptanceCorpus.crossModuleAbove.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: true) == 2)
		#expect(GraphFuzzerReleaseAcceptanceCorpus.crossModuleAbove.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: false) == 6)
		#expect(GraphFuzzerReleaseAcceptanceCorpus.seam.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: true) == nil)
	}

	@Test
	func seedsThatLoseParameters_areSeedsOfTheirCorpus_forEachRelease() {
		for (release, seedsByCorpus) in Self.seedsThatLoseParametersByRelease {
			for (corpus, seeds) in seedsByCorpus {
				#expect(seeds.keys.allSatisfy { $0 < UInt64(ReleaseAcceptanceLongRunConfiguration.seedCount(of: corpus)) }, "\(release) \(corpus)")
			}
		}
	}

	// MARK: Checks of the generator

	/// An issue this tree's own checks of its generator record of a graph while a run generates it.
	struct CheckIssue: Hashable {
		/// The check, by what its issue's comment begins with.
		enum Check: String, CaseIterable {
			/// `MockRootTreeChecks`: the fold clears a mock's `@Sendable` capture check, whose world finds a capture.
			case sendableCaptureFold = "The fold clears the Sendable capture check of the mock of "
		}

		let seed: UInt64
		let check: Check

		init(seed: UInt64, check: Check) {
			self.seed = seed
			self.check = check
		}

		/// The issue `comment` describes, naming a type of the seed's graph first, `S<seed>_`.
		init?(comment: String) {
			guard let check = Check.allCases.first(where: { comment.hasPrefix($0.rawValue) }) else { return nil }
			let typeName = comment.dropFirst(check.rawValue.count)
			guard typeName.hasPrefix("S"), let seed = UInt64(typeName.dropFirst().prefix { $0.isASCII && $0.isNumber }) else { return nil }
			self.init(seed: seed, check: check)
		}
	}

	/// The listed issues of the generator's own checks, by the corpus whose graphs they are of.
	static let checkIssuesByCorpus: [GraphFuzzerReleaseAcceptanceCorpus: Set<CheckIssue>] = [:]

	// MARK: Classes

	@Test
	func classify_reportsOlderReleaseRejects_whenOlderToolReportsAnError() {
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .rejectedRun, current: .cleanRun(), probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .olderReleaseRejects, rejection: .toolError, details: "error: Dependency cycle detected")))
	}

	@Test
	func classify_reportsOlderReleaseRejects_whenOlderMacrosRejectFixture() {
		let older = GraphFuzzerReleaseRun.compiledRun(exitCode: 1, stderr: "/scratch/Fixture/S0_Root0.swift:3:2: error: @Instantiated property must be a stored property")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: older, current: .cleanRun(), probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .olderReleaseRejects, rejection: .macroError, details: "@Instantiated property must be a stored property")))
	}

	@Test
	func classify_reportsOlderReleaseRejects_whenOlderGeneratedCodeDoesNotCompile() {
		let older = GraphFuzzerReleaseRun.compiledRun(exitCode: 1, stderr: "/scratch/Generated/S0_Root0+SafeDI.swift:9:4: error: cannot find 'tBuilder' in scope")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: older, current: .cleanRun(), probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .olderReleaseRejects, rejection: .compileFailure, details: "cannot find 'tBuilder' in scope")))
	}

	@Test
	func refusedLazyCapture_hasNoProblem_whenOlderToolRefusesTheGraphForTheCapturedValue() throws {
		let capture = try #require(GraphFuzzerRefusedLazyCapture.baseCorpusCaptures.first)
		let older = GraphFuzzerReleaseRun(outcome: .rejected(diagnostics: Self.refusal(of: capture)))
		#expect(try capture.problem(in: Self.verdict(older: older, current: Self.runCapturing(capture))) == nil)
	}

	@Test
	func listedSeed_accountsForItsBreak_onlyWhenTheDetailsAreTheExpectedOnes() throws {
		let listedSeed = try #require(Self.lazyValuesCapturedBySendableBuilders.first)
		let expectedDetails = try #require(listedSeed.expectedDetails)
		let detailsAndAnswers = [
			(expectedDetails, true),
			// The planted fault: a second error beside the accepted one.
			("\(expectedDetails)\ncannot find 'tBuilder' in scope", false),
			("cannot find 'tBuilder' in scope", false),
		]
		for (details, answer) in detailsAndAnswers {
			#expect(listedSeed.accounts(for: GraphFuzzerReleaseVerdict(verdictClass: .currentDoesNotCompile, details: details)) == answer, "\(details)")
		}
		#expect(!listedSeed.accounts(for: GraphFuzzerReleaseVerdict(verdictClass: .currentRejects, details: expectedDetails)))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func details_nameTheRelease_whereTheComparatorSaysKnownRight() {
		let difference = DifferentialValueDifference(probe: "App()", path: ["page", "window"], feature: "Pane", knownRight: "nil")
		let verdict = GraphFuzzerReleaseVerdict(verdictClass: .valuesDiffer, details: difference.description)
		#expect(verdict.details(namingRelease: "2.4.6") == """
		probe `App()` at page > window:
		  feature:     Pane
		  2.4.6:       nil
		""")
	}

	@Test
	func listedSeed_accountsForItsBreak_onlyWhenTheDetailsHaveTheExpectedDigest() {
		let details = "probe `App()` at page > window:\n  feature:     Pane(route: \"hall\")\n  known right: Pane(route: \"house\")"
		let accepted = GraphFuzzerReleaseVerdict(verdictClass: .valuesDiffer, details: details)
		let listedSeed = ListedSeed(
			corpus: .crossModuleAbove,
			seed: 0,
			kind: .exemption,
			verdictClass: .valuesDiffer,
			reason: Self.placeIsReachedAnotherWayReason,
			expectedDetailsDigest: accepted.detailsDigest,
		)
		#expect(listedSeed.accounts(for: accepted))
		// The planted fault: a second value is wrong beside the accepted difference.
		#expect(!listedSeed.accounts(for: GraphFuzzerReleaseVerdict(verdictClass: .valuesDiffer, details: "\(details)\nprobe `App()` at page > lamp:\n  feature:     nil\n  known right: Lamp")))
	}

	@Test
	func awaitingDecisionLines_countSeedsByReasonAndThoseWithoutDigest_whenOthersAreListedForAnotherKind() {
		func listedSeed(_ seed: UInt64, _ kind: ListedSeed.Kind, _ reason: String, digest: String? = nil) -> ListedSeed {
			ListedSeed(corpus: .base, seed: seed, kind: kind, verdictClass: .valuesDiffer, reason: reason, expectedDetailsDigest: digest)
		}
		#expect(Self.awaitingDecisionLines(of: [
			listedSeed(0, .awaitingDecision, "reads another value"),
			listedSeed(1, .exemption, "reads another value"),
			listedSeed(2, .awaitingDecision, "calls another builder", digest: "0123456789abcdef"),
			listedSeed(3, .awaitingDecision, "reads another value"),
			listedSeed(4, .openDefect, "crashes"),
		]) == [
			"awaiting-decision-count 1 calls another builder",
			"awaiting-decision-count 2 reads another value",
			"awaiting-decision-without-digest 2",
		])
	}

	@Test
	func acceptedDifferences_listOnlySeedsThatAreExemptedOrAwaitADecision() {
		let listed = Set((Self.listedSeedsByRelease["2.4.6"] ?? []).filter { [.exemption, .awaitingDecision].contains($0.kind) && $0.expectedDetailsDigest != nil }.map { "\($0.corpus.rawValue) \($0.seed)" })
		let digested = Set(GraphFuzzerAcceptedDifferences.detailsDigestsByCorpus.flatMap { corpus, digests in
			digests.keys.map { "\(corpus.rawValue) \($0)" }
		})
		#expect(digested == listed)
	}

	@Test
	func refusedLazyCapture_hasNoProblem_whenTheCompilerReportsTheCaptureInTheOlderReleasesCodeToo() throws {
		let capture = try #require(GraphFuzzerRefusedLazyCapture.baseCorpusCaptures.first)
		#expect(try capture.problem(in: Self.verdict(older: Self.runCapturing(capture), current: Self.runCapturing(capture))) == nil)
	}

	@Test
	func refusedLazyCapture_hasAProblemBesideTheBreak_whenOlderReleaseBuildsTheGraph() throws {
		// The planted fault: an app the older release builds, whose code now captures a lazy value.
		let capture = try #require(GraphFuzzerRefusedLazyCapture.baseCorpusCaptures.first)
		let verdict = try Self.verdict(older: .cleanRun(), current: Self.runCapturing(capture))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .currentDoesNotCompile, details: capture.compilerErrorText))
		#expect(capture.problem(in: verdict) == Self.problem(of: capture, verdictClass: "D"))
	}

	@Test
	func refusedLazyCapture_hasAProblem_whenOlderToolRefusesTheGraphForAnotherReasonToo() throws {
		let capture = try #require(GraphFuzzerRefusedLazyCapture.baseCorpusCaptures.first)
		let older = GraphFuzzerReleaseRun(outcome: .rejected(diagnostics: "\(Self.refusal(of: capture))\nerror: Dependency cycle detected"))
		#expect(try capture.problem(in: Self.verdict(older: older, current: Self.runCapturing(capture))) == Self.problem(of: capture, verdictClass: "A/tool"))
	}

	@Test
	func classify_reportsCurrentRejects_whenOnlyCurrentToolReportsAnError() {
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: .rejectedRun, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentRejects, details: "error: Dependency cycle detected")))
	}

	@Test
	func classify_reportsCurrentTraps_whenOnlyCurrentToolCrashes() {
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: .trappedRun, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentTraps, details: "The tool crashed: signal 4 ended its process.")))
	}

	@Test
	func classify_reportsOlderReleaseRejects_whenBothToolsCrash() {
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .trappedRun, current: .trappedRun, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .olderReleaseRejects, rejection: .toolError, details: "The tool crashed: signal 4 ended its process.")))
	}

	@Test
	func classify_reportsCurrentDoesNotCompile_whenOnlyCurrentGeneratedCodeFailsToCompile() {
		let current = GraphFuzzerReleaseRun.compiledRun(exitCode: 1, stderr: "/scratch/Generated/S0_Root0+SafeDI.swift:9:4: error: cannot find 'tBuilder' in scope")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentDoesNotCompile, details: "cannot find 'tBuilder' in scope")))
	}

	@Test
	func classify_reportsCurrentDoesNotCompileWithTheExitCode_whenCompilerCrashesOnCurrentGeneratedCode() {
		let current = GraphFuzzerReleaseRun.compiledRun(exitCode: 139, stderr: "Please submit a bug report (https://swift.org/contributing/#reporting-bugs) and include the crash backtrace.")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentDoesNotCompile, details: "The compiler located no error and exited with 139, as when it crashes.")))
	}

	@Test
	func classify_reportsCurrentDrawsNewGeneratedWarning_whenOnlyCurrentGeneratedCodeDrawsAWarning() {
		let current = GraphFuzzerReleaseRun.compiledRun(stderr: "/scratch/Generated/S0_Root0+SafeDIMock.swift:12:7: warning: initialization of immutable value 't7Builder' was never used")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentDrawsNewGeneratedWarning, details: "initialization of immutable value 't7Builder' was never used")))
	}

	@Test
	func classify_reportsCurrentDrawsNewGeneratedWarning_whenWarningIsAtFixtureLineASourceLocationDirectiveAttributesGeneratedCodeTo() {
		let current = GraphFuzzerReleaseRun.compiledRun(stderr: "/scratch/SourceLocation/S0_T1.swift:6:3: warning: variable 't3' was never mutated")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, probes: Self.noProbes)
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentDrawsNewGeneratedWarning, details: "variable 't3' was never mutated")))
	}

	@Test
	func classify_comparesValuesOfANewGeneratedWarningsGraph_whenCorpusComparesValuesPastNewGeneratedWarnings() {
		let current = GraphFuzzerReleaseRun.compiledRun(stderr: "/scratch/Generated/S0_Root0+SafeDIMock.swift:12:7: warning: initialization of immutable value 't7Builder' was never used")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, comparesValuesPastNewGeneratedWarnings: true, probes: Self.noProbes)
		#expect(classification == .comparesValues(GraphFuzzerReleaseVerdict(verdictClass: .currentDrawsNewGeneratedWarning, details: "initialization of immutable value 't7Builder' was never used"), probes: []))
	}

	@Test
	func verdict_reportsValuesDifferWithNewGeneratedWarning_whenNewGeneratedWarningsGraphsValuesDiffer() {
		let difference = DifferentialValueDifference(probe: "S0_Root0()", path: ["S0_Root0", "t1"], feature: "<2> S0_T1", knownRight: "nil")
		let warned = GraphFuzzerReleaseVerdict(verdictClass: .currentDrawsNewGeneratedWarning, details: "initialization of immutable value 't7Builder' was never used")
		let verdict = GraphFuzzerReleaseAcceptance.verdict(warned, comparing: .success(DifferentialValueComparison(featureDescription: "", knownRightDescription: "", differences: [difference])))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .valuesDiffer, annotations: [.newGeneratedWarning], details: difference.description))
	}

	@Test
	func verdict_keepsNewGeneratedWarning_whenNewGeneratedWarningsGraphsValuesAgree() {
		let warned = GraphFuzzerReleaseVerdict(verdictClass: .currentDrawsNewGeneratedWarning, rootProbeCount: 1, details: "initialization of immutable value 't7Builder' was never used")
		let verdict = GraphFuzzerReleaseAcceptance.verdict(warned, comparing: .success(DifferentialValueComparison(featureDescription: "", knownRightDescription: "", differences: [])))
		#expect(verdict == warned)
	}

	@Test
	func verdict_reportsValuesNotCompared_whenNewGeneratedWarningsGraphsComparisonFails() {
		let warned = GraphFuzzerReleaseVerdict(verdictClass: .currentDrawsNewGeneratedWarning, details: "initialization of immutable value 't7Builder' was never used")
		let error = DifferentialValueOracleError(path: .feature, stage: .runningProbes, description: "S0_Root0() crashed")
		let verdict = GraphFuzzerReleaseAcceptance.verdict(warned, comparing: .failure(error))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .valuesNotCompared, annotations: [.newGeneratedWarning], details: "\(error)"))
	}

	@Test
	func classify_reportsTheLostParameters_whenCurrentOverridesDropABuilder() {
		let classification = GraphFuzzerReleaseAcceptance.classify(
			older: .cleanRun(generatedFiles: ["Home+SafeDI.swift": "extension Home { public struct SafeDIOverrides { public init(s1Builder: Int? = nil, s2Builder: Int? = nil) {} } }"]),
			current: .cleanRun(generatedFiles: ["Home+SafeDI.swift": "extension Home { public struct SafeDIOverrides { public init(s1Builder: Int? = nil) {} } }"]),
			probes: Self.noProbes,
		)
		#expect(classification == .comparesValues(
			GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, lostParameters: ["Home.SafeDIOverrides.init no longer takes `s2Builder`"]),
			probes: [],
		))
	}

	@Test
	func classify_comparesValuesOfProbesBothGenerate_whenBothCompileCleanly() {
		let probes = [DifferentialValueProbe("S0_Root0()"), DifferentialValueProbe("S0_T1.mock()"), DifferentialValueProbe("S0_T2.mock()")]
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(generatedFiles: ["Old.swift": ""]), current: .cleanRun()) { generatedFiles in
			generatedFiles["Old.swift"] == nil ? probes : Array(probes.prefix(2))
		}
		#expect(classification == .comparesValues(
			GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, rootProbeCount: 1, mockProbeCount: 1, skippedProbeCounts: [.onlyCurrentGenerates: 1]),
			probes: Array(probes.prefix(2)),
		))
	}

	@Test
	func classify_countsMocksWithoutSamples_whenNoProbeCanCallThem() {
		let probes = [DifferentialValueProbe("S0_Root0()")]
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: .cleanRun(), probeNamesByEntry: { _ in ["S0_T1.mock": [], "S0_T2.mock": []] }) { _ in probes }
		#expect(classification == .comparesValues(
			GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, rootProbeCount: 1, mockProbeCount: 0, skippedProbeCounts: [.requiresParameterWithoutSample: 2]),
			probes: probes,
		))
	}

	/// A probe that only the older release's code gets hides whatever it compared, so it is no skip where this tree offers
	/// the same entry.
	@Test
	func classify_reportsValuesNotComparedAndNamesProbe_whenOnlyOlderReleasesEntryOfTheSameLabelsIsCalled() {
		let older = GraphFuzzerReleaseRun.compiledRun(generatedFiles: ["S0_Root0+SafeDI.swift": "older"], stderr: "")
		let classification = GraphFuzzerReleaseAcceptance.classify(
			older: older,
			current: .compiledRun(generatedFiles: ["S0_Root0+SafeDI.swift": "current"], stderr: ""),
			probeNamesByEntry: { $0.values.contains("older")
				? ["S0_Root0(engine:)": ["S0_Root0(engine: each place)"], "S0_Root0(removed:)": ["S0_Root0(removed: each place)"]]
				: ["S0_Root0(engine:)": []]
			},
		) { _ in [DifferentialValueProbe("S0_Root0()")] }
		#expect(classification == .decided(GraphFuzzerReleaseVerdict(
			verdictClass: .valuesNotCompared,
			rootProbeCount: 1,
			skippedProbeCounts: [.requiresParameterWithoutSample: 1],
			details: "Nothing writes these probes for this tree’s generated code, which offers what they call as the older release does. The probes’ writer knows no value for a type as this tree spells it:\nS0_Root0(engine: each place)",
		)))
	}

	@Test
	func verdict_reportsValuesAgree_whenComparisonFindsNoDifference() {
		let compared = GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, mockProbeCount: 1)
		let verdict = GraphFuzzerReleaseAcceptance.verdict(compared, comparing: .success(DifferentialValueComparison(featureDescription: "", knownRightDescription: "", differences: [])))
		#expect(verdict == compared)
	}

	@Test
	func verdict_reportsValuesNotCompared_whenNoProbeComparedAValue() {
		let verdict = GraphFuzzerReleaseAcceptance.verdict(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree), comparing: .success(DifferentialValueComparison(featureDescription: "", knownRightDescription: "", differences: [])))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .valuesNotCompared, details: "Both releases build the graph, but no probe compares a value of it."))
	}

	@Test
	func verdict_reportsValuesDiffer_whenComparisonFindsADifference() {
		let difference = DifferentialValueDifference(probe: "S0_Root0()", path: ["S0_Root0", "t1"], feature: "<2> S0_T1", knownRight: "nil")
		let verdict = GraphFuzzerReleaseAcceptance.verdict(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree), comparing: .success(DifferentialValueComparison(featureDescription: "", knownRightDescription: "", differences: [difference])))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .valuesDiffer, details: difference.description))
	}

	@Test
	func verdict_reportsValuesAgree_whenLazyInstancesAreOnlyCreatedLater() {
		let difference = DifferentialValueDifference(probe: "S0_Root0()", path: ["creation order"], feature: "creation order: <2> <3> <1>", knownRight: "creation order: <3> <2> <1>")
		let compared = GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, rootProbeCount: 1)
		let verdict = GraphFuzzerReleaseAcceptance.verdict(compared, comparing: .success(DifferentialValueComparison(featureDescription: "", knownRightDescription: "", differences: [difference], differsOnlyInLaterLazyInstances: true)))
		#expect(verdict == compared)
	}

	@Test
	func verdict_reportsValuesNotCompared_whenComparatorCannotDescribeAPath() {
		let error = DifferentialValueOracleError(path: .knownRight, stage: .runningProbes, description: "The probe executable crashed.")
		let verdict = GraphFuzzerReleaseAcceptance.verdict(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree), comparing: .failure(error))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .valuesNotCompared, details: "\(error)"))
	}

	// MARK: Annotations

	@Test
	func classify_annotatesNewSourceDiagnostic_whenOnlyCurrentMacrosWarnAboutFixture() {
		let current = GraphFuzzerReleaseRun.compiledRun(stderr: "/scratch/Fixture/S0_T1.swift:4:2: warning: 'customMockName' is deprecated")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, probes: Self.noProbes)
		#expect(classification == .comparesValues(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, annotations: [.newSourceDiagnostic]), probes: []))
	}

	@Test
	func classify_annotatesNewSourceDiagnostic_whenOnlyCurrentToolWarns() {
		let current = GraphFuzzerReleaseRun(outcome: .compiled(
			generatedFiles: [:],
			toolWarnings: ["<fixture-directory>/S0_T1.swift:4:2: warning: Received property is never read"],
			compilation: GraphFuzzerReleaseCompilation(exitCode: 0, stderr: ""),
		))
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(), current: current, probes: Self.noProbes)
		#expect(classification == .comparesValues(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, annotations: [.newSourceDiagnostic]), probes: []))
	}

	@Test
	func classify_annotatesNothing_whenBothToolsReportOneWarningInTheirOwnForms() {
		let message = "This #SafeDIConfiguration sets `mockConditionalCompilation` and is not in a file named `SafeDIConfiguration.swift`, so SafeDI had to scan this module’s files twice."
		let older = GraphFuzzerReleaseRun(outcome: .compiled(generatedFiles: [:], toolWarnings: ["<fixture-directory>/shop/Sources/FuzzFeature/S1_Plain.swift:22:1: warning: \(message)"], compilation: GraphFuzzerReleaseCompilation(exitCode: 0, stderr: "")))
		let current = GraphFuzzerReleaseRun(outcome: .compiled(generatedFiles: [:], toolWarnings: ["SourceDiagnostic(severity: SafeDICore.SourceDiagnostic.Severity.warning, location: nil, message: \"\(message)\", fixIts: [])"], compilation: GraphFuzzerReleaseCompilation(exitCode: 0, stderr: "")))
		let classification = GraphFuzzerReleaseAcceptance.classify(older: older, current: current, probes: Self.noProbes)
		#expect(classification == .comparesValues(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree), probes: []))
	}

	@Test
	func classify_annotatesSharedGeneratedWarning_whenBothGeneratedCodesDrawTheWarning() {
		let warning = "/scratch/Generated/S0_Root0+SafeDI.swift:12:7: warning: variable 't3' was never mutated"
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .compiledRun(stderr: warning), current: .compiledRun(stderr: warning.replacingOccurrences(of: ":12:", with: ":14:")), probes: Self.noProbes)
		#expect(classification == .comparesValues(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, annotations: [.sharedGeneratedWarning]), probes: []))
	}

	// MARK: Graphs that trap

	/// Each listed graph crashes this tree's tool, so an entry whose trap is fixed fails here before a run of its corpus. A
	/// crash is seen as one and is no refusal.
	@Test(arguments: GraphFuzzerReleaseAcceptanceCorpus.allCases.filter { !$0.seedsTrappingThisTree.isEmpty })
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func run_reportsATrap_forEveryGraphListedAsTrapping(corpus: GraphFuzzerReleaseAcceptanceCorpus) async throws {
		let seeds = corpus.seedsTrappingThisTree.sorted()
		let runs = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await GraphFuzzerReleaseAcceptance.run(.currentTreeInItsOwnProcess(), over: corpus.fixture(forSeed: seed), filesToDelete: &filesToDelete)
		}
		for (seed, run) in zip(seeds, runs) {
			#expect(run.isTrapped, "Seed \(seed) no longer traps: \(run)")
		}
	}

	/// The planted fault: a tool whose process a signal ends, over a graph of one module and one split into several.
	@Test(arguments: [GraphFuzzerReleaseAcceptanceCorpus.base, .crossModuleFilled])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func run_reportsATrap_whenASignalEndsTheToolsProcess(corpus: GraphFuzzerReleaseAcceptanceCorpus) async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let tool = try SafeDIToolBaseComparisonTests.script("kill -ILL $$", filesToDelete: &filesToDelete)
		let release = GraphFuzzerRelease(name: "a tool that crashes", tool: .executable(tool), runtimeSource: nil)
		let run = try await GraphFuzzerReleaseAcceptance.run(release, over: corpus.fixture(forSeed: 0), filesToDelete: &filesToDelete)
		#expect(run == GraphFuzzerReleaseRun(outcome: .trapped(description: "The tool crashed: signal 4 ended its process.")))
	}

	/// The planted fault: a graph listed as trapping that this tree builds. Its values are compared all the same, and the
	/// problem the long run fails with names it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_haveATrapListProblem_whenAListedGraphDoesNotTrap() async throws {
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(forSeeds: [0, 1], older: .currentTree, trappingSeeds: [1])
		#expect(verdicts.map(\.verdict.verdictClass) == [.valuesAgree, .valuesAgree])
		#expect(verdicts.map { $0.verdict.trapListProblem(ofSeed: $0.seed) } == [
			nil,
			"Seed 1 is listed as trapping this tree’s generator (`seedsTrappingThisTree`), but its tool ends without a crash. Remove it from the list.",
		])
	}

	// MARK: Values

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportNoBreak_whenCurrentTreeIsComparedWithItself() async throws {
		guard compileVerificationIsEnabled else { return }
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(forSeeds: [0, 1, 2, 3], older: .currentTree)
		#expect(verdicts.map(\.seed) == [0, 1, 2, 3])
		#expect(verdicts.allSatisfy { !$0.verdict.verdictClass.isBreak && $0.verdict.verdictClass != .valuesNotCompared }, "\(verdicts)")
		#expect(verdicts.count(where: { $0.verdict.verdictClass == .valuesAgree }) >= 3, "\(verdicts)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_compareGraphOnItsOwnWithIsolatedBudget_whenItsProbeSpendsTheBatchsTraversals() async throws {
		guard compileVerificationIsEnabled else { return }
		// Seed 0's probes traverse more than one wrapper, so a batch budget of one traversal spends it, and only the
		// comparison on its own under `DifferentialValueLimits.isolatedFuzzerGraph` gives the graph a verdict. Without that
		// second comparison the verdict is class X.
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(
			forSeeds: [0],
			older: .currentTree,
			batchLimits: DifferentialValueLimits(probeTimeLimitInSeconds: 60, traversalsPerProbe: 1),
		)
		#expect(verdicts.map(\.seed) == [0])
		#expect(verdicts.allSatisfy { $0.verdict.verdictClass == .valuesAgree }, "\(verdicts)")
	}

	@Test(arguments: GraphFuzzerReleaseAcceptanceCorpus.allCases)
	func lastComparisonLimits_tellFewerCallsApartThanTheIsolatedComparison_whenGeneratedCodeDiffers(corpus: GraphFuzzerReleaseAcceptanceCorpus) throws {
		// The loop matrix alone has no last comparison: its first one tells five calls apart already.
		guard corpus != .loopMatrix else {
			#expect(corpus.lastComparisonLimits == nil)
			return
		}
		let lastLength = try #require(corpus.lastComparisonLimits?.traversalContextLength)
		#expect(lastLength < corpus.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: false) ?? .max)
	}

	@Test(arguments: [GraphFuzzerReleaseAcceptanceCorpus.seam, .publicMock, .loopMatrix, .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportNoBreak_whenCurrentTreeIsComparedWithItselfOverGraphsSplitAcrossModules(corpus: GraphFuzzerReleaseAcceptanceCorpus) async throws {
		guard compileVerificationIsEnabled else { return }
		let seeds = Self.splitSeeds[corpus] ?? []
		#expect(try seeds.allSatisfy { try corpus.fixture(forSeed: $0).modules != nil })
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(forSeeds: seeds, of: corpus, older: .currentTree)
		#expect(verdicts.map(\.seed) == seeds)
		#expect(verdicts.allSatisfy { $0.verdict.verdictClass == .valuesAgree }, "\(verdicts)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredParameterMockProbes_nameEachSampleByItsParameter_whenTwoParametersShareAType() {
		let probes = Self.fixtureOfMockWithTwoRequiredValues.requiredParameterMockProbes(generatedFiles: Self.generatedMock(passing: "first: first, second: second"))
		#expect(probes.probes == [DifferentialValueProbe("S9001_Screen.mock(first: \"first\", second: \"second\")")])
		#expect(probes.mocksWithoutSamples.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredParameterMockProbes_buildAHelperClass_whenItOnlyStoresWhenItWasCreated() {
		let fixture = GraphFuzzerFixture(seed: 9_002, swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class S9002_Screen: Instantiable {
				public init(filter: S9002_Filter) {
					self.filter = filter
				}

				@Instantiated let filter: S9002_Filter
			}

			public final class S9002_Filter {
				let differentialValueCreationStamp = S9002_CreationCounter.next()
			}
			""",
		])
		let probes = fixture.requiredParameterMockProbes(generatedFiles: ["S9002_Screen+SafeDIMock.swift": """
		extension S9002_Screen {
			public static func mock(
				filter: S9002_Filter
			) -> S9002_Screen {
				S9002_Screen(filter: filter)
			}
		}
		"""])
		#expect(probes.probes == [DifferentialValueProbe("S9002_Screen.mock(filter: differentialValueSample(S9002_Filter(), named: \"filter\"))")])
		#expect(probes.mocksWithoutSamples.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredParameterMockProbes_passAValue_whenAParameterIsAnAutoclosure() {
		let probes = Self.fixtureOfMockWithTwoRequiredValues.requiredParameterMockProbes(generatedFiles: ["S9001_Screen+SafeDIMock.swift": """
		extension S9001_Screen {
			public static func mock(
				first: @autoclosure @Sendable () -> String,
				second: @Sendable () -> String
			) -> S9001_Screen {
				S9001_Screen(first: first(), second: second())
			}
		}
		"""])
		#expect(probes.probes == [DifferentialValueProbe("S9001_Screen.mock(first: \"first\", second: { \"second\" })")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredParameterMockProbes_callThePublicMock_whenItStandsInTheTypesOwnFile() {
		let probes = Self.fixtureOfMockWithTwoRequiredValues.requiredParameterMockProbes(generatedFiles: ["FuzzFeature/S9001_Screen+SafeDI.swift": """
		extension S9001_Screen {
			public static func mock(
				first: String,
				second: String? = nil
			) -> S9001_Screen {
				S9001_Screen(first: first, second: second ?? "")
			}
		}
		"""])
		#expect(probes.probes == [DifferentialValueProbe("S9001_Screen.mock(first: \"first\")")])
		#expect(probes.mocksWithoutSamples.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredParameterMockProbes_leaveOutTheMock_whenATypeHasNoSample() {
		let generatedFiles = ["S9001_Screen+SafeDIMock.swift": """
		extension S9001_Screen {
			public static func mock(
				unknown: S9001_Unknown
			) -> S9001_Screen {
				S9001_Screen(first: "", second: "")
			}
		}
		"""]
		let probes = Self.fixtureOfMockWithTwoRequiredValues.requiredParameterMockProbes(generatedFiles: generatedFiles)
		#expect(probes.probes.isEmpty)
		#expect(probes.mocksWithoutSamples == ["S9001_Screen"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdict_reportsValuesDiffer_whenAMockSwapsTwoRequiredValuesOfOneType() async throws {
		guard compileVerificationIsEnabled else { return }
		let fixture = Self.fixtureOfMockWithTwoRequiredValues
		let older = Self.generatedMock(passing: "first: first, second: second")
		let current = Self.generatedMock(passing: "first: second, second: first")
		let probes = fixture.requiredParameterMockProbes(generatedFiles: current).probes
		let graph = try GraphFuzzerReleaseAcceptance.valueGraph(of: fixture, older: (.currentTree, older), current: (.currentTree, current), probes: probes)
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete))
		let verdict = GraphFuzzerReleaseAcceptance.verdict(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree), comparing: try #require(comparisons.first).result)
		#expect(verdict == GraphFuzzerReleaseVerdict(
			verdictClass: .valuesDiffer,
			details: [
				DifferentialValueDifference(probe: probes[0].name, path: ["<1> S9001_Screen", "first"], feature: #"first: String "second""#, knownRight: #"first: String "first""#),
				DifferentialValueDifference(probe: probes[0].name, path: ["<1> S9001_Screen", "second"], feature: #"second: String "first""#, knownRight: #"second: String "second""#),
			].map(\.description).joined(separator: "\n"),
		))
	}

	@Test(arguments: ["Int", "Double"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdict_reportsValuesDiffer_whenAMockSwapsTwoRequiredValuesOfOneNumberType(type: String) async throws {
		guard compileVerificationIsEnabled else { return }
		let fixture = Self.fixtureOfMockWithTwoRequiredValues(ofType: type)
		let older = Self.generatedMock(ofType: type, passing: "count: count, other: other")
		let current = Self.generatedMock(ofType: type, passing: "count: other, other: count")
		let probes = fixture.requiredParameterMockProbes(generatedFiles: current).probes
		let graph = try GraphFuzzerReleaseAcceptance.valueGraph(of: fixture, older: (.currentTree, older), current: (.currentTree, current), probes: probes)
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete))
		let verdict = GraphFuzzerReleaseAcceptance.verdict(GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree), comparing: try #require(comparisons.first).result)
		#expect(verdict == GraphFuzzerReleaseVerdict(
			verdictClass: .valuesDiffer,
			details: [
				DifferentialValueDifference(probe: probes[0].name, path: ["<1> S9002_Screen", "count"], feature: "count: \(type) \(type == "Double" ? "479035.0" : "479035")", knownRight: "count: \(type) \(type == "Double" ? "260415.0" : "260415")"),
				DifferentialValueDifference(probe: probes[0].name, path: ["<1> S9002_Screen", "other"], feature: "other: \(type) \(type == "Double" ? "260415.0" : "260415")", knownRight: "other: \(type) \(type == "Double" ? "479035.0" : "479035")"),
			].map(\.description).joined(separator: "\n"),
		))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdict_reportsTheOneDifferentValue_whenGeneratedFilesPassAnotherValue() async throws {
		guard compileVerificationIsEnabled else { return }
		let fixture = GraphFuzzerFixture(seed: 9_000, swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class S9000_Root0: Instantiable {
				public init(t1: S9000_T1) {
					self.t1 = t1
				}

				@Instantiated let t1: S9000_T1
			}
			""",
			"""
			@Instantiable
			public final class S9000_T1: Instantiable {
				public init(count: Int = 1) {
					self.count = count
				}

				let count: Int
			}
			""",
		])
		func generatedFiles(passingCount count: String) -> [String: String] {
			["S9000_Root0+SafeDI.swift": """
			extension S9000_Root0 {
				public convenience init() {
					let t1 = S9000_T1(\(count))
					self.init(t1: t1)
				}
			}
			"""]
		}
		let older = generatedFiles(passingCount: "")
		let current = generatedFiles(passingCount: "count: 2")
		let classification = GraphFuzzerReleaseAcceptance.classify(older: .cleanRun(generatedFiles: older), current: .cleanRun(generatedFiles: current)) {
			fixture.differentialValueProbes(generatedFiles: $0)
		}
		guard case let .comparesValues(verdict, probes) = classification else {
			Issue.record("\(classification)")
			return
		}
		let graph = try GraphFuzzerReleaseAcceptance.valueGraph(of: fixture, older: (.currentTree, older), current: (.currentTree, current), probes: probes)
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete))
		let finalVerdict = GraphFuzzerReleaseAcceptance.verdict(verdict, comparing: try #require(comparisons.first).result)
		#expect(finalVerdict == GraphFuzzerReleaseVerdict(
			verdictClass: .valuesDiffer,
			rootProbeCount: 1,
			details: DifferentialValueDifference(probe: "S9000_Root0()", path: ["<1> S9000_Root0", "t1", "count"], feature: "count: Int 2", knownRight: "count: Int 1").description,
		))
	}

	// MARK: Long run

	@Test(.enabled(if: ReleaseAcceptanceLongRunConfiguration.isRequested, "Set SAFEDI_RELEASE_ACCEPTANCE_RELEASE to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_findsNoUnlistedBreak_whenEnabledByEnvironment() async throws {
		let configuration: ReleaseAcceptanceLongRunConfiguration
		switch ReleaseAcceptanceLongRunConfiguration.current {
		case let .success(current):
			configuration = current
		case let .failure(problem):
			// The run was requested, so a missing input fails it rather than skipping it.
			Issue.record(Comment(rawValue: problem.description))
			return
		}
		let report = GraphFuzzerReport(path: configuration.reportPath)
		func reportProblem(_ problem: String) {
			report.append("problem \(problem)")
			Issue.record(Comment(rawValue: problem))
		}
		report.append("release-acceptance release=\(configuration.release.name) corpus=\(configuration.corpus.rawValue) seeds=\(configuration.seeds.lowerBound)..<\(configuration.seeds.upperBound)")
		guard compileVerificationIsEnabled else {
			reportProblem("Release acceptance compiles generated code. Unset SAFEDI_SKIP_COMPILE_CHECK.")
			return
		}
		let start = Date()
		// While a run generates, this tree's own checks of its generator record issues too. Those listed are known, and one
		// listed that no check records fails the run as stale.
		let listedCheckIssues = (Self.checkIssuesByCorpus[configuration.corpus] ?? []).filter { configuration.seeds.contains($0.seed) }
		let recordedCheckIssues = RecordedCheckIssues(listed: listedCheckIssues)
		var verdicts = [(seed: UInt64, verdict: GraphFuzzerReleaseVerdict)]()
		try await withKnownIssue("The checks of the generator fail on listed graphs of the loop matrix and the cross-module matrix", isIntermittent: true) {
			verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(forSeeds: Array(configuration.seeds), of: configuration.corpus, older: configuration.release)
		} matching: { issue in
			issue.comments.contains { recordedCheckIssues.record($0.rawValue) }
		}
		for staleCheckIssue in listedCheckIssues.subtracting(recordedCheckIssues.recorded).sorted(by: { ($0.seed, $0.check.rawValue) < ($1.seed, $1.check.rawValue) }) {
			report.append("stale \(staleCheckIssue.seed) \(staleCheckIssue.check.rawValue)")
			Issue.record(Comment(rawValue: "No check records “\(staleCheckIssue.check.rawValue)” of seed \(staleCheckIssue.seed), which is listed. Remove it from the list."))
		}
		let listedSeeds = (Self.listedSeedsByRelease[configuration.release.name] ?? []).filter { $0.corpus == configuration.corpus }
		let listedSeedBySeed = Dictionary(grouping: listedSeeds, by: \.seed).compactMapValues(\.first)
		for line in Self.awaitingDecisionLines(of: listedSeeds) {
			report.append(line)
		}
		let seedsThatLoseParameters = Self.seedsThatLoseParametersByRelease[configuration.release.name]?[configuration.corpus] ?? [:]
		var classCounts = [GraphFuzzerReleaseAcceptanceClass: Int]()
		var rejectionCounts = [GraphFuzzerReleaseRejection: Int]()
		var annotationCounts = [GraphFuzzerReleaseAnnotation: Int]()
		var skipCounts = [GraphFuzzerReleaseProbeSkip: Int]()
		var rootProbeCount = 0
		var mockProbeCount = 0
		var comparedSeedSum = GraphFuzzerSeedSetSum()
		var comparedSeedCount = 0
		let lazyCaptures = configuration.corpus == .base ? GraphFuzzerRefusedLazyCapture.baseCorpusCaptures : []
		for (seed, verdict) in verdicts {
			// The corpus accepts the compiler's message about these graphs only while the older release refuses them.
			if let problem = lazyCaptures.first(where: { $0.seed == seed })?.problem(in: verdict) {
				report.append("failure \(seed) lazy-capture \(problem)")
				Issue.record(Comment(rawValue: problem))
			}
			if let problem = verdict.trapListProblem(ofSeed: seed) {
				report.append("stale \(seed) trap \(problem)")
				Issue.record(Comment(rawValue: problem))
			}
			classCounts[verdict.verdictClass, default: 0] += 1
			if let rejection = verdict.rejection {
				rejectionCounts[rejection, default: 0] += 1
			}
			for annotation in verdict.annotations {
				annotationCounts[annotation, default: 0] += 1
			}
			for (skip, count) in verdict.skippedProbeCounts {
				skipCounts[skip, default: 0] += count
			}
			rootProbeCount += verdict.rootProbeCount
			mockProbeCount += verdict.mockProbeCount
			if verdict.verdictClass == .valuesAgree || verdict.verdictClass == .valuesDiffer {
				comparedSeedSum.add(seed)
				comparedSeedCount += 1
			}
			var line = "seed \(seed) \(verdict.classDescription)"
			if !verdict.annotations.isEmpty {
				line += " annotations=\(verdict.annotations.sorted().map(\.rawValue).joined(separator: ","))"
			}
			line += " roots=\(verdict.rootProbeCount) mocks=\(verdict.mockProbeCount)"
			if !verdict.skippedProbeCounts.isEmpty {
				line += " skips=\(verdict.skippedProbeCounts.sorted { $0.key < $1.key }.map { "\($0.key.rawValue):\($0.value)" }.joined(separator: ","))"
			}
			report.append(line)
			let listedSeed = listedSeedBySeed[seed]
			if verdict.verdictClass.isBreak || verdict.verdictClass == .valuesNotCompared {
				for detailLine in verdict.details(namingRelease: configuration.release.name).split(separator: "\n") {
					report.append("    \(detailLine)")
				}
				report.append("digest \(seed) \(verdict.detailsDigest)")
				if let listedSeed, listedSeed.accounts(for: verdict) {
					report.append("\(listedSeed.kind.rawValue) \(seed) \(listedSeed.reason)")
				} else {
					let failure = "failure \(seed) \(verdict.verdictClass.rawValue) \(verdict.details.split(separator: "\n").first ?? "")"
					report.append(failure)
					Issue.record(Comment(rawValue: "Seed \(seed) of the \(configuration.corpus.rawValue) corpus's release acceptance against \(configuration.release.name): class \(verdict.verdictClass.rawValue)\n\(verdict.details(namingRelease: configuration.release.name))"))
				}
			} else if let listedSeed {
				report.append("stale \(seed) \(listedSeed.verdictClass.rawValue) \(listedSeed.reason)")
				Issue.record(Comment(rawValue: "Seed \(seed) is listed as \(listedSeed.kind.rawValue) of class \(listedSeed.verdictClass.rawValue) against \(configuration.release.name), but is class \(verdict.verdictClass.rawValue). Remove it from the list."))
			}
			// Beside its class: a caller who passes the parameter doesn't compile, whatever the values are.
			let reasonForLoss = seedsThatLoseParameters[seed]
			if !verdict.lostParameters.isEmpty {
				for loss in verdict.lostParameters {
					report.append("    \(loss)")
				}
				if let reasonForLoss {
					report.append("open-defect \(seed) \(reasonForLoss)")
				} else {
					report.append("failure \(seed) parameters \(verdict.lostParameters[0])")
					Issue.record(Comment(rawValue: "Seed \(seed) of the \(configuration.corpus.rawValue) corpus's release acceptance loses parameters \(configuration.release.name) offers:\n\(verdict.lostParameters.joined(separator: "\n"))"))
				}
			} else if let reasonForLoss {
				report.append("stale \(seed) parameters \(reasonForLoss)")
				Issue.record(Comment(rawValue: "Seed \(seed) is listed as losing parameters against \(configuration.release.name), but loses none. Remove it from the list."))
			}
		}
		report.append("classes " + GraphFuzzerReleaseAcceptanceClass.allCases.sorted().map { "\($0.rawValue)=\(classCounts[$0, default: 0])" }.joined(separator: " "))
		report.append("rejections " + GraphFuzzerReleaseRejection.allCases.map { "\($0.rawValue)=\(rejectionCounts[$0, default: 0])" }.joined(separator: " "))
		report.append("annotations " + GraphFuzzerReleaseAnnotation.allCases.map { "\($0.rawValue)=\(annotationCounts[$0, default: 0])" }.joined(separator: " "))
		report.append("probes roots=\(rootProbeCount) mocks=\(mockProbeCount)")
		report.append("skips " + GraphFuzzerReleaseProbeSkip.allCases.map { "\($0.rawValue)=\(skipCounts[$0, default: 0])" }.joined(separator: " "))
		report.append("compared count=\(comparedSeedCount) sum=\(comparedSeedSum.value)")
		report.append("cpu wall=\(Int(Date().timeIntervalSince(start).rounded()))")
		report.append("completed \(verdicts.count)")
		if verdicts.count != configuration.seeds.count {
			reportProblem("Release acceptance judged \(verdicts.count) of \(configuration.seeds.count) seeds.")
		}
	}

	// MARK: Helpers

	/// A type whose mock requires two values of one type.
	private static let fixtureOfMockWithTwoRequiredValues = GraphFuzzerFixture(seed: 9_001, swiftFileContent: [
		"""
		@Instantiable(generateMock: true)
		public final class S9001_Screen: Instantiable {
			public init(first: String, second: String) {
				self.first = first
				self.second = second
			}

			@Received let first: String
			@Received let second: String
		}
		""",
	])

	/// A type whose mock requires two numbers of one type, whose labels are of one length.
	private static func fixtureOfMockWithTwoRequiredValues(ofType type: String) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 9_002, swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class S9002_Screen: Instantiable {
				public init(count: \(type), other: \(type)) {
					self.count = count
					self.other = other
				}

				@Received let count: \(type)
				@Received let other: \(type)
			}
			""",
		])
	}

	/// The generated mock of that type, whose body hands the initializer `arguments`.
	private static func generatedMock(ofType type: String, passing arguments: String) -> [String: String] {
		["S9002_Screen+SafeDIMock.swift": """
		extension S9002_Screen {
			public static func mock(
				count: \(type),
				other: \(type)
			) -> S9002_Screen {
				S9002_Screen(\(arguments))
			}
		}
		"""]
	}

	/// The generated mock of that type, whose body hands the initializer `arguments`.
	private static func generatedMock(passing arguments: String) -> [String: String] {
		["S9001_Screen+SafeDIMock.swift": """
		extension S9001_Screen {
			public static func mock(
				first: String,
				second: String
			) -> S9001_Screen {
				S9001_Screen(\(arguments))
			}
		}
		"""]
	}

	/// Seeds of the seam and public mock corpora whose graphs are split across modules and accepted, so that a
	/// self-comparison runs every module's tool, compile and probes.
	private static let splitSeeds: [GraphFuzzerReleaseAcceptanceCorpus: [UInt64]] = [
		.seam: [18, 24],
		.publicMock: [0, 2],
		.loopMatrix: [187, 452],
		.crossModuleFilled: [40, 41],
		.crossModuleFills: [1, 12],
		.crossModuleConnect: [0, 5],
		.crossModuleAbove: [0, 1],
		.crossModuleOpenApp: [0, 1],
		.crossModuleTypes: [1, 279],
		.crossModuleManual: [288, 289],
		.crossModuleReceived: [3, 4],
		.crossModuleFormMock: [0, 1],
		.crossModuleLandings: [124, 125],
		.crossModuleFormerTests: [0, 1],
	]

	/// The listed issues of the generator's own checks that a run records.
	private final class RecordedCheckIssues: Sendable {
		init(listed: Set<CheckIssue>) {
			self.listed = listed
		}

		var recorded: Set<CheckIssue> {
			lock.withLock { unsafeRecorded }
		}

		/// Records the issue `comment` describes, and returns whether it is listed.
		func record(_ comment: String) -> Bool {
			guard let issue = CheckIssue(comment: comment), listed.contains(issue) else { return false }
			lock.withLock { _ = unsafeRecorded.insert(issue) }
			return true
		}

		private let listed: Set<CheckIssue>
		// An `NSLock` rather than a `Mutex`, which needs macOS 15: this target compiles for the package’s `platforms`.
		private let lock = NSLock()
		nonisolated(unsafe) private var unsafeRecorded = Set<CheckIssue>()
	}

	/// An error of an older release's tool about `capture`.
	private static func refusal(of capture: GraphFuzzerRefusedLazyCapture) -> String {
		"/scratch/Fixture/App.swift:36:2: error: @Received property `\(capture.label): \(capture.instanceTypeName)` cannot be received inside a `@Sendable` function, \(capture.olderReleaseErrorText) on `Root`"
	}

	/// A run whose generated code does not compile for `capture`.
	private static func runCapturing(_ capture: GraphFuzzerRefusedLazyCapture) -> GraphFuzzerReleaseRun {
		.compiledRun(exitCode: 1, stderr: "/scratch/Generated/Root+SafeDI.swift:9:4: error: \(capture.compilerErrorText)")
	}

	private static func problem(of capture: GraphFuzzerRefusedLazyCapture, verdictClass: String) -> String {
		"Seed \(capture.seed) captures `\(capture.label)` in a `@Sendable` closure, which the base corpus accepts only while the older release refuses the graph for it, but the older release does not (class \(verdictClass)). Remove it from `GraphFuzzerRefusedLazyCapture.baseCorpusCaptures`."
	}

	/// The verdict on a graph from what each release did with it, before values.
	private static func verdict(older: GraphFuzzerReleaseRun, current: GraphFuzzerReleaseRun) throws -> GraphFuzzerReleaseVerdict {
		switch GraphFuzzerReleaseAcceptance.classify(older: older, current: current, probes: noProbes) {
		case let .decided(verdict):
			verdict
		case .comparesValues:
			throw GraphFuzzerInfrastructureError(description: "Both releases build the graph.")
		}
	}

	private static func noProbes(_: [String: String]) -> [DifferentialValueProbe] {
		[]
	}
}

/// The long run's configuration, from the environment `graph-fuzzer.yml`'s release acceptance shards set.
struct ReleaseAcceptanceLongRunConfiguration {
	struct Problem: Error, CustomStringConvertible {
		let description: String
	}

	let release: GraphFuzzerRelease
	let corpus: GraphFuzzerReleaseAcceptanceCorpus
	let seeds: Range<UInt64>
	let reportPath: String

	/// Whether the run is requested: `SAFEDI_RELEASE_ACCEPTANCE_RELEASE` names the older release.
	static var isRequested: Bool {
		ProcessInfo.processInfo.environment["SAFEDI_RELEASE_ACCEPTANCE_RELEASE"] != nil
	}

	/// The configuration a requested run reads, or the problem that keeps it from running: `SAFEDI_RELEASE_ACCEPTANCE_TOOL`
	/// (the older release's built `SafeDITool`), `SAFEDI_RELEASE_ACCEPTANCE_MACROS_TOOL` (its `SafeDIMacros-tool`),
	/// `SAFEDI_RELEASE_ACCEPTANCE_RUNTIME_SOURCES` (its `Sources/SafeDI`) and `SAFEDI_RELEASE_ACCEPTANCE_REPORT` must
	/// each be set and exist (the report's directory, for the report); `SAFEDI_RELEASE_ACCEPTANCE_CORPUS`, when set, names
	/// the corpus (`base`, `base-large`, `seam`, `public-mock`, `loop-matrix`, `cross-module-filled`, `cross-module-fills`, `cross-module-connect` or any other raw value of `GraphFuzzerReleaseAcceptanceCorpus`; `base` when unset); `SAFEDI_RELEASE_ACCEPTANCE_SHARD`,
	/// when set to `<index>/<count>`, runs only that shard of the corpus's seeds; `SAFEDI_RELEASE_ACCEPTANCE_STARTING_SEED`,
	/// when set, starts a drawn corpus's seeds there rather than at 0, so that a release cut judges seeds no run judged
	/// before, where a pull request judges the corpus's own.
	static var current: Result<ReleaseAcceptanceLongRunConfiguration, Problem> {
		let environment = ProcessInfo.processInfo.environment
		var problems = [String]()
		func existingPath(_ name: String, isDirectory: Bool = false) -> URL? {
			guard let path = environment[name], !path.isEmpty else {
				problems.append("\(name) is not set.")
				return nil
			}
			var isActuallyDirectory: ObjCBool = false
			guard FileManager.default.fileExists(atPath: path, isDirectory: &isActuallyDirectory), isActuallyDirectory.boolValue == isDirectory else {
				problems.append("\(name) names no \(isDirectory ? "directory" : "file") at \(path).")
				return nil
			}
			return URL(fileURLWithPath: path)
		}
		let name = environment["SAFEDI_RELEASE_ACCEPTANCE_RELEASE"] ?? ""
		if name.isEmpty {
			problems.append("SAFEDI_RELEASE_ACCEPTANCE_RELEASE must name the older release.")
		}
		let tool = existingPath("SAFEDI_RELEASE_ACCEPTANCE_TOOL")
		let macrosTool = existingPath("SAFEDI_RELEASE_ACCEPTANCE_MACROS_TOOL")
		let runtimeSources = existingPath("SAFEDI_RELEASE_ACCEPTANCE_RUNTIME_SOURCES", isDirectory: true)
		let reportPath = environment["SAFEDI_RELEASE_ACCEPTANCE_REPORT"] ?? ""
		if reportPath.isEmpty || !FileManager.default.fileExists(atPath: URL(fileURLWithPath: reportPath).deletingLastPathComponent().path) {
			problems.append("SAFEDI_RELEASE_ACCEPTANCE_REPORT must name a file in a directory that exists.")
		}
		var corpus = GraphFuzzerReleaseAcceptanceCorpus.base
		if let corpusName = environment["SAFEDI_RELEASE_ACCEPTANCE_CORPUS"], !corpusName.isEmpty {
			if let namedCorpus = GraphFuzzerReleaseAcceptanceCorpus(rawValue: corpusName) {
				corpus = namedCorpus
			} else {
				problems.append("SAFEDI_RELEASE_ACCEPTANCE_CORPUS must be one of \(GraphFuzzerReleaseAcceptanceCorpus.allCases.map(\.rawValue).joined(separator: ", ")).")
			}
		}
		let corpusSeedCount = seedCount(of: corpus)
		var startingSeed = UInt64(0)
		// The loop matrix lists its graphs, so a release cut judges the same ones a pull request does.
		if let startingSeedDescription = environment["SAFEDI_RELEASE_ACCEPTANCE_STARTING_SEED"], !startingSeedDescription.isEmpty, GraphFuzzerReleaseAcceptanceCorpus.drawnCorpora.contains(corpus) {
			if let namedStartingSeed = UInt64(startingSeedDescription), namedStartingSeed <= UInt64.max - UInt64(corpusSeedCount) {
				startingSeed = namedStartingSeed
			} else {
				problems.append("SAFEDI_RELEASE_ACCEPTANCE_STARTING_SEED must be a seed from which the corpus's \(corpusSeedCount) seeds fit.")
			}
		}
		var seeds = startingSeed..<(startingSeed + UInt64(corpusSeedCount))
		// A pull request judges the first graphs of a cross-module matrix family, which hold every pair of its values; a release,
		// with `SAFEDI_RELEASE_ACCEPTANCE_WHOLE_LIST` set to 1, every graph.
		if environment["SAFEDI_RELEASE_ACCEPTANCE_WHOLE_LIST"] != "1" {
			if let family = corpus.crossModuleFamily {
				seeds = 0..<UInt64(GraphFuzzerCrossModuleMatrix.pullRequestGraphCount(of: family))
			} else if let listedSet = corpus.listedSet {
				seeds = 0..<UInt64(listedSet.pullRequestGraphCount)
			}
		}
		if let shardDescription = environment["SAFEDI_RELEASE_ACCEPTANCE_SHARD"] {
			let parts = shardDescription.split(separator: "/", omittingEmptySubsequences: false).map { Int($0) }
			if parts.count == 2, let index = parts[0], let count = parts[1], let shard = GraphFuzzerLongRunConfiguration.shard(index, of: count, startingSeed: seeds.lowerBound, iterations: seeds.count), shard.iterations > 0 {
				seeds = shard.startingSeed..<(shard.startingSeed + UInt64(shard.iterations))
			} else {
				problems.append("SAFEDI_RELEASE_ACCEPTANCE_SHARD must be `<index>/<count>` naming a shard with at least one seed.")
			}
		}
		guard problems.isEmpty, let tool, let macrosTool, let runtimeSources else {
			return .failure(Problem(description: problems.joined(separator: "\n")))
		}
		return .success(ReleaseAcceptanceLongRunConfiguration(
			release: GraphFuzzerRelease(
				name: name,
				tool: .executable(tool),
				runtimeSource: DifferentialValueRuntimeSource(runtimeSourcesDirectory: runtimeSources, macrosToolPath: macrosTool),
			),
			corpus: corpus,
			seeds: seeds,
			reportPath: reportPath,
		))
	}

	/// The number of seeds of `corpus`, as the graph fuzzer's long run judges it, or of graphs the loop matrix lists.
	static func seedCount(of corpus: GraphFuzzerReleaseAcceptanceCorpus) -> Int {
		switch corpus {
		case .base, .baseLarge:
			SafeDIToolGraphFuzzerTests.corpusSeedCount
		case .seam:
			SafeDIToolGraphFuzzerTests.seamCorpusSeedCount
		case .publicMock:
			SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount
		case .loopMatrix:
			GraphFuzzerLoopMatrix.graphs.count
		case .crossModuleFilled:
			GraphFuzzerCrossModuleMatrix.graphs(of: .filled).count
		case .crossModuleFills:
			GraphFuzzerCrossModuleMatrix.graphs(of: .fills).count
		case .crossModuleConnect:
			GraphFuzzerCrossModuleListedSet.connect.graphCount
		case .crossModuleAbove:
			GraphFuzzerCrossModuleListedSet.above.graphCount
		case .crossModuleOpenApp:
			GraphFuzzerCrossModuleListedSet.openApp.graphCount
		case .crossModuleTypes:
			GraphFuzzerCrossModuleListedSet.types.graphCount
		case .crossModuleManual:
			GraphFuzzerCrossModuleListedSet.manual.graphCount
		case .crossModuleClosures:
			GraphFuzzerCrossModuleListedSet.closures.graphCount
		case .crossModuleReentry:
			GraphFuzzerCrossModuleListedSet.reentry.graphCount
		case .crossModuleReceived:
			GraphFuzzerCrossModuleListedSet.received.graphCount
		case .crossModuleFormMock:
			GraphFuzzerCrossModuleListedSet.formMock.graphCount
		case .crossModuleLandings:
			GraphFuzzerCrossModuleListedSet.landings.graphCount
		case .crossModuleFormerTests:
			GraphFuzzerCrossModuleListedSet.formerTests.graphCount
		}
	}
}

extension GraphFuzzerReleaseRun {
	/// A run whose tool reported an error.
	fileprivate static let rejectedRun = GraphFuzzerReleaseRun(outcome: .rejected(diagnostics: "error: Dependency cycle detected"))

	/// A run whose tool crashed.
	fileprivate static let trappedRun = GraphFuzzerReleaseRun(outcome: .trapped(description: GraphFuzzerToolTrap(signal: 4).description))

	/// A run whose tool accepted the graph and whose compile reported nothing.
	fileprivate static func cleanRun(generatedFiles: [String: String] = [:]) -> GraphFuzzerReleaseRun {
		compiledRun(generatedFiles: generatedFiles, stderr: "")
	}

	/// A run whose tool accepted the graph and whose compile reported `stderr`.
	fileprivate static func compiledRun(generatedFiles: [String: String] = [:], exitCode: Int32 = 0, stderr: String) -> GraphFuzzerReleaseRun {
		GraphFuzzerReleaseRun(outcome: .compiled(generatedFiles: generatedFiles, toolWarnings: [], compilation: GraphFuzzerReleaseCompilation(exitCode: exitCode, stderr: stderr)))
	}
}
