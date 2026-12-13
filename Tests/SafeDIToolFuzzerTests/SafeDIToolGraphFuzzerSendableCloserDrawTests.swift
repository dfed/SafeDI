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

/// The draw of a `Sendable` wrapper that closes a cycle on a function the root also calls plainly
/// (`GraphFuzzerSendableCloserDraw`). The function the wrapper is handed, and every function it calls, is `@Sendable`, as
/// 2.4.5 declares them; a plain one does not compile.
struct SafeDIToolGraphFuzzerSendableCloserDrawTests {
	/// The seeds the draw's tests read, numbered by the draw alone.
	static let seedCount: UInt64 = 128

	@Test
	func draw_drawsEachChoiceInPinnedNumberOfGraphs_whenSeedsAreTheDrawsOwn() {
		// The draw is deterministic, so a change in how often it draws each choice is a reviewed diff.
		let draws = (0..<Self.seedCount).map(GraphFuzzerSendableCloserDraw.draw(forSeed:))
		let counts = [
			draws.count { $0.rootBuildsScreenFirst },
			draws.count { $0.screenReceivesModel },
			draws.count { $0.closingWrapper == "SendableLazilyInstantiated" },
			draws.count { $0.closingLabel == "model" },
			draws.count { $0.panelBuildsModelAgain },
			Set(draws.map { [$0.rootBuildsScreenFirst, $0.screenReceivesModel, $0.closingWrapper == "SendableLazilyInstantiated", $0.closingLabel == "model", $0.panelBuildsModelAgain] }).count,
		]
		#expect(counts == [58, 64, 64, 59, 73, 31])
	}

	@Test
	func generate_acceptsRootInAtLeastTenDrawnGraphs_whenSendableWrapperClosesCycleOnPlainFunction() async {
		// The floor beside the pin: the tool generates the root's tree in at least ten of the draw's graphs, so the draw
		// keeps standing in for its unit tests. A graph whose `Screen` receives `model` beneath a `Panel` that declares
		// `model: SendableInstantiator<Model>` hides the received label, which the tool reports, as it does elsewhere.
		var accepted = 0
		for seed in 0..<Self.seedCount {
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.files(ofSeed: seed), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.generatedFiles?["F000+SafeDI.swift"] != nil
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(5), 18, 28, 31, 33, 40, 45, 59, 63, 65, 67, 73, 82, 90, 107, 110, 112, 116, 117])
	func generate_acceptsRootAndCompiles_whenSendableWrapperClosesCycleOnPlainFunction(seed: UInt64) async throws {
		// The tool lays the root's tree out and every generated file compiles. Each seed is one of the draw's graphs whose
		// root function the wrapper is handed fails to compile when it is declared plainly: "converting non-Sendable
		// function value to '@Sendable () -> …'".
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.files(ofSeed: seed), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?["F000+SafeDI.swift"] != nil)
	}

	/// The files of `seed`'s graph, named `F<index>.swift`; the root's file is `F000.swift`.
	private static func files(ofSeed seed: UInt64) -> [String: String] {
		var files = [String: String]()
		for (index, content) in GraphFuzzerSendableCloserDraw.fixture(forSeed: seed).swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		return files
	}
}
