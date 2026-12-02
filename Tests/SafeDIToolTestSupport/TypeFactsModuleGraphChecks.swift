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

/// Checks that the module's edges of each declaration are the edges every world that reaches it gives it, and that a
/// record's edges as a world's root are its edges as another world's child (`TypeFactsModuleGraph`).
enum TypeFactsModuleGraphChecks {
	/// Runs `operation`, recording an issue for each comparison whose edges differ, and handing each comparison to
	/// `enclosingObserver` too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsModuleGraphObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await TypeFactsModuleGraphObservation.$observer.withValue(TaskLocalFunction { observation in
			if observation.held != observation.taken {
				Issue.record(Comment(rawValue: """
				The declared edges of \(observation.declaration) differ (\(observation.comparison)):
				held: \(observation.held)
				taken: \(observation.taken)
				"""))
			}
			enclosingObserver?(observation)
		}) {
			try await operation()
		}
	}
}
