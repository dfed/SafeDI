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
	/// throws, as a test of an error makes it: the signature passes before the error compared their seams too. Each
	/// comparison is judged as it arrives, and only what an issue prints is kept until `operation` returns, since a seam's
	/// signature can hold thousands of holes.
	static func comparing<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable (SeamTreeReadsComparison) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (findings, continuation) = AsyncStream.makeStream(of: Finding.self)
		let result: Swift.Result<Result, any Error>
		do {
			result = try await .success(SeamTreeReadsObservation.$comparesFacts.withValue(TaskLocalFunction { comparison in
				let signatureDifference = comparison.signatures.flatMap(firstDifference(of:))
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
				The facts of \(finding.seam)’s signature tree differ from the tree:
				\(finding.differences.map { "\($0.field): tree \($0.tree), facts \($0.facts)" }.joined(separator: "\n"))
				"""))
			}
			if let signatureDifference = finding.signatureDifference {
				Issue.record(Comment(rawValue: """
				The signature of \(finding.seam) read from its facts differs from the one read from its tree:
				tree:  \(signatureDifference.tree)
				facts: \(signatureDifference.facts)
				"""))
			}
		}
		return try result.get()
	}

	/// What an issue prints of a comparison that holds a difference.
	private struct Finding: Sendable {
		let seam: String
		let differences: [SeamTreeReadsComparison.Difference]
		let signatureDifference: SignatureDifference?
	}

	/// The first part of two reads of a signature that spell differently, each spelled.
	struct SignatureDifference: Sendable {
		let tree: String
		let facts: String
	}

	/// The first part of `signatures`' two reads that spells differently, or `nil` where they spell alike as
	/// `spelling(of:)` spells them: what emission reads, then the signature without its holes, then each hole, so that no
	/// spelling holds a whole signature (`SafeDIToolSeamScopeByTypeTests`' twenty-four layered screens' ran out of memory
	/// encoding one).
	static func firstDifference(of signatures: SeamTreeReadsComparison.Signatures) -> SignatureDifference? {
		switch (signatures.tree, signatures.facts) {
		case let (.signature(tree, treeEmission), .signature(facts, factsEmission)):
			guard treeEmission == factsEmission else {
				return SignatureDifference(tree: treeEmission.joined(separator: "\n"), facts: factsEmission.joined(separator: "\n"))
			}
			if let difference = differenceOfSpellings(StoredSeamSignature(seamType: tree.seamType, signature: tree.signature.map(withoutHoles(_:))), StoredSeamSignature(seamType: facts.seamType, signature: facts.signature.map(withoutHoles(_:)))) {
				return difference
			}
			let treeHoles = tree.signature?.holes ?? []
			let factsHoles = facts.signature?.holes ?? []
			guard treeHoles.count == factsHoles.count else {
				return SignatureDifference(tree: "\(treeHoles.count) holes", facts: "\(factsHoles.count) holes")
			}
			for (treeHole, factsHole) in zip(treeHoles, factsHoles) {
				if let difference = differenceOfSpellings(treeHole, factsHole) {
					return difference
				}
			}
			return nil
		case (.signature, .threw), (.threw, .signature), (.threw, .threw):
			let tree = spelling(of: signatures.tree)
			let facts = spelling(of: signatures.facts)
			return tree == facts ? nil : SignatureDifference(tree: tree, facts: facts)
		}
	}

	private static func withoutHoles(_ signature: SeamSignature) -> SeamSignature {
		SeamSignature(seamType: signature.seamType, parameters: signature.parameters, tiers: signature.tiers, noTierParameters: signature.noTierParameters, holes: [], builders: signature.builders, scopeEnums: signature.scopeEnums, typesDeclaredEscaping: signature.typesDeclaredEscaping, places: signature.places, caseIndexByHole: signature.caseIndexByHole)
	}

	private static func differenceOfSpellings(_ tree: some Encodable, _ facts: some Encodable) -> SignatureDifference? {
		let treeSpelling = encoded(tree)
		let factsSpelling = encoded(facts)
		return treeSpelling == factsSpelling ? nil : SignatureDifference(tree: treeSpelling, facts: factsSpelling)
	}

	private static func encoded(_ value: some Encodable) -> String {
		InOrderSpelling.spelling(of: value)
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
