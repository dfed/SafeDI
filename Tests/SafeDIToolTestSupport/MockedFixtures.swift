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

/// Files whose app runs through the code that generates mocks. A production root is written from its type bodies, so the
/// steps that lay out a tree or node records run for mocks alone, and a test that counts one of them needs a mock.
extension [String] {
	/// The files with a mock in place of the production code of each root.
	/// - Parameter isPublic: Whether each root generates its production code and a public mock instead.
	func mockingRoots(publicly isPublic: Bool = false) -> [String] {
		map { $0.replacingOccurrences(of: "isRoot: true", with: isPublic ? "isRoot: true, generateMock: .public" : "generateMock: true") }
	}

	/// The files with a public mock beside each library type's own tree.
	func publiclyMockingLibraryTypes() -> [String] {
		map { $0.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public") }
	}

	/// The files with each public initializer declared internal, as in a library whose public mock another module calls for
	/// the type, since it can't call the initializer.
	func hidingInitializers() -> [String] {
		map { $0.replacingOccurrences(of: "public init(", with: "init(") }
	}
}
