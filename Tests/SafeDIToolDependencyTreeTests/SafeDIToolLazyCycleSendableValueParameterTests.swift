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
@testable import SafeDIToolTestSupport

/// A lazy cycle built both inside a `@Sendable` function and outside one, whose `LazilyInstantiated` wrapper is not
/// `Sendable`: no `@Sendable` function may capture the wrapper, so each function on the way into the `@Sendable` builder
/// takes the wrapper’s value, each call reads the wrapper’s `instance`, and a call made while the wrapper is still being
/// built passes `nil`, as 2.4.6 writes the tree.
struct SafeDIToolLazyCycleSendableValueParameterTests: ~Copyable {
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
	mutating func generate_passesLazyWrappersInstance_whenLazyCycleHandsWrapperIntoSendableBuilder() async throws {
		// `Root` builds `store: LazilyInstantiated<Store>`, and `Store` builds `Screen` lazily, closing a cycle through
		// `Screen`’s `SendableInstantiator<Row>`, whose `Row` receives `store` only if available. `Screen`’s function takes
		// `store: Store?`: `Root` passes `store.instance`, and `Store`’s own function, which builds the wrapper, passes `nil`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(screen: Screen, store: LazilyInstantiated<Store>) {
				        self.screen = screen
				        self.store = store
				    }

				    @Instantiated public let screen: Screen
				    @Instantiated public let store: LazilyInstantiated<Store>
				}

				@Instantiable
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(rowBuilder: SendableInstantiator<Row>) {
				        self.rowBuilder = rowBuilder
				    }

				    @Instantiated public let rowBuilder: SendableInstantiator<Row>
				}

				@Instantiable
				public actor Store: Instantiable {
				    public init(screen: LazilyInstantiated<Screen>) {
				        self.screen = screen
				    }

				    @Instantiated public let screen: LazilyInstantiated<Screen>
				}

				@Instantiable
				public actor Row: Instantiable {
				    public init(cell: Cell, storeAlias: Store?) {
				        self.cell = cell
				        self.storeAlias = storeAlias
				    }

				    @Instantiated public let cell: Cell
				    @Received(fulfilledByDependencyNamed: "store", ofType: Store.self, onlyIfAvailable: true) public let storeAlias: Store?
				}

				@Instantiable
				public final class Cell: Instantiable, @unchecked Sendable {
				    public init(store: LazilyInstantiated<Store>) {
				        self.store = store
				    }

				    @Instantiated public let store: LazilyInstantiated<Store>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_store() -> Store {
		            let screen = LazilyInstantiated<Screen> {
		                __safeDI_screen(store: nil)
		            }
		            return Store(screen: screen)
		        }
		        @Sendable nonisolated func __safeDI_screen(store: Store?) -> Screen {
		            let rowBuilder = SendableInstantiator<Row> {
		                __safeDI_rowBuilder(store: store)
		            }
		            return Screen(rowBuilder: rowBuilder)
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder(store: Store?) -> Row {
		            let cell: Cell = __safeDI_cell()
		            let storeAlias: Store? = store // Declared as Row.storeAlias
		            return Row(cell: cell, storeAlias: storeAlias)
		        }
		        @Sendable nonisolated func __safeDI_cell() -> Cell {
		            let store = LazilyInstantiated<Store>(__safeDI_store)
		            return Cell(store: store)
		        }
		        let store = LazilyInstantiated<Store>(__safeDI_store)
		        func __safeDI_screen_(store: Store?) -> Screen {
		            let rowBuilder = SendableInstantiator<Row> {
		                __safeDI_rowBuilder(store: store)
		            }
		            return Screen(rowBuilder: rowBuilder)
		        }
		        let screen: Screen = __safeDI_screen_(store: store.instance)
		        self.init(screen: screen, store: store)
		    }
		}
		""", "Unexpected output \(output.generatedFiles?["Root+SafeDI.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
