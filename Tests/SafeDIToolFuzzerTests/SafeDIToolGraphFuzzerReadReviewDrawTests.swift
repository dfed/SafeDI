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

/// The base corpus's draws of the shapes in which a read review of the generator found a value that differs from 2.4.5's.
/// The corpora draw none of them (`drawsReadReviewFinds`) until the generator hands each reader 2.4.5's value, so these
/// tests switch the draws on; the value hunts switch them on too, and compare each reader with 2.4.5's.
struct SafeDIToolGraphFuzzerReadReviewDrawTests {
	@Test
	func baseCorpus_drawsOnlyIfAvailableReadInCycleReenteredTwoWays_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var reenteredTwoWays = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_ReentryTop") else { continue }
			drawn += 1
			if source.contains("_ReentrySide") {
				reenteredTwoWays += 1
			}
		}
		#expect(drawn == 595)
		#expect(reenteredTwoWays == 479)
	}

	@Test(arguments: [UInt64(12), 14, 93, 141])
	func generate_acceptsReentryTopAndCompiles_whenCycleIsReenteredBeneathTypeInstantiatingLabelItsMiddleReadsOnlyIfAvailable(seed: UInt64) async throws {
		// 2.4.5 accepts `ReentryTop`'s tree, and its mock compiles; so must the line, whatever value it hands each reader.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_ReentryTop"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_ReentryTop") } == true)
	}
}
