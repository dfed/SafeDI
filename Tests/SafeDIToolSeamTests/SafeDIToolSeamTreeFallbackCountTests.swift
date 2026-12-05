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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The count of fallbacks to the place tree (`TreeFallback`) on the seam generation-work shapes at their smaller points,
/// with every switch as it ships, as `SafeDIToolTreeFallbackCountTests` counts the per-root scaling shapes: each kind and
/// reason is pinned in `baseline`, so that a change that builds one more tree fails and a change that builds fewer lowers
/// its pin in the same change.
struct SafeDIToolSeamTreeFallbackCountTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	mutating func generate_buildsTreesBaselineCounts_onEverySeamGenerationWorkShape() async throws {
		var counts = [String: Int]()
		for (name, modules) in [
			("shapeE", SafeDIToolSeamScopeByTypeTests.shapeEModules(screenCount: 12)),
			("shapeEPlacesInFillsOfInnerSeam", SafeDIToolSeamScopeByTypeTests.shapeEModules(screenCount: 12, placesInFillsOfInnerSeam: true)),
			("layeredFeatureInFillModules", SafeDIToolSeamGenerationWorkTests.layeredFeatureInFillModules(screenCount: 12)),
		] {
			for fallback in try await fallbacks(generating: modules) {
				counts["\(name): \(fallback.kind)" + (fallback.reason.isEmpty ? "" : " (\(fallback.reason))"), default: 0] += 1
			}
		}
		#expect(counts == Self.baseline)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Each fallback's count, by shape, kind and reason.
	private static let baseline = [
		"layeredFeatureInFillModules: production root tree (seam world)": 1,
		"layeredFeatureInFillModules: seam own root tree (signature reads tree)": 4,
		"layeredFeatureInFillModules: seam-world root tree (kind notLaidOut)": 1,
		"shapeE: seam own root tree (signature reads tree)": 2,
		"shapeEPlacesInFillsOfInnerSeam: seam own root tree (records not asked)": 1,
		"shapeEPlacesInFillsOfInnerSeam: seam own root tree (signature reads tree)": 4,
	]

	/// The fallbacks generating `modules` makes, in no order.
	private mutating func fallbacks(generating modules: [ModuleFixture]) async throws -> [TreeFallback] {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { _, fallback in continuation.yield(fallback) }) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: modules,
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesMade,
			)
		}
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		return fallbacks
	}
}
