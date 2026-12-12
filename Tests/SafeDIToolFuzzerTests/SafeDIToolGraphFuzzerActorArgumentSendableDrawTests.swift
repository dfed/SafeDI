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

/// The base corpus's draw of a `@Sendable` builder function built for the argument of an actor a public mock builds
/// (`addingSendableBuilderBeneathPublicMockActorArgument`). The function building `ArgItem` beneath `ArgShelf` is inside
/// the actor's extraction, which `ArgShelf` starts; a mock that starts its extraction in a body with no overrides refuses
/// `ArgShop`, which 2.4.5 lays out. The corpora draw no `ArgShop` (`drawsSendableBuilderBeneathPublicMockActorArgument`),
/// so these tests switch the draw on.
struct SafeDIToolGraphFuzzerActorArgumentSendableDrawTests {
	@Test
	func baseCorpus_drawsSendableBuilderBeneathPublicMockActorArgument_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsSendableBuilderBeneathPublicMockActorArgument.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_ArgShop") else { continue }
			drawn += 1
		}
		#expect(drawn == 121)
	}

	@Test(arguments: [UInt64(290), 691, 767, 2_526, 2_972, 3_339, 3_856, 4_998])
	func generate_acceptsArgShopAndCompiles_whenSendableBuilderIsBuiltForPublicMockActorArgument(seed: UInt64) async throws {
		// The tool lays `ArgShop`'s mock out, as 2.4.5 does, and every generated file compiles. A mock that starts the
		// `@Sendable` function's extraction in a body with no overrides refuses `ArgShop`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsSendableBuilderBeneathPublicMockActorArgument.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_ArgShop"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_ArgShop") } == true)
	}
}
