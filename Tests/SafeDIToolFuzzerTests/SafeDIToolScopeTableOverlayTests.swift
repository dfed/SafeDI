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
import Synchronization
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The overlay oracle: a seam signature pass's table, assembled from the base frozen once per declaration map and the
/// records of the seams the pass calls, gives every key of the pass's map the record frozen from that map, and no record
/// to a key outside it. A task that settles some of a level's seams beside others assembles its tables from a base of its
/// own, so the oracle runs over one task and over four.
///
/// With `ScopeTable.id(forKey:)` answering from the base for a key outside the pass's map, every smoke seed fails, seed 0
/// first. The fill lookup in `FrozenScopeMap.overlaying` reads through that one function, but the mask cannot change its
/// answer on input SafeDI accepts: a pass's reachable types follow every `@Instantiated` dependency, a hole's own property
/// included, so the type that fills a hole of a call the pass makes is in the pass's map. With that lookup alone reading
/// the base unmasked, none of the seam corpus's seeds 0..<2000 fails.
struct SafeDIToolScopeTableOverlayTests {
	@Test(arguments: [1, 4])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func generate_assemblesEveryPassTableAsItsOwnMapFreezes_whenRunOverSeamSmokeSeeds(taskCount: Int) async throws {
		let overlaysBySeed = Mutex([UInt64: [ScopeTableObservation.Overlay]]())
		let mostTasks = Mutex(0)
		for seed in SafeDIToolGraphFuzzerTests.seamSmokeSeeds {
			let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree])
			try await ScopeTableObservation.$overlayOracle.withValue(TaskLocalFunction { overlay in overlaysBySeed.withLock { $0[seed, default: []].append(overlay) } }) {
				try await SeamSignatureObservation.$width.withValue(taskCount) {
					try await SeamSignatureObservation.$observesLevels.withValue(TaskLocalFunction { level in mostTasks.withLock { $0 = max($0, level.taskCount) } }) {
						_ = try await GraphFuzzerOracle.toolOutcome(of: fixture)
					}
				}
			}
		}
		let judged = overlaysBySeed.withLock { $0 }
		#expect(judged.filter { $0.value.contains { $0.assembled != $0.frozen } }.keys.sorted() == [])
		#expect(judged.filter { $0.value.contains { !$0.keysOutsideThePass.isEmpty } }.keys.sorted() == [])
		// A seed whose graph is refused before a pass, or holds no library type, isn’t judged.
		#expect(judged.count >= 10)
		#expect(mostTasks.withLock { $0 } == taskCount)
	}
}
