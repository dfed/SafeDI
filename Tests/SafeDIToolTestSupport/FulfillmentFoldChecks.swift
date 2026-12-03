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

import SafeDICore
import Testing

/// The check both test executors run on every validation of every graph they generate: the fold over the facts of each
/// type errs one way only. It may send trees that pass to the walk of every route, and must never find no route that may
/// fail in trees that walk rejects (`ValidationWalkObservation.foldComparison`, which makes the walk run either way).
enum FulfillmentFoldChecks {
	/// Whether the executors compare the fold with the walk, which makes the walk run on every graph. `false` only where
	/// a test counts what the tool does by itself: the walk then runs only where the fold finds a route that may fail.
	@TaskLocal static var comparesFoldWithWalk = true

	/// What the executors set as `ValidationWalkObservation.foldComparison`: the check below, or nothing where a test
	/// turned the comparison off.
	static func comparison(handingOn enclosingObserver: TaskLocalFunction<@Sendable (FulfillmentFoldComparison) -> Void>?) -> TaskLocalFunction<@Sendable (FulfillmentFoldComparison) -> Void>? {
		comparesFoldWithWalk ? recordingClearedRejections(handingOn: enclosingObserver) : nil
	}

	/// Runs `body` with the executors' four checks of the fold: the one below, as `ValidationWalkObservation.foldComparison`,
	/// and, as `ValidationWalkObservation.receivedCycleFactsComparison`, that a fold reading a scope map's facts read once
	/// from its frozen records (production's map, and each mock scope map) answers what a fold folding the map's scopes
	/// itself answers, and, as `ValidationWalkObservation.readsFromAboveComparison`,
	/// that the fold of what a validated record's tree reads from above misses no read, in no form, that a walk finds, and, as
	/// `ValidationWalkObservation.childrenRequiringEachOtherComparison`, that production's check of children that require one
	/// another reports reading the column the freeze folded what it reports reading the scopes.
	/// The two nested async `withValue` calls stay out of line and unoptimized: Swift 6.2.4's release builds on Linux abort
	/// in `swift_task_dealloc` ("freed pointer was not the last allocation") where such calls are inlined into the caller's
	/// frame (graph-fuzzer.yml run 46279045661).
	@inline(never) @_optimize(none)
	static func comparing<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		try await ValidationWalkObservation.$foldComparison.withValue(comparison(handingOn: ValidationWalkObservation.foldComparison)) {
			try await ValidationWalkObservation.$receivedCycleFactsComparison.withValue(recordingFactsDifferences(handingOn: ValidationWalkObservation.receivedCycleFactsComparison)) {
				try await ValidationWalkObservation.$readsFromAboveComparison.withValue(recordingMissingReads(handingOn: ValidationWalkObservation.readsFromAboveComparison)) {
					try await ValidationWalkObservation.$childrenRequiringEachOtherComparison.withValue(recordingChildrenCheckDifferences(handingOn: ValidationWalkObservation.childrenRequiringEachOtherComparison)) {
						try await body()
					}
				}
			}
		}
	}

	/// An observer that records an issue for each validation whose fold read a mock scope map's shared facts and answered
	/// otherwise than a fold that folds the map itself, then hands the comparison to `enclosingObserver`.
	static func recordingFactsDifferences(handingOn enclosingObserver: TaskLocalFunction<@Sendable (ReceivedCycleFactsComparison) -> Void>?) -> TaskLocalFunction<@Sendable (ReceivedCycleFactsComparison) -> Void> {
		TaskLocalFunction { comparison in
			if comparison.routeReadingSharedFacts != comparison.routeFoldingItsOwnFacts {
				Issue.record(Comment(rawValue: "The fold reading the scope map’s facts read from its frozen records found \(comparison.routeReadingSharedFacts ?? "no route") that may fail, where the fold folding them itself found \(comparison.routeFoldingItsOwnFacts ?? "no route")"))
			}
			enclosingObserver?(comparison)
		}
	}

	/// An observer that records an issue for each validation of production trees whose check of children that require one
	/// another reported, reading the records, otherwise than it reports reading the scopes, then hands the comparison to
	/// `enclosingObserver`.
	static func recordingChildrenCheckDifferences(handingOn enclosingObserver: TaskLocalFunction<@Sendable (ChildrenRequiringEachOtherComparison) -> Void>?) -> TaskLocalFunction<@Sendable (ChildrenRequiringEachOtherComparison) -> Void> {
		TaskLocalFunction { comparison in
			if comparison.readingRecords != comparison.readingScopes {
				Issue.record(Comment(rawValue: "Production’s check of children that require one another reported, reading the column the freeze folded, \(comparison.readingRecords ?? "nothing"), where reading the scopes it reports \(comparison.readingScopes ?? "nothing")"))
			}
			enclosingObserver?(comparison)
		}
	}

	/// An observer that records an issue for each record whose fold of reads from above misses a read, label and forms, that
	/// a walk of its tree finds, then hands the comparison to `enclosingObserver`. The fold may hold more, on a cycle.
	static func recordingMissingReads(handingOn enclosingObserver: TaskLocalFunction<@Sendable (ReadsFromAboveComparison) -> Void>?) -> TaskLocalFunction<@Sendable (ReadsFromAboveComparison) -> Void> {
		TaskLocalFunction { comparison in
			let missingReads = Set(comparison.walked).subtracting(comparison.folded)
			if !missingReads.isEmpty {
				Issue.record(Comment(rawValue: "The fold of what the tree of \(comparison.type) reads from above misses \(missingReads.sorted().joined(separator: "; "))"))
			}
			enclosingObserver?(comparison)
		}
	}

	/// An observer that records an issue for each validation whose trees the walk rejected where the fold found no route
	/// that may fail, then hands the comparison to `enclosingObserver`.
	static func recordingClearedRejections(handingOn enclosingObserver: TaskLocalFunction<@Sendable (FulfillmentFoldComparison) -> Void>?) -> TaskLocalFunction<@Sendable (FulfillmentFoldComparison) -> Void> {
		TaskLocalFunction { comparison in
			if comparison.walkRejected, comparison.routeThatMayFail == nil {
				Issue.record("The fold over the facts of each type found no route that may fail in trees the walk of every route rejects.")
			}
			enclosingObserver?(comparison)
		}
	}
}
