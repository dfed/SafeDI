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

/// Checks, for every clean declaration a later world of a module folds, that its row is the row the module took from
/// the first world that reached it (`TypeFactsModuleReads`): a clean declaration reads the same in every world.
enum TypeFactsModuleReadsChecks {
	/// Runs `operation`, recording an issue for each clean declaration whose rows differ, and handing each comparison to
	/// `enclosingObserver` too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsModuleReadsObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await TypeFactsModuleReadsObservation.$observer.withValue(TaskLocalFunction { observation in
			if observation.held != observation.folded {
				Issue.record(Comment(rawValue: """
				The clean declaration \(observation.declaration)’s \(observation.row) row differs in a later world:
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
