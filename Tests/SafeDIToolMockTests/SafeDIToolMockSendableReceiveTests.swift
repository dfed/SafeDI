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

/// A mock reads no value it cannot send inside a `@Sendable` function, as 2.4.5's mocks do: a value `mock()` binds that
/// a promoted `Sendable` builder's tree receives is reported, and a property instantiated only if available that nothing
/// fulfills is bound `nil` there.
struct SafeDIToolMockSendableReceiveTests: ~Copyable {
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
	mutating func mock_throwsSendableCaptureError_whenPromotedSendableBuildersTreeReceivesOtherFormOfItsLabel() async {
		// `Screen`’s mock promotes `widgetBuilder: SendableInstantiator<Widget>`, whose tree receives `widgetBuilder` only if
		// available as an `Instantiator<Widget>`, which `mock()` binds: the `@Sendable` function cannot capture it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Widget.swift"]):7:5: error: @Received property `widgetBuilder: Instantiator<Widget>?` cannot be received inside a `@Sendable` function in chain: Screen -> Widget. SafeDI builds `widgetBuilder: SendableInstantiator<Widget>` on `Screen` in a `@Sendable` function, which cannot capture `widgetBuilder: Instantiator<Widget>?`, which the tree of `Screen` receives from outside it, because `Instantiator<Widget>` is not `Sendable`. Declare `widgetBuilder` as `SendableInstantiator<Widget>` where it is declared and where it is received as `Instantiator<Widget>` to fix. `SendableInstantiator<Widget>` builds `Widget` in a `@Sendable` function, so what the tree of `Widget` receives from outside that function must be `Sendable` too.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(widgetBuilder: SendableInstantiator<Widget>) {
					        self.widgetBuilder = widgetBuilder
					    }

