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

/// The base corpus's roll of rows 34 and 45 (`addingCloserLeavingLabelNilAboveReader`): a builder loop through an erased
/// builder whose closer must hand its target's function a label the function's own body reads only if available as
/// another type, so reads `nil`, while a type the loop builds again beneath it reads the label's value. A layout that
/// hands the function nothing refuses `CloseRoot`, which 2.4.5 generates. The corpora draw no `CloseRoot` (`drawsCloserLeavingLabelNilAboveReader`), so these
/// tests switch the draw on.
struct SafeDIToolGraphFuzzerCloserNilLabelDrawTests {
	@Test
	func baseCorpus_drawsCloserLeavingLabelNilAboveReader_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsCloserLeavingLabelNilAboveReader.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_CloseRoot") else { continue }
			drawn += 1
		}
		#expect(drawn == 285)
	}

	@Test
	func baseCorpus_generatesCloseRootInAtLeastTenDrawnGraphs_whenCloserLeavesLabelNilAboveReader() async throws {
		// The floor beside the pin: the tool generates `CloseRoot`'s tree in at least ten of the graphs that draw it, so
		// the draw keeps standing in for its unit tests.
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsCloserLeavingLabelNilAboveReader.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("_CloseRoot") else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.generatedFiles?.values.contains(where: { $0.contains("extension S\(seed)_CloseRoot") }) == true
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(47), 88, 279, 393, 566, 627, 754, 755])
	func generate_acceptsCloseRootAndCompiles_whenCloserLeavesLabelNilAboveReader(seed: UInt64) async throws {
		// The tool generates `CloseRoot`'s tree, as 2.4.5 does, and every generated file compiles. A layout whose closer hands
		// the loop's target nothing of the label refuses `CloseRoot`, and the generation throws: line 79289dfd6 refuses
		// `CloseRoot` in each of these seeds (47, 279, 566 and 755 draw row 34's shape; 88, 393, 627 and 754 row 45's), and
		// in 161 of the 285 drawn graphs.
		let fixture = GraphFuzzerGenerator.$drawsCloserLeavingLabelNilAboveReader.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_CloseRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_CloseRoot") } == true)
	}
}
