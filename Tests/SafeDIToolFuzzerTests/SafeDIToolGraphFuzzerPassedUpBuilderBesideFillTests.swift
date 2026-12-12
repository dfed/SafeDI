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
import Testing
@testable import SafeDIToolTestSupport

/// The public mock corpus's draw of a mocked consumer that passes up one builder from a call inside a public mock's fill
/// and from a call at its own level (`GraphFuzzerPublicMockDraw.drawBuilderPassedUpInsideAndBesideFill`): `PassUpRoot`
/// builds `PassUpShell`, whose place `PassUpLive` fills, and `PassUpLive` or `PassUpOther` at its own level, each of
/// which instantiates `passUpStore`, which nothing fulfills. The corpus draws none of it
/// (`drawsBuilderPassedUpInsideAndBesideFill`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerPassedUpBuilderBesideFillTests {
	@Test
	func publicMockCorpus_drawsBuilderPassedUpInsideAndBesideFill_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var rootLevelOther = 0
		var lazy = 0
		var sendableLazy = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount) {
			let source = GraphFuzzerPublicMockDraw.$drawsBuilderPassedUpInsideAndBesideFill.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_PassUpRoot:") else { continue }
			drawn += 1
			if source.contains("_PassUpOther:") {
				rootLevelOther += 1
			}
			if source.contains("passUpStore: SendableLazilyInstantiated<") {
				sendableLazy += 1
			} else if source.contains("passUpStore: LazilyInstantiated<") {
				lazy += 1
			}
		}
		#expect(drawn == 562)
		#expect(rootLevelOther == 276)
		#expect(lazy == 185)
		#expect(sendableLazy == 61)
	}

	@Test(arguments: [UInt64(2), 5, 8, 13, 17, 26])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func publicMockCorpus_generatesAndJudgesGraph_whenConsumerPassesUpOneBuilderInsideAndBesideFill(seed: UInt64) async throws {
		// Every seed draws a cell of its own: 13 a plain place and 5 with `PassUpOther` at the root's level, 8 and 17 the
		// `LazilyInstantiated` forms, 2 and 26 the `SendableLazilyInstantiated` one. Each is refused as a graph SafeDI cannot
		// yet generate (`notLaidOut`) with the fill reading the name `mock()` binds the builder apart by, and its feature and
		// known-right paths then disagree on acceptance.
		let results = try await GraphFuzzerPublicMockDraw.$drawsBuilderPassedUpInsideAndBesideFill.withValue(true) {
			try await GraphFuzzerOracle.results(forSeeds: [seed], features: [.generateMockPublic])
		}
		for result in results {
			#expect(result.fixture.swiftFileContent.joined().contains("_PassUpRoot:"))
			// A graph the tool refuses as one it cannot yet generate is judged by no oracle, so the seed must be accepted.
			switch result.outcome {
			case .accepted:
				break
			case let .rejected(diagnostics):
				Issue.record("Seed \(seed) is rejected: \(diagnostics)")
			}
			for finding in GraphFuzzerFinding.findings(failure: result.failure, laterFailures: result.laterFailures, knownIssue: nil, retentionIsJudged: result.isJudgedForRetention) {
				switch finding {
				case .passed:
					break
				case let .failure(failure):
					Issue.record(failure.issueComment(fixture: result.fixture))
				case .knownIssue, .staleKnownIssue, .staleRenamedGraphDifference, .staleBuilderSurfaceSignature, .staleLeakEntry:
					Issue.record("Seed \(seed): \(finding)")
				}
			}
		}
	}
}
