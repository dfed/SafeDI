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
/// that `_received` function. The draw is on in the base corpus, whose oracles judge its values against 2.4.5's.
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
		// The first four corpus graphs that draw `AgainRoot` generate its code, as 2.4.5 does, and every generated file
		// compiles. With the member's function placed where the root's `_received` function returns its call, `AgainRoot`'s
		// code called a function it never declared, and the compile failed.
		let seeds = Array((0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy.filter { seed in
			GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n").contains("S\(seed)_AgainRoot")
		}.prefix(4))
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
			#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_AgainRoot") } == true)
		}
	}

	/// How many graphs of the base corpus draw `AgainRoot`'s tree, as CI's corpus run counts them: owed until the first
	/// run of the draw reports it, so this test fails until the count is copied in.
	private static let pinnedDrawnCount = -1
	/// How many of them have `AgainOwner` receive `againValue` too: owed with `pinnedDrawnCount`.
	private static let pinnedOwnerReceivingValueCount = -1

	/// How many graphs of the base corpus draw `AgainRoot`'s tree, and how many of them have `AgainOwner` receive
	/// `againValue` beside `AgainMate`.
	private static func drawnCounts() -> (drawn: Int, ownerReceivingValue: Int) {
		var drawn = 0
		var ownerReceivingValue = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			guard source.contains("S\(seed)_AgainRoot") else { continue }
			drawn += 1
			if source.components(separatedBy: "@Received let againValue: S\(seed)_AgainValue").count > 2 {
				ownerReceivingValue += 1
			}
		}
		return (drawn, ownerReceivingValue)
	}
}
