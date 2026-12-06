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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The per-type facts' set of the fills of a world's calls whose code is generated and whose tree leads to a place
/// (`TypeFactsDrawnFills`), against what the tree finds (`DependencyTreeGenerator.emittingFillsByKey(inTreeRootedAt:)`):
/// `Top`, a seam of `Feature`, builds `Sub0` to `Sub<n-1>`, each a seam whose place `place<i>: any Place<i>` `Feature`
/// does not fulfill, so `Top` passes each up; `Host`, a seam of `App`, builds `Top` and fills each place with
/// `DefaultPlace<i>`, whose declarations each test chooses. `Gadget`, which nothing `App` sees fulfills, is a place of
/// `Host`'s own, and so is `Gizmo`, a place of `Feature`'s `Mid` that `App`'s call of `Mid` passes up.
struct SafeDIToolSeamDrawnFillsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drawnFills_holdsFill_whenItsTreeBuildsPlace() async throws {
		let drawn = try await drawnFillKeys(fillDeclarations: [["@Instantiated let gadget: any Gadget"]])

		#expect(drawn.facts == [Self.key(0)])
		#expect(drawn.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drawnFills_leavesOutFill_whenItsTreeLeadsToNoPlace() async throws {
		// `DefaultPlace0` builds nothing; `DefaultPlace1`, beside it, builds `Gadget`.
		let drawn = try await drawnFillKeys(fillDeclarations: [[], ["@Instantiated let gadget: any Gadget"]])

		#expect(drawn.facts == [Self.key(1)])
		#expect(drawn.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drawnFills_holdsFill_whenItsTreeReachesPlaceOnlyThroughChainOfReenteringCalls() async throws {
		// `DefaultPlace0` builds `Sub1`, whose call re-enters `place1`'s fill; `DefaultPlace1` builds `Sub2`, which re-enters
		// `place2`'s; only `DefaultPlace2` builds a place. `place0` leads there only once `place1` does, which leads there
		// only once `place2` does: a fixed point, which one round over the re-entries does not reach.
		let drawn = try await drawnFillKeys(fillDeclarations: [
			["@Instantiated let sub1: Sub1"],
			["@Instantiated let sub2: Sub2"],
			["@Instantiated let gadget: any Gadget"],
		])

		#expect(drawn.facts == [Self.key(0), Self.key(1), Self.key(2)])
		#expect(drawn.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drawnFills_holdsEveryFillOfSharedDeclaration_whenItsTreeReachesPlaceThroughReenteringCall() async throws {
		// `Twin`, a seam whose place `place0: any Place0` `Top` passes up beside `Sub0`'s, is filled with `DefaultPlace0` too:
		// both fills build one declaration of the world, whose call of `Sub1` re-enters `place1`'s fill, which builds a place.
		let drawn = try await drawnFillKeys(
			fillDeclarations: [["@Instantiated let sub1: Sub1"], ["@Instantiated let gadget: any Gadget"]],
			twinPlaceOf: 0,
		)

		#expect(drawn.facts == [Self.key(0), Self.key(1), "Twin SafeDICarrierScope_Place0 place0 place0: any Place0"])
		#expect(drawn.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drawnFills_holdsFill_whenItsTreeCallsSeamThatPassesPlaceUp() async throws {
		// `DefaultPlace0` builds `Mid`, whose place `gizmo` nothing `App` sees fulfills: `App`'s call of `Mid` passes it up.
		let drawn = try await drawnFillKeys(fillDeclarations: [["@Instantiated let mid: Mid"], []])

