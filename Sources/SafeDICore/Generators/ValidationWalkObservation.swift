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

/// What the walk that validates a module's trees did (`DependencyTreeGenerator.validatePropertiesAreFulfillable(onRootScopes:…)`),
/// handed to `observer`, which the tests set, never the tool.
public enum ValidationWalkObservation: Sendable {
	/// The walk validated a scope of a tree, along one path.
	case validatedScope
	/// The walk skipped a scope's subtree, since a walk of it along a path that gives it an equal context completed and found
	/// nothing (see `cycle-validation.md`, "Clean subtrees").
	case skippedCleanSubtree
	/// A scope's received properties were collected from those of the scopes it creates, along one path or in one pass
	/// over a cycle (`DependencyTreeGenerator.collectReceivedProperties`).
	case collectedReceivedPropertiesOfScope
	/// The walk built the key of a scope's subtree, to skip it or to remember its walk. A scope that reaches a cycle of
	/// instantiators stops being keyed after a run of keys no remembered walk equals.
	case keyedSubtree

	/// Called with what the walk did, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (ValidationWalkObservation) -> Void>?

	/// Whether the walk skips a subtree whose walk along an equal context completed and found nothing. `false` only where a
	/// test, or the graph fuzzer's oracle, compares what the walk reports with and without the skip.
	@TaskLocal public static var skipsCleanSubtrees = true

	/// Whether the received properties of the scopes of a cycle are completed in passes over the cycle, before any walk
	/// along its paths (see `cycle-generation.md`, "Walks"). `false` only where a test compares the two.
	@TaskLocal public static var completesReceivedPropertiesByComponent = true

	/// Called, when set, once per validation of a module's trees with what the fold over the facts of each type answered
	/// and what the walk of every route then found (`DependencyTreeGenerator.FulfillmentFold`). Setting it makes the walk
	/// run where the fold found no route that may fail, so a test holds the fold to its one-way error on every graph it
	/// generates; the tool never sets it.
	@TaskLocal public static var foldComparison: TaskLocalFunction<@Sendable (FulfillmentFoldComparison) -> Void>?

	/// Called, when set, once per validation that reads a scope map's facts read once from its frozen records
	/// (`FulfillmentFold.ReceivedCycleFacts`), production's or a mock scope map's, with what the fold answered reading them
	/// and what a fold that folds the map's scopes itself answers; the tool never sets it.
	@TaskLocal public static var receivedCycleFactsComparison: TaskLocalFunction<@Sendable (ReceivedCycleFactsComparison) -> Void>?

	/// Called, when set, once per validation of a module's production trees with what the check of children that require
	/// one another reported reading the records and the column the freeze folded (`FrozenReceivedProperties`), and what it
	/// reports reading the scopes; the tool never sets it.
	@TaskLocal public static var childrenRequiringEachOtherComparison: TaskLocalFunction<@Sendable (ChildrenRequiringEachOtherComparison) -> Void>?

	/// Called, when set, for each record whose tree a mock root's promoted trees reach after a validation passed it, with
	/// what the fold says the tree reads from above (`DependencyTreeGenerator.ReadsFromAboveFold`) and what a walk of each
	/// read up the tree finds; the tool never sets it.
	@TaskLocal public static var readsFromAboveComparison: TaskLocalFunction<@Sendable (ReadsFromAboveComparison) -> Void>?
}

/// What the fold of a record's reads from above answered, beside what a walk of each read up the record's tree finds. The
/// fold may hold more reads than the walk, on a cycle, and never fewer.
public struct ReadsFromAboveComparison: Sendable {
	/// The type of the record.
	public let type: String
	/// Each read the fold holds, as `label: forms`, sorted.
	public let folded: [String]
	/// Each read the walk finds, as `label: forms`, sorted.
	public let walked: [String]
}

/// What production's check of children that require one another reported reading the records and the column the freeze
/// folded, beside what it reports reading the scopes: each the error's text, or `nil` where the trees passed.
public struct ChildrenRequiringEachOtherComparison: Sendable {
	/// What the check reading the records reported.
	public let readingRecords: String?
	/// What the check reading the scopes reported.
	public let readingScopes: String?
}

/// What the fold over the facts of each type answered reading a mock scope map's facts folded once, beside what it answers
/// folding them itself.
public struct ReceivedCycleFactsComparison: Sendable {
	/// The judgement the fold reading the shared facts found some route may fail, by name, or `nil`.
	public let routeReadingSharedFacts: String?
	/// The judgement the fold that folds the map itself found some route may fail, by name, or `nil`.
	public let routeFoldingItsOwnFacts: String?
}

/// What the fold over the facts of each type answered for the trees of one validation, beside what the walk of their
/// routes found.
public struct FulfillmentFoldComparison: Sendable {
	/// The judgement the fold found some route may fail, by name, or `nil` where it found no route that may fail.
	public let routeThatMayFail: String?
	/// Whether the walk of every route rejected the trees.
	public let walkRejected: Bool
}
