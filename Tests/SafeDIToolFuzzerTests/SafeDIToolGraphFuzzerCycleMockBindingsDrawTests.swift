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

/// The base corpus's draw of a production root that declares every value a cycle member's mock binds, over a cycle entered
/// at two identities (`addingRootDeclaringWhatCycleMockBinds`): `FoldBack` builds `FoldHead` by value and through an erased
/// builder, and `FoldRoot` declares what `FoldBack` declares, so no module fold clears what a world's per-path fold
/// reports. A fold that walks the cycle one round past the entry it closed on finds a `@Sendable` function capturing
/// `lazyAnyFoldValue`, which none does, and refuses `FoldRoot`, which 2.4.5 accepts. The corpora draw no `FoldRoot`
/// (`drawsRootDeclaringWhatCycleMockBinds`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerCycleMockBindingsDrawTests {
	@Test
	func baseCorpus_drawsRootDeclaringWhatCycleMockBinds_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsRootDeclaringWhatCycleMockBinds.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_FoldRoot") else { continue }
			drawn += 1
		}
		#expect(drawn == 134)
	}

	@Test(arguments: [UInt64(0), 198, 212, 290])
	func generate_acceptsFoldRootAndCompiles_whenCycleEnteredAtTwoIdentitiesBeneathRootDeclaringWhatMockBinds(seed: UInt64) async throws {
		// The tool accepts `FoldRoot`, as 2.4.5 does, and its code and every mock compile. A fold that walks the cycle one
		// round too many refuses `FoldRoot`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsRootDeclaringWhatCycleMockBinds.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_FoldRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_FoldRoot") } == true)
	}
}
