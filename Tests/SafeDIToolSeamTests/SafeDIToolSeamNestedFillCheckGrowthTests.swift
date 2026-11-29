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

/// Fills nested in fills, each fill calling the next seam: what generation does grows linearly with how deep they nest.
struct SafeDIToolSeamNestedFillCheckGrowthTests: ~Copyable {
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
	mutating func generate_checksFillsInLinearWork_whenFillsNestDeep() async throws {
		var framesReadingFillTrees = [Int]()
		var framesFindingReentryHidings = [Int]()
		var entriesGatheredForCalls = [Int]()
		for depth in Self.depths {
			let workByStep = try await workByStep(of: Self.fillsNested(depth: depth))
			framesReadingFillTrees.append(workByStep[.readingFillTrees, default: 0])
			framesFindingReentryHidings.append(workByStep[.findingDeclarationsHiddenByReenteringCalls, default: 0])
			entriesGatheredForCalls.append(workByStep[.gatheringFillsOfACall, default: 0])
		}

		// Each depth doubles the one before it, and so may the frames the fill checks visit: each fill's tree holds every fill
		// nested in it, which one walk reaches once, where a walk per fill reached a fill nested n deep n times. Each call adds
		// its own fills to the maps of the calls around it, which it shares, where a copy of them grew with how deep it nests.
		for frames in [framesReadingFillTrees, framesFindingReentryHidings, entriesGatheredForCalls] {
			#expect(frames.allSatisfy { $0 > 0 }, "frames at depths \(Self.depths): \(frames)")
			for (smaller, larger) in zip(frames, frames.dropFirst()) {
				#expect(Double(larger) <= 2.1 * Double(smaller), "frames at depths \(Self.depths): \(frames)")
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let depths = [64, 128, 256]

	/// The work each counted step did while `modules` were generated, summed over every time it ran.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func workByStep(of modules: [ModuleFixture]) async throws -> [GenerationWork.Step: Int] {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			// The code is what the seams' other tests compare; this one counts how it is made.
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var workByStep = [GenerationWork.Step: Int]()
		for await work in stream {
			workByStep[work.step, default: 0] += work.elementCount
		}
		return workByStep
	}

	/// Seams `Home0` to `Home{depth - 1}` of `Feature`, each holding a place `held{index}` that `App`'s `Fill{index}` fills,
	/// each fill but the last calling the next seam: the call of each seam is nested in every fill before it.
	private static func fillsNested(depth: Int) -> [ModuleFixture] {
		var feature = [String]()
		var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"])]
		for index in 0..<depth {
			feature.append("public protocol Held\(index) {}")
			feature.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"]))
			let declarations = index + 1 < depth ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
			app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\(index)", fulfilling: "Held\(index)", declarations: declarations))
		}
		return SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}
}
