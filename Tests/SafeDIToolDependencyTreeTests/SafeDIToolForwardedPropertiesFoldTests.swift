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

/// The first erased instantiator whose first generic argument is not the `@Forwarded` properties of the type it builds,
/// found from the frozen records (`ForwardedPropertiesFold`), in the order the root's tree would have found it.
struct SafeDIToolForwardedPropertiesFoldTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Error Tests

	@Test
	mutating func generate_reportsMismatchInFirstChildsTree_whenLaterPropertyOfRootMismatchesToo() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Middle.swift"]):5:5: error: The first generic argument of `screenBuilder: ErasedInstantiator<String, any Screen>` on `Middle` must be the @Forwarded properties of `Detail`, which it builds. Declare it as `ErasedInstantiator<Int, any Screen>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Screen {}

					@Instantiable
					public final class Detail: Screen, Instantiable {
					    public init(id: Int) {
					        self.id = id
					    }

					    @Forwarded let id: Int
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(screenBuilder: ErasedInstantiator<String, any Screen>) {}

					    @Instantiated(fulfilledByType: "Detail") let screenBuilder: ErasedInstantiator<String, any Screen>
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(middle: Middle, screenBuilder: ErasedInstantiator<String, any Screen>) {}

					    @Instantiated let middle: Middle
					    @Instantiated(fulfilledByType: "Detail") let screenBuilder: ErasedInstantiator<String, any Screen>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	mutating func generate_reportsMismatchAfterPropertyThatClosesCycle_whenTypeInLoopOfInstantiatorsDeclaresIt() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Second.swift"]):6:5: error: The first generic argument of `screenBuilder: ErasedInstantiator<String, any Screen>` on `Second` must be the @Forwarded properties of `Detail`, which it builds. Declare it as `ErasedInstantiator<Int, any Screen>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Screen {}

					@Instantiable
					public final class Detail: Screen, Instantiable {
					    public init(id: Int) {
					        self.id = id
					    }

					    @Forwarded let id: Int
					}
					""",
					"""
					@Instantiable
					public final class First: Instantiable {
					    public init(secondBuilder: Instantiator<Second>) {}

					    @Instantiated let secondBuilder: Instantiator<Second>
					}
					""",
					"""
					@Instantiable
					public final class Second: Instantiable {
					    public init(firstBuilder: Instantiator<First>, screenBuilder: ErasedInstantiator<String, any Screen>) {}

					    @Instantiated let firstBuilder: Instantiator<First>
					    @Instantiated(fulfilledByType: "Detail") let screenBuilder: ErasedInstantiator<String, any Screen>
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(firstBuilder: Instantiator<First>) {}

					    @Instantiated let firstBuilder: Instantiator<First>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	mutating func generate_reportsSecondRootsMismatch_whenFirstRootBuildsTypeBothRootsBuild() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["SecondRoot.swift"]):6:5: error: The first generic argument of `screenBuilder: ErasedInstantiator<String, any Screen>` on `SecondRoot` must be the @Forwarded properties of `Detail`, which it builds. Declare it as `ErasedInstantiator<Int, any Screen>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Screen {}

					@Instantiable
					public final class Detail: Screen, Instantiable {
					    public init(id: Int) {
					        self.id = id
					    }

					    @Forwarded let id: Int
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Shared: Instantiable {
					    public init(leaf: Leaf) {}

					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class FirstRoot: Instantiable {
					    public init(shared: Shared) {}

					    @Instantiated let shared: Shared
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class SecondRoot: Instantiable {
					    public init(shared: Shared, screenBuilder: ErasedInstantiator<String, any Screen>) {}

					    @Instantiated let shared: Shared
					    @Instantiated(fulfilledByType: "Detail") let screenBuilder: ErasedInstantiator<String, any Screen>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
