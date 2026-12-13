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

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenEveryAcceptedGraphOfTheOwnerBuildsBranchHandsEachBuildItsOwnersValue() async throws {
		// The template's production part (`GraphFuzzerNearestDeclarationProbes`) on every graph of the owner-builds branch
		// the tool accepts, in one batch: from `AgainRoot()`, along every path that goes round the loop at most twice, each
		// `AgainMember` and `AgainMate` holds the very `againValue` of the `AgainOwner` nearest above it. With the inner
		// build's mate function declared beside the outer member's, the `AgainMember` that the inner `AgainMate` builds held
		// the outer owner's `againValue`; seed 7, the branch's first accepted graph, fails so with the fix reverted.
		var graphs = [GraphFuzzerTemplateOracle.Graph]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)
			guard GraphFuzzerFeature.features(of: fixture).contains(.loopOwnerBuildingValueItsMemberReceives),
			      try await Self.toolAccepts(fixture)
			else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			graphs.append(try GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: [ModuleFixture(name: "FuzzApp", packageName: "fuzzpkg", swiftFileContentByFilePath: files)],
				probePaths: GraphFuzzerNearestDeclarationProbes.probePaths(root: "S\(seed)_AgainRoot", propertiesByType: Self.ownerBuildsValueProperties(prefix: "S\(seed)_")),
			))
		}
		#expect(graphs.count == Self.pinnedAcceptedOwnerBuildingValueCount)
		#expect(graphs.count(where: { !$0.probePaths.isEmpty }) >= 10)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes == [GraphFuzzerTemplateOracle.Outcome](repeating: .passed, count: graphs.count))
	}

	/// The properties of the owner-builds branch's types, as `GraphFuzzerNearestDeclarationProbes` walks them: the root
	/// builds `againOwner`; `AgainOwner` builds `againValue` and both builders; `AgainMember` receives `againValue` and
	/// `againMateBuilder` and builds `againOwnerBuilder`; `AgainMate` receives `againValue` and `againMemberBuilder`.
	private static func ownerBuildsValueProperties(prefix: String) -> [String: [GraphFuzzerNearestDeclarationProbes.Property]] {
		[
			"\(prefix)AgainRoot": [.init(label: "againOwner", type: "\(prefix)AgainOwner", kind: .instantiated, form: .value)],
			"\(prefix)AgainOwner": [
				.init(label: "againMemberBuilder", type: "\(prefix)AgainMember", kind: .instantiated, form: .instantiator),
				.init(label: "againMateBuilder", type: "\(prefix)AgainMate", kind: .instantiated, form: .instantiator),
				.init(label: "againValue", type: "\(prefix)AgainValue", kind: .instantiated, form: .value),
			],
			"\(prefix)AgainMember": [
				.init(label: "againMateBuilder", type: "\(prefix)AgainMate", kind: .received, form: .instantiator),
				.init(label: "againValue", type: "\(prefix)AgainValue", kind: .received, form: .value),
				.init(label: "againOwnerBuilder", type: "\(prefix)AgainOwner", kind: .instantiated, form: .instantiator),
			],
			"\(prefix)AgainMate": [
				.init(label: "againMemberBuilder", type: "\(prefix)AgainMember", kind: .received, form: .instantiator),
				.init(label: "againValue", type: "\(prefix)AgainValue", kind: .received, form: .value),
			],
			"\(prefix)AgainValue": [],
		]
	}

	/// How many graphs of the owner-builds branch the tool accepts.
	private static let pinnedAcceptedOwnerBuildingValueCount = 33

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
