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

/// The seam corpus's draw of a seam call that keeps a dispatcher in place beside its fills (`addingDispatcherKeptBesideFills`):
/// `KeptRoot` calls `KeptHome` itself and through `KeptBoth`, so the root keeps each call's dispatchers in that call, and
/// each of `KeptHome`'s fills of `KeptService` builds `KeptRelay`, whose dispatcher the call holds after the fill. A call
/// that writes it once per fill declares it more than once in one scope, which does not compile. The corpora draw no
/// `KeptRoot` (`drawsDispatcherKeptBesideFills`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerKeptDispatcherDrawTests {
	@Test
	func seamCorpus_drawsDispatcherKeptBesideFills_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = [UInt64]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.seamCorpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsDispatcherKeptBesideFills.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_KeptRoot") else { continue }
			drawn.append(seed)
		}
		#expect(drawn.count == 67)
	}

	@Test(arguments: [UInt64(26), 38, 93, 121, 273, 769, 858, 883, 931, 1_301, 1_393, 1_560])
	func generate_compilesKeptRoot_whenEachFillOfSeamCallBuildsSeamWhoseDispatcherTheCallKeeps(seed: UInt64) async throws {
		// These are the drawn graphs the tool accepts. Each compiles with each dispatcher a call keeps declared once in it; a
		// call that declares the dispatcher once per fill does not compile ("ambiguous use"), as seeds 38, 273, 883, 931 and
		// 1393 show. The graphs are only compiled: `KeptHome` and `KeptLiveService` build each other through builders, which
		// spends the value comparator's traversals before it reaches every node.
		let fixture = GraphFuzzerGenerator.$drawsDispatcherKeptBesideFills.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_KeptRoot"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}
}
