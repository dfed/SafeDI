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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Two screens that open each other through `SendableInstantiator`s beneath a root that builds the first, every type
/// mocked: the shape where each `mock()` writes its own `Sendable` entered-places types and its own `@Sendable` builder of
/// each screen, which one builder per mocked type per module would write once.
struct SafeDIToolMockSendableScreenCycleTests: ~Copyable {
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
	mutating func mock_writesEachScreensSendableBuilderInEveryMock_whenScreensOpenEachOtherThroughSendableInstantiators() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class AppRoot: Instantiable {
				    public init(profileBuilder: SendableInstantiator<ProfileScreen>, session: Session) {
				        self.profileBuilder = profileBuilder
				        self.session = session
				    }

				    @Instantiated public let profileBuilder: SendableInstantiator<ProfileScreen>
				    @Instantiated public let session: Session
				}
				""",
				"""
				@Instantiable
				public final class Session: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class ProfileScreen: Instantiable, Sendable {
				    public init(settingsBuilder: SendableInstantiator<SettingsScreen>, session: Session) {
				        self.settingsBuilder = settingsBuilder
				        self.session = session
				    }

				    @Instantiated public let settingsBuilder: SendableInstantiator<SettingsScreen>
				    @Received public let session: Session
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class SettingsScreen: Instantiable, Sendable {
				    public init(profileBuilder: SendableInstantiator<ProfileScreen>, session: Session) {
				        self.profileBuilder = profileBuilder
				        self.session = session
				    }

				    @Instantiated public let profileBuilder: SendableInstantiator<ProfileScreen>
				    @Received public let session: Session
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockConfigurationFile == emptyMockConfigurationFileOutput)
		#expect(output.mockFiles["AppRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AppRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            profileBuilder: ProfileScreen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                profileBuilder: profileBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var profileBuilder: ProfileScreen.SafeDIMockConfiguration { __safeDI_storage.profileBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                profileBuilder: ProfileScreen.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.profileBuilder = profileBuilder
		            }

		            let session: (() -> Session)?
		            let profileBuilder: ProfileScreen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AppRoot {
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
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        let __safeDI_profileBuilder__overrides = safeDIOverrides.profileBuilder
		        @Sendable nonisolated func __safeDI_profileBuilder(__safeDI_entered: __safeDI_Entered<ProfileScreen.SafeDIMockConfiguration>) -> ProfileScreen {
		            let settingsBuilder = SendableInstantiator<SettingsScreen> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.settingsBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settingsBuilder, session) } else { ProfileScreen(settingsBuilder: settingsBuilder, session: session) }
		        }
		        @Sendable nonisolated func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<SettingsScreen.SafeDIMockConfiguration>) -> SettingsScreen {
		            let profileBuilder = SendableInstantiator<ProfileScreen> { __safeDI_profileBuilder(__safeDI_entered: __safeDI_entered.entering(0, ProfileScreen.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profileBuilder, session) } else { SettingsScreen(profileBuilder: profileBuilder, session: session) }
		        }
		        let profileBuilder = SendableInstantiator<ProfileScreen> { __safeDI_profileBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_profileBuilder__overrides)) }
		        return AppRoot(profileBuilder: profileBuilder, session: session)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AppRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["ProfileScreen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension ProfileScreen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            settingsBuilder: SettingsScreen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                settingsBuilder: settingsBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var settingsBuilder: SettingsScreen.SafeDIMockConfiguration { __safeDI_storage.settingsBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                settingsBuilder: SettingsScreen.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.settingsBuilder = settingsBuilder
		            }

		            let session: (() -> Session)?
		            let settingsBuilder: SettingsScreen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ProfileScreen {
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
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        let __safeDI_settingsBuilder__overrides = safeDIOverrides.settingsBuilder
		        @Sendable nonisolated func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<SettingsScreen.SafeDIMockConfiguration>) -> SettingsScreen {
		            let profileBuilder = SendableInstantiator<ProfileScreen> { __safeDI_profileBuilder(__safeDI_entered: __safeDI_entered.entering(1, ProfileScreen.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profileBuilder, session) } else { SettingsScreen(profileBuilder: profileBuilder, session: session) }
		        }
		        @Sendable nonisolated func __safeDI_profileBuilder(__safeDI_entered: __safeDI_Entered<ProfileScreen.SafeDIMockConfiguration>) -> ProfileScreen {
		            let settingsBuilder = SendableInstantiator<SettingsScreen> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.settingsBuilder)) }
		            return ProfileScreen(settingsBuilder: settingsBuilder, session: session)
		        }
		        let settingsBuilder = SendableInstantiator<SettingsScreen> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_settingsBuilder__overrides)) }
		        return ProfileScreen(settingsBuilder: settingsBuilder, session: session)
		    }
		}
		#endif

		#if DEBUG
		extension ProfileScreen {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            settingsBuilder: SettingsScreen.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<SettingsScreen>, Session) -> ProfileScreen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                settingsBuilder: settingsBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var settingsBuilder: SettingsScreen.SafeDIMockConfiguration { __safeDI_storage.settingsBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<SettingsScreen>, Session) -> ProfileScreen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                settingsBuilder: SettingsScreen.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<SettingsScreen>, Session) -> ProfileScreen)?
		            ) {
		                self.settingsBuilder = settingsBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let settingsBuilder: SettingsScreen.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<SettingsScreen>, Session) -> ProfileScreen)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["ProfileScreen+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["SettingsScreen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension SettingsScreen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            profileBuilder: ProfileScreen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                profileBuilder: profileBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var profileBuilder: ProfileScreen.SafeDIMockConfiguration { __safeDI_storage.profileBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                profileBuilder: ProfileScreen.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.profileBuilder = profileBuilder
		            }

		            let session: (() -> Session)?
		            let profileBuilder: ProfileScreen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> SettingsScreen {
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
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        let __safeDI_profileBuilder__overrides = safeDIOverrides.profileBuilder
		        @Sendable nonisolated func __safeDI_profileBuilder(__safeDI_entered: __safeDI_Entered<ProfileScreen.SafeDIMockConfiguration>) -> ProfileScreen {
		            let settingsBuilder = SendableInstantiator<SettingsScreen> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.settingsBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settingsBuilder, session) } else { ProfileScreen(settingsBuilder: settingsBuilder, session: session) }
		        }
		        @Sendable nonisolated func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<SettingsScreen.SafeDIMockConfiguration>) -> SettingsScreen {
		            let profileBuilder = SendableInstantiator<ProfileScreen> { __safeDI_profileBuilder(__safeDI_entered: __safeDI_entered.entering(0, ProfileScreen.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profileBuilder, session) } else { SettingsScreen(profileBuilder: profileBuilder, session: session) }
		        }
		        let profileBuilder = SendableInstantiator<ProfileScreen> { __safeDI_profileBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_profileBuilder__overrides)) }
		        return SettingsScreen(profileBuilder: profileBuilder, session: session)
		    }
		}
		#endif

		#if DEBUG
		extension SettingsScreen {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<ProfileScreen>, Session) -> SettingsScreen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<ProfileScreen>, Session) -> SettingsScreen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (SendableInstantiator<ProfileScreen>, Session) -> SettingsScreen)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (SendableInstantiator<ProfileScreen>, Session) -> SettingsScreen)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["SettingsScreen+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
