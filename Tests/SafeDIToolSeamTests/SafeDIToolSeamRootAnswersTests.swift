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

/// The oracle of a seam's own root answered in the pass that settles it (`SeamRootAnswersObservation`,
/// `SeamRootAnswersChecks`): the world the pass answers with the seam's root declarations must equal the world built with
/// them. A seam's own root is laid out in its pass only in a run that observes no node records, which in a test is the run
/// no test observes, so the oracle compares there.
struct SafeDIToolSeamRootAnswersTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersOwnRootAsWorldBuiltWithItsDeclarations_whenRunNoTestObservesLaysOutSeamsOwnRootInItsPass() async throws {
		// `Inner` holds its own place `service` and calls no seam, so the run no test observes lays its own root out in the
		// pass that settles it, from the world that pass answers with `Inner`'s parameter `token`.
		let (stream, continuation) = AsyncStream.makeStream(of: SeamRootAnswersComparison.self)
		_ = try await SeamRootAnswersObservation.$comparesAnsweredWorld.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Service {}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Inner: Instantiable {
					    public init(token: Token, service: any Service) { self.token = token; self.service = service }
					    @Forwarded public let token: Token
					    @Instantiated public let service: any Service
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "Feature"],
				generatesAsRunNoTestObserves: true,
			)
		}
		continuation.finish()
		var comparisons = [SeamRootAnswersComparison]()
		for await comparison in stream {
			comparisons.append(comparison)
		}
		#expect(comparisons.map(\.seamType) == ["Inner"])
		#expect(comparisons.flatMap(\.differences).isEmpty)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
