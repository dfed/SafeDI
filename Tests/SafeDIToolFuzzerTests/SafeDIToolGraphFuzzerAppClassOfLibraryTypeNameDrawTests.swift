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

import Testing
@testable import SafeDIToolTestSupport

/// The draw of an app’s class that has the name of the library’s type that it conforms to or inherits from
/// (`GraphFuzzerAppClassOfLibraryTypeNameDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: `isRefused` says which seeds SafeDI
///   stops, and `outcomes_pass_inTheFloorsSeeds` judges each other one.
struct SafeDIToolGraphFuzzerAppClassOfLibraryTypeNameDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerAppClassOfLibraryTypeNameDraw.draw(seed: seed)
			let second = GraphFuzzerAppClassOfLibraryTypeNameDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerAppClassOfLibraryTypeNameDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerAppClassOfLibraryTypeNameDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerAppClassOfLibraryTypeNameDraw.probePath(of: first) == GraphFuzzerAppClassOfLibraryTypeNameDraw.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerAppClassOfLibraryTypeNameDraw.draw(seed:))
		for libraryType in GraphFuzzerAppClassOfLibraryTypeNameDraw.LibraryType.allCases {
			let ofType = draws.filter { $0.libraryType == libraryType && $0.hallHasOwnTree }
			#expect(ofType.contains { $0.screenMakesDen }, "\(libraryType), made by the library")
			#expect(draws.contains { $0.libraryType == libraryType && !$0.hallHasOwnTree }, "\(libraryType), without a tree of its own")
			for isDrawn in [false, true] {
				#expect(ofType.contains { $0.hallDeclaresScreenFirst == isDrawn && !$0.screenMakesDen }, "\(libraryType), screen first \(isDrawn)")
				#expect(ofType.contains { $0.rootDeclaresDenFirst == isDrawn }, "\(libraryType), den first \(isDrawn)")
				#expect(ofType.contains { $0.isReadBeneathScreen == isDrawn }, "\(libraryType), read beneath the screen \(isDrawn)")
				#expect(ofType.contains { $0.libraryReadsOnlyIfAvailable == isDrawn }, "\(libraryType), library only if available \(isDrawn)")
				#expect(ofType.contains { $0.lampReadsOnlyIfAvailable == isDrawn }, "\(libraryType), lamp only if available \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(ofType.contains { $0.integration == integration }, "\(libraryType), \(integration)")
			}
		}
		for holding in GraphFuzzerAppClassOfLibraryTypeNameDraw.Holding.allCases {
			#expect(draws.contains { $0.readersShareOneDen && $0.screenHolding == holding }, "screen \(holding)")
			#expect(draws.contains { $0.readersShareOneDen && $0.lampHolding == holding }, "lamp \(holding)")
		}
		// The shape that SafeDI stopped although SafeDI 2.4.6 builds it, of a protocol and of a class.
		for libraryType in [GraphFuzzerAppClassOfLibraryTypeNameDraw.LibraryType.protocolWithoutAny, .baseClass] {
			#expect(draws.count { $0.libraryType == libraryType && $0.readersShareOneDen && $0.libraryNamesDenFirst } >= 5, "\(libraryType)")
		}
	}

	/// SafeDI refuses the seeds that `isRefused` says, and no other.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_refusesOnlySeedsWhoseLibraryNamesTheValueFirst_inTheFloorsSeeds() async throws {
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerAppClassOfLibraryTypeNameDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerAppClassOfLibraryTypeNameDraw.graph(of: draw))
			let prefix = draw.typePrefix
			#expect(refusal == (draw.isRefused
					? "App.swift:15:5: error: `den: \(prefix)Den\(draw.lampReadsOnlyIfAvailable ? "?" : "")` on `\(prefix)Lamp` is this module’s own `\(prefix)Den`, but a type of another module hands it a value of the `\(prefix)Den` that `Plans` declares. Give this module’s `\(prefix)Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead."
					: nil), "Seed \(draw.seed)")
		}
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = Self.acceptedDraws
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerAppClassOfLibraryTypeNameDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.acceptedDraws.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = GraphFuzzerAppClassOfLibraryTypeNameDraw.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "app class of library type name seed \(draw.seed)",
				modules: GraphFuzzerAppClassOfLibraryTypeNameDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "none, none")],
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 120

	/// The draws of the floor’s seeds that SafeDI accepts.
	private static var acceptedDraws: [GraphFuzzerAppClassOfLibraryTypeNameDraw.Draw] {
		(UInt64(0)..<floorSeedCount).map(GraphFuzzerAppClassOfLibraryTypeNameDraw.draw(seed:)).filter { !$0.isRefused }
	}
}
