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

/// The gate of a seam's signature overlay (`SeamSignatureOverlay`): on every signature pass of every seam whose signature
/// is read from facts, on every test graph, the rejected ones included, each field the overlay folds must equal the
/// world's, and the signature `seamRoot` reads from the overlay must encode as the one it reads from the world
/// (`SeamSignatureOverlayObservation.comparesWorld`). With a field emptied
/// (`SeamSignatureOverlayObservation.perturbsOverlayField`), `SafeDIToolSeamSignatureOverlayTests`'
/// `generate_reportsDifference_whenOverlayFieldIsPerturbed` cells fail here.
enum SeamSignatureOverlayChecks {
	/// Runs `operation` while comparing the overlay of every seam it reads from facts with the world, handing each
	/// comparison to `enclosingObserver` too, and records an issue for each comparison that holds a difference, also where
	/// `operation` throws. Each comparison is judged as it arrives, and only what an issue prints is kept.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (SeamTreeReadsComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (findings, continuation) = AsyncStream.makeStream(of: Finding.self)
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(SeamSignatureOverlayObservation.$comparesWorld.withValue(TaskLocalFunction { comparison in
				let signatureDifference = comparison.signatures.flatMap(SeamTreeReadsChecks.firstDifference(of:))
				if !comparison.differences.isEmpty || signatureDifference != nil {
					continuation.yield(Finding(seam: comparison.seam, differences: comparison.differences, signatureDifference: signatureDifference))
				}
				enclosingObserver?(comparison)
			}) {
				try await operation()
			})
		} catch {
			result = .failure(error)
		}
		continuation.finish()
		for await finding in findings {
			if !finding.differences.isEmpty {
				Issue.record(Comment(rawValue: """
				The overlay of \(finding.seam)’s signature differs from its world:
				\(finding.differences.map { "\($0.field): world \($0.tree), overlay \($0.facts)" }.joined(separator: "\n"))
				"""))
			}
			if let signatureDifference = finding.signatureDifference {
				Issue.record(Comment(rawValue: """
				The signature of \(finding.seam) read from its overlay differs from the one read from its world:
				world:   \(signatureDifference.tree)
				overlay: \(signatureDifference.facts)
				"""))
			}
		}
		return try result.get()
	}

	/// What an issue prints of a comparison that holds a difference.
	private struct Finding: Sendable {
		let seam: String
		let differences: [SeamTreeReadsComparison.Difference]
		let signatureDifference: SeamTreeReadsChecks.SignatureDifference?
	}
}
