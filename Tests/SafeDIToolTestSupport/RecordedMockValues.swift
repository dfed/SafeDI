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

/// The values a mock is to build, as `DifferentialValueOracle.describe` writes them, recorded when two generators last agreed
/// on them: whole where a person can read them, and as a digest where they fill more than some pages.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum RecordedMockValues {
	case text(String)
	/// The `GraphFuzzerHash` of the description, in hexadecimal.
	case digest(String)

	/// The digest recorded in `digests` for `testCase`, one of the cases a test runs.
	static func digest(of testCase: String, in digests: [String: String]) -> Self {
		.digest(digests[testCase] ?? "none recorded for \(testCase)")
	}

	/// Generates the mocks of `fixtureFiles` and expects `probes` to read `expected` from them.
	static func expect(
		_ expected: Self,
		ofMocksIn fixtureFiles: [String: String],
		probes: [DifferentialValueProbe],
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expect(
			expected,
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// Expects `probes` to read `expected` from `path`. Nothing is read where compile verification is off.
	static func expect(
		_ expected: Self,
		of path: DifferentialValuePath,
		probes: [DifferentialValueProbe],
		samples: [DifferentialValueSample] = [],
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		if let description = try await DifferentialValueOracle.describe(path, probes: probes, samples: samples, filesToDelete: &filesToDelete) {
			switch expected {
			case let .text(text):
				#expect(description == text, "Unexpected values \(description)", sourceLocation: sourceLocation)
			case let .digest(digest):
				var hash = GraphFuzzerHash()
				hash.combine(description)
				#expect(String(hash.value, radix: 16) == digest, "Unexpected values \(description)", sourceLocation: sourceLocation)
			}
		}
	}
}
