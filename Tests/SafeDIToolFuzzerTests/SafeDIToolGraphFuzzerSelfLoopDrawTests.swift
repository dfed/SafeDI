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

/// The base corpus's draw of a promoted loop member that builds itself again (`addingPromotedLoopMemberBuildingItselfAgain`):
/// `SelfLoopRoot`'s mock promotes `selfLoopMemberBuilder` and `selfLoopMateBuilder`, which receive each other, and
/// `SelfLoopMember` builds `SelfLoopRoot` again through `SelfLoopOpener`, so its `_received` function takes what its
/// rebinding of itself hands it beside its mate's. The corpora draw no `SelfLoopRoot`
/// (`drawsPromotedLoopMemberBuildingItselfAgain`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerSelfLoopDrawTests {
	@Test
	func baseCorpus_drawsPromotedLoopMemberBuildingItselfAgain_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var forwarding = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsPromotedLoopMemberBuildingItselfAgain.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_SelfLoopRoot") else { continue }
			drawn += 1
			if source.contains("@Forwarded let selfLoopRoot") {
				forwarding += 1
			}
		}
		#expect(drawn == 109)
		#expect(forwarding == 62)
	}

	@Test(arguments: [UInt64(23), 27, 36, 418, 437, 494])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_buildsRecordedValues_whenPromotedLoopMemberBuildsItselfAgain(seed: UInt64) async throws {
		// Seeds 23, 27 and 36 forward `SelfLoopRoot` through `SelfLoopOpener`, and 418, 437 and 494 do not. Each mock compiles and
		// builds the values recorded for it.
		let fixture = GraphFuzzerGenerator.$drawsPromotedLoopMemberBuildingItselfAgain.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		try await RecordedMockValues.expect(.digest(of: "\(seed)", in: [
			"23": "3c4c831a5398aa80",
			"27": "ed53f4e65fedc994",
			"36": "e1fdb7fb75628230",
			"418": "56a742fdf4bb7346",
			"437": "c9e6aa8ddb3632b2",
			"494": "1cdb885f7c1fea6e",
		]), ofMocksIn: files, probes: [DifferentialValueProbe("S\(seed)_SelfLoopRoot.mock()")], filesToDelete: &filesToDelete)
	}
}
