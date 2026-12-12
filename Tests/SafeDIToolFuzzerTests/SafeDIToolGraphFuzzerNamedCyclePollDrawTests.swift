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

/// The base corpus's draw of a `@Sendable` `@autoclosure` default beneath a cycle whose names pick the edge the
/// configurations leave out (`addingSendableAutoclosureBeneathNamedCycle`): `PollRoot`'s mock promotes the builder of
/// `PollAlpha` or `PollBravo`, which build each other, and the other one builds `PollTicker`, whose `instantiate(…)` takes
/// the default. The corpora draw no `PollRoot` (`drawsSendableAutoclosureBeneathNamedCycle`), so these tests switch the
/// draw on.
struct SafeDIToolGraphFuzzerNamedCyclePollDrawTests {
	@Test
	func baseCorpus_drawsSendableAutoclosureBeneathNamedCycle_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var receivingBravo = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsSendableAutoclosureBeneathNamedCycle.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_PollRoot") else { continue }
			drawn += 1
			if source.contains("@Received let pollBravoBuilder") {
				receivingBravo += 1
			}
		}
		#expect(drawn == 258)
		#expect(receivingBravo == 123)
	}

	@Test(arguments: [UInt64(94), 164, 342, 385, 113, 123])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysPollRootOutFromNodeRecordsWithWalksValues_whenSendableAutoclosureDefaultIsBuiltBeneathNamedCycle(seed: UInt64) async throws {
		// Seeds 94, 164 and 342 receive `PollBravo`, so `PollTicker`, beneath `PollHolder`, is built only beneath the edge
		// left out; 385 receives `PollAlpha`, and 113 and 123 receive `PollBravo` with `PollTicker` built directly. Each mock
		// compiles, is laid out from node records, and builds the walk's values; refused, it keeps the walk, and the second
		// expectation fails.
		let fixture = GraphFuzzerGenerator.$drawsSendableAutoclosureBeneathNamedCycle.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		reportContinuation.finish()
		var pollRootReports = [NodeRecordsReport]()
		for await report in reportStream where report.isMockRoot && report.root.hasSuffix("_PollRoot") {
			pollRootReports.append(report)
		}
		#expect(pollRootReports.count == 1)
		let refusals = pollRootReports.filter { !$0.isLaidOutFromNodeRecords }.map(\.everyRefusal)
		#expect(refusals.isEmpty)
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: files, probes: [DifferentialValueProbe("S\(seed)_PollRoot.mock()")], filesToDelete: &filesToDelete)
	}
}
