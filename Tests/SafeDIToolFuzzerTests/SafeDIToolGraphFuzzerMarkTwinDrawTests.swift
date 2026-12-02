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

/// The base corpus's draw of a mock root above a cycle whose member's twins differ only in a read a parameter carries
/// (`addingMockTwinsReadingLazyWrapperAndValue`): `MarkTwinT` reads `markTwinMark` from `MarkTwinHub`'s lazy wrapper
/// beneath the root and from `MarkTwinC`'s value beneath `MarkTwinC`, so a mock call of `MarkTwinT` beneath `MarkTwinC`
/// closes on the `MarkTwinT` above it, whose function takes the mark. The named seeds here lay `MarkTwinHub`'s mock out
/// and compare its values, identity and creation order with the walk's on every run; its text is judged by those values
/// alone, as the mock proof judges it. The corpora draw no `MarkTwinHub` (`drawsMockTwinsReadingLazyWrapperAndValue`), so
/// these tests switch the draw on.
struct SafeDIToolGraphFuzzerMarkTwinDrawTests {
	@Test
	func baseCorpus_drawsMockTwinsReadingLazyWrapperAndValue_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var sendable = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsMockTwinsReadingLazyWrapperAndValue.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_MarkTwinHub") else { continue }
			drawn += 1
			if source.contains("SendableLazilyInstantiated<S\(seed)_MarkTwinMark>") {
				sendable += 1
			}
		}
		#expect(drawn == 197)
		#expect(sendable == 23)
	}

	@Test(arguments: [UInt64(63), 121, 161, 345])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysMarkTwinHubOutFromNodeRecordsWithWalksValues_whenCycleMembersTwinsReadLazyWrapperAndValue(seed: UInt64) async throws {
		// Each mock compiles, is laid out from node records, and builds the walk's values, identities and creation order;
		// refused, it keeps the walk, and the second expectation fails. With the call beneath `MarkTwinC` handing the
		// function the root's wrapper in place of its own value, each `MarkTwinT` beneath a `MarkTwinC` reads the root's
		// mark, and the values differ.
		let fixture = GraphFuzzerGenerator.$drawsMockTwinsReadingLazyWrapperAndValue.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsChecks.$judgesMockTextByValues.withValue(true) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
					try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				}
			}
		}
		reportContinuation.finish()
		var hubReports = [NodeRecordsReport]()
		for await report in reportStream where report.isMockRoot && report.root.hasSuffix("_MarkTwinHub") {
			hubReports.append(report)
		}
		#expect(hubReports.count == 1)
		let refusals = hubReports.filter { !$0.isLaidOutFromNodeRecords }.map(\.everyRefusal)
		#expect(refusals.isEmpty)
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: files, probes: [DifferentialValueProbe("S\(seed)_MarkTwinHub.mock()")], judgesTextByValues: true, filesToDelete: &filesToDelete)
	}
}
