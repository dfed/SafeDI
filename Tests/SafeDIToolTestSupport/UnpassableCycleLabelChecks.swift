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

/// Checks, for every production root, that a root whose world finds a label no one parameter can pass is one the plan's
/// detector keeps per path: the detector may fire where the world finds nothing, never the other way. And, for every root
/// whose tree is built, that the parameters the facts find for each function a lazy cycle closes on are those the tree
/// declares, which the labels are found from.
enum UnpassableCycleLabelChecks {
	/// Runs `operation` while checking each root, handing each to `enclosingObserver` too, and records an issue for each
	/// root whose world finds a label the detector missed, or whose cycle functions' parameters the facts find otherwise;
	/// the facts' comparison is handed to the enclosing facts observer too.
	static func checking<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (_ root: String, _ detectorFires: Bool, _ worldReports: Bool) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await UnpassableCycleLabelObservation.$detectorObserver.withValue(TaskLocalFunction { root, detectorFires, worldReports in
			if worldReports, !detectorFires {
				Issue.record(Comment(rawValue: "The world of \(root) finds a label no one parameter can pass, which the plan’s detector does not keep per path."))
			}
			enclosingObserver?(root, detectorFires, worldReports)
		}) {
			let enclosingFactsObserver = UnpassableCycleLabelObservation.factsObserver
			return try await UnpassableCycleLabelObservation.$factsObserver.withValue(TaskLocalFunction { root, factsLabels, factsParameterLines, todaysTreeParameterLines in
				// A place's line names the members above it, which the facts keep only where a call beneath can close on them
				// and the tree keeps on every path, so the lines are compared without them.
				CheckKnownIssues.judge(root, of: .unpassableCycleLabels, kind: "CYCLE-FUNCTION-PARAMETERS", fails: withoutMembersAbove(factsParameterLines) != withoutMembersAbove(todaysTreeParameterLines), Comment(rawValue: "CYCLE-FUNCTION-PARAMETERS The facts of \(root) find \(factsParameterLines) where its tree declares \(todaysTreeParameterLines)."))
				enclosingFactsObserver?.function(root, factsLabels, factsParameterLines, todaysTreeParameterLines)
			}) {
				try await operation()
			}
		}
	}

	/// `lines` with the members above each place left out (` beneath [...]`), each distinct line once, sorted.
	private static func withoutMembersAbove(_ lines: [String]) -> [String] {
		Set(lines.map { line in
			guard let start = line.range(of: " beneath ["), let end = line.range(of: "] takes ", range: start.upperBound..<line.endIndex) else { return line }
			return String(line[..<start.lowerBound]) + " takes " + String(line[end.upperBound...])
		}).sorted()
	}
}
