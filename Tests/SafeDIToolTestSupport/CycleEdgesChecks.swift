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

/// The oracle of the module's mock cycle edges: the edges read from the records of the frozen mock scope map
/// (`DependencyTreeGenerator.cycleEdges(in:)`) must be the edges the walk of the map's scopes finds
/// (`CycleEdgesObservation.comparesScopeMap`), on every test graph. `SafeDIToolMockCycleEdgesFromRecordsTests` reads the
/// edges this hands on.
enum CycleEdgesChecks {
	/// Runs `operation` while comparing the cycle edges of every module's mocks it generates, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each module whose two sets of edges differ.
	///
	/// Out of line and unoptimized: Swift 6.2.4's release builds on Linux abort in `swift_task_dealloc` ("freed pointer
	/// was not the last allocation") when nested `TaskLocal.withValue` calls are inlined into one another (3b8bdff1e).
	@inline(never)
	@_optimize(none)
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (CycleEdgesComparison) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await CycleEdgesObservation.$comparesScopeMap.withValue(TaskLocalFunction { comparison in
			if comparison.fromRecords != comparison.fromScopeMap {
				Issue.record(Comment(rawValue: """
				The mock cycle edges read from the records differ from those the walk of the scopes finds:
				scopes:
				\(comparison.fromScopeMap)
				records:
				\(comparison.fromRecords)
				"""))
			}
			enclosingObserver?(comparison)
		}) {
			try await operation()
		}
	}
}
