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

/// The oracle of the public mock tier omissions fold: the diagnostics of the values the module's mock roots' worlds hold
/// for parameters the tiers of other modules' public mocks they call omit, folded over each world
/// (`TypeFactsPublicMockTierOmissions`), must be those the walks of the roots' generator trees find
/// (`TypeFactsPublicMockTierOmissionsObservation.comparesWalk`), in the module error's order, on every test and fuzzer
/// graph.
enum TypeFactsPublicMockTierOmissionsChecks {
	/// Runs `operation` while comparing the omissions of every module it validates, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each module whose two lists differ.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsPublicMockTierOmissionsComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (comparisons, continuation) = AsyncStream.makeStream(of: TypeFactsPublicMockTierOmissionsComparison.self)
		// A run that throws is compared too: the omissions are compared before the module's error is thrown.
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(TypeFactsPublicMockTierOmissionsObservation.$comparesWalk.withValue(TaskLocalFunction { comparison in
				continuation.yield(comparison)
				enclosingObserver?(comparison)
			}) {
				try await operation()
			})
		} catch {
			result = .failure(error)
		}
		continuation.finish()
		for await comparison in comparisons where comparison.folded != comparison.walked {
			Issue.record(Comment(rawValue: """
			The public mock tier omissions fold differs from the walk of the mock roots' generator trees:
			only folded: \(Set(comparison.folded).subtracting(comparison.walked).sorted())
			only walked: \(Set(comparison.walked).subtracting(comparison.folded).sorted())
			folded: \(comparison.folded)
			walked: \(comparison.walked)
			"""))
		}
		return try result.get()
	}
}
