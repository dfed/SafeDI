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

/// `GraphFuzzerMockTakesBuildersAlikeDraw`’s judge. The draw lists its cells, so every cell is judged.
struct SafeDIToolGraphFuzzerMockTakesBuildersAlikeDrawTests {
	@Test
	func cells_haveShapeOfTheFault_inAKnownCount() {
		#expect(GraphFuzzerMockTakesBuildersAlikeDraw.cells.count(where: \.hasShapeOfFault) == 4)
	}

	@Test
	func mock_takesTheSameBuilders_underEveryIntegration() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		var refusedCount = 0
		for cell in GraphFuzzerMockTakesBuildersAlikeDraw.cells {
			let stored = try await GraphFuzzerMockTakesBuildersAlikeDraw.answer(for: cell, integration: .moduleInfo, filesToDelete: &filesToDelete)
			let computed = try await GraphFuzzerMockTakesBuildersAlikeDraw.answer(for: cell, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			switch stored {
			case let .parameters(lines):
				#expect(!lines.isEmpty, "\(cell) writes no mock")
			case .refused:
				refusedCount += 1
			}
			#expect(stored == computed, "\(cell)")
		}
		#expect(refusedCount == 16)
	}
}
