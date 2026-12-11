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

/// The oracle of a seam's own root answered after its build: the world each layout builds with the seam's parameters
/// must equal, column for column, the world built with none and answered with them
/// (`SeamRootAnswersObservation.comparesAnsweredWorld`).
enum SeamRootAnswersChecks {
	/// An observer that records an issue for each seam whose answered world differs, then hands the comparison to
	/// `enclosingObserver`.
	static func recordingDifferences(handingOn enclosingObserver: TaskLocalFunction<@Sendable (SeamRootAnswersComparison) -> Void>?) -> TaskLocalFunction<@Sendable (SeamRootAnswersComparison) -> Void> {
		TaskLocalFunction { comparison in
			if !comparison.differences.isEmpty {
				Issue.record(Comment(rawValue: "The own root of \(comparison.seamType), answered after its build, differs from the world built with its parameters: \(comparison.differences.joined(separator: "; "))"))
			}
			enclosingObserver?(comparison)
		}
	}
}
