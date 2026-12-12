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

/// The base corpus's draw of a lazy cycle built two ways whose non-`Sendable` wrapper's label is renamed and received only
/// if available inside a `@Sendable` builder (`addingLazyCycleAliasInSendableBuilder`). `LazyAliasRow`, an actor built
/// through a `SendableInstantiator`, receives `lazyAliasStore` as a `LazyAliasStore?`, a label the root and the cell hold
/// as a `LazilyInstantiated`; a tool that reads the wrapper inside the `@Sendable` builder refuses the graph, which 2.4.6
/// generates. The corpora draw no `LazyAliasRoot` (`drawsLazyCycleAliasInSendableBuilder`), so these tests switch the
/// draw on.
struct SafeDIToolGraphFuzzerLazyCycleAliasDrawTests {
	@Test
	func baseCorpus_drawsLazyCycleAliasInSendableBuilder_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsLazyCycleAliasInSendableBuilder.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_LazyAliasRoot") else { continue }
			drawn += 1
		}
		#expect(drawn == 435)
	}

	@Test
	func baseCorpus_generatesLazyAliasRootInAtLeastTenDrawnGraphs_whenLazyCycleAliasIsReadInSendableBuilder() async throws {
		// The floor beside the pin: the tool generates `LazyAliasRoot`'s tree in at least ten of the graphs that draw it, so
		// the draw keeps standing in for its unit tests.
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsLazyCycleAliasInSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("_LazyAliasRoot") else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.generatedFiles?.values.contains(where: { $0.contains("extension S\(seed)_LazyAliasRoot") }) == true
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(1), 7, 23, 51, 68, 69, 256, 527])
	func generate_acceptsLazyAliasRootAndCompiles_whenRowInSendableBuilderRenamesLazyCycleWrapper(seed: UInt64) async throws {
		// The tool generates `LazyAliasRoot`'s tree, as 2.4.6 does, and every generated file compiles. A tool that reads
		// the non-`Sendable` wrapper inside the row's `@Sendable` builder refuses the graph, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsLazyCycleAliasInSendableBuilder.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_LazyAliasRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("S\(seed)_LazyAliasRoot") } == true)
	}
}
