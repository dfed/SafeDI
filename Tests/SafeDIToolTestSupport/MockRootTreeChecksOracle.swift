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
import SafeDICore
import Testing

/// The oracle of a mock root's tree checks read from its scopes (`MockRootTreeChecks`): a check the scopes say needs no
/// tree must find nothing in the tree (`MockRootTreeChecksObservation.comparesTree`), and the root's world must find a
/// `Sendable` capture wherever the tree does, and may hold a label no one parameter of a cycle's function can pass
/// wherever the tree reports one, on every test graph. A question the module's fold clears without the world
/// (`TypeFactsWorldAnswersFold`) must be one the world answers no to (`MockRootTreeChecksObservation.comparesFold`), each
/// time a root's world is asked, and a `Sendable` capture it clears one the tree does not find: a fold that clears more
/// would leave out a check that finds something. It also compares
/// each mock root's cycle validation, which walks its records and skips the subtrees that close no cycle
/// (`MockRootCycleSubtrees`), with the whole walk of its scope, and the reach of unpassable cycle labels read from the
/// folded subtrees with the walk of its scope (`MockRootCycleValidationObservation`).
///
/// The world's capture check refuses the world, which then keeps its tree, so it need only be safe: a capture only the
/// world finds costs the tree and is no issue. A run that sets `SAFEDI_SENDABLE_CAPTURE_LOG` to a file appends a line to
/// it for each root, with what its world and its tree find, from which a sweep counts the roots only the world finds a
/// capture in down, and a line for each time a root's world is asked, with what the fold clears and what the world
/// finds, from which a census counts the roots the fold answers without the world.
enum MockRootTreeChecksOracle {
	/// Runs `operation` while comparing the tree checks of every mock root it makes, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each check the scopes left out that finds something in the tree,
	/// for each root whose tree finds a `Sendable` capture or an unpassable cycle label its world misses, and for each root whose world's check did
	/// not run.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (MockRootTreeChecksComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootTreeChecksComparison.self)
		let (foldComparisons, foldContinuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		let enclosingFoldObserver = MockRootTreeChecksObservation.comparesFold
		let (cycleValidations, cycleValidationContinuation) = AsyncStream.makeStream(of: MockRootCycleValidationComparison.self)
		// A run that throws is compared too: the comparisons are made before any mock root's tree is validated.
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { comparison in
				continuation.yield(comparison)
				enclosingObserver?(comparison)
			}) {
				try await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { comparison in
					foldContinuation.yield(comparison)
					enclosingFoldObserver?(comparison)
				}) {
					try await MockRootCycleValidationObservation.$comparesWholeWalk.withValue(TaskLocalFunction { cycleValidationContinuation.yield($0) }) {
						// Every root's fill findings are compared in the same run (`FillFindingsOracle`), which both test executors
						// reach through this call.
						try await FillFindingsOracle.comparing(handingOn: FillFindingsObservation.observer) {
							try await operation()
						}
					}
				}
			})
		} catch {
			result = .failure(error)
		}
		continuation.finish()
		foldContinuation.finish()
		cycleValidationContinuation.finish()
		// The cycle validation that walks the records and skips the subtrees closing no cycle reports what the whole walk of
		// the scope does, asking only about records a mock root's walk can reach, and the reach read from the folded subtrees
		// answers as the walk of the scope.
		for await cycleValidation in cycleValidations {
			if cycleValidation.skippingWalkError != cycleValidation.wholeWalkError {
				Issue.record(Comment(rawValue: """
				The cycle validation of the mock of \(cycleValidation.root) skipping subtrees reports \(cycleValidation.skippingWalkError ?? "nothing"), \
				where the whole walk reports \(cycleValidation.wholeWalkError ?? "nothing")
				"""))
			}
			if let recordsAskedOutsideReach = cycleValidation.recordsAskedOutsideReach, recordsAskedOutsideReach > 0 {
				Issue.record(Comment(rawValue: "The cycle validation of the mock of \(cycleValidation.root) asked about \(recordsAskedOutsideReach) records no mock root’s walk can reach, whose subtrees the module decided nothing of"))
			}
			if cycleValidation.foldedCycleLabelReach != cycleValidation.walkedCycleLabelReach {
				Issue.record(Comment(rawValue: "The folded subtrees of the mock of \(cycleValidation.root) say its tree \(cycleValidation.foldedCycleLabelReach.map { $0 ? "can" : "cannot" } ?? "is not asked whether it can") hold an unpassable cycle label, where the walk of its scope says it \(cycleValidation.walkedCycleLabelReach.map { $0 ? "can" : "cannot" } ?? "is not asked")"))
			}
		}
		var treeComparisons = [MockRootTreeChecksComparison]()
		for await comparison in comparisons {
			treeComparisons.append(comparison)
		}
		// The fold judges reads the world over-refuses (a read only if available that a later call answers, which the
		// world judges through the first caller), so a capture the fold clears must be one the tree does not find; a cycle
		// label it clears, one the world answers no to. A label the world's facts find must pass every gate before them:
		// the root's scopes, the fold and the world's own.
		let rootsWhoseTreeFindsCapture = Set(treeComparisons.filter(\.sendableCaptureFinding.tree).map(\.root))
		// A root's world is asked again where an answer depends on what only a later step knows: a public mock left unbuilt
		// is asked first without the wrappers it takes, whose instances its tree reads, and again with them
		// (`DependencyTreeGenerator.publicMockWorldFindsCaptureOfWrapperParameter`), and the later answer decides. So each
		// root's last answer is judged.
		var lastFoldComparisonByRoot = [String: MockRootWorldAnswersFoldComparison]()
		var rootsInOrderAsked = [String]()
		for await comparison in foldComparisons {
			if lastFoldComparisonByRoot.updateValue(comparison, forKey: comparison.root) == nil {
				rootsInOrderAsked.append(comparison.root)
			}
		}
		for comparison in rootsInOrderAsked.compactMap({ lastFoldComparisonByRoot[$0] }) {
			if let path = ProcessInfo.processInfo.environment["SAFEDI_SENDABLE_CAPTURE_LOG"], !path.isEmpty {
				TypeFactsChecks.append("world answers fold: scopes ask \(comparison.scopesAsk.sendableCapture ? "capture" : "-") \(comparison.scopesAsk.cycleLabel ? "cycle" : "-"), sendable capture \(comparison.sendableCapture.foldClears ? "cleared" : "open") world: \(comparison.sendableCapture.worldFinds.map(String.init) ?? "unasked"), cycle label \(comparison.cycleLabel.foldClears ? "cleared" : "open") world: \(comparison.cycleLabel.worldFinds.map(String.init) ?? "unasked") \(comparison.root)\n", toFileAt: path)
			}
			if comparison.sendableCapture.foldClears, rootsWhoseTreeFindsCapture.contains(comparison.root) {
				Issue.record(Comment(rawValue: "The fold clears the Sendable capture check of the mock of \(comparison.root), whose tree finds a capture"))
			}
			if comparison.cycleLabel.foldClears, comparison.cycleLabel.worldFinds == true {
				Issue.record(Comment(rawValue: "The fold clears the cycle label check of the mock of \(comparison.root), whose world may hold an unpassable label"))
			}
			if comparison.cycleLabel.factsFind, !comparison.scopesAsk.cycleLabel || comparison.cycleLabel.foldClears || comparison.cycleLabel.worldFinds != true {
				Issue.record(Comment(rawValue: "The facts of the world of the mock of \(comparison.root) find a label no one parameter can pass that a gate before them leaves out: scopes ask \(comparison.scopesAsk.cycleLabel), fold clears \(comparison.cycleLabel.foldClears), world may hold \(comparison.cycleLabel.worldFinds.map(String.init) ?? "unasked")"))
			}
		}
		for comparison in treeComparisons {
			if let path = ProcessInfo.processInfo.environment["SAFEDI_SENDABLE_CAPTURE_LOG"], !path.isEmpty {
				TypeFactsChecks.append("sendable capture world: \(comparison.sendableCaptureFinding.world.map(String.init) ?? "unchecked") tree: \(comparison.sendableCaptureFinding.tree) \(comparison.root)\n", toFileAt: path)
			}
			switch (world: comparison.sendableCaptureFinding.world, tree: comparison.sendableCaptureFinding.tree) {
			case (world: nil, tree: _):
				Issue.record(Comment(rawValue: "The world of the mock of \(comparison.root) was not checked for a Sendable capture"))
			case (world: false, tree: true):
				Issue.record(Comment(rawValue: "The tree of the mock of \(comparison.root) finds a Sendable capture its world misses"))
			case (world: true, tree: false), (world: true, tree: true), (world: false, tree: false):
				break
			}
			guard !comparison.findingInTreeWithoutNeed.isEmpty else { continue }
			Issue.record(Comment(rawValue: """
			The scopes of the mock of \(comparison.root) said these checks need no tree, but each finds something in it: \
			\(comparison.findingInTreeWithoutNeed.map(\.rawValue).sorted())
			"""))
		}
		return try result.get()
	}
}
