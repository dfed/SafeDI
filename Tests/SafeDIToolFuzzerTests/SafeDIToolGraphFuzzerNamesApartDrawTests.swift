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

/// The base corpus's draw of a mock root that names a label's overrides apart where one caller of a shared reader
/// forwards its own (`addingNamesApartSeenFromOneCaller`): `ApartRoot` opens `ApartForwarding`, which is forwarded
/// `apartService`, and builds `ApartPlain`, which declares none, and `ApartGauge`, whose only-if-available receive of an
/// instantiator under the label makes `mock()` name the overrides apart. Both callers reach one variant of the
/// `ApartMiddle` that builds the reader, so node records refuse the mock root and keep its walk. The corpora draw no
/// `ApartRoot` (`drawsNamesApartSeenFromOneCaller`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerNamesApartDrawTests {
	@Test
	func baseCorpus_drawsNamesApartSeenFromOneCaller_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = [UInt64]()
		var renaming = [UInt64]()
		var sendable = [UInt64]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsNamesApartSeenFromOneCaller.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_ApartRoot") else { continue }
			drawn.append(seed)
			if source.contains("fulfilledByDependencyNamed: \"apartService\"") {
				renaming.append(seed)
			}
			if source.contains("SendableInstantiator<S\(seed)_ApartForwarding>") {
				sendable.append(seed)
			}
		}
		#expect(drawn.count == 192)
		#expect(renaming.count == 94)
		#expect(sendable.count == 26)
	}

	@Test(arguments: [UInt64(73), 78, 280])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_keepsApartRootsWalk_whenOneCallerOfSharedReaderForwardsLabelMockRootNamesApart(seed: UInt64) async throws {
		// Seeds 73 and 78 rename the label and seed 280 receives it, through `Instantiator`s. Node records refuse
		// `ApartRoot`'s mock for the names apart one variant's calls see (`onlyIfAvailableAnsweredApart`) and keep the
		// walk's text. Without that refusal the root is refused later, as not laid out, and the first expectation fails.
		// In a graph of `Sendable` types the records lay the root out as the walk writes it, so no roll is of one.
		let fixture = GraphFuzzerGenerator.$drawsNamesApartSeenFromOneCaller.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		// The mock gate's four switches, with which the mock gate found the defect.
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
						try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
							try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
						}
					}
				}
			}
		}
		reportContinuation.finish()
		var refusals = [String?]()
		for await report in reportStream where report.isMockRoot && report.root.hasSuffix("_ApartRoot") {
			refusals.append(report.refusal)
		}
		#expect(refusals == ["onlyIfAvailableAnsweredApart"])
		#expect(output.mockFiles.filter { $0.key.contains("ApartRoot") } == walkOutput.mockFiles.filter { $0.key.contains("ApartRoot") })
	}
}
