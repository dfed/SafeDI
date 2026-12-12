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
import Testing
@testable import SafeDIToolTestSupport

/// The public mock corpus's roll of a second loop of builders inside a cycle, drawn only where its switch is on, so that the
/// corpus draws none of it and its pins stand: `GraphFuzzerPublicMockDraw.drawSecondLoopOfBuildersInsideCycle` draws
/// `LoopRoot`, or `LoopMid` beneath it, home to two loops of builders, the second inside the cycle `LoopT7` makes through
/// `LoopT9`. A mock whose second loop made the first loop's configuration afresh on every call compiles and builds the same
/// values, since nothing reads that configuration, so the named seeds are generated and compiled here, and the default it
/// evaluated again is counted by `SafeDIToolNodeRecordsMockLoopTests`'
/// `mock_evaluatesOtherLoopsDefaultsOnce_whenSecondLoopOfBuildersInsideCycleIsCalledAgain`.
struct SafeDIToolGraphFuzzerSecondLoopDrawTests {
	@Test
	func publicMockCorpus_drawsSecondLoopOfBuildersInsideCycle_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		let seeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount)).filter { seed in
			GraphFuzzerPublicMockDraw.$drawsSecondLoopOfBuildersInsideCycle.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}.contains("_LoopRoot:")
		}
		#expect(seeds.count == 542)
	}

	@Test(arguments: [UInt64(2), 3, 6, 10, 11, 13])
	func generate_compilesLoopRootsMock_whenSecondLoopOfBuildersSitsInsideCycle(seed: UInt64) async throws {
		let fixture = GraphFuzzerPublicMockDraw.$drawsSecondLoopOfBuildersInsideCycle.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic])
		}
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_LoopRoot:"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}
}
