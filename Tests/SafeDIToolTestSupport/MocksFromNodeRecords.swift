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

import SafeDICore
import Testing

/// Lays every mock out from node records while a test runs, as `generate` does in a module whose mocks hold a place or
/// call another module's library type or public mock, rather than writing it from its types' bodies. The tests of what node records observe, share and place
/// carry it, and they go with that layout in 2.4.7.
struct MocksFromNodeRecordsTrait: SuiteTrait, TestTrait, TestScoping {
	func provideScope(for _: Test, testCase _: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
		try await NodeRecordsObservation.$writesMocksFromTypeBodies.withValue(false) {
			try await function()
		}
	}

	var isRecursive: Bool {
		true
	}
}

extension Trait where Self == MocksFromNodeRecordsTrait {
	static var mocksFromNodeRecords: Self {
		Self()
	}
}
