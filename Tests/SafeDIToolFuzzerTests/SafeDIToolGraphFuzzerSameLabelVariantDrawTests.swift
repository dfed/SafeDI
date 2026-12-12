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

/// The same-label variant draw (`GraphFuzzerGenerator.sameLabelVariantFixture`): a base corpus graph that is not
/// `Sendable`, with `SameLabelRoot`'s tree added from a stream of its own. `SameLabelSettings`' `sameLabelProfile` closes on
/// `SameLabelRoot`'s lazy `sameLabelProfile`, inside the variant `SameLabelAccount` builds under that label, whose function
/// the type key once called in its place. No corpus draws it, so no corpus pin moves; its graphs are judged here by the
/// corpus's oracles, the compile and value oracles among them.
struct SafeDIToolGraphFuzzerSameLabelVariantDrawTests {
	@Test
	func sameLabelVariantFixture_drawsVariantSharingLabelWithClosedOnPlace_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var throughPage = 0
		var mocked = 0
		for seed in UInt64(0)..<Self.pinnedSeedCount {
			guard let fixture = GraphFuzzerGenerator.sameLabelVariantFixture(forSeed: seed) else { continue }
			let source = fixture.swiftFileContent.joined(separator: "\n")
			#expect(source.contains("class S\(seed)_SameLabelRoot"), "Seed \(seed)")
			drawn += 1
			print("TEMPSHAPE \(seed) page=\(source.contains("_SameLabelPage")) mocked=\(source.contains("@Instantiable(isRoot: true, generateMock: true)\npublic final class S\(seed)_SameLabelRoot")) settingsProfileFirst=\(source.range(of: "sameLabelProfile: S\(seed)_SameLabelProfile").map { r in source[..<r.lowerBound].count } ?? 0)")
			if source.contains("_SameLabelPage") {
				throughPage += 1
			}
			if source.contains("@Instantiable(isRoot: true, generateMock: true)\npublic final class S\(seed)_SameLabelRoot") {
				mocked += 1
			}
		}
		#expect(drawn == 0)
		#expect(throughPage == 0)
		#expect(mocked == 0)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The compile and value oracles judge graphs only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func oracleBatch_passesEveryOracle_forEveryGraphTheToolAccepts() async throws {
		// The floor beside the pins: at least ten graphs of the draw that the tool accepts, each of which every oracle of the
		// corpus judges and passes, the value oracle comparing `SameLabelRoot`'s mock with its production build.
		let counts = try await Self.judge(seeds: Array(UInt64(0)..<Self.oracleBatchSize))
		#expect(counts.drawn == 0)
		#expect(counts.accepted == 0)
		#expect(counts.passed == 0)
		#expect(counts.passed >= 10)
	}

	@Test(arguments: [UInt64(0), 0, 0, 0])
	func generate_compilesSameLabelRoot_whenCycleVariantSharesItsLabelWithClosedOnLazyProperty(seed: UInt64) async throws {
		// The tool generates `SameLabelRoot`'s code, and every generated file compiles. Seeds 0 and 0 build `SameLabelSettings`
		// under `SameLabelAccount`'s label, 0 and 0 `SameLabelPage`; 0 and 0 also mock `SameLabelRoot`. A closer in the
		// variant's body that resolves to the variant's own function of the same label calls a function returning another
		// type, which does not compile: seed 0 fails without the fix.
		let fixture = try #require(GraphFuzzerGenerator.sameLabelVariantFixture(forSeed: seed, storingEveryParameter: true))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_SameLabelRoot") } == true)
	}

	@Test(.enabled(if: SameLabelVariantLongRun.current != nil && compileVerificationIsEnabled, "Set SAFEDI_SAME_LABEL_VARIANT_FROM and SAFEDI_SAME_LABEL_VARIANT_COUNT to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func longRun_passesEveryOracle_whenEnabledByEnvironment() async throws {
		let configuration = try #require(SameLabelVariantLongRun.current)
		let counts = try await Self.judge(seeds: Array(configuration.from..<(configuration.from + configuration.count)))
		print("same-label-variant seeds \(configuration.from)..<\(configuration.from + configuration.count): drawn \(counts.drawn), accepted \(counts.accepted), passed \(counts.passed)")
	}

	// MARK: Private

	/// The seeds the drawn counts are pinned over.
	private static let pinnedSeedCount: UInt64 = 200
	/// The seeds the default test judges with every oracle, in about 30 seconds.
	private static let oracleBatchSize: UInt64 = 0

	/// Draws each seed's graph, runs the tool over those drawn and judges them with the corpus's oracles, recording an
	/// issue for every failure, and counts the graphs drawn, accepted, and accepted, compared by the value oracle and passing.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func judge(seeds: [UInt64]) async throws -> (drawn: Int, accepted: Int, passed: Int) {
		let fixtures = seeds.compactMap { GraphFuzzerGenerator.sameLabelVariantFixture(forSeed: $0) }
		let toolRuns = try await GraphFuzzerOracle.valuesInOrder(of: fixtures, concurrent: ProcessInfo.processInfo.activeProcessorCount) { fixture in
			try await GraphFuzzerOracle.toolRuns(of: fixture)
		}
		let results = try await GraphFuzzerOracle.results(of: toolRuns)
		for result in results {
			if let failure = result.failure {
				Issue.record(failure.issueComment(fixture: result.fixture))
			}
		}
		let accepted = results.filter(\.isAccepted)
		return (fixtures.count, accepted.count, accepted.count { $0.failure == nil && $0.isComparedByValueOracle })
	}
}

/// The seeds `SafeDIToolGraphFuzzerSameLabelVariantDrawTests`' long run draws, read from `SAFEDI_SAME_LABEL_VARIANT_FROM`
/// and `SAFEDI_SAME_LABEL_VARIANT_COUNT`.
struct SameLabelVariantLongRun {
	let from: UInt64
	let count: UInt64

	static var current: SameLabelVariantLongRun? {
		let environment = ProcessInfo.processInfo.environment
		guard let from = environment["SAFEDI_SAME_LABEL_VARIANT_FROM"].flatMap(UInt64.init), let count = environment["SAFEDI_SAME_LABEL_VARIANT_COUNT"].flatMap(UInt64.init) else { return nil }
		return SameLabelVariantLongRun(from: from, count: count)
	}
}
