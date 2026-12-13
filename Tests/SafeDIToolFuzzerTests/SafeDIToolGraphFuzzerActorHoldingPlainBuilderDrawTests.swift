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
			guard Self.declaresSentHost(source, seed: seed) else { continue }
			drawn += 1
		}
		#expect(drawn == 113)
	}

	@Test
	func baseCorpus_acceptsSentHostInAtLeastTenDrawnGraphs_whenActorHoldingPlainBuilderIsBuiltInSendableBuilder() async {
		// The floor beside the pin: the tool generates `SentHost`'s mock in at least ten of the graphs that draw it, so the
		// draw keeps standing in for its unit tests.
		let accepted = await Self.acceptedSentHostGraphs(atLeast: 10) { _ in true }
		#expect(accepted >= 10)
	}

	@Test
	func baseCorpus_acceptsSentHostInAtLeastTenDrawnGraphs_whenSentHostAlsoBuildsActorOutsideSendableBuilder() async {
		// The floor of the second path: the tool generates `SentHost`'s mock in at least ten of the graphs whose `SentHost`
		// also builds `SentStore` by value, outside the `@Sendable` builder function.
		let accepted = await Self.acceptedSentHostGraphs(atLeast: 10) { fixture in Self.sentHostBuildsStoreByValue(fixture) }
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(8), 461, 652, 1_062, 1_185, 1_202, 3_994, 4_257])
	func generate_acceptsSentHostAndCompiles_whenActorHoldingPlainBuilderIsBuiltInSendableBuilder(seed: UInt64) async throws {
		// The tool lays `SentHost`'s mock out, as 2.4.5 does, and every generated file compiles. A mock that refuses every
		// wrapper sent to an actor beneath a `@Sendable` builder function refuses `SentHost`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsActorHoldingPlainBuilderBeneathSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(Self.declaresSentHost(fixture.swiftFileContent.joined(separator: "\n"), seed: seed))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles[Self.sentHostMockFileName(fixture)] != nil)
	}

	@Test(arguments: [UInt64(19), 230, 272, 317, 474, 587, 824, 881])
	func generate_acceptsSentHostAndCompiles_whenSentHostAlsoBuildsActorOutsideSendableBuilder(seed: UInt64) async throws {
		// `SentHost` builds `SentStore` by value too, so the plain builder `SentStore` holds has a parent outside the
		// `@Sendable` builder function, whose body binds the builder's override of its own overrides. A mock that refuses a
		// wrapper sent to an actor with a parent outside such a function refuses `SentHost`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsActorHoldingPlainBuilderBeneathSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(Self.sentHostBuildsStoreByValue(fixture))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles[Self.sentHostMockFileName(fixture)] != nil)
	}

	/// Whether `source` declares `SentHost`, the draw's root, for `seed`.
	private static func declaresSentHost(_ source: String, seed: UInt64) -> Bool {
		GraphFuzzerSeamDependencyDraw.declaredTypeNames(in: source, prefix: "S\(seed)_SentHost") == ["S\(seed)_SentHost"]
	}

	/// Whether the fixture's `SentHost` builds `SentStore` by value as well as through its `@Sendable` builder.
	private static func sentHostBuildsStoreByValue(_ fixture: GraphFuzzerFixture) -> Bool {
		guard let hostFile = fixture.swiftFileContent.first(where: { declaresSentHost($0, seed: fixture.seed) }) else { return false }
		return hostFile.split(separator: "\n").filter { $0 == "\t@Instantiated let sentStore: S\(fixture.seed)_SentStore" }.count == 1
	}

	/// The name of the mock file the tool writes for the file of the fixture that declares `SentHost`, named `F<index>.swift`.
	private static func sentHostMockFileName(_ fixture: GraphFuzzerFixture) -> String {
		let index = fixture.swiftFileContent.firstIndex { declaresSentHost($0, seed: fixture.seed) } ?? -1
		return String(format: "F%03d+SafeDIMock.swift", index)
	}

	/// The number of the corpus's graphs, up to `floor`, that draw `SentHost`, pass `isCounted`, and whose `SentHost` mock
	/// the tool generates.
	private static func acceptedSentHostGraphs(atLeast floor: Int, where isCounted: (GraphFuzzerFixture) -> Bool) async -> Int {
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsActorHoldingPlainBuilderBeneathSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard declaresSentHost(fixture.swiftFileContent.joined(separator: "\n"), seed: seed), isCounted(fixture) else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.mockFiles[sentHostMockFileName(fixture)] != nil
			else { continue }
			accepted += 1
			guard accepted < floor else { break }
		}
		return accepted
	}
}
