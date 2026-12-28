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

/// The internal mock of a type that generates its dependency tree takes, for each hole type whose places it builds by value
/// in plain code, a closure that takes nothing, which the builder function of each type that instantiates a place calls
/// once per build, as the type's own tree calls the builder its initializer takes, in place of a value per place.
struct SafeDIToolSeamOwnMockBuilderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – a builder per hole type

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsBuilderOncePerBuildOfHolder_whenPlaceIsBeneathInstantiator() async throws {
		// Each `Profile` the instantiator builds calls the builder, as the seam's own tree does.
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let profileBuilder: Instantiator<Profile>"], probes: [
			Self.probe(named: "profiles", building: """
			var profiles: [Profile]? = [service.profileBuilder.instantiate(), service.profileBuilder.instantiate()]
			let whileHeld = LiveUserService.alive - aliveBefore
			let distinct = profiles?[0].userService !== profiles?[1].userService
			profiles = nil
			return withExtendedLifetime(service) { "while held \\(whileHeld), distinct \\(distinct), after \\(LiveUserService.alive - aliveBefore)" }
			"""),
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let profileBuilder: __safeDI_UserServiceCarrier_Profile<__safeDI_Built>

		        public init(profileBuilder: __safeDI_UserServiceCarrier_Profile<__safeDI_Built>) {
		            self.profileBuilder = profileBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(profileBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope(__safeDI_builder))
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		            .init(userService: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_profileBuilder(up: __safeDI_UserServiceCarrier_Profile<any UserService>) -> Profile {
		            let userService: any UserService = up.userService()
		            return Profile(userService: userService)
		        }
		        let profileBuilder = Instantiator<Profile> {
		            __safeDI_profileBuilder(up: __safeDI_userServiceBuilder.profileBuilder)
		        }
		        self.init(profileBuilder: profileBuilder)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_79F1716338ED155B {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profileBuilder: ((any UserService) -> Profile)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profileBuilder: profileBuilder
		            )
		        }

		        var profileBuilder: ((any UserService) -> Profile)? { __safeDI_storage.profileBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profileBuilder: ((any UserService) -> Profile)?
		            ) {
		                self.profileBuilder = profileBuilder
		            }

		            let profileBuilder: ((any UserService) -> Profile)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userService: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_profileBuilder(safeDIBuilder: ((any UserService) -> Profile)?) -> Profile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Profile(userService: userService) }
		        }
		        let profileBuilder = Instantiator<Profile> {
		            __safeDI_profileBuilder(safeDIBuilder: safeDIOverrides.profileBuilder)
		        }
		        return Service(profileBuilder: profileBuilder)
		    }
		}
		#endif
		"""])
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("referenceProfiles()"), DifferentialValueProbe("mockProfiles()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			// The seam's own tree: two values while both profiles live, none once they are gone. The base's mock shares its one
			// flat value: while held 1, distinct false, after 1.
			#expect(description == """
			probe referenceProfiles()
			String "while held 2, distinct true, after 0"
			probe mockProfiles()
			String "while held 2, distinct true, after 0"

			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesOneBuilderForTwoPlacesOfOneHoleType_whenPlacesHaveTwoLabels() async throws {
		// `Profile`'s `userService` and `Settings`' `service` are one hole type: one builder, called once for each.
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let profile: Profile", "@Instantiated public let settings: Settings"], probes: [
			Self.probe(named: "places", building: """
			let distinct = service.profile.userService !== service.settings.service
			return withExtendedLifetime(service) { "alive \\(LiveUserService.alive - aliveBefore), distinct \\(distinct)" }
			"""),
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let profile: __safeDI_UserServiceCarrier_Profile<__safeDI_Built>
		        public let settings: (Profile) -> __safeDI_UserServiceCarrier_Settings<__safeDI_Built>

		        public init(profile: __safeDI_UserServiceCarrier_Profile<__safeDI_Built>, settings: @escaping (Profile) -> __safeDI_UserServiceCarrier_Settings<__safeDI_Built>) {
		            self.profile = profile
		            self.settings = settings
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		        public let service: () -> __safeDI_Built

		        public init(service: @escaping () -> __safeDI_Built) {
		            self.service = service
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(profile: __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope(__safeDI_builder), settings: { _ in __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		            .init(userService: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		            .init(service: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_profile(up: __safeDI_UserServiceCarrier_Profile<any UserService>) -> Profile {
		            let userService: any UserService = up.userService()
		            return Profile(userService: userService)
		        }
		        let profile: Profile = __safeDI_profile(up: __safeDI_userServiceBuilder.profile)
		        @inline(never) func __safeDI_settings(up: __safeDI_UserServiceCarrier_Settings<any UserService>) -> Settings {
		            let service: any UserService = up.service()
		            return Settings(service: service)
		        }
		        let settings: Settings = __safeDI_settings(up: __safeDI_userServiceBuilder.settings(profile))
		        self.init(profile: profile, settings: settings)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_9DAF19CCFAEAD170 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: ((any UserService) -> Profile)? = nil,
		            settings: ((any UserService) -> Settings)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile,
		                settings: settings
		            )
		        }

		        var profile: ((any UserService) -> Profile)? { __safeDI_storage.profile }
		        var settings: ((any UserService) -> Settings)? { __safeDI_storage.settings }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: ((any UserService) -> Profile)?,
		                settings: ((any UserService) -> Settings)?
		            ) {
		                self.profile = profile
		                self.settings = settings
		            }

		            let profile: ((any UserService) -> Profile)?
		            let settings: ((any UserService) -> Settings)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userService: () -> any UserService = { userServiceBuilder() }
		        let __safeDI_service: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_profile(safeDIBuilder: ((any UserService) -> Profile)?) -> Profile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Profile(userService: userService) }
		        }
		        let profile: Profile = __safeDI_profile(safeDIBuilder: safeDIOverrides.profile)
		        func __safeDI_settings(safeDIBuilder: ((any UserService) -> Settings)?) -> Settings {
		            let service = __safeDI_service()
		            return if let safeDIBuilder { safeDIBuilder(service) } else { Settings(service: service) }
		        }
		        let settings: Settings = __safeDI_settings(safeDIBuilder: safeDIOverrides.settings)
		        return Service(profile: profile, settings: settings)
		    }
		}
		#endif
		"""])
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("referencePlaces()"), DifferentialValueProbe("mockPlaces()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == """
			probe referencePlaces()
			String "alive 2, distinct true"
			probe mockPlaces()
			String "alive 2, distinct true"

			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderForPlaceOfInnerSeamItBuildsInline_whenInnerSeamIsInAnotherModule() async throws {
		// `Inner`, a seam of module `Core`, holds the place; `Service` builds it inline in its mock, which takes the builder.
		// `Service`'s own initializers take `Inner`'s enum, which the seam's tree hands up, and are unchanged.
		let modules = [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContent: [
				"""
				import SafeDI

				public protocol UserService: AnyObject {}

				@Instantiable(generateDependencyTree: true)
				public final class Inner: Instantiable {
				    public init(userService: any UserService) {
				        self.userService = userService
				    }

				    @Instantiated public let userService: any UserService
				}
				""",
			]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import Core
				import SafeDI

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(inner: Inner) {
				        self.inner = inner
				    }

				    @Instantiated public let inner: Inner
				}
				""",
			], dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Core"]?.generatedFiles == ["Core.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Inner {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        let userService: any UserService = __safeDI_userServiceBuilder.userService()
		        self.init(userService: userService)
		    }
		}

		public typealias __safeDI_Core_Inner = Inner

		extension Inner {
		    public enum __safeDI_Inner_77377260EC17D5BB {}
		}
		"""])
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let inner: __safeDI_Core_Inner.__safeDI_UserServiceCarrier<__safeDI_Built>

		        public init(inner: __safeDI_Core_Inner.__safeDI_UserServiceCarrier<__safeDI_Built>) {
		            self.inner = inner
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_inner(up: __safeDI_Core_Inner.__safeDI_UserServiceCarrier<any UserService>) -> Inner {
		            _ = Inner.__safeDI_Inner_77377260EC17D5BB.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Inner(__safeDI_userServiceBuilder: up)
		        }
		        let inner: Inner = __safeDI_inner(up: __safeDI_userServiceBuilder.inner)
		        self.init(inner: inner)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_06307680A837C431 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            inner: ((any UserService) -> Inner)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                inner: inner
		            )
		        }

		        var inner: ((any UserService) -> Inner)? { __safeDI_storage.inner }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                inner: ((any UserService) -> Inner)?
		            ) {
		                self.inner = inner
		            }

		            let inner: ((any UserService) -> Inner)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userService: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_inner(safeDIBuilder: ((any UserService) -> Inner)?) -> Inner {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Inner(userService: userService) }
		        }
		        let inner: Inner = __safeDI_inner(safeDIBuilder: safeDIOverrides.inner)
		        return Service(inner: inner)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_labelsBuilderByFulfillingAndReturnedTypes_whenPlaceIsErasedToAnotherType() async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import SafeDI

				public protocol UserService: AnyObject {}

				public struct AnyUserService {
				    public init(_ userService: any UserService) {
				        self.userService = userService
				    }

				    public let userService: any UserService
				}

				@Instantiable
				public final class Profile: Instantiable {
				    public init(userService: AnyUserService) {
				        self.userService = userService
				    }

				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) public let userService: AnyUserService
				}

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(profile: Profile) {
				        self.profile = profile
				    }

				    @Instantiated public let profile: Profile
				}
				""",
			]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_DefaultUserService_AnyUserServiceBuilt = AnyUserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DefaultUserService_AnyUserServiceCarrier<__safeDI_Built> {
		        public let profile: __safeDI_DefaultUserService_AnyUserServiceCarrier_Profile<__safeDI_Built>

		        public init(profile: __safeDI_DefaultUserService_AnyUserServiceCarrier_Profile<__safeDI_Built>) {
		            self.profile = profile
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DefaultUserService_AnyUserServiceCarrier_Profile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_defaultUserService_AnyUserServiceBuilder: __safeDI_DefaultUserService_AnyUserServiceCarrier<__safeDI_DefaultUserService_AnyUserServiceBuilt>) {
		        @inline(never) func __safeDI_profile(up: __safeDI_DefaultUserService_AnyUserServiceCarrier_Profile<AnyUserService>) -> Profile {
		            let userService: AnyUserService = up.userService()
		            return Profile(userService: userService)
		        }
		        let profile: Profile = __safeDI_profile(up: __safeDI_defaultUserService_AnyUserServiceBuilder.profile)
		        self.init(profile: profile)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_D28D8BD236A9880E {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: ((AnyUserService) -> Profile)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile
		            )
		        }

		        var profile: ((AnyUserService) -> Profile)? { __safeDI_storage.profile }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: ((AnyUserService) -> Profile)?
		            ) {
		                self.profile = profile
		            }

		            let profile: ((AnyUserService) -> Profile)?
		        }
		    }

		    static func mock(
		        defaultUserService_AnyUserServiceBuilder: @escaping () -> AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userService: () -> AnyUserService = { defaultUserService_AnyUserServiceBuilder() }
		        func __safeDI_profile(safeDIBuilder: ((AnyUserService) -> Profile)?) -> Profile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Profile(userService: userService) }
		        }
		        let profile: Profile = __safeDI_profile(safeDIBuilder: safeDIOverrides.profile)
		        return Service(profile: profile)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsPlaceInsideEachHoldersFunction_whenTwoSiblingsInstantiatePlaceUnderOneLabel() async throws {
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let settings: Settings", "@Instantiated public let account: Account"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let settings: __safeDI_UserServiceCarrier_Settings<__safeDI_Built>
		        public let account: (Settings) -> __safeDI_UserServiceCarrier_Account<__safeDI_Built>

		        public init(settings: __safeDI_UserServiceCarrier_Settings<__safeDI_Built>, account: @escaping (Settings) -> __safeDI_UserServiceCarrier_Account<__safeDI_Built>) {
		            self.settings = settings
		            self.account = account
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		        public let service: () -> __safeDI_Built

		        public init(service: @escaping () -> __safeDI_Built) {
		            self.service = service
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Account<__safeDI_Built> {
		        public let service: () -> __safeDI_Built

		        public init(service: @escaping () -> __safeDI_Built) {
		            self.service = service
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(settings: __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope(__safeDI_builder), account: { _ in __safeDI_noScope_Service_SafeDICarrierScope_UserService_Account_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		            .init(service: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Account_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Account<__safeDI_Built> {
		            .init(service: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_settings(up: __safeDI_UserServiceCarrier_Settings<any UserService>) -> Settings {
		            let service: any UserService = up.service()
		            return Settings(service: service)
		        }
		        let settings: Settings = __safeDI_settings(up: __safeDI_userServiceBuilder.settings)
		        @inline(never) func __safeDI_account(up: __safeDI_UserServiceCarrier_Account<any UserService>) -> Account {
		            let service: any UserService = up.service()
		            return Account(service: service)
		        }
		        let account: Account = __safeDI_account(up: __safeDI_userServiceBuilder.account(settings))
		        self.init(settings: settings, account: account)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_45092E15AA7ABD88 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            settings: ((any UserService) -> Settings)? = nil,
		            account: ((any UserService) -> Account)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                settings: settings,
		                account: account
		            )
		        }

		        var settings: ((any UserService) -> Settings)? { __safeDI_storage.settings }
		        var account: ((any UserService) -> Account)? { __safeDI_storage.account }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                settings: ((any UserService) -> Settings)?,
		                account: ((any UserService) -> Account)?
		            ) {
		                self.settings = settings
		                self.account = account
		            }

		            let settings: ((any UserService) -> Settings)?
		            let account: ((any UserService) -> Account)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_service: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_settings(safeDIBuilder: ((any UserService) -> Settings)?) -> Settings {
		            let service = __safeDI_service()
		            return if let safeDIBuilder { safeDIBuilder(service) } else { Settings(service: service) }
		        }
		        let settings: Settings = __safeDI_settings(safeDIBuilder: safeDIOverrides.settings)
		        func __safeDI_account(safeDIBuilder: ((any UserService) -> Account)?) -> Account {
		            let service = __safeDI_service()
		            return if let safeDIBuilder { safeDIBuilder(service) } else { Account(service: service) }
		        }
		        let account: Account = __safeDI_account(safeDIBuilder: safeDIOverrides.account)
		        return Service(settings: settings, account: account)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsReceiverParameterAndHolderBuilderValue_whenPlaceSharesLabelWithReceiveThatStaysParameter() async throws {
		// `Settings` instantiates `service`, a place; `Reader` receives `service` of another type, which the mock takes as a
		// parameter: the receiver reads the parameter, the holder its own binding.
		let modules = Self.serviceModule(
			serviceDeclarations: ["@Instantiated public let settings: Settings", "@Instantiated public let reader: Reader"],
			extraDeclarations: [
				"""
				public final class Clock {
				    public init() {}
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(service: Clock) {
				        self.service = service
				    }

				    @Received public let service: Clock
				}
				""",
			],
			probes: [
				"""
				func mockReceiverAndHolder() -> String {
				    let aliveBefore = LiveUserService.alive
				    let clock = Clock()
				    let service = Service.mock(service: clock, userServiceBuilder: { LiveUserService() })
				    return withExtendedLifetime(service) { "alive \\(LiveUserService.alive - aliveBefore), receiver holds argument \\(service.reader.service === clock)" }
				}
				""",
			],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let settings: (LazilyInstantiated<Clock>, Reader) -> __safeDI_UserServiceCarrier_Settings<__safeDI_Built>

		        public init(settings: @escaping (LazilyInstantiated<Clock>, Reader) -> __safeDI_UserServiceCarrier_Settings<__safeDI_Built>) {
		            self.settings = settings
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		        public let service: () -> __safeDI_Built

		        public init(service: @escaping () -> __safeDI_Built) {
		            self.service = service
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(service: Clock, userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(settings: { _, _ in __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		            .init(service: { __safeDI_builder() })
		        }
		        self.init(__safeDI_service: service, __safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_service __safeDI_service_: @autoclosure @escaping () -> Clock, __safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        let service = LazilyInstantiated<Clock>(__safeDI_service_)
		        let reader = Reader(service: service.instance)
		        @inline(never) func __safeDI_settings(up: __safeDI_UserServiceCarrier_Settings<any UserService>) -> Settings {
		            let service: any UserService = up.service()
		            return Settings(service: service)
		        }
		        let settings: Settings = __safeDI_settings(up: __safeDI_userServiceBuilder.settings(service, reader))
		        self.init(settings: settings, reader: reader)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_967B238748E4B542 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            settings: ((any UserService) -> Settings)? = nil,
		            reader: ((Clock) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                settings: settings,
		                reader: reader
		            )
		        }

		        var settings: ((any UserService) -> Settings)? { __safeDI_storage.settings }
		        var reader: ((Clock) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                settings: ((any UserService) -> Settings)?,
		                reader: ((Clock) -> Reader)?
		            ) {
		                self.settings = settings
		                self.reader = reader
		            }

		            let settings: ((any UserService) -> Settings)?
		            let reader: ((Clock) -> Reader)?
		        }
		    }

		    static func mock(
		        service: Clock,
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_service: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_settings(safeDIBuilder: ((any UserService) -> Settings)?) -> Settings {
		            let service = __safeDI_service()
		            return if let safeDIBuilder { safeDIBuilder(service) } else { Settings(service: service) }
		        }
		        let settings: Settings = __safeDI_settings(safeDIBuilder: safeDIOverrides.settings)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(service) } else { Reader(service: service) }
		        return Service(settings: settings, reader: reader)
		    }
		}
		#endif
		"""])
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("mockReceiverAndHolder()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == "probe mockReceiverAndHolder()\nString \"alive 1, receiver holds argument true\"\n")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsBuilderByNameApart_whenSeamsOwnPropertyIsLabeledLikeBuilder() async throws {
		// `Service` instantiates `userServiceBuilder`, whose binding would hide the builder `mock()` takes under that label.
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let userServiceBuilder: Instantiator<Analytics>", "@Instantiated public let profile: Profile"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let profile: (Instantiator<Analytics>) -> __safeDI_UserServiceCarrier_Profile<__safeDI_Built>

		        public init(profile: @escaping (Instantiator<Analytics>) -> __safeDI_UserServiceCarrier_Profile<__safeDI_Built>) {
		            self.profile = profile
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(profile: { _ in __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		            .init(userService: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder __safeDI_userServiceBuilder_: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_userServiceBuilder() -> Analytics {
		            Analytics()
		        }
		        let userServiceBuilder = Instantiator<Analytics>(__safeDI_userServiceBuilder)
		        @inline(never) func __safeDI_profile(up: __safeDI_UserServiceCarrier_Profile<any UserService>) -> Profile {
		            let userService: any UserService = up.userService()
		            return Profile(userService: userService)
		        }
		        let profile: Profile = __safeDI_profile(up: __safeDI_userServiceBuilder_.profile(userServiceBuilder))
		        self.init(userServiceBuilder: userServiceBuilder, profile: profile)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_6EDAAF66DCE9D331 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            userServiceBuilder: (() -> Analytics)? = nil,
		            profile: ((any UserService) -> Profile)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                userServiceBuilder: userServiceBuilder,
		                profile: profile
		            )
		        }

		        var userServiceBuilder: (() -> Analytics)? { __safeDI_storage.userServiceBuilder }
		        var profile: ((any UserService) -> Profile)? { __safeDI_storage.profile }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                userServiceBuilder: (() -> Analytics)?,
		                profile: ((any UserService) -> Profile)?
		            ) {
		                self.userServiceBuilder = userServiceBuilder
		                self.profile = profile
		            }

		            let userServiceBuilder: (() -> Analytics)?
		            let profile: ((any UserService) -> Profile)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userServiceBuilder_ = userServiceBuilder
		        let __safeDI_userService: () -> any UserService = { __safeDI_userServiceBuilder_() }
		        func __safeDI_userServiceBuilder(safeDIBuilder: (() -> Analytics)?) -> Analytics {
		            if let safeDIBuilder { safeDIBuilder() } else { Analytics() }
		        }
		        let userServiceBuilder = Instantiator<Analytics> {
		            __safeDI_userServiceBuilder(safeDIBuilder: safeDIOverrides.userServiceBuilder)
		        }
		        func __safeDI_profile(safeDIBuilder: ((any UserService) -> Profile)?) -> Profile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Profile(userService: userService) }
		        }
		        let profile: Profile = __safeDI_profile(safeDIBuilder: safeDIOverrides.profile)
		        return Service(userServiceBuilder: userServiceBuilder, profile: profile)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsBuilderByNameApart_whenHolderDeclaresPropertyLabeledLikeBuilder() async throws {
		// `Badge` instantiates `userServiceBuilder` beside its place, so a call of the builder by its label inside `Badge`'s
		// function would name the local before its declaration.
		let modules = Self.serviceModule(
			serviceDeclarations: ["@Instantiated public let badge: Badge"],
			extraDeclarations: [
				"""
				@Instantiable
				public final class Badge: Instantiable {
				    public init(userService: any UserService, userServiceBuilder: Instantiator<Analytics>) {
				        self.userService = userService
				        self.userServiceBuilder = userServiceBuilder
				    }

				    @Instantiated public let userService: any UserService
				    @Instantiated public let userServiceBuilder: Instantiator<Analytics>
				}
				""",
			],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let badge: __safeDI_UserServiceCarrier_Badge<__safeDI_Built>

		        public init(badge: __safeDI_UserServiceCarrier_Badge<__safeDI_Built>) {
		            self.badge = badge
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Badge<__safeDI_Built> {
		        public let userService: (Instantiator<Analytics>) -> __safeDI_Built

		        public init(userService: @escaping (Instantiator<Analytics>) -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(badge: __safeDI_noScope_Service_SafeDICarrierScope_UserService_Badge_Scope(__safeDI_builder))
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Badge_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Badge<__safeDI_Built> {
		            .init(userService: { _ in __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder __safeDI_userServiceBuilder_: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_userServiceBuilder() -> Analytics {
		            Analytics()
		        }
		        @inline(never) func __safeDI_badge(up: __safeDI_UserServiceCarrier_Badge<any UserService>) -> Badge {
		            let userServiceBuilder = Instantiator<Analytics>(__safeDI_userServiceBuilder)
		            let userService: any UserService = up.userService(userServiceBuilder)
		            return Badge(userService: userService, userServiceBuilder: userServiceBuilder)
		        }
		        let badge: Badge = __safeDI_badge(up: __safeDI_userServiceBuilder_.badge)
		        self.init(badge: badge)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_DB810E1656283777 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            badge: Badge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                badge: badge
		            )
		        }

		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                badge: Badge.SafeDIMockConfiguration
		            ) {
		                self.badge = badge
		            }

		            let badge: Badge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userServiceBuilder_ = userServiceBuilder
		        let __safeDI_userService: () -> any UserService = { __safeDI_userServiceBuilder_() }
		        func __safeDI_userServiceBuilder(safeDIBuilder: (() -> Analytics)?) -> Analytics {
		            if let safeDIBuilder { safeDIBuilder() } else { Analytics() }
		        }
		        func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            let userService = __safeDI_userService()
		            let userServiceBuilder = Instantiator<Analytics> {
		                __safeDI_userServiceBuilder(safeDIBuilder: safeDIOverrides.userServiceBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(userService, userServiceBuilder) } else { Badge(userService: userService, userServiceBuilder: userServiceBuilder) }
		        }
		        let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		        return Service(badge: badge)
		    }
		}
		#endif

		#if DEBUG
		extension Badge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            userServiceBuilder: (() -> Analytics)? = nil,
		            _ safeDIBuilder: ((any UserService, Instantiator<Analytics>) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                userServiceBuilder: userServiceBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var userServiceBuilder: (() -> Analytics)? { __safeDI_storage.userServiceBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any UserService, Instantiator<Analytics>) -> Badge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                userServiceBuilder: (() -> Analytics)?,
		                safeDIBuilder: ((any UserService, Instantiator<Analytics>) -> Badge)?
		            ) {
		                self.userServiceBuilder = userServiceBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let userServiceBuilder: (() -> Analytics)?
		            let safeDIBuilder: ((any UserService, Instantiator<Analytics>) -> Badge)?
		        }
		    }
		}
		#endif

		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesBuilderLabelApart_whenSeamsInitializerTakesDefaultValuedParameterLabeledLikeBuilder() async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import SafeDI

				public protocol Analytics: AnyObject {}

				public final class AnalyticsBuilder: Sendable {
				    public static let shared = AnalyticsBuilder()
				}

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(analytics: any Analytics, analyticsBuilder: AnalyticsBuilder = .shared) {
				        self.analytics = analytics
				        self.analyticsBuilder = analyticsBuilder
				    }

				    @Instantiated public let analytics: any Analytics
				    public let analyticsBuilder: AnalyticsBuilder
				}
				""",
			]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_AnalyticsBuilt = any Analytics

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_AnalyticsCarrier<__safeDI_Built> {
		        public let analytics: () -> __safeDI_Built

		        public init(analytics: @escaping () -> __safeDI_Built) {
		            self.analytics = analytics
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_analyticsBuilder: __safeDI_AnalyticsCarrier<__safeDI_AnalyticsBuilt>) {
		        let analytics: any Analytics = __safeDI_analyticsBuilder.analytics()
		        self.init(analytics: analytics)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_C55F6AE0B5E31BD6 {}
		}

		#if DEBUG
		extension Service {
		    static func mock(
		        analyticsBuilder: AnalyticsBuilder = .shared,
		        analyticsBuilder_: @escaping () -> any Analytics
		    ) -> Service {
		        let analytics: any Analytics = analyticsBuilder_()
		        return Service(analytics: analytics, analyticsBuilder: analyticsBuilder)
		    }
		}
		#endif
		"""])
	}

	// MARK: Tests – a builder per hole type for every kind of place

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderForPlace_whenPlaceIsHeldLazily() async throws {
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let userService: LazilyInstantiated<any UserService>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(userService: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        let userService = LazilyInstantiated<any UserService> { __safeDI_userServiceBuilder.userService() }
		        self.init(userService: userService)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_3AB0D4BFE5B82066 {}
		}

		#if DEBUG
		extension Service {
		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService
		    ) -> Service {
		        let userService = LazilyInstantiated<any UserService>(userServiceBuilder)
		        return Service(userService: userService)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesSendableBuilderForPlace_whenPlaceIsBuiltInSendableFunction() async throws {
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let profileBuilder: SendableInstantiator<SendableProfile>"], extraDeclarations: [Self.sendableProfile])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_SendableProfile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceSendableCarrier<__safeDI_Built>: Sendable {
		        public let profileBuilder: @Sendable () -> __safeDI_UserServiceCarrier_SendableProfile<__safeDI_Built>

		        public init(profileBuilder: @escaping @Sendable () -> __safeDI_UserServiceCarrier_SendableProfile<__safeDI_Built>) {
		            self.profileBuilder = profileBuilder
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceSendableBuilder: @escaping @Sendable () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDISendableCarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceSendableCarrier<__safeDI_Built> {
		            .init(profileBuilder: { __safeDI_noScope_Service_SafeDICarrierScope_UserService_SendableProfile_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_SendableProfile_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_SendableProfile<__safeDI_Built> {
		            .init(userService: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceSendableBuilder: __safeDI_noScope_Service_SafeDISendableCarrierScope_UserService(userServiceSendableBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceSendableBuilder: __safeDI_UserServiceSendableCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) @Sendable nonisolated func __safeDI_profileBuilder(up: __safeDI_UserServiceCarrier_SendableProfile<any UserService>) -> SendableProfile {
		            let userService: any UserService = up.userService()
		            return SendableProfile(userService: userService)
		        }
		        let profileBuilder = SendableInstantiator<SendableProfile> {
		            __safeDI_profileBuilder(up: __safeDI_userServiceSendableBuilder.profileBuilder())
		        }
		        self.init(profileBuilder: profileBuilder)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_485D33F3AB457FEA {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profileBuilder: (@Sendable (any UserService) -> SendableProfile)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profileBuilder: profileBuilder
		            )
		        }

		        var profileBuilder: (@Sendable (any UserService) -> SendableProfile)? { __safeDI_storage.profileBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                profileBuilder: (@Sendable (any UserService) -> SendableProfile)?
		            ) {
		                self.profileBuilder = profileBuilder
		            }

		            let profileBuilder: (@Sendable (any UserService) -> SendableProfile)?
		        }
		    }

		    static func mock(
		        userServiceSendableBuilder: @escaping @Sendable () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userService: @Sendable () -> any UserService = { userServiceSendableBuilder() }
		        @Sendable nonisolated func __safeDI_profileBuilder(safeDIBuilder: ((any UserService) -> SendableProfile)?) -> SendableProfile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { SendableProfile(userService: userService) }
		        }
		        let __safeDI_profileBuilder__overrides = safeDIOverrides.profileBuilder
		        let profileBuilder = SendableInstantiator<SendableProfile> {
		            __safeDI_profileBuilder(safeDIBuilder: __safeDI_profileBuilder__overrides)
		        }
		        return Service(profileBuilder: profileBuilder)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderThatTakesNothingForPlace_whenPlaceIsErasedInstantiatorThatForwardsNothing() async throws {
		// An erased instantiator that forwards nothing is built from the builder, which each instantiation calls; the mock
		// takes the builder the seam's readable initializer takes, `() -> any UserService`, as a plain place's.
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated(fulfilledByType: \"DefaultUserService\") public let userServiceBuilder: ErasedInstantiator<(), any UserService>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_DefaultUserService_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DefaultUserService_UserServiceCarrier<__safeDI_Built> {
		        public let userServiceBuilder: () -> ErasedInstantiator<(), __safeDI_Built>.Builder

		        public init(userServiceBuilder: @escaping () -> ErasedInstantiator<(), __safeDI_Built>.Builder) {
		            self.userServiceBuilder = userServiceBuilder
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(defaultUserService_UserServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_DefaultUserService_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_DefaultUserService_UserServiceCarrier<__safeDI_Built> {
		            .init(userServiceBuilder: { { _ in __safeDI_builder() } })
		        }
		        self.init(__safeDI_defaultUserService_UserServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_DefaultUserService_UserService(defaultUserService_UserServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_defaultUserService_UserServiceBuilder: __safeDI_DefaultUserService_UserServiceCarrier<__safeDI_DefaultUserService_UserServiceBuilt>) {
		        let userServiceBuilder = ErasedInstantiator<(), any UserService>(__safeDI_defaultUserService_UserServiceBuilder.userServiceBuilder())
		        self.init(userServiceBuilder: userServiceBuilder)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_E84EC0855E29A8F5 {}
		}

		#if DEBUG
		extension Service {
		    static func mock(
		        defaultUserService_UserServiceBuilder: @escaping () -> any UserService
		    ) -> Service {
		        let userServiceBuilder = ErasedInstantiator<(), any UserService>(defaultUserService_UserServiceBuilder)
		        return Service(userServiceBuilder: userServiceBuilder)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_listsBuilderAmongReceivedParametersByLabel_whenMockTakesReceivedParametersOnEitherSideOfIt() async throws {
		// `Reader` receives `alarm` and `zone`, which the mock takes as parameters: the builder is listed between them, as an
		// internal mock lists a builder it passes up to another module's public mock among the received parameters.
		let modules = Self.serviceModule(
			serviceDeclarations: ["@Instantiated public let settings: Settings", "@Instantiated public let reader: Reader"],
			extraDeclarations: [
				"""
				public final class Clock {
				    public init() {}
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(alarm: Clock, zone: Clock) {
				        self.alarm = alarm
				        self.zone = zone
				    }

				    @Received public let alarm: Clock
				    @Received public let zone: Clock
				}
				""",
			],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let settings: (LazilyInstantiated<Clock>, LazilyInstantiated<Clock>, Reader) -> __safeDI_UserServiceCarrier_Settings<__safeDI_Built>

		        public init(settings: @escaping (LazilyInstantiated<Clock>, LazilyInstantiated<Clock>, Reader) -> __safeDI_UserServiceCarrier_Settings<__safeDI_Built>) {
		            self.settings = settings
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		        public let service: () -> __safeDI_Built

		        public init(service: @escaping () -> __safeDI_Built) {
		            self.service = service
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(alarm: Clock, zone: Clock, userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(settings: { _, _, _ in __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Settings_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Settings<__safeDI_Built> {
		            .init(service: { __safeDI_builder() })
		        }
		        self.init(__safeDI_alarm: alarm, __safeDI_zone: zone, __safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_alarm: @autoclosure @escaping () -> Clock, __safeDI_zone: @autoclosure @escaping () -> Clock, __safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        let alarm = LazilyInstantiated<Clock>(__safeDI_alarm)
		        let zone = LazilyInstantiated<Clock>(__safeDI_zone)
		        let reader = Reader(alarm: alarm.instance, zone: zone.instance)
		        @inline(never) func __safeDI_settings(up: __safeDI_UserServiceCarrier_Settings<any UserService>) -> Settings {
		            let service: any UserService = up.service()
		            return Settings(service: service)
		        }
		        let settings: Settings = __safeDI_settings(up: __safeDI_userServiceBuilder.settings(alarm, zone, reader))
		        self.init(settings: settings, reader: reader)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_E238099AFDA48E66 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            settings: ((any UserService) -> Settings)? = nil,
		            reader: ((Clock, Clock) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                settings: settings,
		                reader: reader
		            )
		        }

		        var settings: ((any UserService) -> Settings)? { __safeDI_storage.settings }
		        var reader: ((Clock, Clock) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                settings: ((any UserService) -> Settings)?,
		                reader: ((Clock, Clock) -> Reader)?
		            ) {
		                self.settings = settings
		                self.reader = reader
		            }

		            let settings: ((any UserService) -> Settings)?
		            let reader: ((Clock, Clock) -> Reader)?
		        }
		    }

		    static func mock(
		        alarm: Clock,
		        userServiceBuilder: @escaping () -> any UserService,
		        zone: Clock,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_service: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_settings(safeDIBuilder: ((any UserService) -> Settings)?) -> Settings {
		            let service = __safeDI_service()
		            return if let safeDIBuilder { safeDIBuilder(service) } else { Settings(service: service) }
		        }
		        let settings: Settings = __safeDI_settings(safeDIBuilder: safeDIOverrides.settings)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(alarm, zone) } else { Reader(alarm: alarm, zone: zone) }
		        return Service(settings: settings, reader: reader)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesWrappersBuilderForPlace_whenPlaceIsInstantiatorThatForwardsValue() async throws {
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated(fulfilledByType: \"DefaultUserService\") public let userServiceBuilder: ErasedInstantiator<String, any UserService>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_DefaultUserService_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DefaultUserService_UserServiceCarrier<__safeDI_Built> {
		        public let userServiceBuilder: () -> ErasedInstantiator<String, __safeDI_Built>.Builder

		        public init(userServiceBuilder: @escaping () -> ErasedInstantiator<String, __safeDI_Built>.Builder) {
		            self.userServiceBuilder = userServiceBuilder
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(defaultUserService_UserServiceBuilder: @escaping ErasedInstantiator<String, any UserService>.Builder) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_DefaultUserService_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping ErasedInstantiator<String, __safeDI_Built>.Builder) -> __safeDI_Feature_Service.__safeDI_DefaultUserService_UserServiceCarrier<__safeDI_Built> {
		            .init(userServiceBuilder: { __safeDI_builder })
		        }
		        self.init(__safeDI_defaultUserService_UserServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_DefaultUserService_UserService(defaultUserService_UserServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_defaultUserService_UserServiceBuilder: __safeDI_DefaultUserService_UserServiceCarrier<__safeDI_DefaultUserService_UserServiceBuilt>) {
		        let userServiceBuilder = ErasedInstantiator<String, any UserService>(__safeDI_defaultUserService_UserServiceBuilder.userServiceBuilder())
		        self.init(userServiceBuilder: userServiceBuilder)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_0443A595CDD4796A {}
		}

		#if DEBUG
		extension Service {
		    static func mock(
		        defaultUserService_UserServiceBuilder: @escaping ErasedInstantiator<String, any UserService>.Builder
		    ) -> Service {
		        let userServiceBuilder = ErasedInstantiator<String, any UserService>(defaultUserService_UserServiceBuilder)
		        return Service(userServiceBuilder: userServiceBuilder)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesCalledMocksReadableBuilder_whenPlaceIsReachedThroughCallOfAnotherModulesPublicMock() async throws {
		// `Panel`, another module's public mock, holds a place of `UserService`, which `Feature` cannot fill: `Service`'s
		// mock passes it up, taking the builder a person writes, as the seam's readable initializer does.
		let modules = [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContent: [
				"""
				import SafeDI

				public protocol UserService: AnyObject {}

				@Instantiable(generateDependencyTree: true, generateMock: .public)
				public final class Panel: Instantiable {
				    init(userService: any UserService) {
				        self.userService = userService
				    }

				    @Instantiated public let userService: any UserService
				}
				""",
			]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import Core
				import SafeDI

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated public let panel: Panel
				}
				""",
			], dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Core"]?.generatedFiles == ["Core.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Panel {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        let userService: any UserService = __safeDI_userServiceBuilder.userService()
		        self.init(userService: userService)
		    }
		}

		public typealias __safeDI_Core_Panel = Panel

		extension Panel {
		    public enum __safeDI_Panel_7286E80DE81EE22D {}
		}

		#if DEBUG
		extension Panel {
		    nonisolated public enum SafeDIMockScope_UserService {
		        nonisolated public struct userService_Values {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let userService: (userService_Values) -> __safeDI_Built

		            public init(userService: @escaping (userService_Values) -> __safeDI_Built) {
		                self.userService = userService
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(userService: { _ in __safeDI_builder() })
		            }
		        }
		    }

		    public static func mock(
		        userServiceBuilder: @escaping () -> any UserService
		    ) -> Panel {
		        Panel.__safeDI_mock(userServiceBuilder: .init(__safeDI_noScope: userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        userServiceBuilder __safeDI_userServiceBuilder: Panel.SafeDIMockScope_UserService.__safeDI_Builder<any UserService>
		    ) -> Panel {
		        let userService: any UserService = __safeDI_userServiceBuilder.userService(SafeDIMockScope_UserService.userService_Values())
		        return Panel(userService: userService)
		    }
		}

		extension Panel {
		    public enum __safeDI_Panel_mock_F6067D88F054320F {}
		}
		#endif
		"""])
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let panel: __safeDI_Core_Panel.__safeDI_UserServiceCarrier<__safeDI_Built>

		        public init(panel: __safeDI_Core_Panel.__safeDI_UserServiceCarrier<__safeDI_Built>) {
		            self.panel = panel
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_panel(up: __safeDI_Core_Panel.__safeDI_UserServiceCarrier<any UserService>) -> Panel {
		            _ = Panel.__safeDI_Panel_7286E80DE81EE22D.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_userServiceBuilder: up)
		        }
		        let panel: Panel = __safeDI_panel(up: __safeDI_userServiceBuilder.panel)
		        self.init(panel: panel)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_EEAA918C876264F3 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: ((@escaping () -> any UserService) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel
		            )
		        }

		        var panel: ((@escaping () -> any UserService) -> Panel)? { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: ((@escaping () -> any UserService) -> Panel)?
		            ) {
		                self.panel = panel
		            }

		            let panel: ((@escaping () -> any UserService) -> Panel)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userServiceBuilder = userServiceBuilder
		        func __safeDI_panel(safeDIBuilder: ((@escaping () -> any UserService) -> Panel)?) -> Panel {
		            _ = Panel.__safeDI_Panel_mock_F6067D88F054320F.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(__safeDI_userServiceBuilder) } else { Panel.__safeDI_mock(userServiceBuilder: .init(__safeDI_noScope: __safeDI_userServiceBuilder)) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIBuilder: safeDIOverrides.panel)
		        return Service(panel: panel)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderForPlace_whenPlaceIsBeneathLazilyInstantiated() async throws {
		// `Profile`, which holds the place, is built when its wrapper is read: so is the place, by the builder.
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let profile: LazilyInstantiated<Profile>"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let profile: __safeDI_UserServiceCarrier_Profile<__safeDI_Built>

		        public init(profile: __safeDI_UserServiceCarrier_Profile<__safeDI_Built>) {
		            self.profile = profile
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(userServiceBuilder: @escaping () -> any UserService) {
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier<__safeDI_Built> {
		            .init(profile: __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope(__safeDI_builder))
		        }
		        @Sendable nonisolated func __safeDI_noScope_Service_SafeDICarrierScope_UserService_Profile_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Service.__safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		            .init(userService: { __safeDI_builder() })
		        }
		        self.init(__safeDI_userServiceBuilder: __safeDI_noScope_Service_SafeDICarrierScope_UserService(userServiceBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_profile(up: __safeDI_UserServiceCarrier_Profile<any UserService>) -> Profile {
		            let userService: any UserService = up.userService()
		            return Profile(userService: userService)
		        }
		        let profile = LazilyInstantiated<Profile> {
		            __safeDI_profile(up: __safeDI_userServiceBuilder.profile)
		        }
		        self.init(profile: profile)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_862A24E7617B4ED9 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: ((any UserService) -> Profile)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile
		            )
		        }

		        var profile: ((any UserService) -> Profile)? { __safeDI_storage.profile }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: ((any UserService) -> Profile)?
		            ) {
		                self.profile = profile
		            }

		            let profile: ((any UserService) -> Profile)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userService: () -> any UserService = { userServiceBuilder() }
		        func __safeDI_profile(safeDIBuilder: ((any UserService) -> Profile)?) -> Profile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Profile(userService: userService) }
		        }
		        let profile = LazilyInstantiated<Profile> {
		            __safeDI_profile(safeDIBuilder: safeDIOverrides.profile)
		        }
		        return Service(profile: profile)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesOneBuilderForOwnPlaceAndCalledMocksPlace_whenHoleTypeIsReachedBothWays() async throws {
		// `Service` builds a place of `UserService` in `Profile`, and `Panel`, another module's public mock, holds one too: the
		// seam takes one builder for both, and so does its mock, which builds its own place with it and passes it to `Panel`.
		let modules = Self.panelModules(serviceDeclarations: ["@Instantiated public let profile: Profile", "@Instantiated public let panel: Panel"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Service {
		    public typealias __safeDI_UserServiceBuilt = any UserService

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let profile: (Panel) -> __safeDI_UserServiceCarrier_Profile<__safeDI_Built>
		        public let panel: __safeDI_Core_Panel.__safeDI_UserServiceCarrier<__safeDI_Built>

		        public init(profile: @escaping (Panel) -> __safeDI_UserServiceCarrier_Profile<__safeDI_Built>, panel: __safeDI_Core_Panel.__safeDI_UserServiceCarrier<__safeDI_Built>) {
		            self.profile = profile
		            self.panel = panel
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_UserServiceCarrier_Profile<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<__safeDI_UserServiceBuilt>) {
		        @inline(never) func __safeDI_panel(up: __safeDI_Core_Panel.__safeDI_UserServiceCarrier<any UserService>) -> Panel {
		            _ = Panel.__safeDI_Panel_7286E80DE81EE22D.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_userServiceBuilder: up)
		        }
		        let panel: Panel = __safeDI_panel(up: __safeDI_userServiceBuilder.panel)
		        @inline(never) func __safeDI_profile(up: __safeDI_UserServiceCarrier_Profile<any UserService>) -> Profile {
		            let userService: any UserService = up.userService()
		            return Profile(userService: userService)
		        }
		        let profile: Profile = __safeDI_profile(up: __safeDI_userServiceBuilder.profile(panel))
		        self.init(profile: profile, panel: panel)
		    }
		}

		public typealias __safeDI_Feature_Service = Service

		extension Service {
		    public enum __safeDI_Service_A396CF91972CE4B2 {}
		}

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            profile: ((any UserService) -> Profile)? = nil,
		            panel: ((@escaping () -> any UserService) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                profile: profile,
		                panel: panel
		            )
		        }

		        var profile: ((any UserService) -> Profile)? { __safeDI_storage.profile }
		        var panel: ((@escaping () -> any UserService) -> Panel)? { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                profile: ((any UserService) -> Profile)?,
		                panel: ((@escaping () -> any UserService) -> Panel)?
		            ) {
		                self.profile = profile
		                self.panel = panel
		            }

		            let profile: ((any UserService) -> Profile)?
		            let panel: ((@escaping () -> any UserService) -> Panel)?
		        }
		    }

		    static func mock(
		        userServiceBuilder: @escaping () -> any UserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let __safeDI_userServiceBuilder = userServiceBuilder
		        let __safeDI_userService: () -> any UserService = { __safeDI_userServiceBuilder() }
		        func __safeDI_profile(safeDIBuilder: ((any UserService) -> Profile)?) -> Profile {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder { safeDIBuilder(userService) } else { Profile(userService: userService) }
		        }
		        let profile: Profile = __safeDI_profile(safeDIBuilder: safeDIOverrides.profile)
		        func __safeDI_panel(safeDIBuilder: ((@escaping () -> any UserService) -> Panel)?) -> Panel {
		            _ = Panel.__safeDI_Panel_mock_F6067D88F054320F.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(__safeDI_userServiceBuilder) } else { Panel.__safeDI_mock(userServiceBuilder: .init(__safeDI_noScope: __safeDI_userServiceBuilder)) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIBuilder: safeDIOverrides.panel)
		        return Service(profile: profile, panel: panel)
		    }
		}
		#endif
		"""])
	}

	// MARK: Tests – what a builder builds, against the seam

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLazilyHeldPlaceWhenReadAsSeamDoes_whenSeamThatGeneratesMockHoldsPlaceLazily() async throws {
		// The mock takes the hole type's builder, as the seam's readable initializer does, and builds the value when the
		// wrapper is read, not before.
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let userService: LazilyInstantiated<any UserService>"], probes: [
			"""
			func referenceLazyRead() -> String {
			    let aliveBefore = LiveUserService.alive
			    let service = Service(userServiceBuilder: { LiveUserService() })
			    return lazyRead(service, aliveBefore: aliveBefore)
			}

			func mockLazyRead() -> String {
			    let aliveBefore = LiveUserService.alive
			    let service = Service.mock(userServiceBuilder: { LiveUserService() })
			    return lazyRead(service, aliveBefore: aliveBefore)
			}
			""",
			"""
			func lazyRead(_ service: Service, aliveBefore: Int) -> String {
			    let builtBeforeTheRead = LiveUserService.alive - aliveBefore
			    let userService = service.userService.instance
			    return withExtendedLifetime(userService) { "built before the read \\(builtBeforeTheRead), after it \\(LiveUserService.alive - aliveBefore)" }
			}
			""",
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("referenceLazyRead()"), DifferentialValueProbe("mockLazyRead()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == """
			probe referenceLazyRead()
			String "built before the read 0, after it 1"
			probe mockLazyRead()
			String "built before the read 0, after it 1"

			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsSendableBuilderOncePerBuildOfHolder_whenSeamThatGeneratesMockHoldsPlaceInSendableInstantiator() async throws {
		// The mock takes the hole type's `@Sendable` builder, as the seam's readable initializer does, and each holder the
		// `SendableInstantiator` builds calls it.
		let body = """
		var profiles: [SendableProfile]? = [service.profileBuilder.instantiate(), service.profileBuilder.instantiate()]
		let whileHeld = LiveUserService.alive - aliveBefore
		let distinct = profiles?[0].userService !== profiles?[1].userService
		profiles = nil
		return withExtendedLifetime(service) { "while held \\(whileHeld), distinct \\(distinct), after \\(LiveUserService.alive - aliveBefore)" }
		"""
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated public let profileBuilder: SendableInstantiator<SendableProfile>"], extraDeclarations: [Self.sendableProfile], probes: [
			"""
			func referenceSendableProfiles() -> String {
			    let aliveBefore = LiveUserService.alive
			    let service = Service(userServiceSendableBuilder: { LiveUserService() })
			\(body.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
			}

			func mockSendableProfiles() -> String {
			    let aliveBefore = LiveUserService.alive
			    let service = Service.mock(userServiceSendableBuilder: { LiveUserService() })
			\(body.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
			}
			""",
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("referenceSendableProfiles()"), DifferentialValueProbe("mockSendableProfiles()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == """
			probe referenceSendableProfiles()
			String "while held 2, distinct true, after 0"
			probe mockSendableProfiles()
			String "while held 2, distinct true, after 0"

			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsForwardedValueToBuilderAsSeamDoes_whenSeamThatGeneratesMockHoldsForwardingPlace() async throws {
		// The mock takes the place's own wrapper's builder, which takes what the place forwards, as the seam's readable
		// initializer does, and each build calls it with the forwarded value.
		let body = """
		var users: [any UserService]? = [service.userServiceBuilder.instantiate("first"), service.userServiceBuilder.instantiate("second")]
		let whileHeld = LiveUserService.alive - aliveBefore
		let distinct = users?[0] !== users?[1]
		users = nil
		return withExtendedLifetime(service) { "while held \\(whileHeld), distinct \\(distinct), handed \\(names), after \\(LiveUserService.alive - aliveBefore)" }
		"""
		let modules = Self.serviceModule(serviceDeclarations: ["@Instantiated(fulfilledByType: \"DefaultUserService\") public let userServiceBuilder: ErasedInstantiator<String, any UserService>"], probes: [
			"""
			func referenceForwardedNames() -> String {
			    let aliveBefore = LiveUserService.alive
			    var names = [String]()
			    let service = Service(defaultUserService_UserServiceBuilder: { name in
			        names.append(name)
			        return LiveUserService()
			    })
			\(body.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
			}

			func mockForwardedNames() -> String {
			    let aliveBefore = LiveUserService.alive
			    var names = [String]()
			    let service = Service.mock(defaultUserService_UserServiceBuilder: { name in
			        names.append(name)
			        return LiveUserService()
			    })
			\(body.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
			}
			""",
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("referenceForwardedNames()"), DifferentialValueProbe("mockForwardedNames()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == """
			probe referenceForwardedNames()
			String "while held 2, distinct true, handed [\\"first\\", \\"second\\"], after 0"
			probe mockForwardedNames()
			String "while held 2, distinct true, handed [\\"first\\", \\"second\\"], after 0"

			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsBuilderForEachPlaceAsSeamDoes_whenSeamThatGeneratesMockReachesPlaceThroughCallOfAnotherModulesPublicMock() async throws {
		// The mock takes the one builder the seam's readable initializer takes, builds its own place with it and hands it to
		// `Panel`'s mock, which builds its place with it: each place gets a value of its own, and nothing outlives the service.
		let body = """
		let whileHeld = LiveUserService.alive - aliveBefore
		let distinct = service?.profile.userService !== service?.panel.userService
		service = nil
		return "while held \\(whileHeld), distinct \\(distinct), after \\(LiveUserService.alive - aliveBefore)"
		"""
		let modules = Self.panelModules(serviceDeclarations: ["@Instantiated public let profile: Profile", "@Instantiated public let panel: Panel"], probes: [
			"""
			func referencePlaces() -> String {
			    let aliveBefore = LiveUserService.alive
			    var service: Service? = Service(userServiceBuilder: { LiveUserService() })
			\(body.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
			}

			func mockPlaces() -> String {
			    let aliveBefore = LiveUserService.alive
			    var service: Service? = Service.mock(userServiceBuilder: { LiveUserService() })
			\(body.split(separator: "\n").map { "    \($0)" }.joined(separator: "\n"))
			}
			""",
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("referencePlaces()"), DifferentialValueProbe("mockPlaces()")], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			#expect(description == """
			probe referencePlaces()
			String "while held 2, distinct true, after 0"
			probe mockPlaces()
			String "while held 2, distinct true, after 0"

			""")
		}
	}

	@Test
	mutating func generate_takesOneSendableBuilderForOwnPlaceAndCalledMocksPlace_whenCalledMockIsBuiltInSendableFunction() async throws {
		// `Screen` builds `Gadget`'s place of `Api` and `D`, another module's public mock with a place of `Api` of its own, each
		// in a `@Sendable` builder function, so both places are of the `@Sendable` family: the seam takes one builder for
		// both, and so does its mock, which takes the builder `D`'s mock passes up `@Sendable`.
		let modules = [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContent: [
				"""
				import SafeDI

				public protocol Api: Sendable {}

				@Instantiable(generateDependencyTree: true, generateMock: .public)
				public final class D: Instantiable, Sendable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}
				""",
			]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import Core
				import SafeDI

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Screen: Instantiable {
				    public init(dBuilder: SendableInstantiator<D>, gadgetBuilder: SendableInstantiator<Gadget>) {
				        self.dBuilder = dBuilder
				        self.gadgetBuilder = gadgetBuilder
				    }

				    @Instantiated let dBuilder: SendableInstantiator<D>
				    @Instantiated let gadgetBuilder: SendableInstantiator<Gadget>
				}

				@Instantiable
				public final class Gadget: Instantiable, Sendable {
				    public init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}
				""",
			], dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Screen {
		    public typealias __safeDI_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Gadget<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiSendableCarrier<__safeDI_Built>: Sendable {
		        public let dBuilder: @Sendable () -> __safeDI_Core_D.__safeDI_ApiCarrier<__safeDI_Built>
		        public let gadgetBuilder: @Sendable () -> __safeDI_ApiCarrier_Gadget<__safeDI_Built>

		        public init(dBuilder: @escaping @Sendable () -> __safeDI_Core_D.__safeDI_ApiCarrier<__safeDI_Built>, gadgetBuilder: @escaping @Sendable () -> __safeDI_ApiCarrier_Gadget<__safeDI_Built>) {
		            self.dBuilder = dBuilder
		            self.gadgetBuilder = gadgetBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiSendableBuilder: __safeDI_ApiSendableCarrier<__safeDI_ApiBuilt>) {
		        @inline(never) @Sendable nonisolated func __safeDI_dBuilder(up: __safeDI_Core_D.__safeDI_ApiCarrier<any Api>) -> D {
		            _ = D.__safeDI_D_D740AF79FDC059A7.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return D(__safeDI_apiBuilder: up)
		        }
		        let __safeDI_apiSendableBuilder_dBuilder = __safeDI_apiSendableBuilder.dBuilder
		        let dBuilder = SendableInstantiator<D> {
		            __safeDI_dBuilder(up: __safeDI_apiSendableBuilder_dBuilder())
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_gadgetBuilder(up: __safeDI_ApiCarrier_Gadget<any Api>) -> Gadget {
		            let api: any Api = up.api()
		            return Gadget(api: api)
		        }
		        let __safeDI_apiSendableBuilder_gadgetBuilder = __safeDI_apiSendableBuilder.gadgetBuilder
		        let gadgetBuilder = SendableInstantiator<Gadget> {
		            __safeDI_gadgetBuilder(up: __safeDI_apiSendableBuilder_gadgetBuilder())
		        }
		        self.init(dBuilder: dBuilder, gadgetBuilder: gadgetBuilder)
		    }
		}

		public typealias __safeDI_Feature_Screen = Screen

		extension Screen {
		    public enum __safeDI_Screen_8EF9F6B229FB82E5 {}
		}

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            dBuilder: (@Sendable (@escaping () -> any Api) -> D)? = nil,
		            gadgetBuilder: (@Sendable (any Api) -> Gadget)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                dBuilder: dBuilder,
		                gadgetBuilder: gadgetBuilder
		            )
		        }

		        var dBuilder: (@Sendable (@escaping () -> any Api) -> D)? { __safeDI_storage.dBuilder }
		        var gadgetBuilder: (@Sendable (any Api) -> Gadget)? { __safeDI_storage.gadgetBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                dBuilder: (@Sendable (@escaping () -> any Api) -> D)?,
		                gadgetBuilder: (@Sendable (any Api) -> Gadget)?
		            ) {
		                self.dBuilder = dBuilder
		                self.gadgetBuilder = gadgetBuilder
		            }

		            let dBuilder: (@Sendable (@escaping () -> any Api) -> D)?
		            let gadgetBuilder: (@Sendable (any Api) -> Gadget)?
		        }
		    }

		    static func mock(
		        apiSendableBuilder: @escaping @Sendable () -> any Api,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_api: @Sendable () -> any Api = { apiSendableBuilder() }
		        @Sendable nonisolated func __safeDI_dBuilder(safeDIBuilder: ((@escaping () -> any Api) -> D)?) -> D {
		            _ = D.__safeDI_D_mock_1410F11B00C13F09.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(apiSendableBuilder) } else { D.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiSendableBuilder)) }
		        }
		        let __safeDI_dBuilder__overrides = safeDIOverrides.dBuilder
		        let dBuilder = SendableInstantiator<D> {
		            __safeDI_dBuilder(safeDIBuilder: __safeDI_dBuilder__overrides)
		        }
		        @Sendable nonisolated func __safeDI_gadgetBuilder(safeDIBuilder: ((any Api) -> Gadget)?) -> Gadget {
		            let api = __safeDI_api()
		            return if let safeDIBuilder { safeDIBuilder(api) } else { Gadget(api: api) }
		        }
		        let __safeDI_gadgetBuilder__overrides = safeDIOverrides.gadgetBuilder
		        let gadgetBuilder = SendableInstantiator<Gadget> {
		            __safeDI_gadgetBuilder(safeDIBuilder: __safeDI_gadgetBuilder__overrides)
		        }
		        return Screen(dBuilder: dBuilder, gadgetBuilder: gadgetBuilder)
		    }
		}
		#endif
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Module `Feature`: `UserService`, which nothing fulfills, `LiveUserService`, which a test's builder returns, counting
	/// its live instances, the types that hold its places, `extraDeclarations`, and the seam `Service`, which declares
	/// `serviceDeclarations` and generates its internal mock; then `probes`.
	private static func serviceModule(serviceDeclarations: [String], extraDeclarations: [String] = [], probes: [String] = []) -> [ModuleFixture] {
		let parameters = serviceDeclarations.map { declaration in
			declaration.split(separator: " ").drop { !$0.hasSuffix(":") || $0.hasPrefix("@") }.joined(separator: " ")
		}
		let labels = parameters.map { $0.prefix { $0 != ":" } }
		return [
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import SafeDI

				public protocol UserService: AnyObject {}

				public final class LiveUserService: UserService {
				    public init() { LiveUserService.alive += 1 }
				    deinit { LiveUserService.alive -= 1 }
				    nonisolated(unsafe) public static var alive = 0
				}

				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Profile: Instantiable {
				    public init(userService: any UserService) {
				        self.userService = userService
				    }

				    @Instantiated public let userService: any UserService
				}

				@Instantiable
				public final class Settings: Instantiable {
				    public init(service: any UserService) {
				        self.service = service
				    }

				    @Instantiated public let service: any UserService
				}

				@Instantiable
				public final class Account: Instantiable {
				    public init(service: any UserService) {
				        self.service = service
				    }

				    @Instantiated public let service: any UserService
				}
				""",
			] + extraDeclarations.map { "import SafeDI\n\n" + $0 } + [
				"""
				import SafeDI

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {
				\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
				    }

				\(serviceDeclarations.map { "    \($0)" }.joined(separator: "\n"))
				}
				""",
			] + probes, swiftFileContentByFilePath: plainDependencyTreeInitializersConfiguration),
		]
	}

	/// Module `Core`, which declares `UserService` and `Panel`, a public mock that holds a place of it, and generates its
	/// plain dependency tree initializers; and module `Feature`, which declares `LiveUserService`, `Profile`, which holds a
	/// place of `UserService`, and the seam `Service`, which declares `serviceDeclarations` and generates its internal mock;
	/// then `probes`, with `Feature`'s plain dependency tree initializers where there are any.
	private static func panelModules(serviceDeclarations: [String], probes: [String] = []) -> [ModuleFixture] {
		let parameters = serviceDeclarations.map { declaration in
			declaration.split(separator: " ").drop { !$0.hasSuffix(":") || $0.hasPrefix("@") }.joined(separator: " ")
		}
		let labels = parameters.map { $0.prefix { $0 != ":" } }
		return [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContent: [
				"""
				import SafeDI

				public protocol UserService: AnyObject {}

				@Instantiable(generateDependencyTree: true, generateMock: .public)
				public final class Panel: Instantiable {
				    init(userService: any UserService) {
				        self.userService = userService
				    }

				    @Instantiated public let userService: any UserService
				}
				""",
			]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import Core
				import SafeDI

				public final class LiveUserService: UserService {
				    public init() { LiveUserService.alive += 1 }
				    deinit { LiveUserService.alive -= 1 }
				    nonisolated(unsafe) public static var alive = 0
				}

				@Instantiable
				public final class Profile: Instantiable {
				    public init(userService: any UserService) {
				        self.userService = userService
				    }

				    @Instantiated public let userService: any UserService
				}

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {
				\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
				    }

				\(serviceDeclarations.map { "    \($0)" }.joined(separator: "\n"))
				}
				""",
			] + probes.map { "import Core\nimport SafeDI\n\n" + $0 }, swiftFileContentByFilePath: probes.isEmpty ? [:] : plainDependencyTreeInitializersConfiguration, dependencies: ["Core"]),
		]
	}

	/// `SendableProfile`, which holds a place of `UserService` and is built in a `SendableInstantiator`.
	private static let sendableProfile = """
	@Instantiable
	public final class SendableProfile: Instantiable, @unchecked Sendable {
	    public init(userService: any UserService) {
	        self.userService = userService
	    }

	    @Instantiated public let userService: any UserService
	}
	"""

	/// Two probes named `reference<name>()` and `mock<name>()` that run `body` on a `Service` its readable initializer builds
	/// and on one its mock builds, each filling every place with `LiveUserService`, `body` reading `aliveBefore`.
	private static func probe(named name: String, building body: String) -> String {
		let capitalized = name.prefix(1).uppercased() + name.dropFirst()
		let indentedBody = body.split(separator: "\n", omittingEmptySubsequences: false).map { "    \($0)" }.joined(separator: "\n")
		return """
		func reference\(capitalized)() -> String {
		    let aliveBefore = LiveUserService.alive
		    let service = Service(userServiceBuilder: { LiveUserService() })
		\(indentedBody)
		}

		func mock\(capitalized)() -> String {
		    let aliveBefore = LiveUserService.alive
		    let service = Service.mock(userServiceBuilder: { LiveUserService() })
		\(indentedBody)
		}
		"""
	}
}
