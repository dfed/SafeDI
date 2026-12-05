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

/// The oracle of the tier omission errors written from facts: for every root the walk judges, the diagnostics the
/// findings from the root's world print (`TierOmissionsFromFacts`) must equal those the walk's findings print, on every
/// test and fuzzer graph, wherever facts judge the root.
enum TierOmissionsOracleChecks {
	/// Runs `operation` while comparing the tier omissions of every root it judges, handing each report to
	/// `enclosingObserver` too, and records an issue for each root whose two printings differ.
	/// A run that throws is compared too: the tier omission errors are among what it throws.
	static func comparing<Value>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (TierOmissionsOracleObservation.Report) -> Void>?, _ operation: () async throws -> Value) async throws -> Value {
		let (reports, continuation) = AsyncStream.makeStream(of: TierOmissionsOracleObservation.Report.self)
		let result: Result<Value, any Error>
		do {
			result = try await .success(TierOmissionsOracleObservation.$observer.withValue(TaskLocalFunction { report in
				continuation.yield(report)
				enclosingObserver?(report)
			}) {
				try await operation()
			})
		} catch {
			result = .failure(error)
		}
		continuation.finish()
		for await report in reports {
			guard let facts = report.facts, facts != report.walk else { continue }
			Issue.record(Comment(rawValue: """
			The \(report.kind.rawValue) omissions facts find of \(report.root) differ from the walk's:
			walk:
			\(report.walk.joined(separator: "\n"))
			facts:
			\(facts.joined(separator: "\n"))
			"""))
		}
		return try result.get()
	}
}
