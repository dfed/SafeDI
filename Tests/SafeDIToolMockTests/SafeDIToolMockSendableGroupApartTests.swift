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

/// A function outside every `@Sendable` function and on no cycle that builds one inside begins a group of its own,
/// handed `mock()`’s `Sendable` places with none entered, where no place a function beneath it reads is entered above it:
/// a cycle of plain builders above it then keeps its plain configurations, as 2.4.5’s walk read the `@Sendable`
/// function’s overrides into a local before it.
struct SafeDIToolMockSendableGroupApartTests: ~Copyable {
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
	mutating func mock_handsSendablePlacesWithNoneEntered_whenPlainCycleBuildsTypeOffItsCycleThatOpensSendableCycle() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, leaf: Leaf) {
				        self.screenBuilder = screenBuilder
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: SendableInstantiator<Panel>, leaf: Leaf) {
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				    }

				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				    @Instantiated let leaf: Leaf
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

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: (() -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                panelBuilder: panelBuilder,
		                leaf: leaf
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: (() -> Leaf)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: (() -> Leaf)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration())) }
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration.panelBuilder)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, panelBuilder, leaf) } else { Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf) } else { Panel(panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder_(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf) } else { Panel(panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder)) }
		        let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.panelBuilder)) }
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: (() -> Leaf)? = nil,
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder,
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: (() -> Leaf)?,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)?
		            ) {
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: (() -> Leaf)?
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_handsSendablePlacesLeftOut_whenPlainParentEnteredLeftOutBuildsSendableGroup() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Stamp: Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, leaf: Leaf, stamp: Stamp = Stamp()) {
				        self.screenBuilder = screenBuilder
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				        self.stamp = stamp
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let leaf: Leaf
				    let stamp: Stamp
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: SendableInstantiator<Panel>, label: Label, stamp: Stamp = Stamp()) {
				        self.panelBuilder = panelBuilder
				        self.label = label
				        self.stamp = stamp
				    }

				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				    @Instantiated let label: Label
				    let stamp: Stamp
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init(stamp: Stamp = Stamp()) {
				        self.stamp = stamp
				    }

				    let stamp: Stamp
				}
				""",
				"""
				@Instantiable
				public final class Label: Instantiable, Sendable {
				    public init(stamp: Stamp = Stamp()) {
				        self.stamp = stamp
				    }

				    let stamp: Stamp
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
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: Leaf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                panelBuilder: panelBuilder,
		                leaf: leaf
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: Leaf.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: Leaf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        stamp: Stamp = Stamp(),
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Screen.SafeDIMockConfiguration())) }
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: (__safeDI_entered.isLeftOut ? __safeDI_enteredSendable.leavingOut : __safeDI_enteredSendable).enteringNearest((__safeDI_entered.isLeftOut ? __safeDI_enteredSendable.leavingOut : __safeDI_enteredSendable).isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.panelBuilder)) }
		            let leaf: Leaf = __safeDI_leaf(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Leaf.SafeDIMockConfiguration() : __safeDI_entered.configuration.leaf))
		            return if __safeDI_entered.isLeftOut { Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, panelBuilder, leaf, __safeDI_entered.configuration.stamp) } else { Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let label: Label = __safeDI_label_(safeDIOverrides: __safeDI_entered.isLeftOut ? Label.SafeDIMockConfiguration() : __safeDI_entered.configuration.label, __safeDI_isLeftOut: __safeDI_entered.isLeftOut)
		            return if __safeDI_entered.isLeftOut { Panel(panelBuilder: panelBuilder, label: label) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, label, __safeDI_entered.configuration.stamp()) } else { Panel(panelBuilder: panelBuilder, label: label, stamp: __safeDI_entered.configuration.stamp()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder_(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let label: Label = __safeDI_label(safeDIOverrides: __safeDI_entered.isLeftOut ? Label.SafeDIMockConfiguration() : __safeDI_entered.configuration.label, __safeDI_isLeftOut: __safeDI_entered.isLeftOut)
		            return if __safeDI_entered.isLeftOut { Panel(panelBuilder: panelBuilder, label: label) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, label, __safeDI_entered.configuration.stamp()) } else { Panel(panelBuilder: panelBuilder, label: label, stamp: __safeDI_entered.configuration.stamp()) }
		        }
		        @Sendable nonisolated func __safeDI_label(safeDIOverrides: Label.SafeDIMockConfiguration, __safeDI_isLeftOut: Bool) -> Label {
		            return if __safeDI_isLeftOut { Label() } else if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp()) } else { Label(stamp: safeDIOverrides.stamp()) }
		        }
		        func __safeDI_label_(safeDIOverrides: Label.SafeDIMockConfiguration, __safeDI_isLeftOut: Bool) -> Label {
		            return if __safeDI_isLeftOut { Label() } else if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp()) } else { Label(stamp: safeDIOverrides.stamp()) }
		        }
		        func __safeDI_leaf(__safeDI_entered: __safeDI_Entered<Leaf.SafeDIMockConfiguration>) -> Leaf {
		            return if __safeDI_entered.isLeftOut { Leaf() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.stamp) } else { Leaf(stamp: __safeDI_entered.configuration.stamp) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder)) }
		        let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.panelBuilder)) }
		        let leaf: Leaf = __safeDI_leaf(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.leaf))
		        return Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf, stamp: stamp)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            stamp: Stamp = Stamp(),
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, Stamp) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder,
		                leaf: leaf,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var stamp: Stamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, Stamp) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: Leaf.SafeDIMockConfiguration,
		                stamp: Stamp,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, Stamp) -> Screen)?
		            ) {
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: Leaf.SafeDIMockConfiguration
		            let stamp: Stamp
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, Stamp) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPublicMockCallOverridesOfSendableForm_whenSendableLoopBuildsPublicMockThatTakesOverrides() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "feature", swiftFileContent: [
					"""
					import SafeDI

					public final class Stamp: Sendable {
					    public init() {}
					}

					@Instantiable(generateMock: .public)
					public final class Badge: Instantiable, Sendable {
					    init(leaf: Leaf, stamp: Stamp = Stamp()) {
					        self.leaf = leaf
					        self.stamp = stamp
					    }

					    @Instantiated let leaf: Leaf
					    let stamp: Stamp
					}

					@Instantiable
					public final class Leaf: Instantiable, Sendable {
					    public init(stamp: Stamp = Stamp()) {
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
					    public init(panelBuilder: SendableInstantiator<Panel>, stamp: Stamp = Stamp()) {
					        self.panelBuilder = panelBuilder
					        self.stamp = stamp
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					    let stamp: Stamp
					}

					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>, stamp: Stamp = Stamp()) {
					        self.panelBuilder = panelBuilder
					        self.badgeBuilder = badgeBuilder
					        self.stamp = stamp
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					    @Instantiated let badgeBuilder: Instantiator<Badge>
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
		        stamp: Stamp? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(stamp: stamp, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        stamp: Stamp? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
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
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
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
		            return Panel.__safeDI_init(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp(), safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        _ = Badge.__safeDI_Badge_mock_6FD7FE5A95F775ED.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_badgeBuilder(__safeDI_entered: __safeDI_Entered<(@Sendable () -> Badge.SafeDIOverrides)?>) -> Badge {
		            Badge.__safeDI_mock(safeDIOverrides: __safeDI_entered.configuration?() ?? .init())
		        }
		        let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_panelBuilder__overrides)) }
		        return Root(panelBuilder: panelBuilder, stamp: stamp)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_6FD7FE5A95F775ED {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        badgeBuilder: (@Sendable () -> Badge.SafeDIOverrides)? = nil,
		        stamp: @autoclosure @escaping @Sendable () -> Stamp? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>, Stamp) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            badgeBuilder: badgeBuilder,
		            stamp: stamp,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var badgeBuilder: (@Sendable () -> Badge.SafeDIOverrides)? { __safeDI_storage.badgeBuilder }
		    /// `nil` keeps the default of `Panel`’s `stamp`.
		    public var stamp: @Sendable () -> Stamp? { __safeDI_storage.stamp }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>, Stamp) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            badgeBuilder: (@Sendable () -> Badge.SafeDIOverrides)?,
		            stamp: @escaping @Sendable () -> Stamp?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>, Stamp) -> Panel)?
		        ) {
		            self.badgeBuilder = badgeBuilder
		            self.stamp = stamp
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let badgeBuilder: (@Sendable () -> Badge.SafeDIOverrides)?
		        let stamp: @Sendable () -> Stamp?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>, Stamp) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>, stamp: Stamp?, safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>, Stamp) -> Panel)?) -> Panel {
		        let stamp = stamp ?? (Stamp())
		        return if let safeDIBuilder { safeDIBuilder(panelBuilder, badgeBuilder, stamp) } else { Panel(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder, stamp: stamp) }
		    }
		}
		#endif

		""")
	}

	@Test
	mutating func mock_handsPlacesOfItsGroupToTypeBuildingSendableCycle_whenActorBuildsCycleAboveIt() async throws {
		// `Store`, an actor, builds `Hub`’s cycle, so `Hub`’s group is handed the `Sendable` places. `Panel`, beneath `Hub`
		// and building `Leaf` in a `@Sendable` function, starts no group apart: a group apart beneath an actor would be
		// handed `mock()`’s plain places by a function whose own `Sendable` places share their name.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Stamp: Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				@Instantiable
				public actor Store: Instantiable {
				    public init(hubBuilder: Instantiator<Hub>) {
				        self.hubBuilder = hubBuilder
				    }

				    @Instantiated let hubBuilder: Instantiator<Hub>
				}
				""",
				"""
				@Instantiable
				public final class Hub: Instantiable, @unchecked Sendable {
				    public init(hubBuilder: Instantiator<Hub>, panel: Panel) {
				        self.hubBuilder = hubBuilder
				        self.panel = panel
				    }

				    @Instantiated let hubBuilder: Instantiator<Hub>
				    @Instantiated let panel: Panel
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(leafBuilder: SendableInstantiator<Leaf>, stamp: Stamp = Stamp()) {
				        self.leafBuilder = leafBuilder
				        self.stamp = stamp
				    }

				    @Instantiated let leafBuilder: SendableInstantiator<Leaf>
				    let stamp: Stamp
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init(stamp: Stamp = Stamp()) {
				        self.stamp = stamp
				    }

				    let stamp: Stamp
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
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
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
		        func __safeDI_hubBuilder(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Hub.SafeDIMockConfiguration())) }
		            let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.panel))
		            return if __safeDI_entered.isLeftOut { Hub(hubBuilder: hubBuilder, panel: panel) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, panel) } else { Hub(hubBuilder: hubBuilder, panel: panel) }
		        }
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let __safeDI_leafBuilder__overrides = __safeDI_entered.isLeftOut ? Leaf.SafeDIMockConfiguration() : __safeDI_entered.configuration.leafBuilder
		            let __safeDI_leafBuilder__isLeftOut = __safeDI_entered.isLeftOut
		            let leafBuilder = SendableInstantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_leafBuilder__overrides, __safeDI_isLeftOut: __safeDI_leafBuilder__isLeftOut)
		            }
		            return if __safeDI_entered.isLeftOut { Panel(leafBuilder: leafBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leafBuilder, __safeDI_entered.configuration.stamp()) } else { Panel(leafBuilder: leafBuilder, stamp: __safeDI_entered.configuration.stamp()) }
		        }
		        @Sendable nonisolated func __safeDI_leafBuilder(safeDIOverrides: Leaf.SafeDIMockConfiguration, __safeDI_isLeftOut: Bool) -> Leaf {
		            if __safeDI_isLeftOut { Leaf() } else if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp()) } else { Leaf(stamp: safeDIOverrides.stamp()) }
		        }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let __safeDI_hubBuilder__overrides = safeDIOverrides.hubBuilder
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_hubBuilder__overrides)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hubBuilder) } else { Store(hubBuilder: hubBuilder) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        return Root(store: store)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_handsSendablePlacesWithNoneEntered_whenTypeLookedUpBeneathStartIsBuiltInSiblingBranchToo() async throws {
		// `Branch`, a `@Sendable` function beside the plain cycle, builds a `Panel` cycle too: no `Panel` is above `panelBuilder`,
		// so a lookup beneath it finds what it finds with the groups joined, and `panelBuilder` still starts a group.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, leaf: Leaf, branchBuilder: SendableInstantiator<Branch>) {
				        self.screenBuilder = screenBuilder
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				        self.branchBuilder = branchBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let leaf: Leaf
				    @Instantiated let branchBuilder: SendableInstantiator<Branch>
				}

				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: SendableInstantiator<Panel>, leaf: Leaf) {
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				    }

				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				    @Instantiated let leaf: Leaf
				}

				@Instantiable
				public final class Branch: Instantiable, @unchecked Sendable {
				    public init(otherPanelBuilder: SendableInstantiator<Panel>) {
				        self.otherPanelBuilder = otherPanelBuilder
				    }

				    @Instantiated let otherPanelBuilder: SendableInstantiator<Panel>
				}

				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init() {}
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
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: (() -> Leaf)? = nil,
		            branchBuilder: Branch.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                panelBuilder: panelBuilder,
		                leaf: leaf,
		                branchBuilder: branchBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var branchBuilder: Branch.SafeDIMockConfiguration { __safeDI_storage.branchBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: (() -> Leaf)?,
		                branchBuilder: Branch.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		                self.branchBuilder = branchBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: (() -> Leaf)?
		            let branchBuilder: Branch.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration())) }
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration.panelBuilder)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            let __safeDI_branchBuilder__overrides = __safeDI_entered.configuration.branchBuilder
		            let branchBuilder = SendableInstantiator<Branch> {
		                __safeDI_branchBuilder(safeDIOverrides: __safeDI_branchBuilder__overrides)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, panelBuilder, leaf, branchBuilder) } else { Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf, branchBuilder: branchBuilder) }
		        }
		        func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf) } else { Panel(panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder_(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf) } else { Panel(panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_branchBuilder(safeDIOverrides: Branch.SafeDIMockConfiguration) -> Branch {
		            let __safeDI_otherPanelBuilder__overrides = safeDIOverrides.otherPanelBuilder
		            let otherPanelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_otherPanelBuilder__overrides)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(otherPanelBuilder) } else { Branch(otherPanelBuilder: otherPanelBuilder) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder)) }
		        let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.panelBuilder)) }
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        let __safeDI_branchBuilder__overrides = safeDIOverrides.branchBuilder
		        let branchBuilder = SendableInstantiator<Branch> {
		            __safeDI_branchBuilder(safeDIOverrides: __safeDI_branchBuilder__overrides)
		        }
		        return Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf, branchBuilder: branchBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: (() -> Leaf)? = nil,
		            branchBuilder: Branch.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, SendableInstantiator<Branch>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder,
		                leaf: leaf,
		                branchBuilder: branchBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var branchBuilder: Branch.SafeDIMockConfiguration { __safeDI_storage.branchBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, SendableInstantiator<Branch>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: (() -> Leaf)?,
		                branchBuilder: Branch.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, SendableInstantiator<Branch>) -> Screen)?
		            ) {
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		                self.branchBuilder = branchBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: (() -> Leaf)?
		            let branchBuilder: Branch.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, Leaf, SendableInstantiator<Branch>) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_handsSendablePlacesWithNoneEntered_whenMemberOfPlainCycleBuildsSendableFunction() async throws {
		// The member of the plain `Screen` cycle builds the `@Sendable` function itself, and the one cycle member of `Panel` is
		// beneath both `Panel`s: the `@Sendable` function and the plain `plainPanelBuilder` each start a group, which join.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, plainPanelBuilder: Instantiator<Panel>, panelBuilder: SendableInstantiator<Panel>) {
				        self.screenBuilder = screenBuilder
				        self.plainPanelBuilder = plainPanelBuilder
				        self.panelBuilder = panelBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let plainPanelBuilder: Instantiator<Panel>
				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				}

				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: Instantiator<Panel>) {
				        self.panelBuilder = panelBuilder
				    }

				    @Instantiated let panelBuilder: Instantiator<Panel>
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
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            plainPanelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                plainPanelBuilder: plainPanelBuilder,
		                panelBuilder: panelBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var plainPanelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.plainPanelBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                plainPanelBuilder: Panel.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		                self.plainPanelBuilder = plainPanelBuilder
		                self.panelBuilder = panelBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let plainPanelBuilder: Panel.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration())) }
		            let plainPanelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration.plainPanelBuilder)) }
		            let __safeDI_panelBuilder__overrides = __safeDI_entered.configuration.panelBuilder
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_panelBuilder__overrides)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, plainPanelBuilder, panelBuilder) } else { Screen(screenBuilder: screenBuilder, plainPanelBuilder: plainPanelBuilder, panelBuilder: panelBuilder) }
		        }
		        func __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Panel(panelBuilder: panelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Panel(panelBuilder: panelBuilder) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder)) }
		        let plainPanelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.plainPanelBuilder)) }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_panelBuilder__overrides)) }
		        return Screen(screenBuilder: screenBuilder, plainPanelBuilder: plainPanelBuilder, panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            plainPanelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, SendableInstantiator<Panel>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                plainPanelBuilder: plainPanelBuilder,
		                panelBuilder: panelBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var plainPanelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.plainPanelBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, SendableInstantiator<Panel>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                plainPanelBuilder: Panel.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, SendableInstantiator<Panel>) -> Screen)?
		            ) {
		                self.plainPanelBuilder = plainPanelBuilder
		                self.panelBuilder = panelBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let plainPanelBuilder: Panel.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Panel>, SendableInstantiator<Panel>) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_keepsTypeAboveCycleInParentsGroup_whenEverySendableFunctionItBuildsStartsGroup() async throws {
		// `screen` builds `panelBuilder`, which starts a group of its own beneath the `Screen` cycle, so `screen` starts none:
		// the cycle stays plain, as 2.4.5 reads the `@Sendable` function’s overrides into a local inside it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, plainPanelBuilder: Instantiator<Panel>, panelBuilder: SendableInstantiator<Panel>) {
				        self.screenBuilder = screenBuilder
				        self.plainPanelBuilder = plainPanelBuilder
				        self.panelBuilder = panelBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let plainPanelBuilder: Instantiator<Panel>
				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				}

				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: Instantiator<Panel>) {
				        self.panelBuilder = panelBuilder
				    }

				    @Instantiated let panelBuilder: Instantiator<Panel>
				}

				@Instantiable(generateMock: true)
				public final class Holder: Instantiable, @unchecked Sendable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: Screen
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Holder {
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
		    ) -> Holder {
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
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screen(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let plainPanelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration.plainPanelBuilder)) }
		            let __safeDI_panelBuilder__overrides = __safeDI_entered.configuration.panelBuilder
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_panelBuilder__overrides)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, plainPanelBuilder, panelBuilder) } else { Screen(screenBuilder: screenBuilder, plainPanelBuilder: plainPanelBuilder, panelBuilder: panelBuilder) }
		        }
		        func __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Panel(panelBuilder: panelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Panel(panelBuilder: panelBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.screen))
		        return Holder(screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_handsSendablePlacesLeftOut_whenSendableFunctionStartsGroupBeneathCycleEnteredLeftOut() async throws {
		// `Other` closes the `Screen` cycle along an edge the configurations leave out; the `@Sendable` function that starts a
		// group is handed `mock()`’s places with none entered, and the `Leaf` with a default beneath both groups joins them.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Stamp: Sendable {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, otherBuilder: Instantiator<Other>, plainPanelBuilder: Instantiator<Panel>, panelBuilder: SendableInstantiator<Panel>, stamp: Stamp = Stamp()) {
				        self.screenBuilder = screenBuilder
				        self.otherBuilder = otherBuilder
				        self.plainPanelBuilder = plainPanelBuilder
				        self.panelBuilder = panelBuilder
				        self.stamp = stamp
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let otherBuilder: Instantiator<Other>
				    @Instantiated let plainPanelBuilder: Instantiator<Panel>
				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				    let stamp: Stamp
				}

				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: Instantiator<Panel>, leaf: Leaf, stamp: Stamp = Stamp()) {
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				        self.stamp = stamp
				    }

				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let leaf: Leaf
				    let stamp: Stamp
				}

				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init(stamp: Stamp = Stamp()) {
				        self.stamp = stamp
				    }

				    let stamp: Stamp
				}

				@Instantiable
				public final class Other: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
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
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            otherBuilder: Other.SafeDIMockConfiguration = .init(),
		            plainPanelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                otherBuilder: otherBuilder,
		                plainPanelBuilder: plainPanelBuilder,
		                panelBuilder: panelBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var otherBuilder: Other.SafeDIMockConfiguration { __safeDI_storage.otherBuilder }
		        var plainPanelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.plainPanelBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                otherBuilder: Other.SafeDIMockConfiguration,
		                plainPanelBuilder: Panel.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		                self.otherBuilder = otherBuilder
		                self.plainPanelBuilder = plainPanelBuilder
		                self.panelBuilder = panelBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let otherBuilder: Other.SafeDIMockConfiguration
		            let plainPanelBuilder: Panel.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        stamp: Stamp = Stamp(),
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Screen.SafeDIMockConfiguration())) }
		            let otherBuilder = Instantiator<Other> { __safeDI_otherBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Other.SafeDIMockConfiguration())) }
		            let plainPanelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: (__safeDI_entered.isLeftOut ? __safeDI_enteredSendable.leavingOut : __safeDI_enteredSendable).enteringNearest((__safeDI_entered.isLeftOut ? __safeDI_enteredSendable.leavingOut : __safeDI_enteredSendable).isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.plainPanelBuilder)) }
		            let __safeDI_panelBuilder__overrides = __safeDI_entered.isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.panelBuilder
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_panelBuilder__overrides)) }
		            return if __safeDI_entered.isLeftOut { Screen(screenBuilder: screenBuilder, otherBuilder: otherBuilder, plainPanelBuilder: plainPanelBuilder, panelBuilder: panelBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, otherBuilder, plainPanelBuilder, panelBuilder, __safeDI_entered.configuration.stamp) } else { Screen(screenBuilder: screenBuilder, otherBuilder: otherBuilder, plainPanelBuilder: plainPanelBuilder, panelBuilder: panelBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_otherBuilder(__safeDI_entered: __safeDI_Entered<Other.SafeDIMockConfiguration>) -> Other {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? Screen.SafeDIMockConfiguration() : __safeDI_entered.configuration.screenBuilder)) }
		            return if __safeDI_entered.isLeftOut { Other(screenBuilder: screenBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Other(screenBuilder: screenBuilder) }
		        }
		        func __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(2, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf: Leaf = __safeDI_leaf(safeDIOverrides: __safeDI_entered.isLeftOut ? Leaf.SafeDIMockConfiguration() : __safeDI_entered.configuration.leaf, __safeDI_isLeftOut: __safeDI_entered.isLeftOut)
		            return if __safeDI_entered.isLeftOut { Panel(panelBuilder: panelBuilder, leaf: leaf) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf, __safeDI_entered.configuration.stamp()) } else { Panel(panelBuilder: panelBuilder, leaf: leaf, stamp: __safeDI_entered.configuration.stamp()) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration, __safeDI_isLeftOut: Bool) -> Leaf {
		            return if __safeDI_isLeftOut { Leaf() } else if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp()) } else { Leaf(stamp: safeDIOverrides.stamp()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(2, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf: Leaf = __safeDI_leaf_(safeDIOverrides: __safeDI_entered.isLeftOut ? Leaf.SafeDIMockConfiguration() : __safeDI_entered.configuration.leaf, __safeDI_isLeftOut: __safeDI_entered.isLeftOut)
		            return if __safeDI_entered.isLeftOut { Panel(panelBuilder: panelBuilder, leaf: leaf) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf, __safeDI_entered.configuration.stamp()) } else { Panel(panelBuilder: panelBuilder, leaf: leaf, stamp: __safeDI_entered.configuration.stamp()) }
		        }
		        @Sendable nonisolated func __safeDI_leaf_(safeDIOverrides: Leaf.SafeDIMockConfiguration, __safeDI_isLeftOut: Bool) -> Leaf {
		            return if __safeDI_isLeftOut { Leaf() } else if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp()) } else { Leaf(stamp: safeDIOverrides.stamp()) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder)) }
		        let otherBuilder = Instantiator<Other> { __safeDI_otherBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.otherBuilder)) }
		        let plainPanelBuilder = Instantiator<Panel> { __safeDI_plainPanelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.plainPanelBuilder)) }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_panelBuilder__overrides)) }
		        return Screen(screenBuilder: screenBuilder, otherBuilder: otherBuilder, plainPanelBuilder: plainPanelBuilder, panelBuilder: panelBuilder, stamp: stamp)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            plainPanelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            stamp: Stamp = Stamp(),
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Other>, Instantiator<Panel>, SendableInstantiator<Panel>, Stamp) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                plainPanelBuilder: plainPanelBuilder,
		                panelBuilder: panelBuilder,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var plainPanelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.plainPanelBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var stamp: Stamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Other>, Instantiator<Panel>, SendableInstantiator<Panel>, Stamp) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                plainPanelBuilder: Panel.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                stamp: Stamp,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Other>, Instantiator<Panel>, SendableInstantiator<Panel>, Stamp) -> Screen)?
		            ) {
		                self.plainPanelBuilder = plainPanelBuilder
		                self.panelBuilder = panelBuilder
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let plainPanelBuilder: Panel.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let stamp: Stamp
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Other>, Instantiator<Panel>, SendableInstantiator<Panel>, Stamp) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_keepsGroupsJoined_whenTypeLookedUpBeneathStartIsEnteredAboveIt() async throws {
		// `Screen` is entered above `panelBuilder` and looked up beneath it, by the `@Sendable` `screenBuilder` of `Panel`, so
		// `panelBuilder` starts no group: a lookup beneath it must find the `Screen` entered above.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, leaf: Leaf) {
				        self.screenBuilder = screenBuilder
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let leaf: Leaf
				}

				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(panelBuilder: SendableInstantiator<Panel>, leaf: Leaf, screenBuilder: SendableInstantiator<Screen>) {
				        self.panelBuilder = panelBuilder
				        self.leaf = leaf
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				    @Instantiated let leaf: Leaf
				    @Instantiated let screenBuilder: SendableInstantiator<Screen>
				}

				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init() {}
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
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            leaf: (() -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                panelBuilder: panelBuilder,
		                leaf: leaf
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                leaf: (() -> Leaf)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.panelBuilder = panelBuilder
		                self.leaf = leaf
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let leaf: (() -> Leaf)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		        @Sendable nonisolated func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, panelBuilder, leaf) } else { Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.entering(2, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            let screenBuilder = SendableInstantiator<Screen> { __safeDI_screenBuilder_(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.screenBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf, screenBuilder) } else { Panel(panelBuilder: panelBuilder, leaf: leaf, screenBuilder: screenBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder_(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(__safeDI_entered: __safeDI_entered.entering(2, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            let screenBuilder = SendableInstantiator<Screen> { __safeDI_screenBuilder_(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.screenBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, leaf, screenBuilder) } else { Panel(panelBuilder: panelBuilder, leaf: leaf, screenBuilder: screenBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder_(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(1, Panel.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, panelBuilder, leaf) } else { Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder, nearestOfType: true)) }
		        let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.panelBuilder, nearestOfType: true)) }
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return Screen(screenBuilder: screenBuilder, panelBuilder: panelBuilder, leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)? = nil,
		            _ safeDIBuilder: (@Sendable (Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leaf: (@Sendable () -> Leaf)?,
		                safeDIBuilder: (@Sendable (Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (@Sendable () -> Leaf)?
		            let safeDIBuilder: (@Sendable (Instantiator<Screen>, Instantiator<Panel>, Leaf) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
