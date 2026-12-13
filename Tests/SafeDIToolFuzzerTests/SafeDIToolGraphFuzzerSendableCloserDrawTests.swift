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

/// The base corpus's draw of a `Sendable` wrapper that closes a cycle on a function the root also calls plainly
/// (`addingSendableWrapperClosingCycleOnPlainFunction`). The function the wrapper is handed, and every function it calls,
/// is `@Sendable`, as 2.4.5 declares them; a plain one does not compile. The corpora draw no `SendableCloserRoot`
/// (`drawsSendableWrapperClosingCycleOnPlainFunction`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerSendableCloserDrawTests {
	@Test
	func baseCorpus_drawsSendableWrapperClosingCycleOnPlainFunction_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawnSeeds = [UInt64]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsSendableWrapperClosingCycleOnPlainFunction.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed)
			}
			guard Self.declaresSendableCloserRoot(fixture) else { continue }
			drawnSeeds.append(seed)
		}
		#expect(drawnSeeds.count == 127)
	}

	@Test
	func baseCorpus_acceptsSendableCloserRootInAtLeastTenDrawnGraphs_whenSendableWrapperClosesCycleOnPlainFunction() async {
		// The floor beside the pin: the tool generates `SendableCloserRoot`'s tree in at least ten of the graphs that draw
		// it, so the draw keeps standing in for its unit tests.
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsSendableWrapperClosingCycleOnPlainFunction.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard Self.declaresSendableCloserRoot(fixture) else { continue }
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.files(of: fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.generatedFiles?[Self.sendableCloserRootFileName(fixture)] != nil
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(195), 198, 251, 273, 346, 587, 735, 840])
	func generate_acceptsSendableCloserRootAndCompiles_whenSendableWrapperClosesCycleOnPlainFunction(seed: UInt64) async throws {
		// The tool lays `SendableCloserRoot`'s tree out and every generated file compiles. A function the wrapper is handed
		// that is declared plainly fails to compile: "converting non-Sendable function value to '@Sendable () -> …'".
		let fixture = GraphFuzzerGenerator.$drawsSendableWrapperClosingCycleOnPlainFunction.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(Self.declaresSendableCloserRoot(fixture))
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.files(of: fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?[Self.sendableCloserRootFileName(fixture)] != nil)
	}

	/// The fixture's files, named `F<index>.swift`.
	private static func files(of fixture: GraphFuzzerFixture) -> [String: String] {
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		return files
	}

	/// The name of the dependency tree file the tool writes for the file of the fixture that declares `SendableCloserRoot`.
	private static func sendableCloserRootFileName(_ fixture: GraphFuzzerFixture) -> String {
		let index = fixture.swiftFileContent.firstIndex { declaresSendableCloserRoot(GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: [$0])) } ?? -1
		return String(format: "F%03d+SafeDI.swift", index)
	}

	/// Whether the fixture declares `SendableCloserRoot`, the draw's root.
	private static func declaresSendableCloserRoot(_ fixture: GraphFuzzerFixture) -> Bool {
		let name = "\(fixture.typeNamePrefix)SendableCloserRoot"
		return GraphFuzzerSeamDependencyDraw.declaredTypeNames(in: fixture.swiftFileContent.joined(separator: "\n"), prefix: name) == [name]
	}
}
