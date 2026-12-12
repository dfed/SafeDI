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

/// The base corpus's draw of a call that passes `nil` to a function a lazy cycle makes `@Sendable`
/// (`addingCallPassingNilToSendableCycleFunction`). `NilItem`'s call of `NilRow`'s builder function sits inside
/// `NilRoot`'s `nilItem`, which is still being built there, so it passes `nil` and captures nothing; a capture check that
/// reports it refuses `NilRoot`, which 2.4.5 generates. The corpora draw no `NilRoot`
/// (`drawsCallPassingNilToSendableCycleFunction`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerNilCycleCallDrawTests {
	@Test
	func baseCorpus_drawsCallPassingNilToSendableCycleFunction_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var buildingRowByValue = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsCallPassingNilToSendableCycleFunction.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_NilRoot") else { continue }
			drawn += 1
			if source.contains("let nilRow: S\(seed)_NilRow") {
				buildingRowByValue += 1
			}
		}
		#expect(drawn == 127)
		#expect(buildingRowByValue == 65)
	}

	@Test(arguments: [UInt64(471), 517, 564, 565])
	func generate_acceptsNilRootAndCompiles_whenCallInsideLazyDeclarationBeingBuiltPassesSendableCycleFunctionNil(seed: UInt64) async throws {
		// The tool generates `NilRoot`'s code, as 2.4.5 does, and every generated file compiles. Seeds 517 and 564 also build
		// `NilRow` by value. A capture check that reports `NilItem`'s call, which passes `nil`, refuses `NilRoot`, and the
		// generation throws.
		let fixture = GraphFuzzerGenerator.$drawsCallPassingNilToSendableCycleFunction.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_NilRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_NilRoot") } == true)
	}
}
