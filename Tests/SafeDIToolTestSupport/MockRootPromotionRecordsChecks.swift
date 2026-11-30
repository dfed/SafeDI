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

import Foundation
import SafeDICore
import Testing

/// The oracle of promotion's records path: every mock root's promotion as the records path decides it
/// (`DependencyTreeGenerator.promoteMockRoot(_:rows:)`) must be the promotion the Scope path decides
/// (`MockRootPromotionObservation.comparesRecords`), field by field, on every test graph, until the records path
/// replaces the Scope path. A run that sets `SAFEDI_PROMOTION_RECORDS_LOG` to a file appends a line to it for each
/// comparison, from which a sweep counts the comparisons made.
enum MockRootPromotionRecordsChecks {
	/// Runs `operation` while comparing the promotion of every mock root it makes, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each root whose two promotions differ.
	///
	/// Out of line and unoptimized: Swift 6.2.4's release builds on Linux abort in `swift_task_dealloc` ("freed pointer
	/// was not the last allocation") when nested `TaskLocal.withValue` calls are inlined into one another (3b8bdff1e).
	@inline(never)
	@_optimize(none)
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (MockRootPromotionComparison) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await MockRootPromotionObservation.$comparesRecords.withValue(TaskLocalFunction { comparison in
			if let path = ProcessInfo.processInfo.environment["SAFEDI_PROMOTION_RECORDS_LOG"], !path.isEmpty {
				TypeFactsChecks.append("promotion compared \(comparison.records == comparison.scopes ? "equal" : "different") \(comparison.mockedType)\n", toFileAt: path)
			}
			if comparison.records != comparison.scopes {
				Issue.record(Comment(rawValue: """
				The records path promotes the mock of \(comparison.mockedType) otherwise than the Scope path:
				scopes:
				\(comparison.scopes)
				records:
				\(comparison.records ?? "no record of the mocked type")
				"""))
			}
			enclosingObserver?(comparison)
		}) {
			try await operation()
		}
	}

	/// Runs `operation` while comparing what each check of a mock root's declarations, promoted trees and constructions
	/// finds on the records path, run on its promotion plan, with what the Scope path's finds, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each check whose two paths find otherwise. Out of line and
	/// unoptimized, as `comparing(handingOn:_:)` is.
	@inline(never)
	@_optimize(none)
	static func comparingChecks<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (MockRootPromotionCheckComparison) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await MockRootPromotionObservation.$comparesChecks.withValue(TaskLocalFunction { comparison in
			if let path = ProcessInfo.processInfo.environment["SAFEDI_PROMOTION_RECORDS_LOG"], !path.isEmpty {
				TypeFactsChecks.append("checks compared \(comparison.records == comparison.scopes ? "equal" : "different") \(comparison.checks) \(comparison.scopes == "passes" ? "passes" : "finds") \(comparison.mockedType)\n", toFileAt: path)
			}
			if comparison.records != comparison.scopes {
				Issue.record(Comment(rawValue: """
				The records path's \(comparison.checks) checks of the mock of \(comparison.mockedType) find otherwise than the Scope path's:
				scopes:
				\(comparison.scopes)
				records:
				\(comparison.records)
				"""))
			}
			enclosingObserver?(comparison)
		}) {
			try await operation()
		}
	}
}
