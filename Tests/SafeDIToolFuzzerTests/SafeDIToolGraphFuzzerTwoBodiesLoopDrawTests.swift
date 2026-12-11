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

/// The seam corpus's draw of a loop of builders whose seam call is made in two bodies (`addingSeamCallLoopBuiltInTwoBodies`):
/// `TwiceMid` builds `TwiceMate` and `TwiceSeam`, a seam, each of which receives the other's builder, and `TwiceRoot` builds
/// `TwiceMid` in two bodies, so each body declares the seam call's own function. `TwiceMate`'s `_received` function, which
/// makes the seam call again through that function, declared beside the root's statements named it out of its scope,
/// which does not compile. The corpora draw no `TwiceRoot` (`drawsSeamCallLoopBuiltInTwoBodies`), so these tests switch the
/// draw on.
struct SafeDIToolGraphFuzzerTwoBodiesLoopDrawTests {
	@Test
	func seamCorpus_drawsSeamCallLoopBuiltInTwoBodies_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		#expect(Self.drawnSeeds().count == 72)
	}

	@Test(arguments: [UInt64(30), 365, 391, 548, 1_055, 1_311])
	func generate_compilesTwiceRoot_whenLoopMatesSeamCallIsMadeInTwoBodies(seed: UInt64) async throws {
		// These drawn graphs the tool accepts each compile; with the mate's `_received` function declared beside the root's
		// statements, 365, 391, 548 and 1055 do not ("cannot find in scope"). The graphs are only compiled, as the kept
		// dispatcher's draw is: the value comparator's inline path finds no `TwiceSeam` in its module, so it cannot describe
		// them. The handwritten test of the shape (`SafeDIToolSeamReceivedBuilderCycleTests`) compares its values with the
		// visible build.
		let fixture = GraphFuzzerGenerator.$drawsSeamCallLoopBuiltInTwoBodies.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_TwiceRoot"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}

	private static func drawnSeeds() -> [UInt64] {
		(0..<UInt64(SafeDIToolGraphFuzzerTests.seamCorpusSeedCount)).filter { seed in
			GraphFuzzerGenerator.$drawsSeamCallLoopBuiltInTwoBodies.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]).swiftFileContent.joined(separator: "\n")
			}.contains("_TwiceRoot")
		}
	}
}
