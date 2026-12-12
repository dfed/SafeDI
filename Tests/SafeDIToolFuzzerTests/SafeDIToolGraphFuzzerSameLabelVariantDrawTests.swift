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

/// The base corpus's draw of a cycle variant sharing its label with a place a call in it closes on
/// (`addingVariantSharingLabelWithClosedOnPlace`). `SameLabelSettings`' `sameLabelProfile` closes on `SameLabelRoot`'s
/// lazy `sameLabelProfile`, inside the variant `SameLabelAccount` builds under that label, whose function the type key
/// once called in its place. The corpora draw no `SameLabelRoot` (`drawsVariantSharingLabelWithClosedOnPlace`), so these
/// tests switch the draw on.
struct SafeDIToolGraphFuzzerSameLabelVariantDrawTests {
	@Test
	func baseCorpus_drawsVariantSharingLabelWithClosedOnPlace_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var throughPage = 0
		var mocked = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsVariantSharingLabelWithClosedOnPlace.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_SameLabelRoot") else { continue }
			drawn += 1
			if source.contains("_SameLabelPage") {
				throughPage += 1
			}
			if source.contains("@Instantiable(isRoot: true, generateMock: true)\npublic final class S\(seed)_SameLabelRoot") {
				mocked += 1
			}
		}
		#expect(drawn == 281)
		#expect(throughPage == 144)
		#expect(mocked == 148)
	}

	@Test
	func baseCorpus_toolAcceptsVariantSharingLabelWithClosedOnPlace_inAtLeastTenGraphs() async throws {
		// The floor beside the drawn pins: at least ten graphs of the draw that the tool accepts. Measured over the whole base
		// corpus, 160 of the 281 drawn graphs are accepted; the test stops at the tenth.
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) where accepted < 10 {
			let fixture = GraphFuzzerGenerator.$drawsVariantSharingLabelWithClosedOnPlace.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("_SameLabelRoot") else { continue }
			switch try await GraphFuzzerOracle.toolOutcome(of: fixture) {
			case .accepted:
				accepted += 1
			case .rejected:
				break
			}
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(62), 69, 144, 267])
	func generate_compilesSameLabelRoot_whenCycleVariantSharesItsLabelWithClosedOnLazyProperty(seed: UInt64) async throws {
		// The tool generates `SameLabelRoot`'s code, and every generated file compiles. Seeds 69 and 267 build `SameLabelSettings`
		// under `SameLabelAccount`'s label, 62 and 144 `SameLabelPage`; 62 and 267 also mock `SameLabelRoot`. A closer in the
		// variant's body that resolves to the variant's own function of the same label calls a function returning another
		// type, which does not compile: each seed fails without the fix.
		let fixture = GraphFuzzerGenerator.$drawsVariantSharingLabelWithClosedOnPlace.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_SameLabelRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_SameLabelRoot") } == true)
	}
}
