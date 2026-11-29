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

enum PlanCaptureChecks {
	/// Runs `operation` while recording an issue for each root laid out from its per-type plan whose `@Sendable` captures
	/// the fold over its plan finds (`PlanCaptureFold`) are not, one per receive, wrapper and capturing function, those the
	/// walk of its tree per path finds, and hands each root to `enclosingObserver` too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (_ root: String, _ todaysCaptures: [String], _ foldedCaptures: [String]) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await PlanCaptureObservation.$observer.withValue(TaskLocalFunction { root, todaysCaptures, foldedCaptures in
			if todaysCaptures != foldedCaptures {
				Issue.record(Comment(rawValue: """
				The fold over the per-type plan of \(root) finds other captures of a wrapper that is not `Sendable` in a \
				`@Sendable` function than the walk of its tree per path.
				Today's walk:
				\(todaysCaptures.joined(separator: "\n"))
				The fold:
				\(foldedCaptures.joined(separator: "\n"))
				"""))
			}
			enclosingObserver?(root, todaysCaptures, foldedCaptures)
		}) {
			try await operation()
		}
	}
}
