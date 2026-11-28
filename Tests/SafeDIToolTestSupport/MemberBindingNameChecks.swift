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

/// Checks every member binding a seam's tree names against the name `SeamMemberBindingNamer` gives it on each of its
/// paths, from the names bound above it alone, so that a walk of the seam's keys can name it without its paths.
enum MemberBindingNameChecks {
	/// Runs `operation` while checking each binding, handing each to `enclosingObserver` too, and records an issue for each
	/// binding whose name the namer gives otherwise on any of its paths.
	static func checking<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (_ todaysName: String, _ namersNames: [String]) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await MemberBindingNameObservation.$observer.withValue(TaskLocalFunction { todaysName, namersNames in
			if namersNames.contains(where: { $0 != todaysName }) {
				Issue.record(Comment(rawValue: "MEMBER-BINDING-NAME Today’s tree names a member binding \(todaysName) where the namer names it \(namersNames) on its paths."))
			}
			enclosingObserver?(todaysName, namersNames)
		}) {
			try await operation()
		}
	}
}
