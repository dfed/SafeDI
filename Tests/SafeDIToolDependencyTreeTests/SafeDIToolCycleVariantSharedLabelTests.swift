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

/// A variant on a cycle whose property shares its label with a place outside the cycle that a call in the variant's
/// body closes on: the root's lazy `profile: LazilyInstantiated<Profile>`, which `Settings`' own `profile: Profile`
/// closes on, while `Account` builds `profile: Settings` (or `profile: Page`) as a variant of the per-type plan. The
/// variant's function is called by index and named by the layout, so the call that closes on the root's `profile`
/// calls the root's function, never the variant's own of the same label. Each test pins the root's file, which compiles
/// in production and in its mock, and compares the values `Root.mock()` builds with those `Root()` builds.
struct SafeDIToolCycleVariantSharedLabelTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTheClosedOnPlacesFunction_whenVariantOnCycleSharesItsLabel(reversingFileOrder: Bool) async throws {
		let output = try await generate(Self.twoDeclarationsFixture, reversingFileOrder: reversingFileOrder)
		#expect(output.rootFile == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_profile() -> Profile {
		            let settingsBuilder = Instantiator<Settings>(__safeDI_settingsBuilder)
		            return Profile(settingsBuilder: settingsBuilder)
		        }
		        func __safeDI_settingsBuilder() -> Settings {
		            let profile: Profile = __safeDI_profile()
		            let accountBuilder = Instantiator<Account>(__safeDI_accountBuilder)
		            return Settings(profile: profile, accountBuilder: accountBuilder)
		        }
		        func __safeDI_accountBuilder() -> Account {
		            let profile: Settings = __safeDI_settingsBuilder()
		            return Account(profile: profile)
		        }
		        let profile = LazilyInstantiated<Profile>(__safeDI_profile)
		        let account: Account = __safeDI_accountBuilder()
		        self.init(profile: profile, account: account)
		    }
		}
		""")
		#expect(output.mockFile == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: Profile.SafeDIMockConfiguration = .init(),
		            account: Account.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile,
		                account: account
		            )
		        }

		        var profile: Profile.SafeDIMockConfiguration { __safeDI_storage.profile }
		        var account: Account.SafeDIMockConfiguration { __safeDI_storage.account }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: Profile.SafeDIMockConfiguration,
		                account: Account.SafeDIMockConfiguration
		            ) {
		                self.profile = profile
		                self.account = account
		            }

		            let profile: Profile.SafeDIMockConfiguration
		            let account: Account.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_profile(__safeDI_entered: __safeDI_Entered<Profile.SafeDIMockConfiguration>) -> Profile {
		            let settingsBuilder = Instantiator<Settings> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(1, Settings.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settingsBuilder) } else { Profile(settingsBuilder: settingsBuilder) }
		        }
		        func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<Settings.SafeDIMockConfiguration>) -> Settings {
		            let profile: Profile = __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.profile))
		            let accountBuilder = Instantiator<Account> { __safeDI_accountBuilder(__safeDI_entered: __safeDI_entered.entering(2, Account.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile, accountBuilder) } else { Settings(profile: profile, accountBuilder: accountBuilder) }
		        }
		        func __safeDI_accountBuilder(__safeDI_entered: __safeDI_Entered<Account.SafeDIMockConfiguration>) -> Account {
		            let profile: Settings = __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.profile, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile) } else { Account(profile: profile) }
		        }
		        let profile = LazilyInstantiated<Profile> { __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.profile)) }
		        let account: Account = __safeDI_accountBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.account))
		        return Root(profile: profile, account: account)
		    }
		}
		#endif
		""")
		try await expectMockBuildsTheRootsValues(output, probes: [
			DifferentialValueProbe(name: "root", expression: "Root.mock()", knownRightExpression: "Root()"),
			DifferentialValueProbe(name: "settings beneath the account", expression: "Root.mock().account.profile.accountBuilder.instantiate().profile", knownRightExpression: "Root().account.profile.accountBuilder.instantiate().profile"),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTheClosedOnPlacesFunction_whenThreeDeclarationsOfOneLabelHaveThreeTypes(reversingFileOrder: Bool) async throws {
		let output = try await generate(Self.threeDeclarationsFixture, reversingFileOrder: reversingFileOrder)
		#expect(output.rootFile == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_profile() -> Profile {
		            let panel: Panel = __safeDI_panel()
		            return Profile(panel: panel)
		        }
		        func __safeDI_panel() -> Panel {
		            let settingsBuilder = Instantiator<Settings>(__safeDI_settingsBuilder)
		            return Panel(settingsBuilder: settingsBuilder)
		        }
		        func __safeDI_settingsBuilder() -> Settings {
		            let profile: Profile = __safeDI_profile()
		            let menuBuilder = Instantiator<Menu>(__safeDI_menuBuilder)
		            return Settings(profile: profile, menuBuilder: menuBuilder)
		        }
		        func __safeDI_menuBuilder() -> Menu {
		            let account: Account = __safeDI_account()
		            return Menu(account: account)
		        }
		        func __safeDI_account() -> Account {
		            let profile: Page = __safeDI_profile_()
		            return Account(profile: profile)
		        }
		        func __safeDI_profile_() -> Page {
		            let settings: Settings = __safeDI_settingsBuilder()
		            return Page(settings: settings)
		        }
		        let profile = LazilyInstantiated<Profile>(__safeDI_profile)
		        let account: Account = __safeDI_account()
		        self.init(profile: profile, account: account)
		    }
		}
		""")
		#expect(output.mockFile == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: Profile.SafeDIMockConfiguration = .init(),
		            account: Account.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile,
		                account: account
		            )
		        }

		        var profile: Profile.SafeDIMockConfiguration { __safeDI_storage.profile }
		        var account: Account.SafeDIMockConfiguration { __safeDI_storage.account }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: Profile.SafeDIMockConfiguration,
		                account: Account.SafeDIMockConfiguration
		            ) {
		                self.profile = profile
		                self.account = account
		            }

		            let profile: Profile.SafeDIMockConfiguration
		            let account: Account.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_profile(__safeDI_entered: __safeDI_Entered<Profile.SafeDIMockConfiguration>) -> Profile {
		            let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.panel))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panel) } else { Profile(panel: panel) }
		        }
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let settingsBuilder = Instantiator<Settings> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(2, Settings.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settingsBuilder) } else { Panel(settingsBuilder: settingsBuilder) }
		        }
		        func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<Settings.SafeDIMockConfiguration>) -> Settings {
		            let profile: Profile = __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.profile))
		            let menuBuilder = Instantiator<Menu> { __safeDI_menuBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.menuBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile, menuBuilder) } else { Settings(profile: profile, menuBuilder: menuBuilder) }
		        }
		        func __safeDI_menuBuilder(__safeDI_entered: __safeDI_Entered<Menu.SafeDIMockConfiguration>) -> Menu {
		            let account: Account = __safeDI_account(__safeDI_entered: __safeDI_entered.entering(4, Account.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(account) } else { Menu(account: account) }
		        }
		        func __safeDI_account(__safeDI_entered: __safeDI_Entered<Account.SafeDIMockConfiguration>) -> Account {
		            let profile: Page = __safeDI_profile_(__safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.profile))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile) } else { Account(profile: profile) }
		        }
		        func __safeDI_profile_(__safeDI_entered: __safeDI_Entered<Page.SafeDIMockConfiguration>) -> Page {
		            let settings: Settings = __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(6, __safeDI_entered.configuration.settings, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settings) } else { Page(settings: settings) }
		        }
		        let profile = LazilyInstantiated<Profile> { __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.profile)) }
		        let account: Account = __safeDI_account(__safeDI_entered: __safeDI_entered.entering(4, safeDIOverrides.account))
		        return Root(profile: profile, account: account)
		    }
		}
		#endif
		""")
		try await expectMockBuildsTheRootsValues(output, probes: [
			DifferentialValueProbe(name: "root", expression: "Root.mock()", knownRightExpression: "Root()"),
			DifferentialValueProbe(name: "settings beneath the page", expression: "Root.mock().account.profile.settings.menuBuilder.instantiate().account.profile.settings", knownRightExpression: "Root().account.profile.settings.menuBuilder.instantiate().account.profile.settings"),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTheClosedOnPlacesFunction_whenVariantBuildsItsBuilderBeforeTheSharedLabel(reversingFileOrder: Bool) async throws {
		let output = try await generate(Self.builderFirstFixture, reversingFileOrder: reversingFileOrder)
		#expect(output.rootFile == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_profile() -> Profile {
		            let settingsBuilder = Instantiator<Settings>(__safeDI_settingsBuilder)
		            return Profile(settingsBuilder: settingsBuilder)
		        }
		        func __safeDI_settingsBuilder() -> Settings {
		            let accountBuilder = Instantiator<Account>(__safeDI_accountBuilder)
		            let profile: Profile = __safeDI_profile()
		            return Settings(accountBuilder: accountBuilder, profile: profile)
		        }
		        func __safeDI_accountBuilder() -> Account {
		            let profile: Settings = __safeDI_settingsBuilder()
		            return Account(profile: profile)
		        }
		        let profile = LazilyInstantiated<Profile>(__safeDI_profile)
		        let account: Account = __safeDI_accountBuilder()
		        self.init(profile: profile, account: account)
		    }
		}
		""")
		#expect(output.mockFile == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: Profile.SafeDIMockConfiguration = .init(),
		            account: Account.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile,
		                account: account
		            )
		        }

		        var profile: Profile.SafeDIMockConfiguration { __safeDI_storage.profile }
		        var account: Account.SafeDIMockConfiguration { __safeDI_storage.account }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: Profile.SafeDIMockConfiguration,
		                account: Account.SafeDIMockConfiguration
		            ) {
		                self.profile = profile
		                self.account = account
		            }

		            let profile: Profile.SafeDIMockConfiguration
		            let account: Account.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_profile(__safeDI_entered: __safeDI_Entered<Profile.SafeDIMockConfiguration>) -> Profile {
		            let settingsBuilder = Instantiator<Settings> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(1, Settings.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settingsBuilder) } else { Profile(settingsBuilder: settingsBuilder) }
		        }
		        func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<Settings.SafeDIMockConfiguration>) -> Settings {
		            let accountBuilder = Instantiator<Account> { __safeDI_accountBuilder(__safeDI_entered: __safeDI_entered.entering(2, Account.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let profile: Profile = __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.profile))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(accountBuilder, profile) } else { Settings(accountBuilder: accountBuilder, profile: profile) }
		        }
		        func __safeDI_accountBuilder(__safeDI_entered: __safeDI_Entered<Account.SafeDIMockConfiguration>) -> Account {
		            let profile: Settings = __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.profile, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile) } else { Account(profile: profile) }
		        }
		        let profile = LazilyInstantiated<Profile> { __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.profile)) }
		        let account: Account = __safeDI_accountBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.account))
		        return Root(profile: profile, account: account)
		    }
		}
		#endif
		""")
		try await expectMockBuildsTheRootsValues(output, probes: [
			DifferentialValueProbe(name: "root", expression: "Root.mock()", knownRightExpression: "Root()"),
			DifferentialValueProbe(name: "settings beneath the account", expression: "Root.mock().account.profile.accountBuilder.instantiate().profile", knownRightExpression: "Root().account.profile.accountBuilder.instantiate().profile"),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTheClosedOnPlacesFunction_whenSendableVariantOnCycleSharesItsLabel(reversingFileOrder: Bool) async throws {
		let output = try await generate(Self.sendableFixture, reversingFileOrder: reversingFileOrder)
		#expect(output.rootFile == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_profile() -> Profile {
		            let settingsBuilder = SendableInstantiator<Settings>(__safeDI_settingsBuilder)
		            return Profile(settingsBuilder: settingsBuilder)
		        }
		        @Sendable nonisolated func __safeDI_settingsBuilder() -> Settings {
		            let profile: Profile = __safeDI_profile()
		            let accountBuilder = SendableInstantiator<Account>(__safeDI_accountBuilder)
		            return Settings(profile: profile, accountBuilder: accountBuilder)
		        }
		        @Sendable nonisolated func __safeDI_accountBuilder() -> Account {
		            let profile: Settings = __safeDI_settingsBuilder()
		            return Account(profile: profile)
		        }
		        let profile = SendableLazilyInstantiated<Profile>(__safeDI_profile)
		        func __safeDI_account() -> Account {
		            let profile: Settings = __safeDI_settingsBuilder()
		            return Account(profile: profile)
		        }
		        let account: Account = __safeDI_account()
		        self.init(profile: profile, account: account)
		    }
		}
		""")
		#expect(output.mockFile == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: Profile.SafeDIMockConfiguration = .init(),
		            account: Account.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile,
		                account: account
		            )
		        }

		        var profile: Profile.SafeDIMockConfiguration { __safeDI_storage.profile }
		        var account: Account.SafeDIMockConfiguration { __safeDI_storage.account }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                profile: Profile.SafeDIMockConfiguration,
		                account: Account.SafeDIMockConfiguration
		            ) {
		                self.profile = profile
		                self.account = account
		            }

		            let profile: Profile.SafeDIMockConfiguration
		            let account: Account.SafeDIMockConfiguration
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_profile__overrides = safeDIOverrides.profile
		        @Sendable nonisolated func __safeDI_profile(__safeDI_entered: __safeDI_Entered<Profile.SafeDIMockConfiguration>) -> Profile {
		            let settingsBuilder = SendableInstantiator<Settings> { __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(1, Settings.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(settingsBuilder) } else { Profile(settingsBuilder: settingsBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_settingsBuilder(__safeDI_entered: __safeDI_Entered<Settings.SafeDIMockConfiguration>) -> Settings {
		            let profile: Profile = __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.profile))
		            let accountBuilder = SendableInstantiator<Account> { __safeDI_accountBuilder(__safeDI_entered: __safeDI_entered.entering(2, Account.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile, accountBuilder) } else { Settings(profile: profile, accountBuilder: accountBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_accountBuilder(__safeDI_entered: __safeDI_Entered<Account.SafeDIMockConfiguration>) -> Account {
		            let profile: Settings = __safeDI_settingsBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.profile, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile) } else { Account(profile: profile) }
		        }
		        let profile = SendableLazilyInstantiated<Profile> { __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_profile__overrides)) }
		        func __safeDI_profile_(__safeDI_entered: __safeDI_Entered<Settings.SafeDIMockConfiguration>) -> Settings {
		            let profile: Profile = __safeDI_profile(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.profile))
		            let accountBuilder = SendableInstantiator<Account> { __safeDI_accountBuilder(__safeDI_entered: __safeDI_entered.entering(2, Account.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile, accountBuilder) } else { Settings(profile: profile, accountBuilder: accountBuilder) }
		        }
		        func __safeDI_account(__safeDI_entered: __safeDI_Entered<Account.SafeDIMockConfiguration>) -> Account {
		            let profile: Settings = __safeDI_profile_(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.profile, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(profile) } else { Account(profile: profile) }
		        }
		        let account: Account = __safeDI_account(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.account))
		        return Root(profile: profile, account: account)
		    }
		}
		#endif
		""")
		try await expectMockBuildsTheRootsValues(output, probes: [
			DifferentialValueProbe(name: "root", expression: "Root.mock()", knownRightExpression: "Root()"),
			DifferentialValueProbe(name: "settings beneath the account", expression: "Root.mock().account.profile.accountBuilder.instantiate().profile", knownRightExpression: "Root().account.profile.accountBuilder.instantiate().profile"),
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private struct Output {
		let fixtureFiles: [String: String]
		let generatedFiles: [String: String]
		let rootFile: String?
		let mockFile: String?
	}

	/// Generates `fixture`'s files in the order given, or reversed.
	private mutating func generate(_ fixture: [(name: String, content: String)], reversingFileOrder: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws -> Output {
		let ordered = reversingFileOrder ? Array(fixture.reversed()) : fixture
		var fixtureFiles = [String: String]()
		for (index, file) in ordered.enumerated() {
			fixtureFiles["F\(index)_\(file.name).swift"] = file.content
		}
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles, sourceLocation: sourceLocation)
		let rootIndex = try #require(ordered.firstIndex { $0.name == "Root" }, sourceLocation: sourceLocation)
		return Output(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, rootFile: generatedFiles["F\(rootIndex)_Root+SafeDI.swift"], mockFile: generatedFiles["F\(rootIndex)_Root+SafeDIMock.swift"])
	}

	/// Compares what each probe's mock expression builds with what its production expression builds, from one output.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMockBuildsTheRootsValues(_ output: Output, probes: [DifferentialValueProbe], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let path = DifferentialValuePath(fixtureFiles: output.fixtureFiles, generatedFiles: output.generatedFiles)
		let comparison = try await DifferentialValueOracle.compare(feature: path, knownRight: path, probes: probes, filesToDelete: &filesToDelete)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The mock builds other values than the root for \(difference)\n\(comparison.report)", sourceLocation: sourceLocation)
		}
	}

	private static let counterFile = (name: "Stamps", content: DifferentialValueCreationStamp.counterDeclaration(named: "Stamps"))

	/// `Root`'s lazy `profile` and `Account`'s `profile: Settings`, a variant of the cycle `Settings` → `Account` →
	/// `Settings`, whose `profile: Profile` closes on the root's.
	private static let twoDeclarationsFixture: [(name: String, content: String)] = [
		rootFile,
		accountFile(profileType: "Settings"),
		("Settings", """
		@Instantiable
		public final class Settings: Instantiable {
		    public init(profile: Profile, accountBuilder: Instantiator<Account>) {
		        self.profile = profile
		        self.accountBuilder = accountBuilder
		    }

		    @Instantiated let profile: Profile
		    @Instantiated let accountBuilder: Instantiator<Account>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		profileFile,
		counterFile,
	]

	/// `twoDeclarationsFixture` with `Settings` declaring its builder before `profile`.
	private static let builderFirstFixture: [(name: String, content: String)] = [
		rootFile,
		accountFile(profileType: "Settings"),
		("Settings", """
		@Instantiable
		public final class Settings: Instantiable {
		    public init(accountBuilder: Instantiator<Account>, profile: Profile) {
		        self.accountBuilder = accountBuilder
		        self.profile = profile
		    }

		    @Instantiated let accountBuilder: Instantiator<Account>
		    @Instantiated let profile: Profile
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		profileFile,
		counterFile,
	]

	/// Three declarations of `profile`: the root's `LazilyInstantiated<Profile>`, `Account`'s `Page`, and `Settings`'
	/// `Profile`, which closes on the root's, beneath `Page`, a variant of the cycle `Settings` → `Menu` → `Account` →
	/// `Page` → `Settings`.
	private static let threeDeclarationsFixture: [(name: String, content: String)] = [
		rootFile,
		accountFile(profileType: "Page"),
		("Page", """
		@Instantiable
		public final class Page: Instantiable {
		    public init(settings: Settings) {
		        self.settings = settings
		    }

		    @Instantiated let settings: Settings
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Settings", """
		@Instantiable
		public final class Settings: Instantiable {
		    public init(profile: Profile, menuBuilder: Instantiator<Menu>) {
		        self.profile = profile
		        self.menuBuilder = menuBuilder
		    }

		    @Instantiated let profile: Profile
		    @Instantiated let menuBuilder: Instantiator<Menu>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Menu", """
		@Instantiable
		public final class Menu: Instantiable {
		    public init(account: Account) {
		        self.account = account
		    }

		    @Instantiated let account: Account
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Profile", """
		@Instantiable
		public final class Profile: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Panel", """
		@Instantiable
		public final class Panel: Instantiable {
		    public init(settingsBuilder: Instantiator<Settings>) {
		        self.settingsBuilder = settingsBuilder
		    }

		    @Instantiated let settingsBuilder: Instantiator<Settings>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		counterFile,
	]

	/// `twoDeclarationsFixture` with `Sendable` wrappers: the root's `SendableLazilyInstantiated<Profile>`, whose
	/// builder functions are `@Sendable`, and the cycle `Settings` → `Account` → `Settings` through
	/// `SendableInstantiator`s.
	private static let sendableFixture: [(name: String, content: String)] = [
		("Root", """
		@Instantiable(isRoot: true, generateMock: true)
		public final class Root: Instantiable {
		    public init(profile: SendableLazilyInstantiated<Profile>, account: Account) {
		        self.profile = profile
		        self.account = account
		    }

		    @Instantiated let profile: SendableLazilyInstantiated<Profile>
		    @Instantiated let account: Account
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Account", """
		@Instantiable
		public final class Account: Instantiable, Sendable {
		    public init(profile: Settings) {
		        self.profile = profile
		    }

		    @Instantiated let profile: Settings
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Settings", """
		@Instantiable
		public final class Settings: Instantiable, Sendable {
		    public init(profile: Profile, accountBuilder: SendableInstantiator<Account>) {
		        self.profile = profile
		        self.accountBuilder = accountBuilder
		    }

		    @Instantiated let profile: Profile
		    @Instantiated let accountBuilder: SendableInstantiator<Account>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Profile", """
		@Instantiable
		public final class Profile: Instantiable, Sendable {
		    public init(settingsBuilder: SendableInstantiator<Settings>) {
		        self.settingsBuilder = settingsBuilder
		    }

		    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		counterFile,
	]

	private static let rootFile = (name: "Root", content: """
	@Instantiable(isRoot: true, generateMock: true)
	public final class Root: Instantiable {
	    public init(profile: LazilyInstantiated<Profile>, account: Account) {
	        self.profile = profile
	        self.account = account
	    }

	    @Instantiated let profile: LazilyInstantiated<Profile>
	    @Instantiated let account: Account
	    let differentialValueCreationStamp = Stamps.next()
	}
	""")

	private static func accountFile(profileType: String) -> (name: String, content: String) {
		("Account", """
		@Instantiable
		public final class Account: Instantiable {
		    public init(profile: \(profileType)) {
		        self.profile = profile
		    }

		    @Instantiated let profile: \(profileType)
		    let differentialValueCreationStamp = Stamps.next()
		}
		""")
	}

	private static let profileFile = (name: "Profile", content: """
	@Instantiable
	public final class Profile: Instantiable {
	    public init(settingsBuilder: Instantiator<Settings>) {
	        self.settingsBuilder = settingsBuilder
	    }

	    @Instantiated let settingsBuilder: Instantiator<Settings>
	    let differentialValueCreationStamp = Stamps.next()
	}
	""")
}
