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

/// A mock root's cycle validation reads the mock scope map's records and the subtrees folded from them once per map
/// (`MockRootCycleSubtrees`). These cells cover the shapes in which that validation walks a record the fold cannot clear
/// and finds nothing to report.
struct SafeDIToolMockRootCycleSubtreeTests: ~Copyable {
	// MARK: Initialization

	init() throws {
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
	mutating func mock_buildsReceiveFromNearerDeclaration_whenTypeBetweenDeclaresLabelOfEntryAbove() async throws {
		// `Leaf` receives `x` while `x: X` is on the stack above it, but `Mid`, between them, declares `x: OtherX`, which
		// fulfills the receive: no cycle closes, and the walk goes on.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(x: X) { self.x = x }
				    @Instantiated let x: X
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(mid: Mid) { self.mid = mid }
				    @Instantiated let mid: Mid
				}
				""",
				"""
				@Instantiable
				public final class Mid: Instantiable {
				    public init(x: OtherX, leaf: Leaf) { self.x = x; self.leaf = leaf }
				    @Instantiated let x: OtherX
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class OtherX: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(x: OtherX) { self.x = x }
				    @Received let x: OtherX
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            x: X.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x
		            )
		        }

		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: X.SafeDIMockConfiguration
		            ) {
		                self.x = x
		            }

		            let x: X.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let x = if let safeDIBuilder = safeDIOverrides.x { safeDIBuilder() } else { OtherX() }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(x) } else { Leaf(x: x) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x, leaf) } else { Mid(x: x, leaf: leaf) }
		        }
		        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration) -> X {
		            let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mid) } else { X(mid: mid) }
		        }
		        let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x)
		        return Screen(x: x)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLazyCycle_whenMockRootReceivesValueBesideChildOnLazyCycle() async throws {
		// `aBuilder`'s subtree reaches `A` again, so it has no folded subtree, and the reach of unpassable cycle labels
		// walks the records, starting from the forms the mock root receives.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(theme: Theme, aBuilder: Instantiator<A>) { self.theme = theme; self.aBuilder = aBuilder }
				    @Received let theme: Theme
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				public final class Theme {}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        theme: Theme,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let b: B = __safeDI_b(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
		        }
		        func __safeDI_b(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(theme: theme, aBuilder: aBuilder)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
