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

/// Base corpus seeds whose mocks write a cycle's functions in the mock root's body, where every call hands a parameter the
/// same parameter of `mock()`, or `nil`. Each seed's mocks are compiled and build the values recorded for them, by value, by
/// identity and by the order of every creation, which the fixture's creation stamps record.
struct SafeDIToolGraphFuzzerNestedCycleFunctionTests {
	@Test(arguments: [UInt64(3), 16, 77, 1_147, 2_316, 3_502])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_buildsRecordedValues_whenCycleFunctionIsWrittenInMockRootsBody(seed: UInt64) async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let probes = output.mockFiles.keys.sorted().flatMap { Self.probes(ofMocksIn: output.mockFiles[$0] ?? "") }
		#expect(!probes.isEmpty)
		try await RecordedMockValues.expect(.digest(of: "\(seed)", in: [
			"3": "fe23317bd20b4924",
			"16": "affabc889cee87ef",
			"77": "3a89291268e2b0ee",
			"1147": "127041ff6a73b7a0",
			"2316": "2a909319a696a908",
			"3502": "939d234dc215d19c",
		]), ofMocksIn: files, probes: probes, filesToDelete: &filesToDelete)
	}

	/// A call of each generated `mock()` in the file whose every required parameter is of a graph's unbuildable type,
	/// which the call constructs; a mock taking another required parameter is not called.
	private static func probes(ofMocksIn file: String) -> [DifferentialValueProbe] {
		var probes = [DifferentialValueProbe]()
		let lines = file.components(separatedBy: "\n")
		var index = 0
		while index < lines.count {
			let line = lines[index]
			index += 1
			guard line.hasPrefix("    static func mock(") else { continue }
			var arguments = [String]()
			var callable = true
			var returnLine = line
			if !line.hasSuffix("mock(") {
				// A mock that takes nothing is declared on one line.
				callable = line.hasPrefix("    static func mock() -> ")
			} else {
				while index < lines.count, !lines[index].hasPrefix("    ) -> ") {
					let parameter = lines[index].trimmingCharacters(in: .whitespaces)
					index += 1
					guard !parameter.contains(" = ") else { continue }
					let parts = parameter.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ","))) }
					if parts.count == 2, parts[1].range(of: #"^S\d+_Unbuildable\d+\??$"#, options: .regularExpression) != nil {
						arguments.append("\(parts[0]): \(parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "?")))()")
					} else {
						callable = false
					}
				}
				returnLine = index < lines.count ? lines[index] : ""
			}
			guard callable,
			      let returned = returnLine.range(of: #"-> [\w.]+ \{$"#, options: .regularExpression)
			else { continue }
			let type = returnLine[returned].dropFirst(3).dropLast(2)
			probes.append(DifferentialValueProbe("\(type).mock(\(arguments.joined(separator: ", ")))"))
		}
		return probes
	}
}
