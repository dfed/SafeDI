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

/// How long the module's type facts hold each root's world (`TypeFactsModuleSet`): a world no step after the trees reads
/// is never held, and one a step reads is given up at its last reader's read, not once every root is planned.
struct SafeDIToolTypeFactsWorldHoldTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		// A run that throws writes no tree forcer file, whose path the test named before the run.
		for fileToDelete in filesToDelete where FileManager.default.fileExists(atPath: fileToDelete.path) {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_dropsEveryWorldWhenSetFreezes_whenNoStepReadsWorldsAfterTrees() async throws {
		// Node records lay out every root from its world, which nothing after the trees reads. The test observes node
		// records, so the builder holds each world until the freeze, which drops all six; a run no test observes holds none.
		let counts = try await heldWorldCounts(of: Self.roots(declaring: "@Instantiated let service: Service"))
		#expect(counts == [1, 2, 3, 4, 5, 6, 0])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Six roots, each with `declaration`, and the `Service` they or what they build instantiate.
	private static func roots(declaring declaration: String) -> [String] {
		["First", "Second", "Third", "Fourth", "Fifth", "Sixth"].map {
			seamFixtureType(named: "\($0)Root", isRoot: true, declarations: [declaration])
		} + [seamFixtureType(named: "Service", declarations: [])]
	}

	/// The number of worlds the module's type facts hold, each time it changes, in the run that generates `files`.
	private mutating func heldWorldCounts(of files: [String], moduleMembershipArguments: [String] = [], namesTreeForcers: Bool = false) async throws -> [Int] {
		let treeForcersOutput: URL?
		if namesTreeForcers {
			let output = TestTemporaryDirectory.uniquePath(prefix: "TreeForcers", pathExtension: "txt")
			filesToDelete.append(output)
			treeForcersOutput = output
		} else {
			treeForcersOutput = nil
		}
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await TypeFactsModuleSetObservation.$heldWorldsObserver.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: files,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: moduleMembershipArguments,
				treeForcersOutput: treeForcersOutput,
			)
		}
		continuation.finish()
		var heldWorldCounts = [Int]()
		for await count in stream {
			heldWorldCounts.append(count)
		}
		return heldWorldCounts
	}
}
