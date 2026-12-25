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

/// The draw of library apps whose generated code must not follow the names of their types (`GraphFuzzerLibraryNamesDraw`), judged by
/// comparing the text generated under each choice of names.
///
/// The template's tests this suite does without: every one that reads probes or outcomes. The draw's oracle is the text, not
/// a value.
struct SafeDIToolGraphFuzzerLibraryNamesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryNamesDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryNamesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryNamesDraw.namings(of: first).map { $0.modules.map(\.swiftFileContentByFilePath) } == GraphFuzzerLibraryNamesDraw.namings(of: second).map { $0.modules.map(\.swiftFileContentByFilePath) }, "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryNamesDraw.draw(seed:))
		for integration in MultiModuleIntegration.allCases {
			for sharing in GraphFuzzerLibraryNamesDraw.Sharing.allCases {
				for sortsFirst in [false, true] {
					#expect(draws.contains { $0.integration == integration && $0.shape == .keptName(sharing: sharing, firstPlaceSortsFirst: sortsFirst) }, "\(integration) \(sharing) \(sortsFirst)")
				}
			}
			for screenSpells in [false, true] {
				for homeSpells in [false, true] {
					#expect(draws.contains { draw in
						guard case let .twoSpellings(screenSpellsAny, homeSpellsAny, held) = draw.shape else { return false }
						return draw.integration == integration && screenSpellsAny == screenSpells && homeSpellsAny == homeSpells && Set(held).count > 1
					}, "\(integration) \(screenSpells) \(homeSpells)")
				}
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.propertiesAreReversed == isDrawn }, "reversed \(isDrawn)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func declarations_areTheSame_whateverTheTypesAreCalled() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryNamesDraw.draw(seed:))
		let declarations = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await GraphFuzzerLibraryNamesDraw.declarations(of: draw)
		}
		for (draw, declarations) in zip(draws, declarations) {
			#expect(declarations.count == GraphFuzzerLibraryNamesDraw.namings(of: draw).count, "Seed \(draw.seed)")
			#expect(declarations.allSatisfy { !$0.isEmpty }, "Seed \(draw.seed)")
			#expect(Set(declarations).count == 1, "Seed \(draw.seed) \(draw.shape)")
		}
	}

	/// Where the faults are, the code of these seeds follows the names.
	@Test
	func reFindingSeeds_areOfTheFaultsShapes_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLibraryNamesDraw.draw(seed:)) {
			switch draw.shape {
			case let .twoSpellings(screenSpellsAny, homeSpellsAny, _):
				#expect(screenSpellsAny != homeSpellsAny, "Seed \(draw.seed) spells the type one way")
			case let .keptName(_, firstPlaceSortsFirst):
				#expect(firstPlaceSortsFirst == draw.propertiesAreReversed, "Seed \(draw.seed) has its places in the order of their names")
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, are judged.
	private static let floorSeedCount: UInt64 = 120
	/// Seeds of the floor whose code follows the names where the faults are.
	private static let reFindingSeeds: [UInt64] = [0, 3, 6, 15, 25, 26]
}
