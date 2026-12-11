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

/// A type a cycle of instantiators builds again has no `SafeDIOverrides` entry of its own, since its parent's
/// configuration has no field for the property that closes the cycle. It reads the overrides of the nearest type of its
/// kind above it, and so do the types it builds, so a mock's overrides hold however many times a test goes around the
/// loop (`MockLowering+CycleOverrides.swift`).
struct SafeDIToolMockCycleOverrideReadTests: ~Copyable {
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

	/// A `Screen` a `Step` builds again through `screenBuilder` reads the overrides of the `Screen` above it, as do the
	/// types it builds: its configuration has no field for `screenBuilder`, which closes the cycle.
	@Test
	mutating func mock_reopenedTypeReadsNearestSameTypeAncestorsOverrides_whenInstantiatorCycleBuildsItAgain() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Home: Instantiable {
				    public init(screen: Screen) { self.screen = screen }
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable {
				    public init(cache: Cache, stepBuilder: Instantiator<Step>) {
				        self.cache = cache
				        self.stepBuilder = stepBuilder
				    }
				    @Instantiated let cache: Cache
				    @Instantiated let stepBuilder: Instantiator<Step>
				}
				""",
				"""
				@Instantiable
				public struct Step: Instantiable {
				    public init(model: Model, screenBuilder: Instantiator<Screen>) {
				        self.model = model
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let model: Model
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Model: Instantiable {
				    public init(cache: Cache) { self.cache = cache }
				    @Received let cache: Cache
				}
				""",
				"""
				@Instantiable
				public struct Cache: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = Instantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, stepBuilder) } else { Screen(cache: cache, stepBuilder: stepBuilder) }
		        }
		        func __safeDI_stepBuilder(cache: Cache, __safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
		            let model = if let safeDIBuilder = __safeDI_entered.configuration.model { safeDIBuilder(cache) } else { Model(cache: cache) }
		            let screenBuilder = Instantiator<Screen> { __safeDI_screen(__safeDI_entered: __safeDI_entered.entering(1, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(model, screenBuilder) } else { Step(model: model, screenBuilder: screenBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.screen))
		        return Home(screen: screen)
		    }
		}
		#endif
		""")
	}

	/// Inside `@Sendable` builder functions the reopened `Screen` reads the same overrides, through the locals read before
	/// the outermost such function.
	@Test
	mutating func mock_reopenedTypeReadsNearestSameTypeAncestorsOverrides_whenSendableInstantiatorCycleBuildsItAgain() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Home: Instantiable, Sendable {
				    public init(screen: Screen) { self.screen = screen }
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable, Sendable {
				    public init(cache: Cache, stepBuilder: SendableInstantiator<Step>) {
				        self.cache = cache
				        self.stepBuilder = stepBuilder
				    }
				    @Instantiated let cache: Cache
				    @Instantiated let stepBuilder: SendableInstantiator<Step>
				}
				""",
				"""
				@Instantiable
				public struct Step: Instantiable, Sendable {
				    public init(model: Model, screenBuilder: SendableInstantiator<Screen>) {
				        self.model = model
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let model: Model
				    @Instantiated let screenBuilder: SendableInstantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Model: Instantiable, Sendable {
				    public init(cache: Cache) { self.cache = cache }
				    @Received let cache: Cache
				}
				""",
				"""
				@Instantiable
				public struct Cache: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_stepBuilder(cache: Cache, __safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
		            let model = if let safeDIBuilder = __safeDI_entered.configuration.model { safeDIBuilder(cache) } else { Model(cache: cache) }
		            let screenBuilder = SendableInstantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(1, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(model, screenBuilder) } else { Step(model: model, screenBuilder: screenBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = SendableInstantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, stepBuilder) } else { Screen(cache: cache, stepBuilder: stepBuilder) }
		        }
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = SendableInstantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, stepBuilder) } else { Screen(cache: cache, stepBuilder: stepBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.screen))
		        return Home(screen: screen)
		    }
		}
		#endif
		""")
	}

	/// Two properties of `Step` build `Screen` again, and both read the `Screen` above them outside `Step`'s configuration: each override is read into one local, which both construction functions read.
	@Test
	mutating func mock_readsEachOverrideIntoOneLocal_whenTwoSendablePropertiesBuildTypeAgainOutsideConfigurationPath() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Home: Instantiable, Sendable {
				    public init(screen: Screen) { self.screen = screen }
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable, Sendable {
				    public init(cache: Cache, stepBuilder: SendableInstantiator<Step>) {
				        self.cache = cache
				        self.stepBuilder = stepBuilder
				    }
				    @Instantiated let cache: Cache
				    @Instantiated let stepBuilder: SendableInstantiator<Step>
				}
				""",
				"""
				@Instantiable
				public struct Step: Instantiable, Sendable {
				    public init(model: Model, screenBuilder: SendableInstantiator<Screen>, otherScreenBuilder: SendableInstantiator<Screen>) {
				        self.model = model
				        self.screenBuilder = screenBuilder
				        self.otherScreenBuilder = otherScreenBuilder
				    }
				    @Instantiated let model: Model
				    @Instantiated let screenBuilder: SendableInstantiator<Screen>
				    @Instantiated let otherScreenBuilder: SendableInstantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Model: Instantiable, Sendable {
				    public init(cache: Cache) { self.cache = cache }
				    @Received let cache: Cache
				}
				""",
				"""
				@Instantiable
				public struct Cache: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_stepBuilder(cache: Cache, __safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
		            let model = if let safeDIBuilder = __safeDI_entered.configuration.model { safeDIBuilder(cache) } else { Model(cache: cache) }
		            let screenBuilder = SendableInstantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(1, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let otherScreenBuilder = SendableInstantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(2, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(model, screenBuilder, otherScreenBuilder) } else { Step(model: model, screenBuilder: screenBuilder, otherScreenBuilder: otherScreenBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = SendableInstantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, stepBuilder) } else { Screen(cache: cache, stepBuilder: stepBuilder) }
		        }
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = SendableInstantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, stepBuilder) } else { Screen(cache: cache, stepBuilder: stepBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.screen))
		        return Home(screen: screen)
		    }
		}
		#endif
		""")
	}

	/// A public mock hands the reopened `Screen`'s construction function the overrides of the `Screen` above it.
	@Test
	mutating func publicMock_reopenedTypeReadsNearestSameTypeAncestorsOverrides_whenInstantiatorCycleBuildsItAgain() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public struct Home: Instantiable {
				    public init(screen: Screen) { self.screen = screen }
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable {
				    public init(cache: Cache, stepBuilder: Instantiator<Step>) {
				        self.cache = cache
				        self.stepBuilder = stepBuilder
				    }
				    @Instantiated let cache: Cache
				    @Instantiated let stepBuilder: Instantiator<Step>
				}
				""",
				"""
				@Instantiable
				public struct Step: Instantiable {
				    public init(model: Model, screenBuilder: Instantiator<Screen>) {
				        self.model = model
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let model: Model
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Model: Instantiable {
				    public init(cache: Cache) { self.cache = cache }
				    @Received let cache: Cache
				}
				""",
				"""
				@Instantiable
				public struct Cache: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screen: __safeDI_Screen_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        public var screen: __safeDI_Screen_MockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: __safeDI_Screen_MockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: __safeDI_Screen_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        Home.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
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
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		            func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<__safeDI_Screen_MockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = Instantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return Screen.__safeDI_init(cache: cache, stepBuilder: stepBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_stepBuilder(cache: Cache, __safeDI_entered: __safeDI_Entered<__safeDI_Step_MockConfiguration>) -> Step {
		            let model = if let safeDIBuilder = __safeDI_entered.configuration.model { safeDIBuilder(cache) } else { Model(cache: cache) }
		            let screenBuilder = Instantiator<Screen> { __safeDI_screen(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_Screen_MockConfiguration(), nearestOfType: true)) }
		            return Step.__safeDI_init(model: model, screenBuilder: screenBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.screen))
		        return Home(screen: screen)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	/// Of two `Screen`s the mocked type builds, each one the cycle builds again reads the overrides of its own nearest
	/// `Screen`, never the other property's.
	@Test
	mutating func mock_eachReopenedTypeReadsItsOwnNearestAncestorsOverrides_whenTwoPropertiesBuildTheCycle() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Home: Instantiable {
				    public init(primary: Screen, secondary: Screen) {
				        self.primary = primary
				        self.secondary = secondary
				    }
				    @Instantiated let primary: Screen
				    @Instantiated let secondary: Screen
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable {
				    public init(cache: Cache, stepBuilder: Instantiator<Step>) {
				        self.cache = cache
				        self.stepBuilder = stepBuilder
				    }
				    @Instantiated let cache: Cache
				    @Instantiated let stepBuilder: Instantiator<Step>
				}
				""",
				"""
				@Instantiable
				public struct Step: Instantiable {
				    public init(model: Model, screenBuilder: Instantiator<Screen>) {
				        self.model = model
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let model: Model
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Model: Instantiable {
				    public init(cache: Cache) { self.cache = cache }
				    @Received let cache: Cache
				}
				""",
				"""
				@Instantiable
				public struct Cache: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            primary: Screen.SafeDIMockConfiguration = .init(),
		            secondary: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                primary: primary,
		                secondary: secondary
		            )
		        }

		        var primary: Screen.SafeDIMockConfiguration { __safeDI_storage.primary }
		        var secondary: Screen.SafeDIMockConfiguration { __safeDI_storage.secondary }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                primary: Screen.SafeDIMockConfiguration,
		                secondary: Screen.SafeDIMockConfiguration
		            ) {
		                self.primary = primary
		                self.secondary = secondary
		            }

		            let primary: Screen.SafeDIMockConfiguration
		            let secondary: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_primary(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let cache = if let safeDIBuilder = __safeDI_entered.configuration.cache { safeDIBuilder() } else { Cache() }
		            let stepBuilder = Instantiator<Step> {
		                __safeDI_stepBuilder(cache: cache, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cache, stepBuilder) } else { Screen(cache: cache, stepBuilder: stepBuilder) }
		        }
		        func __safeDI_stepBuilder(cache: Cache, __safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
		            let model = if let safeDIBuilder = __safeDI_entered.configuration.model { safeDIBuilder(cache) } else { Model(cache: cache) }
		            let screenBuilder = Instantiator<Screen> { __safeDI_primary(__safeDI_entered: __safeDI_entered.entering(1, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(model, screenBuilder) } else { Step(model: model, screenBuilder: screenBuilder) }
		        }
		        let primary: Screen = __safeDI_primary(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.primary))
		        let secondary: Screen = __safeDI_primary(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.secondary))
		        return Home(primary: primary, secondary: secondary)
		    }
		}
		#endif
		""")
	}

	/// A `Ping` that `otherPingBuilder` builds and its `Pong` builds again reads the overrides of the `Ping` above it,
	/// through the locals read before the outermost `@Sendable` function: each override is read into one local, however
	/// many places read it.
	@Test
	mutating func mock_readsEachOverrideIntoOneLocal_whenSendableCycleBuildsTypeAgainBeneathSecondEntry() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Ping: Instantiable, Sendable {
				    public nonisolated init(label: String = "ping", pongBuilder: SendableInstantiator<Pong>) {
				        self.label = label
				        self.pongBuilder = pongBuilder
				    }

				    public let label: String
				    @Instantiated public let pongBuilder: SendableInstantiator<Pong>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Pong: Instantiable, Sendable {
				    public nonisolated init(label: String = "pong", pingBuilder: SendableInstantiator<Ping>) {
				        self.label = label
				        self.pingBuilder = pingBuilder
				    }

				    public let label: String
				    @Instantiated public let pingBuilder: SendableInstantiator<Ping>
				}
				""",
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Game: Instantiable {
				    public init(pingBuilder: SendableInstantiator<Ping>, otherPingBuilder: SendableInstantiator<Ping>) {
				        self.pingBuilder = pingBuilder
				        self.otherPingBuilder = otherPingBuilder
				    }

				    @Instantiated let pingBuilder: SendableInstantiator<Ping>
				    @Instantiated let otherPingBuilder: SendableInstantiator<Ping>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Game+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Game {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pingBuilder: Ping.SafeDIMockConfiguration = .init(),
		            otherPingBuilder: Ping.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pingBuilder: pingBuilder,
		                otherPingBuilder: otherPingBuilder
		            )
		        }

		        var pingBuilder: Ping.SafeDIMockConfiguration { __safeDI_storage.pingBuilder }
		        var otherPingBuilder: Ping.SafeDIMockConfiguration { __safeDI_storage.otherPingBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                pingBuilder: Ping.SafeDIMockConfiguration,
		                otherPingBuilder: Ping.SafeDIMockConfiguration
		            ) {
		                self.pingBuilder = pingBuilder
		                self.otherPingBuilder = otherPingBuilder
		            }

		            let pingBuilder: Ping.SafeDIMockConfiguration
		            let otherPingBuilder: Ping.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Game {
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
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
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
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_pingBuilder__overrides = safeDIOverrides.pingBuilder
		        @Sendable nonisolated func __safeDI_pingBuilder(__safeDI_entered: __safeDI_Entered<Ping.SafeDIMockConfiguration>) -> Ping {
		            let pongBuilder = SendableInstantiator<Pong> { __safeDI_pongBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? Pong.SafeDIMockConfiguration() : __safeDI_entered.configuration.pongBuilder)) }
		            return if __safeDI_entered.isLeftOut { Ping(pongBuilder: pongBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.label(), pongBuilder) } else { Ping(label: __safeDI_entered.configuration.label(), pongBuilder: pongBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_pongBuilder(__safeDI_entered: __safeDI_Entered<Pong.SafeDIMockConfiguration>) -> Pong {
		            let pingBuilder = SendableInstantiator<Ping> { __safeDI_pingBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Ping.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Pong(pingBuilder: pingBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.label(), pingBuilder) } else { Pong(label: __safeDI_entered.configuration.label(), pingBuilder: pingBuilder) }
		        }
		        let pingBuilder = SendableInstantiator<Ping> { __safeDI_pingBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_pingBuilder__overrides, nearestOfType: true)) }
		        let __safeDI_otherPingBuilder__overrides = safeDIOverrides.otherPingBuilder
		        @Sendable nonisolated func __safeDI_otherPingBuilder(__safeDI_entered: __safeDI_Entered<Ping.SafeDIMockConfiguration>) -> Ping {
		            let pongBuilder = SendableInstantiator<Pong> { __safeDI_pongBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.pongBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.label(), pongBuilder) } else { Ping(label: __safeDI_entered.configuration.label(), pongBuilder: pongBuilder) }
		        }
		        let otherPingBuilder = SendableInstantiator<Ping> { __safeDI_otherPingBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_otherPingBuilder__overrides)) }
		        return Game(pingBuilder: pingBuilder, otherPingBuilder: otherPingBuilder)
		    }
		}
		#endif
		""")
	}

	/// A cycle that builds `Card` as itself under `header` and as `CardProtocol` under `footer` closes on the node of the same
	/// property type and concrete type around it; a `Card` built again under the other type, which no node around it
	/// builds so, reads its own field of its parent's configuration, not the nearest `Card`'s: each call of a function on
	/// the cycle reads its field before the nearest configuration of its type, which it reads only where its field is left
	/// out (`enteringFieldFirst`).
	@Test
	mutating func mock_readsOwnFieldBeforeNearestOfType_whenCycleBuildsOneTypeAsItselfAndAsProtocolItFulfills() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol CardProtocol {}
				@Instantiable(generateMock: true)
				public final class App: Instantiable {
				    public init(feed: Feed) { self.feed = feed }
				    @Instantiated let feed: Feed
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable {
				    public init(header: Card, footer: any CardProtocol) {
				        self.header = header
				        self.footer = footer
				    }
				    @Instantiated let header: Card
				    @Instantiated let footer: any CardProtocol
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [CardProtocol.self])
				public final class Card: CardProtocol, Instantiable {
				    public init(detail: Instantiator<Detail>, title: String = "default") {
				        self.detail = detail
				        self.title = title
				    }
				    @Instantiated let detail: Instantiator<Detail>
				    let title: String
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(feedBuilder: Instantiator<Feed>) { self.feedBuilder = feedBuilder }
				    @Instantiated let feedBuilder: Instantiator<Feed>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["App+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension App {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feed: Feed.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feed: feed
		            )
		        }

		        var feed: Feed.SafeDIMockConfiguration { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feed: Feed.SafeDIMockConfiguration
		            ) {
		                self.feed = feed
		            }

		            let feed: Feed.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> App {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_header(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, __safeDI_entered.configuration.title) } else { Card(detail: detail, title: __safeDI_entered.configuration.title) }
		        }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Feed.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Detail(feedBuilder: feedBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder) } else { Detail(feedBuilder: feedBuilder) }
		        }
		        func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.footer))
		            return if __safeDI_entered.isLeftOut { Feed(header: header, footer: footer) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        func __safeDI_footer(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> any CardProtocol {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, __safeDI_entered.configuration.title) } else { Card(detail: detail, title: __safeDI_entered.configuration.title) }
		        }
		        func __safeDI_feed(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.configuration.footer))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        let feed: Feed = __safeDI_feed(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.feed))
		        return App(feed: feed)
		    }
		}
		#endif
		""")
	}

	/// As above, where no construction on the cycle reads a default-valued field of its configuration: no place is entered
	/// left out, and the places carry no flag that says so.
	@Test
	mutating func mock_readsOwnFieldBeforeNearestOfType_whenNoConstructionOnCycleReadsFieldOfItsConfiguration() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol CardProtocol {}
				@Instantiable(generateMock: true)
				public final class App: Instantiable {
				    public init(feed: Feed) { self.feed = feed }
				    @Instantiated let feed: Feed
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable {
				    public init(header: Card, footer: any CardProtocol) {
				        self.header = header
				        self.footer = footer
				    }
				    @Instantiated let header: Card
				    @Instantiated let footer: any CardProtocol
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [CardProtocol.self])
				public final class Card: CardProtocol, Instantiable {
				    public init(detail: Instantiator<Detail>) {
				        self.detail = detail
				    }
				    @Instantiated let detail: Instantiator<Detail>
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(feedBuilder: Instantiator<Feed>) { self.feedBuilder = feedBuilder }
				    @Instantiated let feedBuilder: Instantiator<Feed>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["App+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension App {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feed: Feed.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feed: feed
		            )
		        }

		        var feed: Feed.SafeDIMockConfiguration { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feed: Feed.SafeDIMockConfiguration
		            ) {
		                self.feed = feed
		            }

		            let feed: Feed.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> App {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_header(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Card(detail: detail) }
		        }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Feed.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Detail(feedBuilder: feedBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder) } else { Detail(feedBuilder: feedBuilder) }
		        }
		        func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.footer))
		            return if __safeDI_entered.isLeftOut { Feed(header: header, footer: footer) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        func __safeDI_footer(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> any CardProtocol {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Card(detail: detail) }
		        }
		        func __safeDI_feed(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.configuration.footer))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        let feed: Feed = __safeDI_feed(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.feed))
		        return App(feed: feed)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_readsOwnFieldBeforeNearestOfType_whenSendableInstantiatorClosesCycle() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol CardProtocol {}
				@Instantiable(generateMock: true)
				public final class App: Instantiable {
				    public init(feed: Feed) { self.feed = feed }
				    @Instantiated let feed: Feed
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable {
				    public init(header: Card, footer: any CardProtocol) {
				        self.header = header
				        self.footer = footer
				    }
				    @Instantiated let header: Card
				    @Instantiated let footer: any CardProtocol
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [CardProtocol.self])
				public final class Card: CardProtocol, Instantiable {
				    public init(detail: Instantiator<Detail>, title: String = "default") {
				        self.detail = detail
				        self.title = title
				    }
				    @Instantiated let detail: Instantiator<Detail>
				    let title: String
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(feedBuilder: SendableInstantiator<Feed>) { self.feedBuilder = feedBuilder }
				    @Instantiated let feedBuilder: SendableInstantiator<Feed>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["App+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension App {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feed: Feed.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feed: feed
		            )
		        }

		        var feed: Feed.SafeDIMockConfiguration { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                feed: Feed.SafeDIMockConfiguration
		            ) {
		                self.feed = feed
		            }

		            let feed: Feed.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> App {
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
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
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
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringFieldFirst<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, ownFieldLeftOut: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                let leftOut = ownFieldLeftOut || self.isLeftOut
		                if leftOut, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: !leftOut, configured: __safeDI_Configured(configuration: configuration), isLeftOut: leftOut, above: top), isLeftOut: leftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_header(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, __safeDI_entered.configuration.title()) } else { Card(detail: detail, title: __safeDI_entered.configuration.title()) }
		        }
		        @Sendable nonisolated func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Feed.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Detail(feedBuilder: feedBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder) } else { Detail(feedBuilder: feedBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.footer))
		            return if __safeDI_entered.isLeftOut { Feed(header: header, footer: footer) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        @Sendable nonisolated func __safeDI_footer(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> any CardProtocol {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, __safeDI_entered.configuration.title()) } else { Card(detail: detail, title: __safeDI_entered.configuration.title()) }
		        }
		        func __safeDI_footer_(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> any CardProtocol {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, __safeDI_entered.configuration.title()) } else { Card(detail: detail, title: __safeDI_entered.configuration.title()) }
		        }
		        func __safeDI_feed(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer_(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.configuration.footer))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        let feed: Feed = __safeDI_feed(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.feed))
		        return App(feed: feed)
		    }
		}
		#endif
		""")
	}

	/// As above, where a `SendableInstantiator` closes the cycle and no construction on it reads a default-valued field.

	@Test
	mutating func mock_readsOwnFieldBeforeNearestOfType_whenSendableInstantiatorClosesCycleAndNoConstructionReadsField() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol CardProtocol {}
				@Instantiable(generateMock: true)
				public final class App: Instantiable {
				    public init(feed: Feed) { self.feed = feed }
				    @Instantiated let feed: Feed
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable {
				    public init(header: Card, footer: any CardProtocol) {
				        self.header = header
				        self.footer = footer
				    }
				    @Instantiated let header: Card
				    @Instantiated let footer: any CardProtocol
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [CardProtocol.self])
				public final class Card: CardProtocol, Instantiable {
				    public init(detail: Instantiator<Detail>) {
				        self.detail = detail
				    }
				    @Instantiated let detail: Instantiator<Detail>
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(feedBuilder: SendableInstantiator<Feed>) { self.feedBuilder = feedBuilder }
				    @Instantiated let feedBuilder: SendableInstantiator<Feed>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["App+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension App {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feed: Feed.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feed: feed
		            )
		        }

		        var feed: Feed.SafeDIMockConfiguration { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                feed: Feed.SafeDIMockConfiguration
		            ) {
		                self.feed = feed
		            }

		            let feed: Feed.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> App {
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
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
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
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringFieldFirst<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, ownFieldLeftOut: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                let leftOut = ownFieldLeftOut || self.isLeftOut
		                if leftOut, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: !leftOut, configured: __safeDI_Configured(configuration: configuration), isLeftOut: leftOut, above: top), isLeftOut: leftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_header(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Card(detail: detail) }
		        }
		        @Sendable nonisolated func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Feed.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Detail(feedBuilder: feedBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder) } else { Detail(feedBuilder: feedBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Card.SafeDIMockConfiguration() : __safeDI_entered.configuration.footer))
		            return if __safeDI_entered.isLeftOut { Feed(header: header, footer: footer) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        @Sendable nonisolated func __safeDI_footer(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> any CardProtocol {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Card(detail: detail) }
		        }
		        func __safeDI_footer_(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> any CardProtocol {
		            let detail = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Detail.SafeDIMockConfiguration() : __safeDI_entered.configuration.detail)) }
		            return if __safeDI_entered.isLeftOut { Card(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Card(detail: detail) }
		        }
		        func __safeDI_feed(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let header: Card = __safeDI_header(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.configuration.header))
		            let footer: any CardProtocol = __safeDI_footer_(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.configuration.footer))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(header, footer) } else { Feed(header: header, footer: footer) }
		        }
		        let feed: Feed = __safeDI_feed(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.feed))
		        return App(feed: feed)
		    }
		}
		#endif
		""")
	}

	/// `Leaf` is built twice: by `Mid`, on the cycle of `Top`, `Mid` and `Loop`, whose configuration holds its override,
	/// and by `Holder`, which `Loop` builds beneath the edge the configurations leave out, so `Holder` has no configuration
	/// to hand on. `Leaf`'s type is configured by `Mid`'s, but `Holder`'s `Leaf` is handed none: it is built with no
	/// override, as 2.4.5 builds it, and `Mid`'s reads its own.
	@Test
	mutating func mock_buildsLeafWithNoOverride_whenParentBeneathEdgeConfigurationsLeaveOutHasNoConfigurationAndOtherDeclarationOfLeafTypeIsConfigured() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Top: Instantiable {
				    public init(midBuilder: Instantiator<Mid>) { self.midBuilder = midBuilder }
				    @Instantiated let midBuilder: Instantiator<Mid>
				}
				""",
				"""
				@Instantiable
				public final class Mid: Instantiable {
				    public init(loopBuilder: Instantiator<Loop>, leafBuilder: Instantiator<Leaf>) {
				        self.loopBuilder = loopBuilder
				        self.leafBuilder = leafBuilder
				    }
				    @Instantiated let loopBuilder: Instantiator<Loop>
				    @Instantiated let leafBuilder: Instantiator<Leaf>
				}
				""",
				"""
				@Instantiable
				public final class Loop: Instantiable {
				    public init(topBuilder: Instantiator<Top>, holderBuilder: Instantiator<Holder>) {
				        self.topBuilder = topBuilder
				        self.holderBuilder = holderBuilder
				    }
				    @Instantiated let topBuilder: Instantiator<Top>
				    @Instantiated let holderBuilder: Instantiator<Holder>
				}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    public init(innerLeafBuilder: Instantiator<Leaf>) { self.innerLeafBuilder = innerLeafBuilder }
				    @Instantiated let innerLeafBuilder: Instantiator<Leaf>
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Top+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Top {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            midBuilder: Mid.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                midBuilder: midBuilder
		            )
		        }

		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                midBuilder: Mid.SafeDIMockConfiguration
		            ) {
		                self.midBuilder = midBuilder
		            }

		            let midBuilder: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Top {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_midBuilder(__safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(1, Loop.SafeDIMockConfiguration())) }
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_entered.configuration.leafBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(loopBuilder, leafBuilder) } else { Mid(loopBuilder: loopBuilder, leafBuilder: leafBuilder) }
		        }
		        func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<Loop.SafeDIMockConfiguration>) -> Loop {
		            let topBuilder = Instantiator<Top> { __safeDI_topBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.topBuilder)) }
		            let holderBuilder = Instantiator<Holder>(__safeDI_holderBuilder)
		            return Loop(topBuilder: topBuilder, holderBuilder: holderBuilder)
		        }
		        func __safeDI_topBuilder(__safeDI_entered: __safeDI_Entered<Top.SafeDIMockConfiguration>) -> Top {
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.midBuilder)) }
		            return Top(midBuilder: midBuilder)
		        }
		        func __safeDI_holderBuilder() -> Holder {
		            let innerLeafBuilder = Instantiator<Leaf>(__safeDI_innerLeafBuilder)
		            return Holder(innerLeafBuilder: innerLeafBuilder)
		        }
		        func __safeDI_innerLeafBuilder() -> Leaf {
		            Leaf()
		        }
		        func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.midBuilder)) }
		        return Top(midBuilder: midBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Top {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Mid>) -> Top)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Mid>) -> Top)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Mid>) -> Top)?
		            ) {
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Mid>) -> Top)?
		        }
		    }
		}
		#endif
		""")
	}

	/// `Screen` builds `Sheet` twice, once through an erased builder, and `Sheet` builds a type that builds `Screen` again.
	/// Which edge of that cycle the configurations leave out follows the types' names: named `Detail`, the type `Sheet`
	/// builds is the child of the edge left out (`Sheet`'s `detailBuilder`), so it and the `Screen` it builds again are
	/// built only beneath that edge; named `Window`, it is reached along kept edges, and the edge left out is its own
	/// `screenBuilder`. Each place built beneath the edge is handed a new configuration, entered left out, and its function
	/// reads its configuration only where its place was not entered so, in both namings, as does the `Badge` it builds,
	/// which leaves its default-valued `count` to its initializer there: the names decide which fields the configurations
	/// have, never whether a function reads one.
	@Test
	mutating func mock_readsConfigurationInEveryFunctionOfTheCycleUnderEitherNaming_whenTypeNamesMoveTheEdgeTheConfigurationsLeaveOut() async throws {
		let detailOutput = try await executeSafeDIToolTest(
			swiftFileContent: Self.sheetBuildingCycle(builtTypeName: "Detail"),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		let windowOutput = try await executeSafeDIToolTest(
			swiftFileContent: Self.sheetBuildingCycle(builtTypeName: "Window"),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(detailOutput.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            anySheetBuilder: Sheet.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                anySheetBuilder: anySheetBuilder,
		                sheet: sheet
		            )
		        }

		        var anySheetBuilder: Sheet.SafeDIMockConfiguration { __safeDI_storage.anySheetBuilder }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                anySheetBuilder: Sheet.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration
		            ) {
		                self.anySheetBuilder = anySheetBuilder
		                self.sheet = sheet
		            }

		            let anySheetBuilder: Sheet.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_anySheetBuilder(__safeDI_entered: __safeDI_Entered<Sheet.SafeDIMockConfiguration>) -> AnySheet {
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, Detail.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { AnySheet(Sheet(detailBuilder: detailBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnySheet(safeDIBuilder(detailBuilder)) } else { AnySheet(Sheet(detailBuilder: detailBuilder)) }
		        }
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let badge: Badge = __safeDI_badge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Badge.SafeDIMockConfiguration() : __safeDI_entered.configuration.badge))
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_entered.isLeftOut ? Screen.SafeDIMockConfiguration() : __safeDI_entered.configuration.screenBuilder)) }
		            return if __safeDI_entered.isLeftOut { Detail(badge: badge, screenBuilder: screenBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(badge, screenBuilder) } else { Detail(badge: badge, screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let anySheetBuilder = ErasedInstantiator<(), AnySheet> { __safeDI_anySheetBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? Sheet.SafeDIMockConfiguration() : __safeDI_entered.configuration.anySheetBuilder)) }
		            let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Sheet.SafeDIMockConfiguration() : __safeDI_entered.configuration.sheet))
		            return if __safeDI_entered.isLeftOut { Screen(anySheetBuilder: anySheetBuilder, sheet: sheet) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anySheetBuilder, sheet) } else { Screen(anySheetBuilder: anySheetBuilder, sheet: sheet) }
		        }
		        func __safeDI_sheet(__safeDI_entered: __safeDI_Entered<Sheet.SafeDIMockConfiguration>) -> Sheet {
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, Detail.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Sheet(detailBuilder: detailBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detailBuilder) } else { Sheet(detailBuilder: detailBuilder) }
		        }
		        func __safeDI_badge(__safeDI_entered: __safeDI_Entered<Badge.SafeDIMockConfiguration>) -> Badge {
		            return if __safeDI_entered.isLeftOut { Badge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.count) } else { Badge(count: __safeDI_entered.configuration.count) }
		        }
		        let anySheetBuilder = ErasedInstantiator<(), AnySheet> { __safeDI_anySheetBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.anySheetBuilder)) }
		        let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, safeDIOverrides.sheet))
		        return Screen(anySheetBuilder: anySheetBuilder, sheet: sheet)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            anySheetBuilder: Sheet.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                anySheetBuilder: anySheetBuilder,
		                sheet: sheet,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var anySheetBuilder: Sheet.SafeDIMockConfiguration { __safeDI_storage.anySheetBuilder }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                anySheetBuilder: Sheet.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)?
		            ) {
		                self.anySheetBuilder = anySheetBuilder
		                self.sheet = sheet
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let anySheetBuilder: Sheet.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)?
		        }
		    }
		}
		#endif
		""")
		#expect(windowOutput.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            anySheetBuilder: Sheet.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                anySheetBuilder: anySheetBuilder,
		                sheet: sheet
		            )
		        }

		        var anySheetBuilder: Sheet.SafeDIMockConfiguration { __safeDI_storage.anySheetBuilder }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                anySheetBuilder: Sheet.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration
		            ) {
		                self.anySheetBuilder = anySheetBuilder
		                self.sheet = sheet
		            }

		            let anySheetBuilder: Sheet.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_anySheetBuilder(__safeDI_entered: __safeDI_Entered<Sheet.SafeDIMockConfiguration>) -> AnySheet {
		            let detailBuilder = Instantiator<Window> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Window.SafeDIMockConfiguration() : __safeDI_entered.configuration.detailBuilder)) }
		            return if __safeDI_entered.isLeftOut { AnySheet(Sheet(detailBuilder: detailBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnySheet(safeDIBuilder(detailBuilder)) } else { AnySheet(Sheet(detailBuilder: detailBuilder)) }
		        }
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Window.SafeDIMockConfiguration>) -> Window {
		            let badge: Badge = __safeDI_badge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Badge.SafeDIMockConfiguration() : __safeDI_entered.configuration.badge))
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Screen.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Window(badge: badge, screenBuilder: screenBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(badge, screenBuilder) } else { Window(badge: badge, screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let anySheetBuilder = ErasedInstantiator<(), AnySheet> { __safeDI_anySheetBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? Sheet.SafeDIMockConfiguration() : __safeDI_entered.configuration.anySheetBuilder)) }
		            let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Sheet.SafeDIMockConfiguration() : __safeDI_entered.configuration.sheet))
		            return if __safeDI_entered.isLeftOut { Screen(anySheetBuilder: anySheetBuilder, sheet: sheet) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anySheetBuilder, sheet) } else { Screen(anySheetBuilder: anySheetBuilder, sheet: sheet) }
		        }
		        func __safeDI_sheet(__safeDI_entered: __safeDI_Entered<Sheet.SafeDIMockConfiguration>) -> Sheet {
		            let detailBuilder = Instantiator<Window> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Window.SafeDIMockConfiguration() : __safeDI_entered.configuration.detailBuilder)) }
		            return if __safeDI_entered.isLeftOut { Sheet(detailBuilder: detailBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detailBuilder) } else { Sheet(detailBuilder: detailBuilder) }
		        }
		        func __safeDI_badge(__safeDI_entered: __safeDI_Entered<Badge.SafeDIMockConfiguration>) -> Badge {
		            return if __safeDI_entered.isLeftOut { Badge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.count) } else { Badge(count: __safeDI_entered.configuration.count) }
		        }
		        let anySheetBuilder = ErasedInstantiator<(), AnySheet> { __safeDI_anySheetBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.anySheetBuilder)) }
		        let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, safeDIOverrides.sheet))
		        return Screen(anySheetBuilder: anySheetBuilder, sheet: sheet)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            anySheetBuilder: Sheet.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                anySheetBuilder: anySheetBuilder,
		                sheet: sheet,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var anySheetBuilder: Sheet.SafeDIMockConfiguration { __safeDI_storage.anySheetBuilder }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                anySheetBuilder: Sheet.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)?
		            ) {
		                self.anySheetBuilder = anySheetBuilder
		                self.sheet = sheet
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let anySheetBuilder: Sheet.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<(), AnySheet>, Sheet) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	/// `Leafy` builds a child a closure overrides, so it is configured, yet its initializer takes no default-valued parameter
	/// and nothing beneath it reads one, so its function takes no places. Built in the function of a place that may be
	/// entered along the edge the configurations leave out (`Detail`'s, beneath `Sheet`'s `detailBuilder`; named `Window`,
	/// `Screen`'s, beneath `Window`'s `screenBuilder`, where `Screen` builds `Leafy` too), its override is read of that
	/// place's configuration only where the place was not entered so: there the configuration is made afresh, and reading
	/// it would evaluate `Sheet`'s and `Badge`'s default-valued parameters once more for each construction.
	@Test
	mutating func mock_readsConfiguredChildsOverrideOnlyWherePlaceWasNotEnteredLeftOut_whenChildTakesNoPlacesBesideDefaultValuedSibling() async throws {
		let detailOutput = try await executeSafeDIToolTest(
			swiftFileContent: Self.leafBesideDefaultValuedSiblingCycle(builtTypeName: "Detail", screenBuildsLeafy: false),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		let windowOutput = try await executeSafeDIToolTest(
			swiftFileContent: Self.leafBesideDefaultValuedSiblingCycle(builtTypeName: "Window", screenBuildsLeafy: true),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(detailOutput.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            sheet: Sheet.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sheet: sheet
		            )
		        }

		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                sheet: Sheet.SafeDIMockConfiguration
		            ) {
		                self.sheet = sheet
		            }

		            let sheet: Sheet.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_sheet(__safeDI_entered: __safeDI_Entered<Sheet.SafeDIMockConfiguration>) -> Sheet {
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Detail.SafeDIMockConfiguration())) }
		            return if __safeDI_entered.isLeftOut { Sheet(detailBuilder: detailBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.mode, detailBuilder) } else { Sheet(mode: __safeDI_entered.configuration.mode, detailBuilder: detailBuilder) }
		        }
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let leafy: Leafy = __safeDI_leafy(safeDIOverrides: __safeDI_entered.isLeftOut ? Leafy.SafeDIMockConfiguration() : __safeDI_entered.configuration.leafy)
		            let badge: Badge = __safeDI_badge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Badge.SafeDIMockConfiguration() : __safeDI_entered.configuration.badge))
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.isLeftOut ? Screen.SafeDIMockConfiguration() : __safeDI_entered.configuration.screenBuilder)) }
		            return if __safeDI_entered.isLeftOut { Detail(leafy: leafy, badge: badge, screenBuilder: screenBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leafy, badge, screenBuilder) } else { Detail(leafy: leafy, badge: badge, screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? Sheet.SafeDIMockConfiguration() : __safeDI_entered.configuration.sheet))
		            return if __safeDI_entered.isLeftOut { Screen(sheet: sheet) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sheet) } else { Screen(sheet: sheet) }
		        }
		        func __safeDI_leafy(safeDIOverrides: Leafy.SafeDIMockConfiguration) -> Leafy {
		            let twig = if let safeDIBuilder = safeDIOverrides.twig { safeDIBuilder() } else { Twig() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(twig) } else { Leafy(twig: twig) }
		        }
		        func __safeDI_badge(__safeDI_entered: __safeDI_Entered<Badge.SafeDIMockConfiguration>) -> Badge {
		            return if __safeDI_entered.isLeftOut { Badge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.count) } else { Badge(count: __safeDI_entered.configuration.count) }
		        }
		        let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.sheet))
		        return Screen(sheet: sheet)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            sheet: Sheet.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Sheet) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sheet: sheet,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Sheet) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                sheet: Sheet.SafeDIMockConfiguration,
		                safeDIBuilder: ((Sheet) -> Screen)?
		            ) {
		                self.sheet = sheet
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let sheet: Sheet.SafeDIMockConfiguration
		            let safeDIBuilder: ((Sheet) -> Screen)?
		        }
		    }
		}
		#endif
		""")
		#expect(windowOutput.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leafy: Leafy.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leafy: leafy,
		                sheet: sheet
		            )
		        }

		        var leafy: Leafy.SafeDIMockConfiguration { __safeDI_storage.leafy }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leafy: Leafy.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration
		            ) {
		                self.leafy = leafy
		                self.sheet = sheet
		            }

		            let leafy: Leafy.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_leafy(safeDIOverrides: Leafy.SafeDIMockConfiguration) -> Leafy {
		            let twig = if let safeDIBuilder = safeDIOverrides.twig { safeDIBuilder() } else { Twig() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(twig) } else { Leafy(twig: twig) }
		        }
		        let leafy: Leafy = __safeDI_leafy(safeDIOverrides: safeDIOverrides.leafy)
		        func __safeDI_sheet(__safeDI_entered: __safeDI_Entered<Sheet.SafeDIMockConfiguration>) -> Sheet {
		            let detailBuilder = Instantiator<Window> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? Window.SafeDIMockConfiguration() : __safeDI_entered.configuration.detailBuilder)) }
		            return if __safeDI_entered.isLeftOut { Sheet(detailBuilder: detailBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.mode, detailBuilder) } else { Sheet(mode: __safeDI_entered.configuration.mode, detailBuilder: detailBuilder) }
		        }
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Window.SafeDIMockConfiguration>) -> Window {
		            let leafy: Leafy = __safeDI_leafy(safeDIOverrides: __safeDI_entered.isLeftOut ? Leafy.SafeDIMockConfiguration() : __safeDI_entered.configuration.leafy)
		            let badge: Badge = __safeDI_badge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Badge.SafeDIMockConfiguration() : __safeDI_entered.configuration.badge))
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(2, Screen.SafeDIMockConfiguration())) }
		            return if __safeDI_entered.isLeftOut { Window(leafy: leafy, badge: badge, screenBuilder: screenBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leafy, badge, screenBuilder) } else { Window(leafy: leafy, badge: badge, screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let leafy: Leafy = __safeDI_leafy(safeDIOverrides: __safeDI_entered.isLeftOut ? Leafy.SafeDIMockConfiguration() : __safeDI_entered.configuration.leafy)
		            let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? Sheet.SafeDIMockConfiguration() : __safeDI_entered.configuration.sheet))
		            return if __safeDI_entered.isLeftOut { Screen(leafy: leafy, sheet: sheet) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leafy, sheet) } else { Screen(leafy: leafy, sheet: sheet) }
		        }
		        func __safeDI_badge(__safeDI_entered: __safeDI_Entered<Badge.SafeDIMockConfiguration>) -> Badge {
		            return if __safeDI_entered.isLeftOut { Badge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.count) } else { Badge(count: __safeDI_entered.configuration.count) }
		        }
		        let sheet: Sheet = __safeDI_sheet(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.sheet))
		        return Screen(leafy: leafy, sheet: sheet)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            leafy: Leafy.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Leafy, Sheet) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leafy: leafy,
		                sheet: sheet,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leafy: Leafy.SafeDIMockConfiguration { __safeDI_storage.leafy }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Leafy, Sheet) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leafy: Leafy.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration,
		                safeDIBuilder: ((Leafy, Sheet) -> Screen)?
		            ) {
		                self.leafy = leafy
		                self.sheet = sheet
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leafy: Leafy.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		            let safeDIBuilder: ((Leafy, Sheet) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The cycle of `Screen`, `Sheet` and the type `Sheet` builds, named `builtTypeName`, which builds `Screen` again and a
	/// `Badge` whose initializer has a default-valued parameter.
	private static func sheetBuildingCycle(builtTypeName: String) -> [String] {
		[
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(anySheetBuilder: ErasedInstantiator<(), AnySheet>, sheet: Sheet) {
			        self.anySheetBuilder = anySheetBuilder
			        self.sheet = sheet
			    }
			    @Instantiated(fulfilledByType: "Sheet", erasedToConcreteExistential: true) let anySheetBuilder: ErasedInstantiator<(), AnySheet>
			    @Instantiated let sheet: Sheet
			}
			""",
			"""
			@Instantiable
			public final class Sheet: Instantiable {
			    public init(detailBuilder: Instantiator<\(builtTypeName)>) { self.detailBuilder = detailBuilder }
			    @Instantiated let detailBuilder: Instantiator<\(builtTypeName)>
			}
			""",
			"""
			public final class AnySheet {
			    public init(_ value: Sheet) { self.value = value }
			    public let value: Sheet
			}
			""",
			"""
			@Instantiable
			public final class \(builtTypeName): Instantiable {
			    public init(badge: Badge, screenBuilder: Instantiator<Screen>) {
			        self.badge = badge
			        self.screenBuilder = screenBuilder
			    }
			    @Instantiated let badge: Badge
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    public init(count: Int = 1) { self.count = count }
			    let count: Int
			}
			""",
		]
	}

	/// The cycle of `Screen`, `Sheet` and the type `Sheet` builds, named `builtTypeName`, which builds `Screen` again, a
	/// `Badge` whose initializer has a default-valued parameter, and a `Leafy` that builds a `Twig`, neither of whose
	/// initializers has one; `Screen` builds a `Leafy` too where `screenBuildsLeafy`.
	private static func leafBesideDefaultValuedSiblingCycle(builtTypeName: String, screenBuildsLeafy: Bool) -> [String] {
		[
			screenBuildsLeafy
				? """
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(leafy: Leafy, sheet: Sheet) {
				        self.leafy = leafy
				        self.sheet = sheet
				    }
				    @Instantiated let leafy: Leafy
				    @Instantiated let sheet: Sheet
				}
				"""
				: """
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(sheet: Sheet) { self.sheet = sheet }
				    @Instantiated let sheet: Sheet
				}
				""",
			"""
			@Instantiable
			public final class Sheet: Instantiable {
			    public init(mode: Int = 1, detailBuilder: Instantiator<\(builtTypeName)>) {
			        self.mode = mode
			        self.detailBuilder = detailBuilder
			    }
			    @Instantiated let detailBuilder: Instantiator<\(builtTypeName)>
			    let mode: Int
			}
			""",
			"""
			@Instantiable
			public final class \(builtTypeName): Instantiable {
			    public init(leafy: Leafy, badge: Badge, screenBuilder: Instantiator<Screen>) {
			        self.leafy = leafy
			        self.badge = badge
			        self.screenBuilder = screenBuilder
			    }
			    @Instantiated let leafy: Leafy
			    @Instantiated let badge: Badge
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			"""
			@Instantiable
			public final class Leafy: Instantiable {
			    public init(twig: Twig) { self.twig = twig }
			    @Instantiated let twig: Twig
			}
			""",
			"""
			@Instantiable
			public final class Twig: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    public init(count: Int = 1) { self.count = count }
			    let count: Int
			}
			""",
		]
	}
}
