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

/// The oracle of a mock root's cycle validation (`MockRootCycleValidationObservation`): the walk of the records that skips
/// the subtrees closing no cycle reports what the whole walk of the scope does.
enum MockRootTreeChecksOracle {
	/// Runs `operation` while comparing the cycle validations of every mock root it makes, and records an issue for each
	/// that differs.
	static func comparing<Result>(_ operation: () async throws -> Result) async throws -> Result {
		let (cycleValidations, cycleValidationContinuation) = AsyncStream.makeStream(of: MockRootCycleValidationComparison.self)
		// A run that throws is compared too: the comparisons are made before any mock root's tree is validated.
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(MockRootCycleValidationObservation.$comparesWholeWalk.withValue(TaskLocalFunction { cycleValidationContinuation.yield($0) }) {
				try await operation()
			})
		} catch {
			result = .failure(error)
		}
		cycleValidationContinuation.finish()
		// The cycle validation that walks the records and skips the subtrees closing no cycle reports what the whole walk of
		// the scope does, asking only about records a mock root's walk can reach, and the reach read from the folded subtrees
		// answers as the walk of the scope.
		for await cycleValidation in cycleValidations {
			if cycleValidation.skippingWalkError != cycleValidation.wholeWalkError {
				Issue.record(Comment(rawValue: """
				The cycle validation of the mock of \(cycleValidation.root) skipping subtrees reports \(cycleValidation.skippingWalkError ?? "nothing"), \
				where the whole walk reports \(cycleValidation.wholeWalkError ?? "nothing")
				"""))
			}
			if let recordsAskedOutsideReach = cycleValidation.recordsAskedOutsideReach, recordsAskedOutsideReach > 0 {
				Issue.record(Comment(rawValue: "The cycle validation of the mock of \(cycleValidation.root) asked about \(recordsAskedOutsideReach) records no mock root’s walk can reach, whose subtrees the module decided nothing of"))
			}
			if cycleValidation.foldedCycleLabelReach != cycleValidation.walkedCycleLabelReach {
				Issue.record(Comment(rawValue: "The folded subtrees of the mock of \(cycleValidation.root) say its tree \(cycleValidation.foldedCycleLabelReach.map { $0 ? "can" : "cannot" } ?? "is not asked whether it can") hold an unpassable cycle label, where the walk of its scope says it \(cycleValidation.walkedCycleLabelReach.map { $0 ? "can" : "cannot" } ?? "is not asked")"))
			}
		}
		return try result.get()
	}
}
