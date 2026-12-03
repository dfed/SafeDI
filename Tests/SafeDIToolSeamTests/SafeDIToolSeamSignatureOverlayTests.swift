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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The gate of a seam's signature overlay (`SeamSignatureOverlay`, `SeamSignatureOverlayChecks`), which every test graph
/// runs under: on `SafeDIToolSeamTreeReadsTests`' modules, whose seams' every field is non-empty, the overlay reads what
/// the world reads, and the gate reports each field the overlay is handed emptied.
struct SafeDIToolSeamSignatureOverlayTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsWhatWorldReads_whenOverlayFoldsSeamsTree(integration: MultiModuleIntegration) async throws {
		let comparisons = try await observedComparisons(under: integration)
		#expect(Set(comparisons.map(\.seam)) == ["Panel", "Screen"])
		#expect(comparisons.flatMap(\.differences).isEmpty)
		#expect(comparisons.allSatisfy { $0.signatures.flatMap(SeamTreeReadsChecks.firstDifference(of:)) == nil })
	}

	@Test(arguments: SeamTreeReadsObservation.FactsField.allCases, MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsDifference_whenOverlayFieldIsPerturbed(field: SeamTreeReadsObservation.FactsField, integration: MultiModuleIntegration) async throws {
		// The harness records an issue for each comparison that differs, which is what this test makes happen.
		var comparisons = [SeamTreeReadsComparison]()
		try await withKnownIssue {
			comparisons = try await SeamSignatureOverlayObservation.$perturbsOverlayField.withValue(field) {
				try await observedComparisons(under: integration)
			}
		}
		let screen = try #require(comparisons.first { $0.seam == "Screen" })
		#expect(screen.differences.map(\.field) == [field.rawValue])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func observedComparisons(under integration: MultiModuleIntegration) async throws -> [SeamTreeReadsComparison] {
		let (stream, continuation) = AsyncStream.makeStream(of: SeamTreeReadsComparison.self)
		try await SeamSignatureOverlayObservation.$comparesWorld.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamTreeReadsTests.modules,
				integration: integration,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var comparisons = [SeamTreeReadsComparison]()
		for await comparison in stream {
			comparisons.append(comparison)
		}
		return comparisons
	}
}
