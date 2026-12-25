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
/// SafeDI accepts each app in both property orders or in neither.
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
		#expect(Set(draws.map { $0.ways.map(\.label) }).count > 12)
	}

	/// The floor holds accepted and refused apps, so neither answer alone passes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsBothPropertyOrdersOrNeither_inTheFloorsSeeds() async throws {
		var acceptedSeedCount = 0
		for seed in UInt64(0)..<Self.floorSeedCount {
			let draw = GraphFuzzerPlaceBeneathLoopDraw.draw(seed: seed)
			let isAccepted = try await isAccepted(GraphFuzzerPlaceBeneathLoopDraw.modules(of: draw, isReversed: false))
			let isAcceptedReversed = try await self.isAccepted(GraphFuzzerPlaceBeneathLoopDraw.modules(of: draw, isReversed: true))
			#expect(isAccepted == isAcceptedReversed, "Seed \(seed): \(draw)")
			acceptedSeedCount += isAccepted ? 1 : 0
		}
		#expect(acceptedSeedCount == 27)
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 80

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
