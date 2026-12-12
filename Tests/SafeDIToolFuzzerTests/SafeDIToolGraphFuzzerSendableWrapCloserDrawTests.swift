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

/// The base corpus's roll of four production loops in which a `SendableLazilyInstantiated` closes on a place whose
/// function a builder of the loop shares (`addingSendableLazyWrapperClosingOnSharedFunction`: rows 173 and 240, and draw
/// A's seeds 102725 and 100202). The closer a `@Sendable` closure holds refers to the function, so the function must be
/// `@Sendable`, as 2.4.5 makes it; a layout that leaves it plain generates code that does not compile. The corpora draw
/// no `WrapRoot` (`drawsSendableLazyWrapperClosingOnSharedFunction`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerSendableWrapCloserDrawTests {
	@Test
	func baseCorpus_drawsSendableLazyWrapperClosingOnSharedFunction_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsSendableLazyWrapperClosingOnSharedFunction.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_WrapRoot") else { continue }
			drawn += 1
		}
		#expect(drawn == 305)
	}

	@Test
	func baseCorpus_generatesWrapRootInAtLeastTenDrawnGraphs_whenSendableLazyWrapperClosesOnSharedFunction() async {
		// The floor beside the pin: the tool generates `WrapRoot`'s tree in at least ten of the graphs that draw it, so the
		// draw keeps standing in for its unit tests.
		var accepted = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsSendableLazyWrapperClosingOnSharedFunction.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("_WrapRoot") else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true),
			      output.generatedFiles?.values.contains(where: { $0.contains("extension S\(seed)_WrapRoot") }) == true
			else { continue }
			accepted += 1
			guard accepted < 10 else { break }
		}
		#expect(accepted >= 10)
	}

	@Test(arguments: [UInt64(6), 21, 47, 69, 88, 123, 131, 141, 156, 171, 257, 341, 481, 592])
	func generate_compilesWrapRoot_whenSendableLazyWrapperClosesOnFunctionItsLoopShares(seed: UInt64) async throws {
		// The tool generates `WrapRoot`'s tree, as 2.4.5 does, and every generated file compiles. Line 45ff0b354 leaves the
		// shared function plain, and its code does not compile, in 126 of the 305 drawn graphs, among them these seeds
		// of three shapes: 123, 171 and 257 draw 102725's; 21, 69 and 88 100202's; 6, 156 and 481 row 173's. Seeds 47, 131,
		// 141, 341 and 592 draw row 240's (306002) with `WrapT1` a class whose builder of `WrapT2` is plain, and 131, 341 and 592
		// build `WrapT3`'s second place in a plain function beneath `WrapK`'s `@Sendable` one: the line compiles those, and the
		// tool refuses them when the closer marks a place of a type it builds in a `@Sendable` function or beneath one.
		let fixture = GraphFuzzerGenerator.$drawsSendableLazyWrapperClosingOnSharedFunction.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		reportContinuation.finish()
		// The graph draws `WrapRoot` once, as a production root, and the tool lays its tree out from node records.
		var wrapRootLaidOut = [Bool]()
		for await report in reportStream where !report.isMockRoot && report.root == "S\(seed)_WrapRoot" {
			wrapRootLaidOut.append(report.isLaidOutFromNodeRecords)
		}
		#expect(wrapRootLaidOut == [true])
	}
}
