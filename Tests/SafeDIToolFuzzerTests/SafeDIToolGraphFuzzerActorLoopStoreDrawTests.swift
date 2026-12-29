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

/// The apps whose library actor holds a store that opens the actor’s loop again (`GraphFuzzerActorLoopStoreDraw`), judged by
/// Swift 6: ours must refuse an app that Swift refuses as one module, and must build every app that release 2.4.6 builds.
struct SafeDIToolGraphFuzzerActorLoopStoreDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func cells_holdEachAppInBothOrders() {
		let cells = GraphFuzzerActorLoopStoreDraw.cells
		#expect(cells.count == 480)
		#expect(cells.count { $0.refusal == .inLibrary } == 80)
		#expect(cells.count { $0.refusal == .inApp } == 8)
		#expect(cells.count { $0.refusal == .inAppAsCapture } == 120)
		#expect(cells.count(where: \.isKnownSilentRace) == 16)
	}

	/// Each app that release 2.4.6 builds compiles, `Store`’s builders of a loop among them.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the apps, which compile only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftBuilds_whereSafeDI246Does(isReversed: Bool) async throws {
		let cells = GraphFuzzerActorLoopStoreDraw.cells.filter { $0.refusal == nil && $0.isReversed == isReversed }
		#expect(try await SafeDIToolGraphFuzzerActorPageDrawTests.refusedCells(in: GraphFuzzerActorLoopStoreDraw.modules(of: cells)) == [])
	}

	/// Swift compiles no app whose library it refuses, and looks for what an app gives away only where it finds no captured value,
	/// so the kinds compile apart.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the apps, which compile only when compile verification is enabled"), arguments: GraphFuzzerActorLoopStoreDraw.Refusal.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whereActorWouldReachWhatItsCallerKeeps(refusal: GraphFuzzerActorLoopStoreDraw.Refusal) async throws {
		let cells = GraphFuzzerActorLoopStoreDraw.cells.filter { $0.refusal == refusal }
		#expect(try await SafeDIToolGraphFuzzerActorPageDrawTests.refusedCells(in: GraphFuzzerActorLoopStoreDraw.modules(of: cells)) == cells.map(\.number))
	}

	/// Of the apps that compile, Swift refuses as one module only the race that release 2.4.6 leaves silent as well.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the apps, which compile only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftBuilds_onlyWhereItBuildsTheAppAsOneModuleOrRaceIsKnown() async throws {
		let cells = GraphFuzzerActorLoopStoreDraw.cells.filter { $0.refusal == nil }
		#expect(try await SafeDIToolGraphFuzzerActorPageDrawTests.refusedCells(in: GraphFuzzerActorLoopStoreDraw.oneModule(of: cells)) == cells.filter(\.isKnownSilentRace).map(\.number))
	}
}
