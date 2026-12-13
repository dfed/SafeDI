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
	mutating func generate_passesLazyWrappersInstanceInTreeAndMock_whenLazyCycleHandsWrapperIntoSendableBuilder() async throws {
		// `Root` builds `store: LazilyInstantiated<Store>`, and `Store` builds `Screen` lazily, closing a cycle through
		// `Screen`’s `SendableInstantiator<Row>`, whose `Row` receives `store` only if available. `Screen`’s function takes
		// `store: Store?`: `Root` passes `store.instance`, and `Store`’s own function, which builds the wrapper, passes `nil`.
		// The tree and `Root`’s mock create the store at the same moment, when `Root` is created (the `LazilyInstantiated`
		// section of the Manual): the timing is pinned for both in this one test.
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsNothing_whenLazyCycleHandsWrapperIntoSendableBuilder() async throws {
		// The graph of the test above: the store is created when `Root` is created, and SafeDI does not warn at its declaration,
		// as the Manual’s `LazilyInstantiated` section says of a lazy cycle handing the wrapper into a `@Sendable` builder.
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

		#expect(output.warnings.isEmpty, "Unexpected warnings \(output.warnings)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLazyWrappersInstanceInTreeAndMock_whenStoreBuildsScreenByValueAndRowReadsStoreInsideSendableBuilder() async throws {
		// `Store` builds `Screen` by value, so `Screen`’s function already takes `store: Store?` from `Store`’s own function,
		// which builds the wrapper and passes `nil`, before `Row`’s `@Sendable` builder hands the label on: the parameter it
		// holds is taken by value once, and `Root` passes `store.instance`, in the tree and in `Root`’s mock.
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
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated public let screen: Screen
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
		            let screen: Screen = __safeDI_screen(store: nil)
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
		        let screen: Screen = __safeDI_screen(store: store.instance)
		        self.init(screen: screen, store: store)
		    }
		}
		""", "Unexpected output \(output.generatedFiles?["Root+SafeDI.swift"] ?? "")")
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
		            let screen: Screen = __safeDI_screen(store: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.screen))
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
		        let screen: Screen = __safeDI_screen(store: store.instance, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screen))
		        return Root(screen: screen, store: store)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInTreeAndMock_whenLazyCycleBuiltOneWayReadsWrapperInsideSendableBuilder() async throws {
		// `Root` builds only `store`, so every `Row` is built beneath a store still being built and reads `nil`: the cycle is
		// built one way, no function takes the wrapper’s value, and nothing captures the wrapper, in the tree and in `Root`’s
		// mock, as 2.4.5 writes it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(store: LazilyInstantiated<Store>) {
				        self.store = store
				    }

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
		            let screen = LazilyInstantiated<Screen>(__safeDI_screen)
		            return Store(screen: screen)
		        }
		        @Sendable nonisolated func __safeDI_screen() -> Screen {
		            let rowBuilder = SendableInstantiator<Row>(__safeDI_rowBuilder)
		            return Screen(rowBuilder: rowBuilder)
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
		            let cell: Cell = __safeDI_cell()
		            let storeAlias: Store? = nil // Declared as Row.storeAlias
		            return Row(cell: cell, storeAlias: storeAlias)
		        }
		        @Sendable nonisolated func __safeDI_cell() -> Cell {
		            let store = LazilyInstantiated<Store>(__safeDI_store)
		            return Cell(store: store)
		        }
		        let store = LazilyInstantiated<Store>(__safeDI_store)
		        self.init(store: store)
		    }
		}
		""", "Unexpected output \(output.generatedFiles?["Root+SafeDI.swift"] ?? "")")
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: Store.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                store: Store.SafeDIMockConfiguration
		            ) {
		                self.store = store
		            }

		            let store: Store.SafeDIMockConfiguration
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
		            let screen = LazilyInstantiated<Screen> { __safeDI_screen(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screen)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen) } else { Store(screen: screen) }
		        }
		        @Sendable nonisolated func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let rowBuilder = SendableInstantiator<Row> { __safeDI_rowBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.rowBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rowBuilder) } else { Screen(rowBuilder: rowBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder(__safeDI_entered: __safeDI_Entered<Row.SafeDIMockConfiguration>) -> Row {
		            let cell: Cell = __safeDI_cell(__safeDI_entered: __safeDI_entered.entering(3, Cell.SafeDIMockConfiguration()))
		            let storeAlias: Store? = nil // Declared as Row.storeAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cell, storeAlias) } else { Row(cell: cell, storeAlias: storeAlias) }
		        }
		        @Sendable nonisolated func __safeDI_cell(__safeDI_entered: __safeDI_Entered<Cell.SafeDIMockConfiguration>) -> Cell {
		            let store = LazilyInstantiated<Store> {
		                __safeDI_store(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.store))
		            }
		            return Cell(store: store)
		        }
		        let store = LazilyInstantiated<Store> {
		            __safeDI_store(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.store))
		        }
		        return Root(store: store)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
