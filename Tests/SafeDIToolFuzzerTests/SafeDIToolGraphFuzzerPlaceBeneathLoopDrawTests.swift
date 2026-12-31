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

/// The draw of a place that ways through a library’s loop lead to (`GraphFuzzerPlaceBeneathLoopDraw`), judged by whether
/// SafeDI accepts each app in both property orders or in neither, and by the values the accepted apps read
/// (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: this draw has no known issue, so every outcome has to pass.
/// - `isAccepted_accepts…` and `outcomes_judgeAtLeastTheFloor…`: `acceptedSeeds` lists exactly which seeds are accepted.
/// - `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the floor judges every accepted seed, the re-finding ones too.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerPlaceBeneathLoopDrawTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceBeneathLoopDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceBeneathLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceBeneathLoopDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceBeneathLoopDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceBeneathLoopDraw.probePaths(of: first, isReversed: false) == GraphFuzzerPlaceBeneathLoopDraw.probePaths(of: second, isReversed: false), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBeneathLoopDraw.draw(seed:))
		for declarer in GraphFuzzerPlaceBeneathLoopDraw.Declarer.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.declarers.contains(declarer) == isDrawn }, "\(declarer) \(isDrawn)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
		}
		for wrapper in [GraphFuzzerPlaceBeneathLoopDraw.Wrapper.instantiator, .sendableInstantiator] {
			#expect(draws.contains { $0.photoInSettings == wrapper }, "photo of settings \(wrapper)")
			#expect(draws.contains { $0.photoInAlbum == wrapper }, "photo of album \(wrapper)")
			#expect(draws.contains { $0.albumInPhoto == wrapper }, "album \(wrapper)")
		}
		for wrapper in [GraphFuzzerPlaceBeneathLoopDraw.Wrapper.value, .instantiator] {
			#expect(draws.contains { $0.avatarInAlbum == wrapper }, "avatar of album \(wrapper)")
			#expect(draws.contains { $0.avatarInWidget == wrapper }, "avatar of widget \(wrapper)")
		}
		// Every order of the three ways.
		#expect(Set(draws.map(\.ways)).count == 6)
		#expect(Set(draws.map(\.albumInHome)) == [.instantiator, .sendableInstantiator])
		#expect(Set(draws.map(\.settingsInHome)) == Set(GraphFuzzerPlaceBeneathLoopDraw.Wrapper.allCases))
		#expect(Set(draws.map(\.widgetInHome)) == [.value, .sendableInstantiator])
	}

	/// The floor holds accepted and refused apps, so neither answer alone passes, and which it accepts is pinned.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsBothPropertyOrdersOrNeither_inTheFloorsSeeds() async throws {
		var acceptedSeeds = [UInt64]()
		for seed in UInt64(0)..<Self.floorSeedCount {
			let draw = GraphFuzzerPlaceBeneathLoopDraw.draw(seed: seed)
			let isAccepted = try await isAccepted(GraphFuzzerPlaceBeneathLoopDraw.modules(of: draw, isReversed: false))
			let isAcceptedReversed = try await self.isAccepted(GraphFuzzerPlaceBeneathLoopDraw.modules(of: draw, isReversed: true))
			#expect(isAccepted == isAcceptedReversed, "Seed \(seed): \(draw)")
			if isAccepted {
				acceptedSeeds.append(seed)
			}
		}
		#expect(acceptedSeeds == Self.acceptedSeeds)
	}

	/// Two apps that differ in one declaration alone get different answers, so a floor whose two property orders differ would
	/// be seen.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func isAccepted_tellsTwoAppsApart_whenOnlyOneDeclaresTheValueTheFillRequires() async throws {
		var answers = [Bool]()
		for declarers in [[GraphFuzzerPlaceBeneathLoopDraw.Declarer.root], []] {
			for isReversed in [false, true] {
				let draw = GraphFuzzerPlaceBeneathLoopDraw.Draw(
					seed: 0,
					declarers: declarers,
					ways: [.album, .settings, .widget],
					albumInHome: .instantiator,
					settingsInHome: .instantiator,
					widgetInHome: .value,
					photoInSettings: .instantiator,
					photoInAlbum: .instantiator,
					albumInPhoto: .instantiator,
					avatarInAlbum: .value,
					avatarInWidget: .value,
					readIsOnlyIfAvailable: false,
				)
				try await answers.append(isAccepted(GraphFuzzerPlaceBeneathLoopDraw.modules(of: draw, isReversed: isReversed)))
			}
		}
		#expect(answers == [true, true, false, false])
	}

	/// Judges the values of every app the floor accepts, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsAcceptedSeeds() async throws {
		let graphs = Self.acceptedSeeds.map(GraphFuzzerPlaceBeneathLoopDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerPlaceBeneathLoopDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 80
	/// The floor’s seeds whose app SafeDI accepts.
	///
	/// The seeds that find a library that tells too little of a later way: seed 6 is accepted too where the types on a later way
	/// into the loop, or what a place’s other ways hold, are left out. Without the latter, seeds 0, 17 and 55 are accepted in one
	/// property order alone as well.
	private static let acceptedSeeds: [UInt64] = [0, 1, 5, 8, 10, 13, 14, 17, 19, 21, 23, 26, 28, 31, 33, 35, 38, 50, 55, 56, 58, 59, 62, 64, 65, 67, 69]

	private var filesToDelete: [URL]

	/// Whether `generate` accepts `modules`. What it generates isn’t compiled: the judge reads no value.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func isAccepted(_ modules: [ModuleFixture]) async throws -> Bool {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return true
		} catch is SafeDIToolMultiModuleTestError {
			return false
		}
	}
}
