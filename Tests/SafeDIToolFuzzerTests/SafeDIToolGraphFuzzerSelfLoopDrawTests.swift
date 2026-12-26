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

}
