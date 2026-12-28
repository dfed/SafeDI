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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Labels that only backticks allow, such as `` `a.b` ``, in the code of a mock: each value passed to `mock()` reaches its reader.
struct SafeDIToolMockRawIdentifierReleasedValueTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOnEachPassedLazyValue_whenLabelsHoldDotsOrOtherCharactersThatNeedBackticks(wrapper: String, reversed: Bool) async throws {
		let labels = ["`a.b`", "`2.4`", "`a.b.c`", "`self.x`", "`a-b`", "`a:b`", "`1a`", "`😀`"]
		let ordered = reversed ? Array(labels.reversed()) : labels
		try await expectReleasedValues(
			of: [
				"""
				@Instantiable
				public final class Mark: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(\(ordered.map { "\($0): \(wrapper)<Mark>?" }.joined(separator: ", "))) {
				\(ordered.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
				    }
				\(ordered.map { "    @Received(onlyIfAvailable: true) public let \($0): \(wrapper)<Mark>?" }.joined(separator: "\n"))
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }
				    @Instantiated public let reader: Reader
				}
				""",
			],
			showing: """
			\(labels.enumerated().map { "let lazy\($0.offset) = \(wrapper)<Mark> { Mark() }" }.joined(separator: "\n"))
			let reader = Screen.mock(\(labels.enumerated().sorted { $0.element < $1.element }.map { "\($0.element): lazy\($0.offset)" }.joined(separator: ", "))).reader
			walk.show("passed", [\(labels.enumerated().map { "reader.\($0.element)?.instance === lazy\($0.offset).instance" }.joined(separator: ", "))])
			let empty = Screen.mock().reader
			walk.show("left out", [\(labels.map { "empty.\($0) == nil" }.joined(separator: ", "))])
			""",
			printed: """
			passed = \([Bool](repeating: true, count: labels.count))
			left out = \([Bool](repeating: true, count: labels.count))
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
