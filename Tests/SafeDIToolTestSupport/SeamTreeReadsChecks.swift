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

/// The oracle of a seam signature read from the per-type facts: on every signature pass of every seam, the fields the
/// facts of the seam's tree produce must equal what the tree holds (`SeamTreeReadsObservation`), on every test and fuzzer
/// graph, and where a pass read a seam's signature from the facts alone, building no tree, the signatures `seamRoot` reads
/// from each must encode alike. With a field emptied (`SeamTreeReadsObservation.perturbsFactsField`),
/// `SafeDIToolSeamTreeReadsTests`' `generate_reportsDifference_whenFactsFieldIsPerturbed` cells fail here, and its
/// `generate_reportsSignatureDifference_whenReceiversOfPlacelessSeamsFactsArePerturbed` cells on the signature.
enum SeamTreeReadsChecks {
	/// Runs `operation` while comparing the reads of every seam it computes, handing each comparison to
	/// `enclosingObserver` too, and records an issue for each comparison that holds a difference, also where `operation`
	/// throws, as a test of an error makes it: the signature passes before the error compared their seams too.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (SeamTreeReadsComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (comparisons, continuation) = AsyncStream.makeStream(of: SeamTreeReadsComparison.self)
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(SeamTreeReadsObservation.$comparesFacts.withValue(TaskLocalFunction { comparison in
				continuation.yield(comparison)
				enclosingObserver?(comparison)
			}) {
				try await operation()
			})
		} catch {
			result = .failure(error)
		}
		continuation.finish()
		for await comparison in comparisons {
			if !comparison.differences.isEmpty {
				Issue.record(Comment(rawValue: """
				The facts of \(comparison.seam)’s signature tree differ from the tree:
				\(comparison.differences.map { "\($0.field): tree \($0.tree), facts \($0.facts)" }.joined(separator: "\n"))
				"""))
			}
			if let signatures = comparison.signatures, spelling(of: signatures.tree) != spelling(of: signatures.facts) {
				Issue.record(Comment(rawValue: """
				The signature of \(comparison.seam) read from its facts differs from the one read from its tree:
				tree:  \(spelling(of: signatures.tree))
				facts: \(spelling(of: signatures.facts))
				"""))
			}
		}
		return try result.get()
	}

	/// What `seamRoot` read, as the comparison compares it: a signature encoded with sorted keys, as the skipped confirming
	/// pass's oracle encodes one, `nil` included, followed by what emission reads of the root beside it; or the messages of
	/// the diagnostics it threw, at their locations.
	static func spelling(of outcome: SeamTreeReadsComparison.Signatures.Outcome) -> String {
		switch outcome {
		case let .signature(signature, emission):
			let encoder = JSONEncoder()
			encoder.outputFormatting = [.sortedKeys]
			// A signature encodes whatever it holds; an encoding failure is itself a difference worth seeing.
			guard let data = try? encoder.encode(signature) else { return "(unencodable)" }
			return ([String(decoding: data, as: UTF8.self)] + emission).joined(separator: "\n")
		case let .threw(diagnostics):
			return "threw " + diagnostics.map { diagnostic in
				"\(diagnostic.severity.rawValue) at \(diagnostic.location.map { "\($0)" } ?? "no location"): \(diagnostic.message)"
			}.joined(separator: "; ")
		}
	}
}
