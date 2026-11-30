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

/// The switches of mock generation as the release that deletes the tree sets them: internal mock roots laid out from
/// node records, mock worlds sharing their module's rows, and mocks calling their types' homes. A test that pins the
/// end state's text or values runs inside `withSwitchesOn`, which pins each switch whatever the sweep's switches say.
/// The commit that turns the switches on by default deletes this and its calls.
enum MockEndState {
	static func withSwitchesOn<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) {
			try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					try await body()
				}
			}
		}
	}
}

/// Runs a test inside `MockEndState.withSwitchesOn`: the trait of a test that pins the end state's text.
struct MockEndStateTrait: TestTrait, TestScoping {
	func provideScope(for _: Test, testCase _: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
		try await MockEndState.withSwitchesOn {
			try await function()
		}
	}
}

extension Trait where Self == MockEndStateTrait {
	/// The trait of the tests that pin the end state's text (`MockEndStateTrait`).
	static var mockEndState: Self {
		Self()
	}
}

extension MockEndState {
	/// Expects `description`, what a mock's probes build, to be `pinned`: the values written out, or, for values of
	/// thousands of lines, `sha256 <digest>, <count> lines`, which a comment at the pin says stands in for them.
	static func expectValues(_ description: String, _ pinned: String, sourceLocation: SourceLocation = #_sourceLocation) {
		if pinned.hasPrefix("sha256 ") {
			let lineCount = description.split(separator: "\n", omittingEmptySubsequences: false).count
			let digest = "sha256 \(sha256HexDigest(of: Data(description.utf8))), \(lineCount) lines"
			#expect(digest == pinned, "The mock builds other values than the pin’s:\n\(description)", sourceLocation: sourceLocation)
		} else {
			#expect(description == pinned, "The mock builds other values than the pin’s:\n\(description)", sourceLocation: sourceLocation)
		}
	}
}
