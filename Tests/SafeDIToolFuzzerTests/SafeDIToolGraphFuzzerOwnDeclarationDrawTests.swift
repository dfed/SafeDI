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
@testable import SafeDIToolTestSupport

/// The base corpus's draw of a receive only if available inside a cycle whose types are built both beneath the
/// declaration of the read's own label, while it is being built, and elsewhere (`addingReceiveBeneathItsOwnDeclarationInCycle`).
/// The type key refused the root where one function served both calls. The base corpus draws it, so its oracles judge
/// every graph that gains `OwnRoot`; these tests pin the draw's share and roll each shape. The rolls are of each shape, in
/// each order of `OwnRoot`'s properties where the shape has two: seed 0 `OwnCache`, 114, 587 and 598 `OwnWorker`, 346
/// and 565 `OwnPanel`; each is refused with the type key's change reverted.
struct SafeDIToolGraphFuzzerOwnDeclarationDrawTests {
	@Test
	func baseCorpus_drawsReceiveBeneathItsOwnDeclarationInCycle_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawnByShape = [String: Int]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			guard source.contains("_OwnRoot") else { continue }
			let shape = source.contains("_OwnWorker") ? "worker" : source.contains("_OwnArchive") ? "archive" : source.contains("_OwnCache") ? "cache" : "panel"
			drawnByShape[shape, default: 0] += 1
		}
		#expect(drawnByShape == ["archive": -1, "cache": -1, "panel": 45, "worker": 46])
	}

	@Test(arguments: [UInt64(0), 114, 346, 565, 587, 598])
	func generate_acceptsOwnRootAndCompiles_whenReceiveOnlyIfAvailableInCycleIsBuiltBeneathItsOwnDeclaration(seed: UInt64) async throws {
		// The tool generates `OwnRoot`'s code, passing `nil` at the call made beneath `OwnRoot`'s `ownStore` while it is
		// being built and a declaration elsewhere, as 2.4.5 does, and every generated file compiles. With the type key
		// refusing a function those calls share, `OwnRoot` is refused and the generation throws.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_OwnRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_OwnRoot") } == true)
	}

	@Test
	func seamCorpus_drawsSeamParameterReadBeneathItsOwnDeclarationInCycle_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawnByShape = [String: Int]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.seamCorpusSeedCount) {
			let source = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]).swiftFileContent.joined(separator: "\n")
			guard source.contains("_OwnSeam") else { continue }
			drawnByShape[source.contains("_OwnReader") ? "reader" : "rename", default: 0] += 1
		}
		#expect(drawnByShape == ["reader": 126, "rename": 116])
	}

	@Test(arguments: [(UInt64(3), "reader"), (91, "rename")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolRuns_acceptGraphWithEveryOraclePassing_whenSeamParameterIsReadBeneathItsOwnDeclarationInCycle(seed: UInt64, shape: String) async throws {
		// Seed 3 rolls `OwnReader`'s receive and seed 91 `OwnDetail`'s rename; each is refused ("seam own root tree (not
		// laid out)") with the type key's change reverted. Seeds 5, 10, 43, 44, 57, 81, 95, 106, 127, 137 and 139, which draw
		// `OwnSeam` too, are rejected for other types of their graphs; seeds 131, 153 and 165 are accepted with the change
		// reverted too, so they roll nothing it changed. The seam's tree reads its deferred `ownToken` in the cycle beneath
		// `ownAuth` and `nil` in the copy beneath `OwnLeft`'s `ownToken`, as 2.4.5 does, and every oracle of the seam corpus passes.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree])
		let source = fixture.swiftFileContent.joined(separator: "\n")
		#expect(source.contains("_OwnSeam"))
		#expect((source.contains("_OwnReader") ? "reader" : "rename") == shape)
		let runs = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = runs.firstOutcome else {
			Issue.record("Seed \(seed)’s graph is not accepted:\n\(runs.firstOutcome.description)")
			return
		}
		let results = try await GraphFuzzerOracle.results(of: [runs])
		#expect(results.map { $0.failure.map { "\($0.kind): \($0.details)" } } == [nil])
		#expect(results.flatMap { $0.laterFailures.map { "\($0.kind): \($0.details)" } } == [])
	}
}
