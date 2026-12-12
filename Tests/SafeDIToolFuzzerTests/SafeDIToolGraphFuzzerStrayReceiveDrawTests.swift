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

/// The base corpus's draw of a receive only if available inside a loop of builders built several ways, whose label is
/// declared only in a type that gives no form of the receive's (`addingReceiveNoDeclarationAnswersInCycleBuiltSeveralWays`).
/// `StrayC` receives `strayA` as a `StrayOther?`, which no declaration provides, while `StrayB` above `StrayC`'s loop
/// receives it as the root's `StrayA`; the root was refused where the facts handed `StrayC`'s read `StrayB`'s answer. The
/// corpora draw no `StrayRoot` (`drawsReceiveNoDeclarationAnswersInCycleBuiltSeveralWays`), so these tests switch the
/// draw on.
struct SafeDIToolGraphFuzzerStrayReceiveDrawTests {
	@Test
	func baseCorpus_drawsReceiveNoDeclarationAnswersInCycleBuiltSeveralWays_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var buildingBFirst = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReceiveNoDeclarationAnswersInCycleBuiltSeveralWays.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_StrayRoot") else { continue }
			drawn += 1
			if let strayB = source.range(of: "let strayB: S\(seed)_StrayB"), let strayA = source.range(of: "let strayA: S\(seed)_StrayA\n"), strayB.lowerBound < strayA.lowerBound {
				buildingBFirst += 1
			}
		}
		#expect(drawn == 120)
		#expect(buildingBFirst == 74)
	}

	@Test(arguments: [UInt64(12), 155, 210, 396, 564, 609])
	func generate_acceptsStrayRootAndCompiles_whenReceiveOnlyIfAvailableInCycleBuiltSeveralWaysReadsLabelNoDeclarationProvides(seed: UInt64) async throws {
		// The tool generates `StrayRoot`'s code, passing `nil` at every call of `StrayC`, as 2.4.5 does, and every generated
		// file compiles. With the facts handing `StrayC`'s read `StrayB`'s answer, `StrayRoot` is refused and the generation
		// throws.
		let fixture = GraphFuzzerGenerator.$drawsReceiveNoDeclarationAnswersInCycleBuiltSeveralWays.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_StrayRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let strayRootCode = try #require(output.generatedFiles?.values.first { $0.contains("extension S\(seed)_StrayRoot") })
		#expect(!strayRootCode.contains("strayA: S\(seed)_StrayOther?"))
	}
}
