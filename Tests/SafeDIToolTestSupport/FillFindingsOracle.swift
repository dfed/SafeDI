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

/// Compares, for every root whose generator tree is built, the fill findings its world answers with those its tree
/// reports (`FillFindingsObservation`), for the kinds the world answers (`FillFindingsComparison.answeredKindNames`):
/// the same findings, printing the same diagnostics, in the same order. The comparison is made before the tree's check
/// throws, so every test that expects a fill finding is a case. A finding of a kind the world does not answer yet is the
/// tree's alone. A run that sets `SAFEDI_FILL_FINDINGS_LOG` to a file appends a line to it for each finding of each
/// root, with its kind and which side reports it, a line for each root saying whether its world answered or declined it,
/// why, and in which test, from which a sweep counts the kinds and the declines a corpus reaches, and a line for each root
/// whose calls' fills are hidden anything by re-entering calls, with how many calls each side finds. A world that declines
/// a root (`FillFindingsComparison.declined`) is not compared for its findings; its hidings of re-entering calls are
/// compared whatever it answers.
enum FillFindingsOracle {
	/// Runs `operation` while comparing the fill findings of every root it makes, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each root whose world and tree disagree.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (FillFindingsComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (comparisons, continuation) = AsyncStream.makeStream(of: FillFindingsComparison.self)
		// A run that throws is compared too: the comparisons are made before any fill finding is thrown.
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(FillFindingsObservation.$observer.withValue(TaskLocalFunction { comparison in
				continuation.yield(comparison)
				enclosingObserver?(comparison)
			}) {
				try await operation()
			})
		} catch {
			result = .failure(error)
		}
		continuation.finish()
		for await comparison in comparisons {
			if let path = ProcessInfo.processInfo.environment["SAFEDI_FILL_FINDINGS_LOG"], !path.isEmpty {
				for finding in comparison.tree {
					TypeFactsChecks.append("fill finding tree \(finding.kindName) \(comparison.root)\n", toFileAt: path)
				}
				for finding in comparison.facts {
					TypeFactsChecks.append("fill finding facts \(finding.kindName) \(comparison.root)\n", toFileAt: path)
				}
				// Each root's outcome, with the test that made it, so a sweep names the tests that reach each decline.
				TypeFactsChecks.append("fill finding \(comparison.declined.map { "declined (\($0))" } ?? "answered") \(comparison.root) in \(Test.current?.name ?? "no test")\n", toFileAt: path)
				if !comparison.treeReentryHidings.isEmpty || !comparison.factsReentryHidings.isEmpty {
					TypeFactsChecks.append("fill reentry hidings tree \(comparison.treeReentryHidings.count) facts \(comparison.factsReentryHidings.count) \(comparison.root)\n", toFileAt: path)
					for block in comparison.factsReentryHidings where block.hasSuffix(declinedReentryHidingsSuffix) {
						TypeFactsChecks.append("fill reentry hidings declined \(block.prefix { $0 != "\n" }) \(comparison.root) in \(Test.current?.name ?? "no test")\n", toFileAt: path)
					}
				}
			}
			for issue in issues(of: comparison) {
				Issue.record(Comment(rawValue: issue))
			}
		}
		return try result.get()
	}

	/// What is wrong with `comparison`: the world reports a finding of a kind it does not answer, or its findings of the
	/// kinds it answers are not the tree's.
	/// How the world's projection ends the block of a call it declines (`TypeFactsGraph.projectedFillReentryHidings`).
	static let declinedReentryHidingsSuffix = "\n  closes a cycle on some paths only"

	static func issues(of comparison: FillFindingsComparison) -> [String] {
		var issues = [String]()
		// The hidings of re-entering calls are compared whether the world answers the findings or not.
		// A call whose fills close a cycle on some paths only is declined by the world: its block is the decline, and the
		// tree's block of the same call is not compared.
		let declinedHeaders = Set(comparison.factsReentryHidings.compactMap { block in
			block.hasSuffix(declinedReentryHidingsSuffix) ? String(block.dropLast(declinedReentryHidingsSuffix.count)) : nil
		})
		func header(of block: String) -> String {
			String(block.prefix { $0 != "\n" })
		}
		let treeHidings = comparison.treeReentryHidings.filter { !declinedHeaders.contains(header(of: $0)) }
		let factsHidings = comparison.factsReentryHidings.filter { !declinedHeaders.contains(header(of: $0)) }
		if treeHidings != factsHidings {
			let lines = ["The world of \(comparison.root) answers other hidings of re-entering calls than its tree finds.", "tree:"] + treeHidings + ["world:"] + factsHidings
			issues.append(lines.joined(separator: "\n"))
		}
		// A world that declines a root answers no findings to compare: its reason is logged, and no root declines at the cut.
		guard comparison.declined == nil else { return issues }
		let answered = Set(comparison.answeredKindNames)
		let unanswered = comparison.facts.filter { !answered.contains($0.kindName) }
		if !unanswered.isEmpty {
			issues.append("The world of \(comparison.root) reports fill findings of kinds it does not answer: \(unanswered.map(\.kindName))")
		}
		let tree = comparison.tree.filter { answered.contains($0.kindName) }
		let facts = comparison.facts.filter { answered.contains($0.kindName) }
		if tree != facts {
			var lines = ["The world of \(comparison.root) answers other fill findings than its tree reports.", "tree:"]
			lines += tree.map { "\($0.kindName): \($0.diagnostics.joined(separator: "\n"))" }
			lines.append("world:")
			lines += facts.map { "\($0.kindName): \($0.diagnostics.joined(separator: "\n"))" }
			issues.append(lines.joined(separator: "\n"))
		}
		return issues
	}
}