					    @Received let widgetBuilder: SendableInstantiator<Widget>
					}
					""",
					"""
					@Instantiable
					public final class Widget: Instantiable, @unchecked Sendable {
					    public init(widgetBuilder: Instantiator<Widget>?) {
					        self.widgetBuilder = widgetBuilder
					    }

					    @Received(onlyIfAvailable: true) let widgetBuilder: Instantiator<Widget>?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsUnavailableDependencyNil_whenSharedTypeIsBuiltInsideSendableFunction() async throws {
		// `T5` is built by every mock, so its records are shared, and `Root`’s mock builds it both outside and inside the
		// `@Sendable` function of `v3`: inside, its `v3: Q?`, which nothing fulfills, is `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"public protocol Q {}",
			Self.type("T4", attributes: "(generateMock: true)", "@Instantiated let v3: Instantiator<T5>"),
			Self.type("T5", attributes: "(generateMock: true)", "@Instantiated(onlyIfAvailable: true) let v3: Q?"),
			Self.type("Root", attributes: "(generateMock: true)", "@Instantiated let v1: T4", "@Instantiated let v3: SendableInstantiator<T3>"),
			Self.type("T3", "@Forwarded let v3: T4?", "@Instantiated let v2: LazilyInstantiated<T5>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v1: T4.SafeDIMockConfiguration = .init(),
		            v3: T3.SafeDIMockConfiguration = .init(),
		            v3_Q: Q? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v1: v1,
		                v3: v3
		            )
		            self.v3_Q = v3_Q
		        }

		        var v1: T4.SafeDIMockConfiguration { __safeDI_storage.v1 }
		        var v3: T3.SafeDIMockConfiguration { __safeDI_storage.v3 }
		        let v3_Q: Q?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v1: T4.SafeDIMockConfiguration,
		                v3: T3.SafeDIMockConfiguration
		            ) {
		                self.v1 = v1
		                self.v3 = v3
		            }

		            let v1: T4.SafeDIMockConfiguration
		            let v3: T3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v3_Q: Q? = safeDIOverrides.v3_Q
		        func __safeDI_v3(safeDIOverrides: ((Q?) -> T5)?) -> T5 {
		            let v3: Q? = v3_Q
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(v3) } else { T5(v3: v3) }
		        }
		        func __safeDI_v1(safeDIOverrides: T4.SafeDIMockConfiguration) -> T4 {
		            let v3 = Instantiator<T5> {
		                __safeDI_v3(safeDIOverrides: safeDIOverrides.v3)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v3) } else { T4(v3: v3) }
		        }
		        let v1: T4 = __safeDI_v1(safeDIOverrides: safeDIOverrides.v1)
		        let __safeDI_v3__overrides = safeDIOverrides.v3
		        @Sendable nonisolated func __safeDI_v2() -> T5 {
		            let v3: Q? = nil
		            return if let safeDIBuilder = __safeDI_v3__overrides.v2 { safeDIBuilder(v3) } else { T5(v3: v3) }
		        }
		        @Sendable nonisolated func __safeDI_v3_(v3: T4?) -> T3 {
		            let v2 = LazilyInstantiated<T5>(__safeDI_v2)
		            return if let safeDIBuilder = __safeDI_v3__overrides.safeDIBuilder { safeDIBuilder(v3, v2) } else { T3(v3: v3, v2: v2) }
		        }
		        let v3 = SendableInstantiator<T3> {
		            __safeDI_v3_(v3: $0)
		        }
		        return Root(v1: v1, v3: v3)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	mutating func mock_bindsEachUnavailableDependencyNil_whenSharedTypeBuiltInsideSendableFunctionHasTwo() async throws {
		// As above with a second unavailable dependency, `v4: R?`, beside `v3: Q?` on `T5`: the question about the second
		// reads the answer the first found for `T5`, and both are `nil` inside the `@Sendable` function.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"public protocol Q {}",
			"public protocol R {}",
			Self.type("T4", attributes: "(generateMock: true)", "@Instantiated let v3: Instantiator<T5>"),
			Self.type("T5", attributes: "(generateMock: true)", "@Instantiated(onlyIfAvailable: true) let v3: Q?", "@Instantiated(onlyIfAvailable: true) let v4: R?"),
			Self.type("Root", attributes: "(generateMock: true)", "@Instantiated let v1: T4", "@Instantiated let v3: SendableInstantiator<T3>"),
			Self.type("T3", "@Forwarded let v3: T4?", "@Instantiated let v2: LazilyInstantiated<T5>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v1: T4.SafeDIMockConfiguration = .init(),
		            v3: T3.SafeDIMockConfiguration = .init(),
		            v3_Q: Q? = nil,
		            v4: R? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v1: v1,
		                v3: v3
		            )
		            self.v3_Q = v3_Q
		            self.v4 = v4
		        }

		        var v1: T4.SafeDIMockConfiguration { __safeDI_storage.v1 }
		        var v3: T3.SafeDIMockConfiguration { __safeDI_storage.v3 }
		        let v3_Q: Q?
		        let v4: R?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v1: T4.SafeDIMockConfiguration,
		                v3: T3.SafeDIMockConfiguration
		            ) {
		                self.v1 = v1
		                self.v3 = v3
		            }

		            let v1: T4.SafeDIMockConfiguration
		            let v3: T3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v3_Q: Q? = safeDIOverrides.v3_Q
		        let v4: R? = safeDIOverrides.v4
		        func __safeDI_v3(safeDIOverrides: ((Q?, R?) -> T5)?) -> T5 {
		            let v3: Q? = v3_Q
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(v3, v4) } else { T5(v3: v3, v4: v4) }
		        }
		        func __safeDI_v1(safeDIOverrides: T4.SafeDIMockConfiguration) -> T4 {
		            let v3 = Instantiator<T5> {
		                __safeDI_v3(safeDIOverrides: safeDIOverrides.v3)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v3) } else { T4(v3: v3) }
		        }
		        let v1: T4 = __safeDI_v1(safeDIOverrides: safeDIOverrides.v1)
		        let __safeDI_v3__overrides = safeDIOverrides.v3
		        @Sendable nonisolated func __safeDI_v2() -> T5 {
		            let v3: Q? = nil
		            let v4: R? = nil
		            return if let safeDIBuilder = __safeDI_v3__overrides.v2 { safeDIBuilder(v3, v4) } else { T5(v3: v3, v4: v4) }
		        }
		        @Sendable nonisolated func __safeDI_v3_(v3: T4?) -> T3 {
		            let v2 = LazilyInstantiated<T5>(__safeDI_v2)
		            return if let safeDIBuilder = __safeDI_v3__overrides.safeDIBuilder { safeDIBuilder(v3, v2) } else { T3(v3: v3, v2: v2) }
		        }
		        let v3 = SendableInstantiator<T3> {
		            __safeDI_v3_(v3: $0)
		        }
		        return Root(v1: v1, v3: v3)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLazyWrappersInstance_whenLazyCycleHandsWrapperIntoSendableBuilder() async throws {
		// `Root`’s mock builds `store: LazilyInstantiated<Store>`, whose cycle reaches `Row`, built in `Screen`’s
		// `SendableInstantiator<Row>`, which receives `store` only if available. `LazilyInstantiated<Store>` is not `Sendable`,
		// so `Screen`’s function takes `store: Store?`, as the tree’s does: `Root` passes `store.instance`, and `Store`’s
		// function, which builds the wrapper, passes `nil`.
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

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: Store.SafeDIMockConfiguration = .init(),
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                screen: screen
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                store: Store.SafeDIMockConfiguration,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.store = store
		                self.screen = screen
		            }

		            let store: Store.SafeDIMockConfiguration
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_store(__safeDI_entered: __safeDI_Entered<Store.SafeDIMockConfiguration>) -> Store {
		            let screen = LazilyInstantiated<Screen> { __safeDI_screen(store: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.screen)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen) } else { Store(screen: screen) }
		        }
		        @Sendable nonisolated func __safeDI_screen(store: Store?, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let rowBuilder = SendableInstantiator<Row> { __safeDI_rowBuilder(store: store, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.rowBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rowBuilder) } else { Screen(rowBuilder: rowBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder(store: Store?, __safeDI_entered: __safeDI_Entered<Row.SafeDIMockConfiguration>) -> Row {
		            let cell: Cell = __safeDI_cell(__safeDI_entered: __safeDI_entered.entering(2, Cell.SafeDIMockConfiguration()))
		            let storeAlias: Store? = store // Declared as Row.storeAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cell, storeAlias) } else { Row(cell: cell, storeAlias: storeAlias) }
		        }
		        @Sendable nonisolated func __safeDI_cell(__safeDI_entered: __safeDI_Entered<Cell.SafeDIMockConfiguration>) -> Cell {
		            let store = LazilyInstantiated<Store> { __safeDI_store(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.store)) }
		            return Cell(store: store)
		        }
		        let store = LazilyInstantiated<Store> { __safeDI_store(__safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.store)) }
		        func __safeDI_screen_(store: Store?, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let rowBuilder = SendableInstantiator<Row> { __safeDI_rowBuilder(store: store, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.rowBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rowBuilder) } else { Screen(rowBuilder: rowBuilder) }
		        }
		        let screen: Screen = __safeDI_screen_(store: store.instance, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screen))
		        return Root(screen: screen, store: store)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func type(_ name: String, attributes: String = "", _ declarations: String...) -> String {
		let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
		guard !attributes.isEmpty else { return type }
		return "@Instantiable\(attributes)" + type.dropFirst("@Instantiable".count)
	}
}
