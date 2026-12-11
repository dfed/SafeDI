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

/// Checks that every later world that reaches a clean declaration folds the row the module holds of it, and that the
/// module takes a row only from a world whose walk of the declaration's subtree finds it clean (`TypeFactsModuleEdges`).
/// Fires on either hand mutation of the marked seam: a position the first reacher gives shifted by one fails the first
/// comparison in a later world; a row taken from a declaration that is not clean fails the second.
enum TypeFactsModuleEdgesChecks {
	/// Runs `operation`, recording an issue for each comparison whose rows differ, and handing each comparison to
	/// `enclosingObserver` too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsModuleEdgesObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await TypeFactsModuleEdgesObservation.$observer.withValue(TaskLocalFunction { observation in
			if observation.held != observation.folded {
				Issue.record(Comment(rawValue: """
				The module's row of \(observation.declaration) differs (\(observation.comparison)):
				held: \(observation.held)
				folded: \(observation.folded)
				"""))
			}
			enclosingObserver?(observation)
		}) {
			try await operation()
		}
	}
}
