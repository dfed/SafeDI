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

/// The base corpus's draw of a node built only beneath an edge the mock configurations leave out, whose type a node the
/// mock's overrides reach is built as too (`addingNodeBeneathEdgeConfigurationsLeaveOut`): `OutHolder`'s `OutLeaf`, beneath
/// the edge from `OutMid` to `OutLoop`, beside `OutMid`'s own. The corpora draw no `OutTop`
/// (`drawsNodeBeneathEdgeConfigurationsLeaveOut`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerLeftOutEdgeDrawTests {
	@Test
	func baseCorpus_drawsNodeBeneathEdgeConfigurationsLeaveOut_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var holderBuildsLeafWithBuilder = 0
		for seed in 0..<Self.pinnedSeedCount {
			let source = GraphFuzzerGenerator.$drawsNodeBeneathEdgeConfigurationsLeaveOut.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_OutTop") else { continue }
			drawn += 1
			if source.contains("let innerOutLeafBuilder: Instantiator<S\(seed)_OutLeaf>") {
				holderBuildsLeafWithBuilder += 1
			}
		}
		#expect(drawn == 55)
		#expect(holderBuildsLeafWithBuilder == 40)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func baseCorpus_acceptsFloorOfGraphsDrawingNodeBeneathEdgeConfigurationsLeaveOut_layingOutEachTopFromNodeRecords() async throws {
		// The tool accepts at least the floor of the first drawn graphs and lays out each accepted graph's `OutTop` mock from
		// node records. Another draw of a graph can have the tool reject it, never this one, which holds no shape the tool
		// rejects, so more seeds are run than the floor.
		let drawnSeeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy
			.filter { seed in
				GraphFuzzerGenerator.$drawsNodeBeneathEdgeConfigurationsLeaveOut.withValueInItsOwnFrame(true) {
					GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
				}.contains("_OutTop")
			}
			.prefix(Self.admissionSeedCount)
		var acceptedSeeds = [UInt64]()
		for seed in drawnSeeds {
			let fixture = GraphFuzzerGenerator.$drawsNodeBeneathEdgeConfigurationsLeaveOut.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			let outcome = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
				reportContinuation.yield(report)
			}) {
				try await GraphFuzzerOracle.toolOutcome(of: fixture)
			}
			reportContinuation.finish()
			var topRecordsLayouts = 0
			for await report in reportStream where report.root.hasSuffix("_OutTop") && report.isLaidOutFromNodeRecords {
				topRecordsLayouts += 1
			}
			switch outcome {
			case let .rejected(diagnostics):
				#expect(!diagnostics.contains(GraphFuzzerFixture.typeNamePrefix(forSeed: seed) + "Out"), "seed \(seed) is rejected over the draw’s types: \(diagnostics)")
				continue
			case .accepted:
				break
			}
			acceptedSeeds.append(seed)
			#expect(topRecordsLayouts == 1, "seed \(seed) laid OutTop out from its records \(topRecordsLayouts) times")
		}
		#expect(acceptedSeeds.count >= SafeDIToolGraphFuzzerTests.gatingDrawJudgedGraphFloor, "accepted seeds: \(acceptedSeeds)")
	}

	/// How many of the first drawn seeds the floor's test runs over, more than the floor, since another draw of the graph can
	/// have the tool reject it.
	private static let admissionSeedCount = 20

	/// The seeds the draw's pins count over: the first fifth of the corpus, so that the default run stays short.
	private static let pinnedSeedCount: UInt64 = 1_000

	@Test(arguments: [UInt64(7), 62, 91])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysOutTopFromNodeRecordsWithWalksValues_whenNodeBeneathEdgeConfigurationsLeaveOutHasTypeAnotherNodeConfigures(seed: UInt64) async throws {
		// The first three seeds of the draw whose graphs the tool accepts. Each mock is laid out from node records and builds
		// the walk's values. Seed 62 builds `OutHolder`'s `OutLeaf` through a builder whose record, without the fix, hands
		// it the overrides `OutHolder`'s body was never handed, which refuses the mock (`valuePathResolvesOtherwise`), and
		// the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsNodeBeneathEdgeConfigurationsLeaveOut.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let reports = try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: files, probes: [DifferentialValueProbe("S\(seed)_OutTop.mock()")], filesToDelete: &filesToDelete)
		let topReports = reports.filter { $0.isMockRoot && $0.root.hasSuffix("_OutTop") }
		#expect(topReports.count == 1)
		#expect(topReports.filter { !$0.isLaidOutFromNodeRecords }.map(\.everyRefusal).isEmpty)
	}

	@Test(arguments: [UInt64(7), 62, 91])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_passesTheCorpusOracles_whenNodeBeneathEdgeConfigurationsLeaveOutHasTypeAnotherNodeConfigures(seed: UInt64) async throws {
		// The corpus's own oracles judge each roll as they judge a corpus graph: the tool accepts it, its generated code
		// compiles, and the value oracle finds production's and the mocks' values equal on every route it walks. Seed 62 is
		// refused with the fix reverted (`valuePathResolvesOtherwise`), so its roll fails there.
		// The oracles draw the graph again from its seed, storing every parameter, so the draw stays on throughout.
		try await GraphFuzzerGenerator.$drawsNodeBeneathEdgeConfigurationsLeaveOut.withValue(true) {
			let fixture = GraphFuzzerGenerator.fixture(forSeed: seed)
			#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_OutTop"))
			let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
			guard case .accepted = toolRuns.firstOutcome else {
				Issue.record("seed \(seed) is refused: \(toolRuns.firstOutcome)")
				return
			}
			let compilationFailures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
			#expect(compilationFailures.isEmpty, "\(compilationFailures.values.map { String(describing: $0) }.joined(separator: "\n"))")
			// The value oracle judges the graph wherever generated code is compiled: its value-oracle fixture was generated.
			#expect(toolRuns.valueOracle?.outcome != nil || !compileVerificationIsEnabled)
			let valueFailures = try await GraphFuzzerOracle.valueFailures(of: [toolRuns])
			#expect(valueFailures.isEmpty, "\(valueFailures.values.joined().map(\.details).joined(separator: "\n"))")
		}
	}
}
