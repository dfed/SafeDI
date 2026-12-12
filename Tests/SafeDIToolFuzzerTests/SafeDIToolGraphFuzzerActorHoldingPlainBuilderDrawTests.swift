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

/// The base corpus's draw of an actor that holds a plain builder and is built inside a `@Sendable` builder function, and
/// sometimes outside it too (`addingActorHoldingPlainBuilderBeneathSendableBuilder`). `SentHost`'s mock reads the plain
/// builder's override into a local each body that builds it binds, inside the `@Sendable` function too; a mock that
/// refuses a wrapper sent to an actor beneath such a function refuses `SentHost`, which 2.4.5 lays out. The corpora draw no
/// `SentHost` (`drawsActorHoldingPlainBuilderBeneathSendableBuilder`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerActorHoldingPlainBuilderDrawTests {
	@Test
	func baseCorpus_drawsActorHoldingPlainBuilderBeneathSendableBuilder_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsActorHoldingPlainBuilderBeneathSendableBuilder.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_SentHost") else { continue }
			drawn += 1
		}
		#expect(drawn == 113)
	}

	@Test(arguments: [UInt64(8), 461, 652, 1_062, 1_185, 1_202, 3_994, 4_257])
	func generate_acceptsSentHostAndCompiles_whenActorHoldingPlainBuilderIsBuiltInSendableBuilder(seed: UInt64) async throws {
		// The tool lays `SentHost`'s mock out, as 2.4.5 does, and every generated file compiles. A mock that refuses every
		// wrapper sent to an actor beneath a `@Sendable` builder function refuses `SentHost`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsActorHoldingPlainBuilderBeneathSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_SentHost"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_SentHost") } == true)
	}

	@Test(arguments: [UInt64(19), 230, 272, 317, 474, 587, 824, 881])
	func generate_acceptsSentHostAndCompiles_whenSentHostAlsoBuildsActorOutsideSendableBuilder(seed: UInt64) async throws {
		// `SentHost` builds `SentStore` by value too, so the plain builder `SentStore` holds has a parent outside the
		// `@Sendable` builder function, whose body binds the builder's override of its own overrides. A mock that refuses a
		// wrapper sent to an actor with a parent outside such a function refuses `SentHost`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsActorHoldingPlainBuilderBeneathSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		let source = fixture.swiftFileContent.joined(separator: "\n")
		#expect(source.contains("let sentStore: S\(seed)_SentStore"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_SentHost") } == true)
	}
}
