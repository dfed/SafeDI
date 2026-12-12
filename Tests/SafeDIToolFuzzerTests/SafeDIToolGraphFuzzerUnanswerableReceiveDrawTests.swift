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

/// The base corpus's draw of a receive only if available that no type of a production root's world answers, of a label
/// a cycle member forwards and another type renames only if available (`addingUnanswerableReceiveSharingRenamedLabel`).
/// Counted, the receive left the function that builds `UaRename` no parameter for its rename, which refused `UaRoot`,
/// which 2.4.5 generates. The corpora draw no `UaRoot` (`drawsUnanswerableReceiveSharingRenamedLabel`), so these tests
/// switch the draw on.
struct SafeDIToolGraphFuzzerUnanswerableReceiveDrawTests {
	@Test
	func baseCorpus_drawsUnanswerableReceiveSharingRenamedLabel_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawnSeeds = [UInt64]()
		var readerReceivesFirst = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsUnanswerableReceiveSharingRenamedLabel.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_UaRoot") else { continue }
			drawnSeeds.append(seed)
			if let receive = source.range(of: "let uaValue: S\(seed)_UaOther?"), let builder = source.range(of: "let uaForwardBuilder: Instantiator<S\(seed)_UaForward>", options: .backwards), receive.lowerBound < builder.lowerBound {
				readerReceivesFirst += 1
			}
		}
		#expect(drawnSeeds.count == 309)
		#expect(readerReceivesFirst == 165)
	}

	@Test(arguments: [UInt64(18), 63, 68, 77])
	func generate_acceptsUaRootAndCompiles_whenReceiveOnlyIfAvailableNoTypeAnswersSharesALabelARenameReads(seed: UInt64) async throws {
		// The first four seeds of the draw. The tool generates `UaRoot`'s code, as 2.4.5 does, and every generated file
		// compiles. Counting `UaReader`'s
		// `uaValue`, which no type answers, leaves the function that builds `UaRename` no parameter for its rename, which
		// refuses `UaRoot`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsUnanswerableReceiveSharingRenamedLabel.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_UaRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_UaRoot") } == true)
	}
}
