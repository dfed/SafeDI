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

/// The check of a call's names for its fills' and dispatchers' functions (`FillNamesObservation`), on every test and
/// fuzzer graph: made from the call's fills and dispatchers alone, they must be the names the call claims.
enum FillNamesChecks {
	static func checking<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (FillNamesObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async rethrows -> Result {
		try await FillNamesObservation.$observer.withValue(TaskLocalFunction { names in
			if names.fromRecords != names.claimed {
				Issue.record(Comment(rawValue: "A call’s records name its fills and dispatchers \(names.fromRecords) where the call claims \(names.claimed)"))
			}
			enclosingObserver?(names)
		}) {
			try await operation()
		}
	}
}
