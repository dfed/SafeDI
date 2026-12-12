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

/// The base corpus's draw of a loop of builders a level of another type than its home builds (`addingLoopLevelOfAnotherType`):
/// `LevelLoopRoot`'s mock is home to the loop `LevelLoopMember` ↔ `LevelLoopMate`, which `LevelLoopLevel` builds too,
/// so each level hands the members a struct of its fields. The root builds only the mate in some graphs, and reaches
/// the level only through `LevelLoopReturn`, which leaves it out, in others. The corpora draw no `LevelLoopRoot`
/// (`drawsLoopLevelOfAnotherType`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerLoopLevelDrawTests {
	@Test
	func baseCorpus_drawsLoopLevelOfAnotherType_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var rootBuildsOnlyMate = 0
		var levelEnteredLeftOut = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsLoopLevelOfAnotherType.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_LevelLoopRoot") else { continue }
			drawn += 1
			// The root's declaration runs from its name to the first line that closes a type after it.
			if let rootStart = source.range(of: "class S\(seed)_LevelLoopRoot"), let rootEnd = source.range(of: "\n}", range: rootStart.upperBound..<source.endIndex), !source[rootStart.lowerBound..<rootEnd.lowerBound].contains("levelLoopMemberBuilder") {
				rootBuildsOnlyMate += 1
			}
			if source.contains("_LevelLoopReturn") {
				levelEnteredLeftOut += 1
			}
		}
		#expect(drawn == 286)
		#expect(rootBuildsOnlyMate == 149)
		#expect(levelEnteredLeftOut == 149)
	}

	@Test(arguments: [UInt64(3), 164, 59, 83, 87, 141])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysLevelLoopRootOutFromNodeRecordsWithWalksValues_whenLevelOfAnotherTypeBuildsLoop(seed: UInt64) async throws {
		// Seeds 3 and 164 have the root build only the mate, so it only makes the member again, which the level's place binds;
		// 59 and 83 reach the level through `LevelLoopReturn`, which leaves it out, so each member made again beneath it has a
		// stamp of its own; 87 and 141 draw both. Without either fix, a seed of its cell fails: the mock reads a `levelLoopMemberBuilder`
		// no scope binds, or every member made again beneath the level left out shares one stamp.
		let fixture = GraphFuzzerGenerator.$drawsLoopLevelOfAnotherType.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		reportContinuation.finish()
		var levelLoopRootReports = [NodeRecordsReport]()
		for await report in reportStream where report.isMockRoot && report.root.hasSuffix("_LevelLoopRoot") {
			levelLoopRootReports.append(report)
		}
		#expect(levelLoopRootReports.count == 1)
		let refusals = levelLoopRootReports.filter { !$0.isLaidOutFromNodeRecords }.map(\.everyRefusal)
		#expect(refusals.isEmpty)
		// The level is reached through `LevelLoopReturn` where the configurations leave it out, else directly. The walk lays
		// this mock out from node records too, so 2.4.5's value is given: beneath a level left out, each member a mate makes
		// again has a stamp of its own; beneath the root's level, each reads the stamp of `mock()`'s configuration, made once.
		let root = "S\(seed)_LevelLoopRoot"
		let levelIsEnteredLeftOut = fixture.swiftFileContent.joined().contains("_LevelLoopReturn")
		let level = levelIsEnteredLeftOut
			? "\(root).mock().levelLoopReturnBuilder.instantiate().levelLoopLevelBuilder.instantiate()"
			: "\(root).mock().levelLoopLevelBuilder.instantiate()"
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: files, probes: [
			DifferentialValueProbe("\(root).mock()"),
			DifferentialValueProbe("\(level).levelLoopMemberBuilder.instantiate().levelLoopMateBuilder.instantiate().levelLoopMemberBuilder.instantiate()"),
			DifferentialValueProbe(
				name: "whether two members made again beneath the level share a stamp",
				expression: "{ let level = \(level); return level.levelLoopMemberBuilder.instantiate().levelLoopMateBuilder.instantiate().levelLoopMemberBuilder.instantiate().stamp === level.levelLoopMateBuilder.instantiate().levelLoopMemberBuilder.instantiate().levelLoopMateBuilder.instantiate().levelLoopMemberBuilder.instantiate().stamp }()",
				knownRightExpression: levelIsEnteredLeftOut ? "false" : "true",
			),
		], filesToDelete: &filesToDelete)
	}
}
