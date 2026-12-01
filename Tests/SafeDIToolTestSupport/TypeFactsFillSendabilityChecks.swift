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

/// Checks that each call a world serves from its record's row of fill sendability (`TypeFactsFillSendability.RecordRow`)
/// gives each fill the entry the fold of the same world with no call served gives it, and leaves the node column as that
/// fold does (`TypeFactsFillSendabilityObservation`).
enum TypeFactsFillSendabilityChecks {
	/// Runs `operation`, recording an issue for each world whose rows differ from its fold, and handing each observation to
	/// `enclosingObserver` too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsFillSendabilityObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await TypeFactsFillSendabilityObservation.$observer.withValue(TaskLocalFunction { observation in
			if !observation.differences.isEmpty {
				Issue.record(Comment(rawValue: """
				A world's fill sendability served from records' rows differs from its fold:
				\(observation.differences.joined(separator: "\n"))
				"""))
			}
			enclosingObserver?(observation)
		}) {
			try await operation()
		}
	}
}
