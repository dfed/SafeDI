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

/// The oracle of a mock root's world answers (`MockRootTreeChecks`): every root's world is checked for a `Sendable`
/// capture (`MockRootTreeChecksObservation.reportsChecks`), and a cycle label the module's fold clears without the world
/// (`TypeFactsWorldAnswersFold`) must be one the world answers no to (`MockRootTreeChecksObservation.comparesFold`), each
/// time a root's world is asked: a fold that clears more would leave out a check that finds something. A `Sendable`
/// capture the world or the fold misses is a mock that does not compile, which the compile checks of every test's
/// generated mocks report. It also compares
/// each mock root's cycle validation, which walks its records and skips the subtrees that close no cycle
/// (`MockRootCycleSubtrees`), with the whole walk of its scope, and the reach of unpassable cycle labels read from the
/// folded subtrees with the walk of its scope (`MockRootCycleValidationObservation`).
///
/// A run that sets `SAFEDI_SENDABLE_CAPTURE_LOG` to a file appends a line to it for each root, with what its world finds,
/// and a line for each time a root's world is asked, with what the fold clears and what the world finds, from which a
/// census counts the roots the fold answers without the world.
enum MockRootTreeChecksOracle {
	/// Runs `operation` while reading the tree checks of every mock root it makes, handing each report to
	/// `enclosingObserver` too, and records an issue for each root whose world's check did not run, and for each cycle
	/// label the fold clears that the world may hold.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (MockRootTreeChecksReport) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (reports, continuation) = AsyncStream.makeStream(of: MockRootTreeChecksReport.self)
		let (foldComparisons, foldContinuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		let enclosingFoldObserver = MockRootTreeChecksObservation.comparesFold
		let (cycleValidations, cycleValidationContinuation) = AsyncStream.makeStream(of: MockRootCycleValidationComparison.self)
		let (mocksFromTypeBodies, mocksFromTypeBodiesContinuation) = AsyncStream.makeStream(of: String.self)
		// A run that throws is compared too: the comparisons are made before any mock root's tree is validated.
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(MockRootTreeChecksObservation.$reportsChecks.withValue(TaskLocalFunction { report in
				continuation.yield(report)
				enclosingObserver?(report)
			}) {
				try await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { comparison in
					foldContinuation.yield(comparison)
					enclosingFoldObserver?(comparison)
				}) {
					try await MockRootCycleValidationObservation.$comparesWholeWalk.withValue(TaskLocalFunction { cycleValidationContinuation.yield($0) }) {
						try await MockRootTreeChecksObservation.$observesMockFromTypeBodies.withValue(TaskLocalFunction { mocksFromTypeBodiesContinuation.yield($0) }) {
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
		mocksFromTypeBodiesContinuation.finish()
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
		// A capture the fold clears must be one the fold over the root's world does not find; a cycle label it clears, one
		// the world answers no to. A label the world's facts find must pass every gate before them: the root's scopes, the
		// fold and the world's own.
		// A root's world is asked again where an answer depends on what only a later step knows: a public mock left unbuilt
		// is asked first without the wrappers it takes, whose instances its tree reads, and again with them
		// (`DependencyTreeGenerator.instancesReadThroughWrapperParameters`), and the later answer decides. So each
		// root's last answer is judged.
		var lastFoldComparisonByRoot = [String: MockRootWorldAnswersFoldComparison]()
		var rootsInOrderAsked = [String]()
		for await comparison in foldComparisons {
			if lastFoldComparisonByRoot.updateValue(comparison, forKey: comparison.root) == nil {
				rootsInOrderAsked.append(comparison.root)
			}
		}
		// A mock written from its types' bodies reports the captures its bodies hold (`RootCaptures`), as a production root
		// does, and never reads the fold's answer. SafeDIToolMockSendableBuilderCaptureTests and
		// SafeDIToolMockGenerationErrorTests compare what it reports.
		let rootsFromTypeBodies = await mocksFromTypeBodies.reduce(into: Set<String>()) { $0.insert($1) }
		for comparison in rootsInOrderAsked.compactMap({ lastFoldComparisonByRoot[$0] }) {
			if let path = ProcessInfo.processInfo.environment["SAFEDI_SENDABLE_CAPTURE_LOG"], !path.isEmpty {
				TypeFactsChecks.append("world answers fold: scopes ask \(comparison.scopesAsk.sendableCapture ? "capture" : "-") \(comparison.scopesAsk.cycleLabel ? "cycle" : "-"), sendable capture \(comparison.sendableCapture.foldClears ? "cleared" : "open") world: \(comparison.sendableCapture.worldFinds.map(String.init) ?? "unasked"), cycle label \(comparison.cycleLabel.foldClears ? "cleared" : "open") world: \(comparison.cycleLabel.worldFinds.map(String.init) ?? "unasked") \(comparison.root)\n", toFileAt: path)
			}
			if !rootsFromTypeBodies.contains(comparison.root), comparison.sendableCapture.foldClears, comparison.sendableCapture.worldFinds == true {
				Issue.record(Comment(rawValue: "The fold clears the Sendable capture check of the mock of \(comparison.root), whose world finds a capture"))
			}
			if comparison.cycleLabel.foldClears, comparison.cycleLabel.worldFinds == true {
				Issue.record(Comment(rawValue: "The fold clears the cycle label check of the mock of \(comparison.root), whose world may hold an unpassable label"))
			}
			if comparison.cycleLabel.factsFind, !comparison.scopesAsk.cycleLabel || comparison.cycleLabel.foldClears || comparison.cycleLabel.worldFinds != true {
				Issue.record(Comment(rawValue: "The facts of the world of the mock of \(comparison.root) find a label no one parameter can pass that a gate before them leaves out: scopes ask \(comparison.scopesAsk.cycleLabel), fold clears \(comparison.cycleLabel.foldClears), world may hold \(comparison.cycleLabel.worldFinds.map(String.init) ?? "unasked")"))
			}
		}
		for await report in reports {
			if let path = ProcessInfo.processInfo.environment["SAFEDI_SENDABLE_CAPTURE_LOG"], !path.isEmpty {
				TypeFactsChecks.append("sendable capture world: \(report.worldFindsSendableCapture.map(String.init) ?? "unchecked") \(report.root)\n", toFileAt: path)
			}
			if report.worldFindsSendableCapture == nil {
				Issue.record(Comment(rawValue: "The world of the mock of \(report.root) was not checked for a Sendable capture"))
			}
		}
		return try result.get()
	}
}
