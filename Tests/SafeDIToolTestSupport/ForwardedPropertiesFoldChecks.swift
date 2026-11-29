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

/// The oracle of the forwarded-properties fold: where the fold decides a root's tree, the first erased instantiator it
/// finds whose first generic argument is not the built type's `@Forwarded` properties must be the one the root's tree
/// throws, or the tree must throw none (`ForwardedPropertiesFoldObservation.comparesTree`), on every test graph.
enum ForwardedPropertiesFoldChecks {
	/// Runs `operation` while comparing the fold with the tree of every root it plans, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each root the fold decides otherwise than its tree.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (ForwardedPropertiesFoldComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		try await ForwardedPropertiesFoldObservation.$comparesTree.withValue(TaskLocalFunction { comparison in
			enclosingObserver?(comparison)
			guard comparison.isDecidedByFold, comparison.folded != comparison.built else { return }
			Issue.record(Comment(rawValue: """
			The forwarded-properties fold of \(comparison.root) differs from its tree:
			folded: \(comparison.folded.map { String(describing: $0) } ?? "none")
			built: \(comparison.built.map { String(describing: $0) } ?? "none")
			"""))
		}) {
			try await operation()
		}
	}
}
