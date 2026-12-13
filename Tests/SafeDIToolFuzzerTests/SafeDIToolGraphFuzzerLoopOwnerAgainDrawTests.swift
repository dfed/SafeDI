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
/// that `_received` function. In half its graphs `AgainOwner` builds the `againValue` its `AgainMember` receives: a layout
/// declared the inner build's `AgainMate` function beside the outer `AgainMember`'s, where its call of the `_received`
/// function by name found the outer build's, so the inner `AgainMember` read the outer `againValue` (row213-production).
/// The draw is on in the base corpus, with production code alone: `AgainRoot` is declared `generateMock: false`, so the
/// value oracle gives it no `mock()` and the corpus compiles its production code.
struct SafeDIToolGraphFuzzerLoopOwnerAgainDrawTests {
	@Test
	func baseCorpus_drawsLoopOwnerBuiltAgainWithValueOfItsOwn_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff. The counts are copied from the corpus
		// run's output.
		let counts = Self.drawnCounts()
		#expect(counts.drawn == Self.pinnedDrawnCount)
		#expect(counts.ownerReceivingValue == Self.pinnedOwnerReceivingValueCount)
		#expect(counts.ownerBuildingValue == Self.pinnedOwnerBuildingValueCount)
	}

	@Test
	func baseCorpus_drawsLoopOwnerBuiltAgainWithValueOfItsOwn_inAtLeastTenGraphsOfEachShape() {
		// Below ten graphs a shape no longer stands in for unit tests.
		let counts = Self.drawnCounts()
		#expect(counts.ownerReceivingValue >= 10)
		#expect(counts.ownerBuildingValue >= 10)
		#expect(counts.drawn - counts.ownerReceivingValue - counts.ownerBuildingValue >= 10)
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generatedCode_handsEveryBuildOfTheLoopItsOwnersValue_whenCorpusGraphsOwnerBuildsTheValueItsMemberReceives() async throws {
		// The Manual's rule that a receiver holds the object its nearest declaration binds, judged at run time in the first
		// corpus graph of the owner-builds branch that the tool accepts. Each lap builds an `AgainOwner` again through the
		// `AgainMember` its `AgainMate` builds, and every `AgainMember` and `AgainMate` of that lap must hold that owner's
		// very `againValue` (`===`), which differs from the lap before. With the inner build's mate function declared beside
		// the outer member's, the inner `AgainMember` held the outer owner's `againValue`.
		let drawingSeeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy.filter { seed in
			GraphFuzzerFeature.features(of: GraphFuzzerGenerator.fixture(forSeed: seed)).contains(.loopOwnerBuildingValueItsMemberReceives)
		}
		var acceptedSeed: UInt64?
		for seed in drawingSeeds where acceptedSeed == nil {
			if try await Self.toolAccepts(GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)) {
				acceptedSeed = seed
			}
		}
		let seed = try #require(acceptedSeed)
		#expect(seed == Self.firstAcceptedOwnerBuildingValueSeed)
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
		let path = try DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles))
		let printed = try await DifferentialValueOracle.output(of: path, running: """
		let root = S\(seed)_AgainRoot()
		var owner = root.againOwner
		for lap in 1...3 {
		    let member = owner.againMemberBuilder.instantiate()
		    let mate = owner.againMateBuilder.instantiate()
		    let matesMember = mate.againMemberBuilder.instantiate()
		    let membersMate = member.againMateBuilder.instantiate()
		    print("lap \\(lap): member \\(member.againValue === owner.againValue), mate \\(mate.againValue === owner.againValue), mate's member \\(matesMember.againValue === owner.againValue), member's mate \\(membersMate.againValue === owner.againValue)")
		    let nextOwner = matesMember.againOwnerBuilder.instantiate()
		    print("lap \\(lap): the next owner builds a value of its own: \\(nextOwner.againValue !== owner.againValue)")
		    owner = nextOwner
		}
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		lap 1: member true, mate true, mate's member true, member's mate true
		lap 1: the next owner builds a value of its own: true
		lap 2: member true, mate true, mate's member true, member's mate true
		lap 2: the next owner builds a value of its own: true
		lap 3: member true, mate true, mate's member true, member's mate true
		lap 3: the next owner builds a value of its own: true

		""")
	}

	/// The first graph of the base corpus whose `AgainOwner` builds the `againValue` its `AgainMember` receives and that
	/// the tool accepts.
	private static let firstAcceptedOwnerBuildingValueSeed: UInt64 = 7

	/// How many graphs of the base corpus draw `AgainRoot`'s tree, as the corpus run counts them.
	private static let pinnedDrawnCount = 126
	/// How many of them have `AgainOwner` receive `againValue` too.
	private static let pinnedOwnerReceivingValueCount = 33
	/// How many of them have `AgainOwner` build the `againValue` its `AgainMember` receives.
	private static let pinnedOwnerBuildingValueCount = 61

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

	/// How many graphs of the base corpus draw `AgainRoot`'s tree, how many of them have `AgainOwner` receive
	/// `againValue` beside `AgainMate`, and how many have `AgainOwner` build the `againValue` its `AgainMember` receives.
	private static func drawnCounts() -> (drawn: Int, ownerReceivingValue: Int, ownerBuildingValue: Int) {
		var drawn = 0
		var ownerReceivingValue = 0
		var ownerBuildingValue = 0
		for (seed, fixture) in (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy.map({ ($0, GraphFuzzerGenerator.fixture(forSeed: $0)) }) where Self.drawsAgainRoot(fixture) {
			let source = fixture.swiftFileContent.joined(separator: "\n")
			drawn += 1
			if GraphFuzzerFeature.features(of: fixture).contains(.loopOwnerBuildingValueItsMemberReceives) {
				ownerBuildingValue += 1
			} else if source.components(separatedBy: "@Received let againValue: S\(seed)_AgainValue").count > 2 {
				ownerReceivingValue += 1
			}
		}
		return (drawn, ownerReceivingValue, ownerBuildingValue)
	}
}
