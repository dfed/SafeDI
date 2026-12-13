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

/// The draw of a call of another module's public mock built inside a mock's `@Sendable` cycle function
/// (`GraphFuzzerSendableLoopPublicCallDraw`). The function that builds the call takes the closure that overrides it as
/// the `@Sendable` closure the configuration holds; a plain one is not `Sendable`, and the mock does not compile.
struct SafeDIToolGraphFuzzerSendableLoopPublicCallDrawTests: ~Copyable {
	/// The seeds the draw's tests read, numbered by the draw alone.
	static let seedCount: UInt64 = 96

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test
	func draw_drawsEachChoiceInPinnedNumberOfGraphs_whenSeedsAreTheDrawsOwn() {
		// The draw is deterministic, so a change in how often it draws each choice is a reviewed diff.
		let draws = (0..<Self.seedCount).map(GraphFuzzerSendableLoopPublicCallDraw.draw(forSeed:))
		let counts = [
			draws.count { $0.badgeTakesDefault },
			draws.count { $0.panelTakesDefault },
			draws.count { $0.rootTakesDefault },
		] + GraphFuzzerSendableLoopPublicCallDraw.badgeForms.map { form in draws.count { $0.badgeForm == form } } + [
			Set(draws.map { "\($0.badgeTakesDefault) \($0.panelTakesDefault) \($0.rootTakesDefault) \($0.badgeForm)" }).count,
		]
		#expect(counts == [48, 52, 40, 31, 31, 34, 24])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsRootsMockInAtLeastTenDrawnGraphs_whenSendableCycleFunctionBuildsCallOfPublicMock() async {
		// The floor beside the pin: the tool generates `Root`'s mock in at least ten of the draw's graphs, so the draw keeps
		// standing in for its unit tests.
		var accepted = 0
		for seed in 0..<Self.seedCount {
			guard let output = try? await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerSendableLoopPublicCallDraw.modules(forSeed: seed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete),
			      output.modules["App"]?.generatedFiles["App.swift"] != nil
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(6), 8, 9, 12, 16, 20, 25, 26, 30, 31, 34, 41, 44, 45, 46, 50, 51, 53, 54, 55, 56, 57, 58, 59, 63, 70, 72, 76, 78, 84, 86, 88, 95])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsRootsMockAndCompiles_whenSendableCycleFunctionBuildsCallOfPublicMock(seed: UInt64) async throws {
		// The tool generates `Root`'s mock and both modules compile. Each seed is one of the draw's graphs whose function
		// that builds `Badge` takes the plain closure that overrides it with the places, which does not compile: "type
		// '() -> Badge' does not conform to the 'Sendable' protocol".
		let output = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerSendableLoopPublicCallDraw.modules(forSeed: seed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] != nil)
	}

	private var filesToDelete: [URL]
}
