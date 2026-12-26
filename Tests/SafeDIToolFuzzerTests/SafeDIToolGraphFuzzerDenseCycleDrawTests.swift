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

/// The base corpus's draw of a mock root that enters one dense cycle at two members (`addingMockRootEnteringDenseCycleTwice`):
/// `DenseRoot` opens `Dense0`, and the `DenseEntry` it builds opens another member, so a mock root's world meets a member
/// again off the path and lays each member out from the per-type plan, built two ways. The long run lays mock roots out
/// only under `SAFEDI_GRAPH_FUZZER_LAYS_OUT_MOCK_ROOTS`, so the named seeds here lay `DenseRoot`'s mock out and compare
/// its values with the walk's on every run. The corpora draw no `DenseRoot` (`drawsMockRootEnteringDenseCycleTwice`), so
/// these tests switch the draw on.
struct SafeDIToolGraphFuzzerDenseCycleDrawTests {
	@Test
	func baseCorpus_drawsMockRootEnteringDenseCycleTwice_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var sendable = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsMockRootEnteringDenseCycleTwice.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_DenseRoot") else { continue }
			drawn += 1
			if source.contains("SendableInstantiator<S\(seed)_Dense") {
				sendable += 1
			}
		}
		#expect(drawn == 192)
		#expect(sendable == 30)
	}

}
