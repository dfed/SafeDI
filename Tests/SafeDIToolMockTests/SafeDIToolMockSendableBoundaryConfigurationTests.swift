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

/// A builder handed across a `@Sendable` function’s or an actor’s boundary reads its configuration from a local its
/// parent’s body binds before the boundary, as 2.4.5’s walk read a `@Sendable` function’s overrides into locals: the
/// overrides themselves are not `Sendable`, so a `@Sendable` closure, or a value sent to an actor’s initializer, cannot
/// capture them.
struct SafeDIToolMockSendableBoundaryConfigurationTests: ~Copyable {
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
	mutating func mock_handsSendableOverrideClosureWithEnteredPlaces_whenBuilderOfPublicMockThatTakesNoOverridesIsBeneathSendableLoop() async throws {
		// `Panel`’s configuration is of the `Sendable` form, so it holds the override of `Badge`’s public mock, which takes
		// no overrides, as a `@Sendable` closure, which the builder’s function is handed with the places as it is held.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "feature", swiftFileContent: [
					"""
					import SafeDI

					public final class Stamp: Sendable {
					    public init() {}
					}

					@Instantiable(generateMock: .public)
					public final class Badge: Instantiable {
					    init(stamp: Stamp = Stamp()) {
					        self.stamp = stamp
					    }

					    let stamp: Stamp
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "app", swiftFileContent: [
					"""
					import Feature
					import SafeDI

					@Instantiable(generateMock: .public)
					public final class Root: Instantiable {
					    public init(panelBuilder: SendableInstantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					}

					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>) {
					        self.panelBuilder = panelBuilder
					        self.badgeBuilder = badgeBuilder
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					    @Instantiated let badgeBuilder: Instantiator<Badge>
					}
					""",
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder
		            )
		        }

		        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: __safeDI_App_Panel_MockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		            }

		            let panelBuilder: __safeDI_App_Panel_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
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
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Panel_MockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_App_Panel_MockConfiguration())) }
		            let badgeBuilder = Instantiator<Badge> {
		                __safeDI_badgeBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.badgeBuilder))
		            }
		            return Panel.__safeDI_init(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        _ = Badge.__safeDI_Badge_mock_0558899C30106948.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_badgeBuilder(__safeDI_entered: __safeDI_Entered<(@Sendable () -> Badge)?>) -> Badge {
		            if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder() } else { Badge.__safeDI_mock() }
		        }
		        let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_panelBuilder__overrides)) }
		        return Root(panelBuilder: panelBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        badgeBuilder: (@Sendable () -> Badge)? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            badgeBuilder: badgeBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var badgeBuilder: (@Sendable () -> Badge)? { __safeDI_storage.badgeBuilder }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            badgeBuilder: (@Sendable () -> Badge)?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?
		        ) {
		            self.badgeBuilder = badgeBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let badgeBuilder: (@Sendable () -> Badge)?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>, safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?) -> Panel {
		        if let safeDIBuilder { safeDIBuilder(panelBuilder, badgeBuilder) } else { Panel(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesCalledMocksOverridesFromEnteredConfiguration_whenSendableLazyWrapperUnderCycleCallsPublicMockThatTakesOverrides() async throws {
		// `Panel`’s `@Sendable` builder enters the places, and its configuration holds `Badge`’s overrides as a `@Sendable`
		// closure, which the lazy wrapper’s function is handed with the places: the call of `Badge`’s public mock makes the
		// overrides from it, as a call that reads the field does.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "feature", swiftFileContent: [
					"""
					import SafeDI

					public final class Stamp: Sendable {
					    public init() {}
					}

					@Instantiable(generateMock: .public)
					public final class Badge: Instantiable, @unchecked Sendable {
					    init(badgeBuilder: Instantiator<Badge>, badgeSendBuilder: SendableInstantiator<Badge>, stamp: Stamp = Stamp()) {
					        self.badgeBuilder = badgeBuilder
					        self.badgeSendBuilder = badgeSendBuilder
					        self.stamp = stamp
					    }

					    @Instantiated let badgeBuilder: Instantiator<Badge>
					    @Received let badgeSendBuilder: SendableInstantiator<Badge>
					    let stamp: Stamp
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "app", swiftFileContent: [
					"""
					import Feature
					import SafeDI

					@Instantiable(generateMock: .public)
					public final class Panel: Instantiable, Sendable {
					    public init(panelBuilder: SendableInstantiator<Panel>, badgeLazy: SendableLazilyInstantiated<Badge>, stamp: Stamp = Stamp()) {
					        self.panelBuilder = panelBuilder
					        self.badgeLazy = badgeLazy
					        self.stamp = stamp
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					    @Instantiated let badgeLazy: SendableLazilyInstantiated<Badge>
					    let stamp: Stamp
					}
					""",
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            badgeSendBuilder: (@Sendable () -> Badge.SafeDIOverrides)? = nil,
		            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init(),
		            badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                badgeSendBuilder: badgeSendBuilder,
		                panelBuilder: panelBuilder,
		                badgeLazy: badgeLazy
		            )
		        }

		        public var badgeSendBuilder: (@Sendable () -> Badge.SafeDIOverrides)? { __safeDI_storage.badgeSendBuilder }
		        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }
		        public var badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)? { __safeDI_storage.badgeLazy }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                badgeSendBuilder: (@Sendable () -> Badge.SafeDIOverrides)?,
		                panelBuilder: __safeDI_App_Panel_MockConfiguration,
		                badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)?
		            ) {
		                self.badgeSendBuilder = badgeSendBuilder
		                self.panelBuilder = panelBuilder
		                self.badgeLazy = badgeLazy
		            }

		            let badgeSendBuilder: (@Sendable () -> Badge.SafeDIOverrides)?
		            let panelBuilder: __safeDI_App_Panel_MockConfiguration
		            let badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)?
		        }
		    }

		    public static func mock(
		        stamp: Stamp? = nil,
		        badgeSendBuilder: SendableInstantiator<Badge>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        Panel.__safeDI_mock(stamp: stamp, badgeSendBuilder: badgeSendBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        stamp: Stamp? = nil,
		        badgeSendBuilder: SendableInstantiator<Badge>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let stamp = stamp ?? (Stamp())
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
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_badgeSendBuilder__safeDIBuilder = safeDIOverrides.badgeSendBuilder
		        _ = Badge.__safeDI_Badge_mock_B553490EF4FB0D23.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_badgeSendBuilder() -> Badge {
		            let badgeSendBuilder = if let badgeSendBuilder { badgeSendBuilder } else { SendableInstantiator<Badge>(__safeDI_badgeSendBuilder) }
		            return Badge.__safeDI_mock(badgeSendBuilder: badgeSendBuilder, safeDIOverrides: __safeDI_badgeSendBuilder__safeDIBuilder?() ?? .init())
		        }
		        let badgeSendBuilder = if let badgeSendBuilder { badgeSendBuilder } else { SendableInstantiator<Badge>(__safeDI_badgeSendBuilder) }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Panel_MockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_App_Panel_MockConfiguration())) }
		            let badgeLazy = SendableLazilyInstantiated<Badge> {
		                __safeDI_badgeLazy(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.badgeLazy))
		            }
		            return Panel.__safeDI_init(panelBuilder: panelBuilder, badgeLazy: badgeLazy, stamp: __safeDI_entered.configuration.stamp(), safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        _ = Badge.__safeDI_Badge_mock_B553490EF4FB0D23.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_badgeLazy(__safeDI_entered: __safeDI_Entered<(@Sendable () -> Badge.SafeDIOverrides)?>) -> Badge {
		            Badge.__safeDI_mock(badgeSendBuilder: badgeSendBuilder, safeDIOverrides: __safeDI_entered.configuration?() ?? .init())
		        }
		        let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_panelBuilder__overrides)) }
		        let __safeDI_badgeLazy__overrides = safeDIOverrides.badgeLazy
		        let badgeLazy = SendableLazilyInstantiated<Badge> {
		            __safeDI_badgeLazy(__safeDI_entered: __safeDI_entered.passing(__safeDI_badgeLazy__overrides))
		        }
		        return Panel(panelBuilder: panelBuilder, badgeLazy: badgeLazy, stamp: stamp)
		    }
		}

		extension Panel {
		    public enum __safeDI_Panel_mock_B553490EF4FB0D23 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)? = nil,
		        stamp: @autoclosure @escaping @Sendable () -> Stamp? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableLazilyInstantiated<Badge>, Stamp) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            badgeLazy: badgeLazy,
		            stamp: stamp,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)? { __safeDI_storage.badgeLazy }
		    /// `nil` keeps the default of `Panel`’s `stamp`.
		    public var stamp: @Sendable () -> Stamp? { __safeDI_storage.stamp }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableLazilyInstantiated<Badge>, Stamp) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)?,
		            stamp: @escaping @Sendable () -> Stamp?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableLazilyInstantiated<Badge>, Stamp) -> Panel)?
		        ) {
		            self.badgeLazy = badgeLazy
		            self.stamp = stamp
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let badgeLazy: (@Sendable () -> Badge.SafeDIOverrides)?
		        let stamp: @Sendable () -> Stamp?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableLazilyInstantiated<Badge>, Stamp) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(panelBuilder: SendableInstantiator<Panel>, badgeLazy: SendableLazilyInstantiated<Badge>, stamp: Stamp?, safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableLazilyInstantiated<Badge>, Stamp) -> Panel)?) -> Panel {
		        let stamp = stamp ?? (Stamp())
		        return if let safeDIBuilder { safeDIBuilder(panelBuilder, badgeLazy, stamp) } else { Panel(panelBuilder: panelBuilder, badgeLazy: badgeLazy, stamp: stamp) }
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsConfigurationBeforeSendableFunction_whenPublicMockBuildsTypeInSendableFunctionUnderTwoParents() async throws {
		// A `@Sendable` builder function of `A` that two parents build reads `A`’s configuration from a local the body binds before the function, not from the overrides the function cannot capture.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable, Sendable {
				    public init(aBuilder: SendableInstantiator<A>, c: C) {
				        self.aBuilder = aBuilder
				        self.c = c
				    }

				    @Instantiated let aBuilder: SendableInstantiator<A>
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable, Sendable {
				    public init(leaf: Leaf) {
				        self.leaf = leaf
				    }

				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable, Sendable {
				    public init(aBuilder: SendableInstantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: SendableInstantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            aBuilder: __safeDI_A_MockConfiguration = .init(),
		            c: __safeDI_C_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                c: c
		            )
		        }

		        public var aBuilder: __safeDI_A_MockConfiguration { __safeDI_storage.aBuilder }
		        public var c: __safeDI_C_MockConfiguration { __safeDI_storage.c }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: __safeDI_A_MockConfiguration,
		                c: __safeDI_C_MockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.c = c
		            }

		            let aBuilder: __safeDI_A_MockConfiguration
		            let c: __safeDI_C_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_aBuilder__overrides = safeDIOverrides.aBuilder
		        let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_aBuilder__safeDIBuilder: (@Sendable (Leaf) -> A)?, safeDIOverrides: __safeDI_A_MockConfiguration) -> A {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return A.__safeDI_init(leaf: leaf, safeDIBuilder: __safeDI_aBuilder__safeDIBuilder)
		        }
		        let aBuilder = SendableInstantiator<A> {
		            __safeDI_aBuilder(__safeDI_aBuilder__safeDIBuilder: __safeDI_aBuilder__safeDIBuilder, safeDIOverrides: __safeDI_aBuilder__overrides)
		        }
		        func __safeDI_c(safeDIOverrides: __safeDI_C_MockConfiguration) -> C {
		            let __safeDI_aBuilder__overrides = safeDIOverrides.aBuilder
		            let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder.safeDIBuilder
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(__safeDI_aBuilder__safeDIBuilder: __safeDI_aBuilder__safeDIBuilder, safeDIOverrides: __safeDI_aBuilder__overrides)
		            }
		            return C.__safeDI_init(aBuilder: aBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let c: C = __safeDI_c(safeDIOverrides: safeDIOverrides.c)
		        return Root(aBuilder: aBuilder, c: c)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverridesOfEnclosingSendableFunction_whenActorInSendableFunctionBuildsSendableBuilder() async throws {
		// `F`’s `@Sendable` builder function, built by the actor `B` inside `Root`’s `@Sendable` builder of `B`, reads the locals of the enclosing `@Sendable` function, where the actor’s initializer is sent what it builds.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable, Sendable {
				    public init(bBuilder: SendableInstantiator<B>) {
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let bBuilder: SendableInstantiator<B>
				}
				""",
				"""
				@Instantiable
				public actor B: Instantiable {
				    public init(fBuilder: SendableInstantiator<F>) {
				        self.fBuilder = fBuilder
				    }

				    @Instantiated let fBuilder: SendableInstantiator<F>
				}
				""",
				"""
				@Instantiable
				public final class F: Instantiable, Sendable {
				    public init(name: String = "F") {
				        self.name = name
				    }

				    let name: String
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            bBuilder: __safeDI_B_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder
		            )
		        }

		        public var bBuilder: __safeDI_B_MockConfiguration { __safeDI_storage.bBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bBuilder: __safeDI_B_MockConfiguration
		            ) {
		                self.bBuilder = bBuilder
		            }

		            let bBuilder: __safeDI_B_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_bBuilder__bBuilder_fBuilder_safeDIBuilder = safeDIOverrides.bBuilder.fBuilder.safeDIBuilder
		        let __safeDI_bBuilder__bBuilder_fBuilder_name = safeDIOverrides.bBuilder.fBuilder.name
		        let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_fBuilder() -> F {
		            F.__safeDI_init(name: __safeDI_bBuilder__bBuilder_fBuilder_name(), safeDIBuilder: __safeDI_bBuilder__bBuilder_fBuilder_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_bBuilder() -> B {
		            let fBuilder = SendableInstantiator<F>(__safeDI_fBuilder)
		            return B.__safeDI_init(fBuilder: fBuilder, safeDIBuilder: __safeDI_bBuilder__safeDIBuilder)
		        }
		        let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
		        return Root(bBuilder: bBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsErasedTypeAsTheErasedType_whenSendableErasedInstantiatorIsReceivedOfErasedBuilder() async throws {
		// A received `SendableErasedInstantiator` of a type erased to `any Service` is built as the erased type, as the builder it receives returns it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol Service: Sendable {}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(aBuilder: SendableInstantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: SendableInstantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable, @unchecked Sendable {
				    public init(serviceBuilder: ErasedInstantiator<(), any Service>, sendableServiceBuilder: SendableErasedInstantiator<(), any Service>) {
				        self.serviceBuilder = serviceBuilder
				        self.sendableServiceBuilder = sendableServiceBuilder
				    }

				    @Instantiated(fulfilledByType: "DefaultService") let serviceBuilder: ErasedInstantiator<(), any Service>
				    @Received let sendableServiceBuilder: SendableErasedInstantiator<(), any Service>
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Instantiable, Service, @unchecked Sendable {
				    public init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            sendableServiceBuilder: __safeDI_DefaultService_MockConfiguration = .init(),
		            aBuilder: __safeDI_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sendableServiceBuilder: sendableServiceBuilder,
		                aBuilder: aBuilder
		            )
		        }

		        public var sendableServiceBuilder: __safeDI_DefaultService_MockConfiguration { __safeDI_storage.sendableServiceBuilder }
		        public var aBuilder: __safeDI_A_MockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                sendableServiceBuilder: __safeDI_DefaultService_MockConfiguration,
		                aBuilder: __safeDI_A_MockConfiguration
		            ) {
		                self.sendableServiceBuilder = sendableServiceBuilder
		                self.aBuilder = aBuilder
		            }

		            let sendableServiceBuilder: __safeDI_DefaultService_MockConfiguration
		            let aBuilder: __safeDI_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        sendableServiceBuilder: SendableErasedInstantiator<(), any Service>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(sendableServiceBuilder: sendableServiceBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        sendableServiceBuilder: SendableErasedInstantiator<(), any Service>? = nil,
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_sendableServiceBuilder__overrides = safeDIOverrides.sendableServiceBuilder
		        @Sendable nonisolated func __safeDI_sendableServiceBuilder(sendableServiceBuilder: SendableErasedInstantiator<(), any Service>, __safeDI_entered: __safeDI_Entered<__safeDI_DefaultService_MockConfiguration>) -> any Service {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(sendableServiceBuilder: sendableServiceBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		            return DefaultService.__safeDI_init(aBuilder: aBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(sendableServiceBuilder: SendableErasedInstantiator<(), any Service>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		            let serviceBuilder = ErasedInstantiator<(), any Service> { __safeDI_serviceBuilder(sendableServiceBuilder: sendableServiceBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.serviceBuilder, nearestOfType: true)) }
		            return A.__safeDI_init(serviceBuilder: serviceBuilder, sendableServiceBuilder: sendableServiceBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder(sendableServiceBuilder: SendableErasedInstantiator<(), any Service>, __safeDI_entered: __safeDI_Entered<__safeDI_DefaultService_MockConfiguration>) -> any Service {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(sendableServiceBuilder: sendableServiceBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		            return DefaultService.__safeDI_init(aBuilder: aBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_sendableServiceBuilder_received(__safeDI_entered: __safeDI_Entered<__safeDI_DefaultService_MockConfiguration>, __safeDI_entered_sendableServiceBuilder: __safeDI_Entered<__safeDI_DefaultService_MockConfiguration>) -> any Service {
		            let sendableServiceBuilder = SendableErasedInstantiator<(), any Service> {
		                __safeDI_sendableServiceBuilder_received(__safeDI_entered: __safeDI_entered_sendableServiceBuilder, __safeDI_entered_sendableServiceBuilder: __safeDI_entered_sendableServiceBuilder)
		            }
		            return __safeDI_sendableServiceBuilder(sendableServiceBuilder: sendableServiceBuilder, __safeDI_entered: __safeDI_entered)
		        }
		        let sendableServiceBuilder = SendableErasedInstantiator<(), any Service> {
		            __safeDI_sendableServiceBuilder_received(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_sendableServiceBuilder__overrides), __safeDI_entered_sendableServiceBuilder: __safeDI_entered.enteringNearest(__safeDI_sendableServiceBuilder__overrides))
		        }
		        let __safeDI_aBuilder__overrides = safeDIOverrides.aBuilder
		        let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder(sendableServiceBuilder: sendableServiceBuilder, __safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_aBuilder__overrides)) }
		        return Root(aBuilder: aBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_FB345C0B6A40010B {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsHandedMembersBeforeSendableFunction_whenPublicMockRootHandsDefaultedMembersToSendableBuilder() async throws {
		// The root of a public mock hands `A`’s `@Sendable` builder function the defaulted member it takes through a local bound before the function, which the function captures.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable, Sendable {
				    public init(aBuilder: SendableInstantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: SendableInstantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable, Sendable {
				    public init(bBuilder: SendableInstantiator<B>, name: String = "A") {
				        self.bBuilder = bBuilder
				        self.name = name
				    }

				    @Received let bBuilder: SendableInstantiator<B>
				    let name: String
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable, Sendable {
				    public init(c: C) {
				        self.c = c
				    }

				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable, Sendable {
				    public init(aBuilder: SendableInstantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: SendableInstantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            bBuilder: __safeDI_B_MockConfiguration = .init(),
		            aBuilder: __safeDI_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder,
		                aBuilder: aBuilder
		            )
		        }

		        public var bBuilder: __safeDI_B_MockConfiguration { __safeDI_storage.bBuilder }
		        public var aBuilder: __safeDI_A_MockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bBuilder: __safeDI_B_MockConfiguration,
		                aBuilder: __safeDI_A_MockConfiguration
		            ) {
		                self.bBuilder = bBuilder
		                self.aBuilder = aBuilder
		            }

		            let bBuilder: __safeDI_B_MockConfiguration
		            let aBuilder: __safeDI_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        bBuilder: SendableInstantiator<B>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(bBuilder: bBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        bBuilder: SendableInstantiator<B>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_bBuilder__bBuilder_c_safeDIBuilder = safeDIOverrides.bBuilder.c.safeDIBuilder
		        let __safeDI_bBuilder__bBuilder_c_aBuilder_safeDIBuilder = safeDIOverrides.bBuilder.c.aBuilder.safeDIBuilder
		        let __safeDI_bBuilder__bBuilder_c_aBuilder_name = safeDIOverrides.bBuilder.c.aBuilder.name
		        let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_bBuilder() -> B {
		            let bBuilder = if let bBuilder { bBuilder } else { SendableInstantiator<B>(__safeDI_bBuilder) }
		            let c: C = __safeDI_c(bBuilder: bBuilder)
		            return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_bBuilder__safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_c(bBuilder: SendableInstantiator<B>) -> C {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(bBuilder: bBuilder, safeDIBuilder: __safeDI_bBuilder__bBuilder_c_aBuilder_safeDIBuilder, name: __safeDI_bBuilder__bBuilder_c_aBuilder_name)
		            }
		            return C.__safeDI_init(aBuilder: aBuilder, safeDIBuilder: __safeDI_bBuilder__bBuilder_c_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(bBuilder: SendableInstantiator<B>, safeDIBuilder: (@Sendable (SendableInstantiator<B>, String) -> A)?, name: @escaping @Sendable () -> String?) -> A {
		            A.__safeDI_init(bBuilder: bBuilder, name: name(), safeDIBuilder: safeDIBuilder)
		        }
		        let bBuilder = if let bBuilder { bBuilder } else { SendableInstantiator<B>(__safeDI_bBuilder) }
		        let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder.safeDIBuilder
		        let __safeDI_aBuilder__aBuilder_name = safeDIOverrides.aBuilder.name
		        let aBuilder = SendableInstantiator<A> {
		            __safeDI_aBuilder(bBuilder: bBuilder, safeDIBuilder: __safeDI_aBuilder__safeDIBuilder, name: __safeDI_aBuilder__aBuilder_name)
		        }
		        return Root(aBuilder: aBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_E17E2959281031FE {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsConfigurationBeforeActorInitializer_whenActorBuildsBuilderOfTypeOnCycle() async throws {
		// The actor `Store`’s initializer is sent the builder of `Page`, on a cycle with `Section`: its function reads `Page`’s configuration from a local bound before the actor is built.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				@Instantiable
				public actor Store: Instantiable {
				    public init(pageBuilder: Instantiator<Page>) {
				        self.pageBuilder = pageBuilder
				    }

				    @Instantiated let pageBuilder: Instantiator<Page>
				}
				""",
				"""
				@Instantiable
				public final class Page: Instantiable, @unchecked Sendable {
				    public init(section: Section) {
				        self.section = section
				    }

				    @Instantiated let section: Section
				}
				""",
				"""
				@Instantiable
				public final class Section: Instantiable, @unchecked Sendable {
				    public init(pageBuilder: Instantiator<Page>) {
				        self.pageBuilder = pageBuilder
				    }

				    @Instantiated let pageBuilder: Instantiator<Page>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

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

		        private final class __safeDI_Storage {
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
		        func __safeDI_pageBuilder(__safeDI_entered: __safeDI_Entered<Page.SafeDIMockConfiguration>) -> Page {
		            let section: Section = __safeDI_section(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.section))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(section) } else { Page(section: section) }
		        }
		        func __safeDI_section(__safeDI_entered: __safeDI_Entered<Section.SafeDIMockConfiguration>) -> Section {
		            let pageBuilder = Instantiator<Page> { __safeDI_pageBuilder(__safeDI_entered: __safeDI_entered.entering(0, Page.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pageBuilder) } else { Section(pageBuilder: pageBuilder) }
		        }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let __safeDI_pageBuilder__overrides = safeDIOverrides.pageBuilder
		            let pageBuilder = Instantiator<Page> { __safeDI_pageBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_pageBuilder__overrides)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pageBuilder) } else { Store(pageBuilder: pageBuilder) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        return Root(store: store)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsConfigurationBeforeActorInitializer_whenPublicMockActorBuildsBuilderOfItself() async throws {
		// The public mock of the actor `Store` sends its initializer a builder of `Store` itself, whose function reads its configuration from a local bound before it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public actor Store: Instantiable {
				    public init(storeBuilder: Instantiator<Store>) {
				        self.storeBuilder = storeBuilder
				    }

				    @Instantiated let storeBuilder: Instantiator<Store>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Store+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            storeBuilder: __safeDI_Store_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                storeBuilder: storeBuilder
		            )
		        }

		        public var storeBuilder: __safeDI_Store_MockConfiguration { __safeDI_storage.storeBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                storeBuilder: __safeDI_Store_MockConfiguration
		            ) {
		                self.storeBuilder = storeBuilder
		            }

		            let storeBuilder: __safeDI_Store_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        Store.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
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
		        let __safeDI_storeBuilder__overrides = safeDIOverrides.storeBuilder
		        func __safeDI_storeBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Store_MockConfiguration>) -> Store {
		            let storeBuilder = Instantiator<Store> { __safeDI_storeBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Store_MockConfiguration())) }
		            return Store.__safeDI_init(storeBuilder: storeBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let storeBuilder = Instantiator<Store> { __safeDI_storeBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_storeBuilder__overrides)) }
		        return Store(storeBuilder: storeBuilder)
		    }
		}

		extension Store {
		    public enum __safeDI_Store_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsConfigurationBeforeActorInitializer_whenActorAndRootBothBuildLazyOfSharedType() async throws {
		// The actor `Store` and the root both build a `LazilyInstantiated<Session>`: the one sent to the actor’s initializer reads its configuration from a local bound before the actor is built.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Session: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(session: LazilyInstantiated<Session>, screen: Screen) {
				        self.session = session
				        self.screen = screen
				    }

				    @Instantiated let session: LazilyInstantiated<Session>
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				@Instantiable
				public actor Store: Instantiable {
				    public init(session: LazilyInstantiated<Session>) {
				        self.session = session
				    }

				    @Instantiated let session: LazilyInstantiated<Session>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                screen: screen
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.screen = screen
		            }

		            let session: (() -> Session)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_session__safeDIBuilder = safeDIOverrides.session
		        func __safeDI_session(safeDIOverrides: (() -> Session)?) -> Session {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Session() }
		        }
		        let session = LazilyInstantiated<Session> {
		            __safeDI_session(safeDIOverrides: __safeDI_session__safeDIBuilder)
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let store: Store = Store.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.store)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(store) } else { Screen(store: store) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return Root(session: session, screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    static func __safeDI_mockBuilder(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		        func __safeDI_session(safeDIOverrides: (() -> Session)?) -> Session {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Session() }
		        }
		        let __safeDI_session__safeDIBuilder = safeDIOverrides.session
		        let session = LazilyInstantiated<Session> {
		            __safeDI_session(safeDIOverrides: __safeDI_session__safeDIBuilder)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session) } else { Store(session: session) }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesCalledMocksOverridesInsideSendableFunction_whenSendableBuilderOfPublicMockCallsItself() async throws {
		// `Card`’s public mock is called in a `@Sendable` builder function that calls itself: the function takes the field’s `@Sendable` closure and makes `Card`’s overrides, which no `@Sendable` closure can capture, inside.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(generateMock: .public)
					public final class Card: Instantiable, @unchecked Sendable {
					    init(cardSendableBuilder: SendableInstantiator<Card>, cardBuilder: Instantiator<Card>) {
					        self.cardSendableBuilder = cardSendableBuilder
					        self.cardBuilder = cardBuilder
					    }

					    @Received let cardSendableBuilder: SendableInstantiator<Card>
					    @Instantiated let cardBuilder: Instantiator<Card>
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"""
					import Feature
					import SafeDI

					@Instantiable(generateMock: true)
					public final class Root: Instantiable, @unchecked Sendable {
					    public init(cardSendableBuilder: SendableInstantiator<Card>, detailBuilder: Instantiator<Detail>) {
					        self.cardSendableBuilder = cardSendableBuilder
					        self.detailBuilder = detailBuilder
					    }

					    @Instantiated let cardSendableBuilder: SendableInstantiator<Card>
					    @Instantiated let detailBuilder: Instantiator<Detail>
					}

					@Instantiable
					public final class Detail: Instantiable, @unchecked Sendable {
					    public init(rootLazy: LazilyInstantiated<Root>) {
					        self.rootLazy = rootLazy
					    }

					    @Instantiated let rootLazy: LazilyInstantiated<Root>
					}
					""",
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? = nil,
		            detailBuilder: Detail.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardSendableBuilder: cardSendableBuilder,
		                detailBuilder: detailBuilder
		            )
		        }

		        var cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? { __safeDI_storage.cardSendableBuilder }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?,
		                detailBuilder: Detail.SafeDIMockConfiguration
		            ) {
		                self.cardSendableBuilder = cardSendableBuilder
		                self.detailBuilder = detailBuilder
		            }

		            let cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?
		            let detailBuilder: Detail.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_cardSendableBuilder__safeDIBuilder = safeDIOverrides.cardSendableBuilder
		        _ = Card.__safeDI_Card_mock_EE0084A34CE4C2D0.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_cardSendableBuilder(safeDIOverrides: (@Sendable () -> Card.SafeDIOverrides)?) -> Card {
		            let cardSendableBuilder = SendableInstantiator<Card> {
		                __safeDI_cardSendableBuilder(safeDIOverrides: safeDIOverrides)
		            }
		            return Card.__safeDI_mock(cardSendableBuilder: cardSendableBuilder, safeDIOverrides: safeDIOverrides?() ?? .init())
		        }
		        let cardSendableBuilder = SendableInstantiator<Card> {
		            __safeDI_cardSendableBuilder(safeDIOverrides: __safeDI_cardSendableBuilder__safeDIBuilder)
		        }
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let rootLazy = LazilyInstantiated<Root> { __safeDI_rootLazy(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.rootLazy)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rootLazy) } else { Detail(rootLazy: rootLazy) }
		        }
		        func __safeDI_rootLazy(__safeDI_entered: __safeDI_Entered<Root.SafeDIMockConfiguration>) -> Root {
		            let __safeDI_cardSendableBuilder__safeDIBuilder = __safeDI_entered.configuration.cardSendableBuilder
		            let cardSendableBuilder = SendableInstantiator<Card> {
		                __safeDI_cardSendableBuilder(safeDIOverrides: __safeDI_cardSendableBuilder__safeDIBuilder)
		            }
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(0, Detail.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cardSendableBuilder, detailBuilder) } else { Root(cardSendableBuilder: cardSendableBuilder, detailBuilder: detailBuilder) }
		        }
		        let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.detailBuilder)) }
		        return Root(cardSendableBuilder: cardSendableBuilder, detailBuilder: detailBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? = nil,
		            _ safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>) -> Root)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardSendableBuilder: cardSendableBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? { __safeDI_storage.cardSendableBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>) -> Root)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?,
		                safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>) -> Root)?
		            ) {
		                self.cardSendableBuilder = cardSendableBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?
		            let safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>) -> Root)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            rootLazy: Root.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Root>) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rootLazy: rootLazy,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var rootLazy: Root.SafeDIMockConfiguration { __safeDI_storage.rootLazy }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Root>) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rootLazy: Root.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<Root>) -> Detail)?
		            ) {
		                self.rootLazy = rootLazy
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let rootLazy: Root.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<Root>) -> Detail)?
		        }
		    }
		}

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
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverridesClosureWithEnteredPlaces_whenSendableBuilderOfPublicMockIsBeneathLoopOfBuilders() async throws {
		// Each type takes a defaulted argument, so `Root`’s configuration is handed with the places entered along the loop through `Detail`: `Card`’s `@Sendable` function is handed the field’s `@Sendable` closure with them, as the places are `Sendable` and `Card`’s overrides are not.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"""
					import SafeDI

					public struct Style: Sendable {
					    public init() {}
					}

					@Instantiable(generateMock: .public)
					public final class Card: Instantiable, @unchecked Sendable {
					    init(cardSendableBuilder: SendableInstantiator<Card>, cardBuilder: Instantiator<Card>, style: Style = Style()) {
					        self.cardSendableBuilder = cardSendableBuilder
					        self.cardBuilder = cardBuilder
					    }

					    @Received let cardSendableBuilder: SendableInstantiator<Card>
					    @Instantiated let cardBuilder: Instantiator<Card>
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"""
					import Feature
					import SafeDI

					@Instantiable(generateMock: true)
					public final class Root: Instantiable, @unchecked Sendable {
					    public init(cardSendableBuilder: SendableInstantiator<Card>, detailBuilder: Instantiator<Detail>, style: Style = Style()) {
					        self.cardSendableBuilder = cardSendableBuilder
					        self.detailBuilder = detailBuilder
					    }

					    @Instantiated let cardSendableBuilder: SendableInstantiator<Card>
					    @Instantiated let detailBuilder: Instantiator<Detail>
					}

					@Instantiable
					public final class Detail: Instantiable, @unchecked Sendable {
					    public init(rootLazy: LazilyInstantiated<Root>, style: Style = Style()) {
					        self.rootLazy = rootLazy
					    }

					    @Instantiated let rootLazy: LazilyInstantiated<Root>
					}
					""",
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? = nil,
		            detailBuilder: Detail.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardSendableBuilder: cardSendableBuilder,
		                detailBuilder: detailBuilder
		            )
		        }

		        var cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? { __safeDI_storage.cardSendableBuilder }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?,
		                detailBuilder: Detail.SafeDIMockConfiguration
		            ) {
		                self.cardSendableBuilder = cardSendableBuilder
		                self.detailBuilder = detailBuilder
		            }

		            let cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?
		            let detailBuilder: Detail.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        style: Style = Style(),
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            var isLeftOut = false
		            var leavingOut: __safeDI_SendableEntered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        let __safeDI_cardSendableBuilder__overrides = safeDIOverrides.cardSendableBuilder
		        _ = Card.__safeDI_Card_mock_7BA23A1DA1AF78EB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_cardSendableBuilder(__safeDI_entered: __safeDI_SendableEntered<(@Sendable () -> Card.SafeDIOverrides)?>) -> Card {
		            let cardSendableBuilder = SendableInstantiator<Card> {
		                __safeDI_cardSendableBuilder(__safeDI_entered: __safeDI_entered)
		            }
		            return Card.__safeDI_mock(cardSendableBuilder: cardSendableBuilder, safeDIOverrides: __safeDI_entered.configuration?() ?? .init())
		        }
		        let cardSendableBuilder = SendableInstantiator<Card> {
		            __safeDI_cardSendableBuilder(__safeDI_entered: __safeDI_enteredSendable.passing(__safeDI_cardSendableBuilder__overrides))
		        }
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let rootLazy = LazilyInstantiated<Root> { __safeDI_rootLazy(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? Root.SafeDIMockConfiguration() : __safeDI_entered.configuration.rootLazy)) }
		            return if __safeDI_entered.isLeftOut { Detail(rootLazy: rootLazy) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rootLazy, __safeDI_entered.configuration.style) } else { Detail(rootLazy: rootLazy, style: __safeDI_entered.configuration.style) }
		        }
		        func __safeDI_rootLazy(__safeDI_entered: __safeDI_Entered<Root.SafeDIMockConfiguration>) -> Root {
		            let __safeDI_cardSendableBuilder__overrides = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.cardSendableBuilder
		            let cardSendableBuilder = SendableInstantiator<Card> {
		                __safeDI_cardSendableBuilder(__safeDI_entered: __safeDI_enteredSendable.passing(__safeDI_cardSendableBuilder__overrides))
		            }
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Detail.SafeDIMockConfiguration())) }
		            return if __safeDI_entered.isLeftOut { Root(cardSendableBuilder: cardSendableBuilder, detailBuilder: detailBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cardSendableBuilder, detailBuilder, __safeDI_entered.configuration.style) } else { Root(cardSendableBuilder: cardSendableBuilder, detailBuilder: detailBuilder, style: __safeDI_entered.configuration.style) }
		        }
		        let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.detailBuilder)) }
		        return Root(cardSendableBuilder: cardSendableBuilder, detailBuilder: detailBuilder, style: style)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? = nil,
		            style: Style = Style(),
		            _ safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>, Style) -> Root)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardSendableBuilder: cardSendableBuilder,
		                style: style,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)? { __safeDI_storage.cardSendableBuilder }
		        var style: Style { __safeDI_storage.style }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>, Style) -> Root)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?,
		                style: Style,
		                safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>, Style) -> Root)?
		            ) {
		                self.cardSendableBuilder = cardSendableBuilder
		                self.style = style
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let cardSendableBuilder: (@Sendable () -> Card.SafeDIOverrides)?
		            let style: Style
		            let safeDIBuilder: ((SendableInstantiator<Card>, Instantiator<Detail>, Style) -> Root)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            rootLazy: Root.SafeDIMockConfiguration = .init(),
		            style: Style = Style(),
		            _ safeDIBuilder: ((LazilyInstantiated<Root>, Style) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rootLazy: rootLazy,
		                style: style,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var rootLazy: Root.SafeDIMockConfiguration { __safeDI_storage.rootLazy }
		        var style: Style { __safeDI_storage.style }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Root>, Style) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rootLazy: Root.SafeDIMockConfiguration,
		                style: Style,
		                safeDIBuilder: ((LazilyInstantiated<Root>, Style) -> Detail)?
		            ) {
		                self.rootLazy = rootLazy
		                self.style = style
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let rootLazy: Root.SafeDIMockConfiguration
		            let style: Style
		            let safeDIBuilder: ((LazilyInstantiated<Root>, Style) -> Detail)?
		        }
		    }
		}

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
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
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
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsChildOverrideOfEnteredConfiguration_whenNodeOnCycleInSendableFunctionReadsItsEnteredPlacesWhole() async throws {
		// `Node`, built in `Child`’s `@Sendable` builder function, closes a cycle and takes the places entered, so the extraction binds its configuration whole: `Context`, which `Fill`’s `Node` builds too, reads its override as a field of that configuration, since the extraction binds no local of its own for it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable, Sendable {
				    public init(childBuilder: SendableInstantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: SendableInstantiator<Child>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable, Sendable {
				    public init(node: Node) {
				        self.node = node
				    }

				    @Instantiated let node: Node
				}
				""",
				"""
				@Instantiable
				public final class Node: Instantiable, @unchecked Sendable {
				    public init(context: Context, fillBuilder: Instantiator<Fill>) {
				        self.context = context
				        self.fillBuilder = fillBuilder
				    }

				    @Instantiated let context: Context
				    @Instantiated let fillBuilder: Instantiator<Fill>
				}
				""",
				"""
				@Instantiable
				public final class Fill: Instantiable, @unchecked Sendable {
				    public init(nodeBuilder: Instantiator<Node>) {
				        self.nodeBuilder = nodeBuilder
				    }

				    @Instantiated let nodeBuilder: Instantiator<Node>
				}
				""",
				"""
				@Instantiable
				public final class Context: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            childBuilder: __safeDI_Child_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                childBuilder: childBuilder
		            )
		        }

		        public var childBuilder: __safeDI_Child_MockConfiguration { __safeDI_storage.childBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                childBuilder: __safeDI_Child_MockConfiguration
		            ) {
		                self.childBuilder = childBuilder
		            }

		            let childBuilder: __safeDI_Child_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_childBuilder__childBuilder_node = safeDIOverrides.childBuilder.node
		        let __safeDI_childBuilder__safeDIBuilder = safeDIOverrides.childBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_node(__safeDI_entered: __safeDI_Entered<__safeDI_Node_MockConfiguration>) -> Node {
		            let context = if let safeDIBuilder = __safeDI_entered.configuration.context { safeDIBuilder() } else { Context() }
		            let fillBuilder = Instantiator<Fill> { __safeDI_fillBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.fillBuilder)) }
		            return Node.__safeDI_init(context: context, fillBuilder: fillBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_fillBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Fill_MockConfiguration>) -> Fill {
		            let nodeBuilder = Instantiator<Node> { __safeDI_node(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_Node_MockConfiguration(), nearestOfType: true)) }
		            return Fill.__safeDI_init(nodeBuilder: nodeBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
		            let node: Node = __safeDI_node(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_childBuilder__childBuilder_node))
		            return Child.__safeDI_init(node: node, safeDIBuilder: __safeDI_childBuilder__safeDIBuilder)
		        }
		        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
		        return Root(childBuilder: childBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
