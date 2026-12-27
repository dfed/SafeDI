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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The names `mock()`'s parameters are chosen from, read from a mock root's per-type world (`MockTreeNamesFromWorld`)
/// rather than walked from its generator tree path by path: a mock root whose world answers keeps no tree.
struct SafeDIToolMockTreeNamesWorldTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Answered

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_leavesPublicMockThatIsNotGeneratedUnbuilt_whenItBuildsAPlace() async throws {
		// `Service`'s `public` tier cannot take `token: Token`, so the mock is not generated, and its `Widget`, which no
		// declaration fulfills, is a place of its own tree, which the world names as a site and its facts shape a builder for:
		// the root is left unbuilt, and its world reports the finding.
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public struct Service: Instantiable {
				    init(left: Left, widget: Widget) {
				        self.left = left
				        self.widget = widget
				    }

				    @Instantiated let left: Left
				    @Instantiated let widget: Widget
				}
				""",
				"""
				@Instantiable
				public struct Left: Instantiable {
				    init(token: Token) {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
				"struct Token {}",
				"public struct Widget {}",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			Issue.record("The public mock of `Service` was generated")
		} catch {
			#expect("\(error)".contains("cannot take `token: Token`, which the initializer of `Left` receives"), "\(error)")
		}
	}

	// MARK: Refused

	// MARK: Private

	private var filesToDelete: [URL]
}
