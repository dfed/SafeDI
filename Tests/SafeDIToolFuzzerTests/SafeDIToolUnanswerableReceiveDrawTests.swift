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

/// The "unanswerable receive beside a rename" draw (`GraphFuzzerUnanswerableReceiveDraw`), on by default: a graph of its
/// own types alone, drawn from a stream of its own.
struct SafeDIToolUnanswerableReceiveDrawTests: ~Copyable {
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
	func draw_drawsEachChoiceInPinnedNumberOfGraphs_whenTheFirstSixtyFourSeedsAreDrawn() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var instantiatorHolders = 0
		var wrapperReads = 0
		var entryBuildsReader = 0
		var renameDeclaresAliasFirst = 0
		for seed in 0..<UInt64(64) {
			let draw = GraphFuzzerUnanswerableReceiveDraw(seed: seed)
			if draw.lazyHolder == .instantiator {
				instantiatorHolders += 1
			}
			if draw.readsWrapperType {
				wrapperReads += 1
			}
			if draw.entryBuildsReader {
				entryBuildsReader += 1
			}
			if draw.renameOrder.first == "uaValueAlias" {
				renameDeclaresAliasFirst += 1
			}
		}
		#expect(instantiatorHolders == 23)
		#expect(wrapperReads == 14)
		#expect(entryBuildsReader == 19)
		#expect(renameDeclaresAliasFirst == 31)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_acceptsUaRootInTenOrMoreGraphs_whenTheFirstSixteenSeedsAreGenerated() async {
		// The floor beside the pins: the tool accepts `UaRoot` in ten or more of the draw's first sixteen graphs, so the draw
		// stands in for unit tests. Without the fix, each is refused.
		var accepted = 0
		for seed in 0..<UInt64(16) {
			let draw = GraphFuzzerUnanswerableReceiveDraw(seed: seed)
			// The judged seeds below compile the code; the floor counts what the tool accepts.
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: draw.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true) else { continue }
			if output.dependencyTreeFiles["UaRoot+SafeDI.swift"] != nil {
				accepted += 1
			}
		}
		#expect(accepted == 16)
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(0), 1, 2])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsTheKnownRightValuesOnEveryRoute_whenAReceiveOnlyIfAvailableNoTypeAnswersSharesALabelARenameReads(seed: UInt64) async throws {
		// The tool generates `UaRoot`'s code, every generated file compiles, and it builds the hand-built tree's values on
		// every route `UaForward`, `UaRename` and `UaReader` are built on. Without the fix, the tool refuses `UaRoot` in
		// each of seeds 0, 1 and 2, which 2.4.5 generates.
		let draw = GraphFuzzerUnanswerableReceiveDraw(seed: seed)
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: draw.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: draw.files, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: draw.files, generatedFiles: ["UaRoot+SafeDI.swift": draw.knownRightTree]),
			probes: draw.probes,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
