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

/// The public mock corpus's roll of a mock root's loop of builders whose member of another type than the root a body below
/// the root rebinds, drawn only where its switch is on, so that the corpus draws none of it and its pins stand:
/// `GraphFuzzerPublicMockDraw.drawRootLoopMemberOfAnotherTypeReboundBelow` draws `PlacesT3`, whose mock is home to the loop
/// of `PlacesT2` and `PlacesT8`, and whose `PlacesT8` rebinds `placesT2Builder` for its `PlacesT4`. The mock handed that
/// rebinding the places `PlacesT8`'s tree entered, so a `PlacesT8` built beneath it ran the root's builder of `PlacesT8`
/// again. Each named seed's graph is generated and compiled; the values are read by
/// `SafeDIToolNodeRecordsMockLoopTests.mock_readsOwnFieldOfMemberBuiltBeneathRebindingOfRootsLoop_whenRebindingBodyIsOfAnotherTypeThanRoot`.
struct SafeDIToolGraphFuzzerRootLoopPlacesDrawTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	func publicMockCorpus_drawsRootLoopMemberOfAnotherTypeReboundBelow_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		let seeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount)).filter { seed in
			GraphFuzzerPublicMockDraw.$drawsRootLoopMemberOfAnotherTypeReboundBelow.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}.contains("_PlacesT3:")
		}
		#expect(seeds.count == 558, "\(seeds.prefix(30))")
	}

	@Test(arguments: [UInt64(0), 2, 3, 4, 5, 6])
	func generate_compilesPlacesT3sMock_whenBodyBelowRootRebindsRootLoopMemberOfAnotherType(seed: UInt64) async throws {
		let fixture = GraphFuzzerPublicMockDraw.$drawsRootLoopMemberOfAnotherTypeReboundBelow.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic])
		}
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_PlacesT3:"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
