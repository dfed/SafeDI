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

/// The "place on several ways" draw (`GraphFuzzerPlaceOnSeveralWaysDraw`): a public mock that leads to one place on several
/// ways, and an app that fills it with a type that builds the mock's types again. The tool must refuse the graphs that
/// release 2.4.6 refuses: where it doesn't, the mock hands the app's type another instance without a word.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `outcomes_failOnlyAsKnownIssues…`, `knownIssues_…`:
///   `outcome_refusesWhatRelease246Refuses_forEveryJudgedSeed` judges all 200 seeds, by name, and the draw has no known issue.
/// - `outcomes_pass_forTheSeeds…`, `reFindingSeeds_…`: the seeds that find the fault again are among those 200, named at
///   `seedsRelease246RefusesInApp`.
/// - `outcomes_sayNoProbes…`, `outcomes_sayValuesWereNotJudged…`, `isJudged_isFalse…`: the oracle
///   (`GraphFuzzerPlaceOnSeveralWaysOracle`) reads which graphs SafeDI refuses and runs no probe, so it has no such outcome.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`:
///   `outcome_tellsGeneratedCodeThatDrawsAWarning_fromCodeThatIsAcceptedOrDoesNotCompile` is both.
struct SafeDIToolGraphFuzzerPlaceOnSeveralWaysDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.seedCount {
			#expect(GraphFuzzerPlaceOnSeveralWaysDraw.draw(seed: seed) == GraphFuzzerPlaceOnSeveralWaysDraw.draw(seed: seed), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheJudgedSeeds() {
		let draws = (UInt64(0)..<Self.seedCount).map(GraphFuzzerPlaceOnSeveralWaysDraw.draw(seed:))
		for typeCount in 2...5 {
			#expect(draws.contains { $0.types.count == typeCount }, "\(typeCount) types")
		}
		for form in GraphFuzzerPlaceOnSeveralWaysDraw.Form.allCases {
			#expect(draws.contains { $0.types.contains { $0.edges.contains { $0.form == form } } }, "\(form) in the library")
			#expect(draws.contains { $0.fillEdges.contains { $0.form == form } }, "\(form) in the fill")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.placeIsBuilder == isDrawn && $0.hasMiddleModule }, "builder \(isDrawn) beside a middle module")
			#expect(draws.contains { $0.placeIsOptional == isDrawn && !$0.placeIsBuilder }, "a value only if available \(isDrawn)")
			#expect(draws.contains { $0.hasMiddleModule == isDrawn && $0.receives }, "middle module \(isDrawn) beside received properties")
		}
	}

	/// Bazel's runs read the called mock's plan from its module's file, which lists the place once, and SwiftPM's work it out.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_refusesWhatRelease246Refuses_forEveryJudgedSeed(integration: MultiModuleIntegration) async throws {
		let seeds = Array(UInt64(0)..<Self.seedCount)
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerPlaceOnSeveralWaysOracle.outcome(of: GraphFuzzerPlaceOnSeveralWaysDraw.draw(seed: seed), integration: integration, compiles: false)
		}
		#expect(zip(seeds, outcomes).filter { $0.1 == .refused(moduleName: "App") }.map(\.0) == Self.seedsRelease246RefusesInApp)
		#expect(zip(seeds, outcomes).filter { $0.1 == .refused(moduleName: "Library") }.map(\.0) == Self.seedsRelease246RefusesInLibrary)
		#expect(outcomes.count { $0 == .accepted } == seeds.count - Self.seedsRelease246RefusesInApp.count - Self.seedsRelease246RefusesInLibrary.count)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_generatesCodeThatCompiles_forTheFirstAcceptedSeeds() async throws {
		let seeds = (UInt64(0)..<Self.seedCount).filter { !Self.seedsRelease246RefusesInApp.contains($0) && !Self.seedsRelease246RefusesInLibrary.contains($0) }.prefix(Self.compiledSeedCount)
		let outcomes = try await GraphFuzzerOracle.valuesInOrder(of: Array(seeds), concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerPlaceOnSeveralWaysOracle.outcome(of: GraphFuzzerPlaceOnSeveralWaysDraw.draw(seed: seed), integration: .moduleInfo, compiles: true)
		}
		#expect(zip(seeds, outcomes).filter { $0.1 != .accepted }.map(\.0) == [])
	}

	/// The oracle tells generated code that Swift warns about, or doesn’t compile, from generated code that is fine.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"), arguments: [
		("func generated(_: any Service) {}\n", GraphFuzzerPlaceOnSeveralWaysOracle.Outcome.accepted),
		("func generated(_: Service) {}\n", .generatedCodeDrawsWarnings(moduleName: "App")),
		("func generated(_: any Missing) {}\n", .generatedCodeDoesNotCompile(moduleName: "App")),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcome_tellsGeneratedCodeThatDrawsAWarning_fromCodeThatIsAcceptedOrDoesNotCompile(generatedCode: String, expected: GraphFuzzerPlaceOnSeveralWaysOracle.Outcome) async throws {
		let directory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		var filesToDelete = [directory]
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let fixture = directory.appendingPathComponent("App.swift")
		try "public protocol Service {}\n".write(to: fixture, atomically: true, encoding: .utf8)
		let compilation = try #require(try await verifyModulesCompile(
			[ModuleCompileSources(
				moduleName: "App",
				packageName: nil,
				dependencyModuleNames: [],
				inputSwiftFiles: [fixture],
				generatedFiles: ["App+SafeDI.swift": generatedCode],
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			)],
			recordsIssues: false,
			filesToDelete: &filesToDelete,
		))
		#expect(GraphFuzzerPlaceOnSeveralWaysOracle.outcome(of: compilation) == expected)
	}

	// MARK: Private

	private static let seedCount: UInt64 = 200
	private static let compiledSeedCount = 16

	/// The seeds whose module `App` the published 2.4.6 refuses. A tool that looks at a place's shortest way alone builds,
	/// among others, 2, 7, 9, 14, 16, 22 and 28.
	private static let seedsRelease246RefusesInApp: [UInt64] = [
		0, 2, 6, 7, 9, 12, 14, 16, 22, 24, 25, 28, 29, 32, 34, 35, 37, 38, 42, 44, 46, 47, 48, 49, 50, 52, 55, 57, 58,
		59, 60, 62, 64, 65, 68, 70, 75, 77, 78, 79, 80, 81, 83, 85, 87, 88, 89, 90, 92, 93, 98, 99, 100, 101, 102,
		108, 112, 113, 115, 118, 119, 120, 124, 130, 134, 138, 140, 141, 143, 144, 147, 149, 150, 151, 152, 158, 161,
		162, 163, 164, 166, 168, 172, 175, 177, 178, 180, 182, 183, 184, 187, 188, 189, 190, 191, 196, 197, 198,
	]
	/// The seeds whose library 2.4.6 refuses, each for a dependency cycle of its own.
	private static let seedsRelease246RefusesInLibrary: [UInt64] = [
		5, 54, 56, 72, 104, 109, 117, 125, 154, 181, 186, 199,
	]
}
