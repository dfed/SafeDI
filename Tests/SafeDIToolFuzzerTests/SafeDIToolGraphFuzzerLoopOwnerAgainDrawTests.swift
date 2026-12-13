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

/// The base corpus's draw of a loop of builders whose owner a member builds again beside a value of its own
/// (`addingLoopOwnerBuiltAgainWithValueOfItsOwn`): the loop is built twice, and each build's `AgainMate` reads the
/// `againValue` that build binds. A layout that placed `AgainMember`'s function where the root's `_received` function
/// returns its call wrote it nowhere, and the root's code called a function it never declared; 2.4.5 declares it beside
/// that `_received` function. The draw is on in the base corpus, with production code alone: `AgainRoot` is declared
/// `generateMock: false`, so the value oracle gives it no `mock()` and the corpus compiles its production code.
struct SafeDIToolGraphFuzzerLoopOwnerAgainDrawTests {
	@Test
	func baseCorpus_drawsLoopOwnerBuiltAgainWithValueOfItsOwn_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff. The counts are copied from the corpus
		// run's output.
		let counts = Self.drawnCounts()
		#expect(counts.drawn == Self.pinnedDrawnCount)
		#expect(counts.ownerReceivingValue == Self.pinnedOwnerReceivingValueCount)
	}

	@Test
	func baseCorpus_drawsLoopOwnerBuiltAgainWithValueOfItsOwn_inAtLeastTenGraphsOfEachShape() {
		// Below ten graphs a shape no longer stands in for unit tests.
		let counts = Self.drawnCounts()
		#expect(counts.ownerReceivingValue >= 10)
		#expect(counts.drawn - counts.ownerReceivingValue >= 10)
	}

	@Test
	func generate_writesEveryFunctionTheRootCallsAndCompiles_whenCorpusGraphsDrawLoopOwnerBuiltAgain() async throws {
		// The first four corpus graphs that draw `AgainRoot` and that the tool accepts generate its code, as 2.4.5 does, and
		// every generated file compiles. A corpus graph can be refused for another of its types (a type it leaves missing on
		// purpose), so the seeds are the first four the tool accepts. With the member's function placed where the root's
		// `_received` function returns its call, `AgainRoot`'s code called a function it never declared: the tool accepted
		// the graph, and the compile failed.
		let drawingSeeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy.filter { seed in
			Self.drawsAgainRoot(GraphFuzzerGenerator.fixture(forSeed: seed))
		}
		var seeds = [UInt64]()
		for seed in drawingSeeds where seeds.count < 4 {
			if try await Self.toolAccepts(GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)) {
				seeds.append(seed)
			}
		}
		#expect(seeds.count == 4)
		for seed in seeds {
			let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			// Which file holds the root's extension follows the fixture's files, so its declaration line is looked for whole.
			let generatedLines = (output.generatedFiles ?? [:]).values.flatMap { $0.split(separator: "\n").map(String.init) }
			#expect(generatedLines.firstIndex(of: "extension S\(seed)_AgainRoot {") != nil)
		}
	}

	/// How many graphs of the base corpus draw `AgainRoot`'s tree, as the corpus run counts them.
	private static let pinnedDrawnCount = 126
	/// How many of them have `AgainOwner` receive `againValue` too.
	private static let pinnedOwnerReceivingValueCount = 65

	/// Whether the fixture draws `AgainRoot`'s tree, as the corpus counts the feature.
	private static func drawsAgainRoot(_ fixture: GraphFuzzerFixture) -> Bool {
		GraphFuzzerFeature.features(of: fixture).isSuperset(of: [.loopOwnerBuiltAgainWithValueOfItsOwn])
	}

	/// Whether the tool generates code for the fixture the way the compile test runs it, without compiling the output.
	private static func toolAccepts(_ fixture: GraphFuzzerFixture) async throws -> Bool {
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			return true
		} catch {
			return false
		}
	}

	/// How many graphs of the base corpus draw `AgainRoot`'s tree, and how many of them have `AgainOwner` receive
	/// `againValue` beside `AgainMate`.
	private static func drawnCounts() -> (drawn: Int, ownerReceivingValue: Int) {
		var drawn = 0
		var ownerReceivingValue = 0
		for (seed, fixture) in (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy.map({ ($0, GraphFuzzerGenerator.fixture(forSeed: $0)) }) where Self.drawsAgainRoot(fixture) {
			let source = fixture.swiftFileContent.joined(separator: "\n")
			drawn += 1
			if source.components(separatedBy: "@Received let againValue: S\(seed)_AgainValue").count > 2 {
				ownerReceivingValue += 1
			}
		}
		return (drawn, ownerReceivingValue)
	}
}
