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

/// The base corpus's draw of a rename one variant finds a lazy wrapper for and another, built in a `@Sendable` function,
/// finds nothing for (`addingRenameFindingWrapperBesideSendableFunctionFindingNone`). The `@Sendable` function building
/// `RenameNilRoot`'s lazy screen reads `nil` for the rename, as 2.4.5's mock does; a mock that hands it the wrapper the
/// screen beneath `RenameNilDetail` finds reads the screen inside the wrapper's own builder. The corpora draw no
/// `RenameNilRoot` (`drawsRenameFindingWrapperBesideSendableFunctionFindingNone`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerRenameNilDrawTests {
	@Test
	func baseCorpus_drawsRenameFindingWrapperBesideSendableFunctionFindingNone_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsRenameFindingWrapperBesideSendableFunctionFindingNone.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_RenameNilRoot") else { continue }
			drawn += 1
		}
		#expect(drawn == 128)
	}

	@Test
	func baseCorpus_acceptsRenameNilRootInAtLeastTenDrawnGraphs_whenAnotherVariantFindsLazyWrapper() async {
		// The floor beside the pin: the tool generates `RenameNilRoot`'s tree in at least ten of the graphs that draw it, so
		// the draw keeps standing in for its unit tests.
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsRenameFindingWrapperBesideSendableFunctionFindingNone.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("_RenameNilRoot") else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.generatedFiles?.values.contains(where: { $0.contains("extension S\(seed)_RenameNilRoot") }) == true
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(8), 172, 290, 767, 1_052, 2_186, 3_194, 4_021])
	func generate_acceptsRenameNilRootAndCompiles_whenAnotherVariantFindsLazyWrapper(seed: UInt64) async throws {
		// The tool lays `RenameNilRoot`'s mock out and every generated file compiles. A mock whose `@Sendable` function takes
		// the wrapper another variant of the rename found refused the root (lazy), which 2.4.5 lays out: these are seeds of
		// the 28 the line refused before the fix, among graphs the tool otherwise accepts.
		let fixture = GraphFuzzerGenerator.$drawsRenameFindingWrapperBesideSendableFunctionFindingNone.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_RenameNilRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_RenameNilRoot") } == true)
	}
}
