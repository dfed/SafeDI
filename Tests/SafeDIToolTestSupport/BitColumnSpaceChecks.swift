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

/// Records an issue for each ID a row of a `BitColumnSpace` was handed that the space does not hold, and for each fold
/// handed rows whose columns are numbered otherwise than its own reads' (`BitColumnSpaceObservation`). Either would drop
/// or misplace a read without a sign, which only an oracle comparing values would catch, and only on a graph that shows
/// the difference.
enum BitColumnSpaceChecks {
	/// Runs `operation` while checking every row and fold, handing each finding to `enclosingObserver` too.
	static func checking<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (BitColumnSpaceObservation.Finding) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await BitColumnSpaceObservation.$observer.withValue(TaskLocalFunction { finding in
			switch finding {
			case let .idOutsideSpace(id):
				Issue.record(Comment(rawValue: "A row of a column space was handed ID \(id), which the space does not hold, and left it out."))
			case .foldOverRowsOfOtherSpaces:
				Issue.record("A fold of reads from above was handed hidden rows whose columns are numbered otherwise than its own reads’.")
			}
			enclosingObserver?(finding)
		}) {
			try await operation()
		}
	}
}
