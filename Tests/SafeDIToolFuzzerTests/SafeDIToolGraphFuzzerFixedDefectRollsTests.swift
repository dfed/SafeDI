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

/// The base corpus's draws of two mocks the node-records engine once refused and 2.4.5 generates.
/// `addingMockCycleAnsweringLabelApart` draws a mocked root whose cycle is built two ways, so the calls of one member's
/// function answer a label apart (`TwinApart`). `addingCallerDeclaringLabelInAnotherFormBesideCycle` draws a mock whose
/// call, beside a cycle, passes the mock root's value where the caller declares the label in another form
/// (`AnotherForm`). The corpora draw neither (`drawsMockCycleAnsweringLabelApart`,
/// `drawsCallerDeclaringLabelInAnotherFormBesideCycle`), so these tests switch each on.
struct SafeDIToolGraphFuzzerFixedDefectRollsTests {
	@Test
	func baseCorpus_drawsMockCycleAnsweringLabelApart_inPinnedNumberOfGraphsOfEachShape() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var throughLazyDeclaration = 0
		var throughBuiltMember = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsMockCycleAnsweringLabelApart.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			if source.contains("_TwinApartH") {
				throughLazyDeclaration += 1
			} else if source.contains("_TwinApartT3") {
				throughBuiltMember += 1
			}
		}
		#expect(throughLazyDeclaration == 2_489)
		#expect(throughBuiltMember == 2_511)
	}

	@Test
	func baseCorpus_drawsCallerDeclaringLabelInAnotherFormBesideCycle_inPinnedNumberOfGraphsOfEachShape() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var cycleThroughMember = 0
		var cycleThroughMockRoot = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsCallerDeclaringLabelInAnotherFormBesideCycle.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			if source.contains("_AnotherFormZ2") {
				cycleThroughMember += 1
			} else if source.contains("_AnotherFormC") {
				cycleThroughMockRoot += 1
			}
		}
		#expect(cycleThroughMember == 2_454)
		#expect(cycleThroughMockRoot == 2_546)
	}

	@Test(arguments: [UInt64(0), 1])
	func mock_generatesAndCompilesTwinApartRoot_whenCallsOfOneMembersFunctionAnswerLabelApart(seed: UInt64) async throws {
		// The tool generates `TwinApartRoot`'s mock, as 2.4.5 does, and every generated file compiles. Seed 0 draws
		// `TwinApartH`'s lazy declaration and seed 1 `TwinApartT3`'s built member. With each member's function taking no
		// label its calls answer apart, the mock is refused, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsMockCycleAnsweringLabelApart.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		let output = try await Self.generateAndCompile(fixture)
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
		#expect(output.mockFiles.values.contains { $0.contains("extension \(prefix)TwinApartRoot {") && $0.contains("static func mock(") })
	}

	@Test(arguments: [UInt64(0), 1])
	func mock_generatesAndCompilesAnotherFormMock_whenCallBesideCycleReadsLabelCallerDeclaresInAnotherForm(seed: UInt64) async throws {
		// The tool generates `AnotherFormM`'s and `AnotherFormG`'s mocks, as 2.4.5 does, and every generated file compiles.
		// Seed 1 draws the cycle through `AnotherFormZ` and seed 0 through `AnotherFormC`. With the call passing
		// `AnotherFormG`'s own `anotherX`, which provides no form `AnotherFormA` reads, the mocks are refused, and the
		// generation throws.
		let fixture = GraphFuzzerGenerator.$drawsCallerDeclaringLabelInAnotherFormBesideCycle.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		let output = try await Self.generateAndCompile(fixture)
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
		#expect(output.mockFiles.values.contains { $0.contains("extension \(prefix)AnotherFormM {") && $0.contains("static func mock(") })
		#expect(output.mockFiles.values.contains { $0.contains("extension \(prefix)AnotherFormG {") && $0.contains("static func mock(") })
	}

	private static func generateAndCompile(_ fixture: GraphFuzzerFixture) async throws -> TestOutput {
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		return try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
	}
}
