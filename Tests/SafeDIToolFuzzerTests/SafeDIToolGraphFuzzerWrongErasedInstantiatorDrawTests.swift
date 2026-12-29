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

/// The draw of an erased instantiator that a call of another module’s type leads to and that is declared wrong
/// (`GraphFuzzerWrongErasedInstantiatorDraw`), judged by the error that SafeDI 2.4.6 gives each graph.
///
/// The template’s tests this suite does without all judge values or the oracle that reads them: a refused graph has none.
struct SafeDIToolGraphFuzzerWrongErasedInstantiatorDrawTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		}
	}

	// MARK: Tests

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerWrongErasedInstantiatorDraw.draw(seed: seed)
			let second = GraphFuzzerWrongErasedInstantiatorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerWrongErasedInstantiatorDraw.modules(of: first).map(\.swiftFileContent) == GraphFuzzerWrongErasedInstantiatorDraw.modules(of: second).map(\.swiftFileContent), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerWrongErasedInstantiatorDraw.draw(seed:))
		for callee in GraphFuzzerWrongErasedInstantiatorDraw.Callee.allCases {
			for position in GraphFuzzerWrongErasedInstantiatorDraw.Position.allCases {
				#expect(draws.contains { $0.callee == callee && $0.position == position }, "\(callee), wrong at \(position)")
			}
		}
		for loop in GraphFuzzerWrongErasedInstantiatorDraw.Loop.allCases {
			#expect(draws.count { $0.loop == loop } >= 10, "loop \(loop)")
		}
		for mismatch in GraphFuzzerWrongErasedInstantiatorDraw.Mismatch.allCases {
			#expect(draws.count { $0.mismatch == mismatch } >= 3, "\(mismatch)")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.isSendable == isDrawn } >= 10, "Sendable \(isDrawn)")
			#expect(draws.count { $0.isReversed == isDrawn } >= 10, "reversed \(isDrawn)")
			#expect(draws.count { $0.hasShed == isDrawn } >= 10, "shed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.count { $0.integration == integration } >= 10, "\(integration)")
		}
	}

	@Test
	func draw_drawsTheFixsShape_inAtLeastHalfOfTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerWrongErasedInstantiatorDraw.draw(seed:))
		#expect(draws.count(where: \.isShapeOfFix) >= Int(Self.floorSeedCount) / 2)
	}

	@Test(arguments: UInt64(0)..<Self.floorSeedCount)
	mutating func run_namesTheWrongInstantiatorThatHouseBuildsFirst_orGenerates(seed: UInt64) async throws {
		let draw = GraphFuzzerWrongErasedInstantiatorDraw.draw(seed: seed)
		let modules = GraphFuzzerWrongErasedInstantiatorDraw.modules(of: draw)
		guard draw.wrongDeclaration != nil else {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: draw.integration, filesToDelete: &filesToDelete)
			return
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			GraphFuzzerWrongErasedInstantiatorDraw.expectedDiagnostic(of: draw) { module, file in fixtures[module]!.compilerPath(of: file) } ?? "no error"
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: draw.integration, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many seeds, from 0, the floor runs. More than half of them fail without the fix.
	private static let floorSeedCount: UInt64 = 80
}