		#expect(drawn.facts == [Self.key(0)])
		#expect(drawn.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drawnFills_marksEachFillOnceInWorkLinearInFills_whenChainOfReenteringFillsIsLong() async throws {
		// `DefaultPlace<i>` builds `Sub<i+1>`, re-entering `place<i+1>`'s fill, and the last builds `Gadget`: every fill leads
		// to the place through the chain. The worklist marks each fill once and hands on each re-entry once, so the work
		// grows with n. A fixed point that went over every candidate again for each fill it added would grow with n².
		var work = [Int]()
		for length in [8, 24] {
			let fillDeclarations = (0..<length).map { index in
				index + 1 < length ? ["@Instantiated let sub\(index + 1): Sub\(index + 1)"] : ["@Instantiated let gadget: any Gadget"]
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			let drawn = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await drawnFillKeys(fillDeclarations: fillDeclarations, compileVerification: length == 8 ? .recordingIssues : .skipped)
			}
			continuation.finish()
			var count = 0
			for await step in stream where step.step == .drawingFills {
				count += step.elementCount
			}
			work.append(count)
			#expect(drawn.facts == (0..<length).map(Self.key).sorted())
			#expect(drawn.differences == [])
		}
		// 70 per link of the chain, less 42, summed over every world the run builds that holds the chain: each `Sub<i>`
		// holds a site of its own and calls no seam, so its signature reads its facts, which draw its fills; `Top`, which
		// calls every `Sub<i>` and passes their places up, reads its passed-up places from its facts too, which draw the
		// chain's fills again, where its signature used to read its tree, whose walk counted none; and the node records of
		// a seam's own tree that fills a seam's holes draw them once more (`NodeRecordsObservation.recordsFilledCallsInSeamTrees`).
		// A world that holds no fill walks nothing to draw them, and counts nothing.
		#expect(work == [518, 1_638])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The key of `place<index>`'s fill (`ScopeGenerator.fillKey(of:)`).
	private static func key(_ index: Int) -> String {
		"Sub\(index) SafeDICarrierScope_Place\(index) place\(index) place\(index): any Place\(index)"
	}

	/// What the last signature pass of `Host` found: the facts' drawn fills, and the comparison's differences.
	/// - Parameter twinPlaceOf: The place whose protocol `Twin`, a seam `Top` builds after the others, holds a place of, if any.
	private mutating func drawnFillKeys(fillDeclarations: [[String]], twinPlaceOf twinPlace: Int? = nil, compileVerification: MultiModuleCompileVerification = .recordingIssues) async throws -> (facts: [String], differences: [SeamTreeReadsComparison.Difference]) {
		var feature = [
			"public protocol Gizmo {}",
			seamFixtureType(named: "Mid", isSeam: true, declarations: ["@Instantiated let gizmo: any Gizmo"]),
		]
		var app = [
			"public protocol Gadget {}",
			seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let top: Top"]),
		]
		for (index, declarations) in fillDeclarations.enumerated() {
			feature.append("public protocol Place\(index) {}")
			feature.append(seamFixtureType(named: "Sub\(index)", isSeam: true, declarations: ["@Instantiated let place\(index): any Place\(index)"]))
			app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPlace\(index)", fulfilling: "Place\(index)", declarations: declarations))
		}
		var topDeclarations = fillDeclarations.indices.map { "@Instantiated let sub\($0): Sub\($0)" }
		if let twinPlace {
			feature.append(seamFixtureType(named: "Twin", isSeam: true, declarations: ["@Instantiated let place\(twinPlace): any Place\(twinPlace)"]))
			topDeclarations.append("@Instantiated let twin: Twin")
		}
		feature.append(seamFixtureType(named: "Top", isSeam: true, declarations: topDeclarations))
		let modules = SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
		let (stream, continuation) = AsyncStream.makeStream(of: SeamTreeReadsComparison.self)
		_ = try await SeamTreeReadsObservation.$comparesFacts.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: compileVerification, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var comparisons = [SeamTreeReadsComparison]()
		for await comparison in stream where comparison.seam == "Host" {
			comparisons.append(comparison)
		}
		let comparison = try #require(comparisons.last)
		return (comparison.drawnFillKeys, comparison.differences)
	}
}
