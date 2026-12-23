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

/// A public mock whose own tree builds the mocked type again, inline, through an `Instantiator` of it, with a place beneath:
/// the case on the way back to the mocked type holds the mock's root enum, as a seam's case that builds the seam again holds
/// the seam's.
struct SafeDIToolPublicMockSelfRecursiveTests: ~Copyable {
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
	mutating func generate_holdsTheRootEnumInTheCaseThatBuildsTheMockedTypeAgain_whenPublicMockInstantiatesItself() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureOpeningItself),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.next.instantiate().next.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct service_Values {}

			        nonisolated public struct next_Values {
			            public let service: any Api
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built
			            public let next: (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(service: @escaping (service_Values) -> __safeDI_Built, next: @escaping (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.service = service
			                self.next = next
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() }, next: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            next: __safeDI_Feature_Feature_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                next: next
			            )
			        }

			        public var next: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.next }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                next: __safeDI_Feature_Feature_MockConfiguration
			            ) {
			                self.next = next
			            }

			            let next: __safeDI_Feature_Feature_MockConfiguration
			        }
			    }

			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let service: any Api = __safeDI_apiBuilder.service(SafeDIMockScope_Api.service_Values())
			        let __safeDI_apiBuilder_next = __safeDI_apiBuilder.next(SafeDIMockScope_Api.next_Values(service: service))
			        func __safeDI_next(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let service: any Api = __safeDI_apiBuilder_next.service(SafeDIMockScope_Api.service_Values())
			            let next = Instantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Feature_MockConfiguration(), nearestOfType: true)) }
			            return Feature.__safeDI_init(service: service, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let next = Instantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.next, nearestOfType: true)) }
			        return Feature(service: service, next: next)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_78B17FED03E67B07 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((any Api, Instantiator<Feature>) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((any Api, Instantiator<Feature>) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((any Api, Instantiator<Feature>) -> Feature)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((any Api, Instantiator<Feature>) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(service: any Api, next: Instantiator<Feature>, safeDIBuilder: ((any Api, Instantiator<Feature>) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(service, next) } else { Feature(service: service, next: next) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(
			                    service: { _ in
			                        let service: any Api = LiveApi()
			                        return service
			                    },
			                    next: { _ in __safeDI_apiBuilder_Feature() }
			                )
			            }
			            _ = Feature.__safeDI_Feature_mock_78B17FED03E67B07.self\(Self.featureCallComment)
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsTheRootEnumInTheCaseThatBuildsTheMockedTypeAgain_whenATypeThePublicMockBuildsInstantiatesTheMockedType() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureOpeningAStepThatOpensIt),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.step.featureBuilder.instantiate().step.featureBuilder.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct service_Values {}

			        nonisolated public struct step_Values {
			            public let service: any Api
			        }

			        nonisolated public enum Step_Scope {
			            nonisolated public struct featureBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let featureBuilder: (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			                public init(featureBuilder: @escaping (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                    self.featureBuilder = featureBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(featureBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built
			            public let step: (step_Values) -> SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(service: @escaping (service_Values) -> __safeDI_Built, step: @escaping (step_Values) -> SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.service = service
			                self.step = step
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() }, step: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            step: __safeDI_Feature_Step_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                step: step
			            )
			        }

			        public var step: __safeDI_Feature_Step_MockConfiguration { __safeDI_storage.step }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                step: __safeDI_Feature_Step_MockConfiguration
			            ) {
			                self.step = step
			            }

			            let step: __safeDI_Feature_Step_MockConfiguration
			        }
			    }

			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let service: any Api = __safeDI_apiBuilder.service(SafeDIMockScope_Api.service_Values())
			        let __safeDI_apiBuilder_step = __safeDI_apiBuilder.step(SafeDIMockScope_Api.step_Values(service: service))
			        func __safeDI_step(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Step_MockConfiguration>) -> Step {
			            let __safeDI_apiBuilder_featureBuilder = __safeDI_apiBuilder_step.featureBuilder(SafeDIMockScope_Api.Step_Scope.featureBuilder_Values())
			            let featureBuilder = Instantiator<Feature> { __safeDI_featureBuilder(__safeDI_apiBuilder_featureBuilder: __safeDI_apiBuilder_featureBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Feature_Feature_MockConfiguration(), nearestOfType: true)) }
			            return Step.__safeDI_init(featureBuilder: featureBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_featureBuilder(__safeDI_apiBuilder_featureBuilder: SafeDIMockScope_Api.__safeDI_Builder<any Api>, __safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let service: any Api = __safeDI_apiBuilder_featureBuilder.service(SafeDIMockScope_Api.service_Values())
			            let step: Step = __safeDI_step(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.step))
			            return Feature.__safeDI_init(service: service, step: step, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let step: Step = __safeDI_step(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.step))
			        return Feature(service: service, step: step)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_54BF86ACC74B5A85 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration {
			    public init(
			        step: __safeDI_Feature_Step_MockConfiguration = .init(),
			        _ safeDIBuilder: ((any Api, Step) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            step: step,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var step: __safeDI_Feature_Step_MockConfiguration { __safeDI_storage.step }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((any Api, Step) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            step: __safeDI_Feature_Step_MockConfiguration,
			            safeDIBuilder: ((any Api, Step) -> Feature)?
			        ) {
			            self.step = step
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let step: __safeDI_Feature_Step_MockConfiguration
			        let safeDIBuilder: ((any Api, Step) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(service: any Api, step: Step, safeDIBuilder: ((any Api, Step) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(service, step) } else { Feature(service: service, step: step) }
			    }
			}

			/// Configuration for how `Step` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Step_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Feature>) -> Step)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Step` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Feature>) -> Step)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Feature>) -> Step)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Feature>) -> Step)?
			    }
			}

			extension Step {
			    static func __safeDI_init(featureBuilder: Instantiator<Feature>, safeDIBuilder: ((Instantiator<Feature>) -> Step)?) -> Step {
			        if let safeDIBuilder { safeDIBuilder(featureBuilder) } else { Step(featureBuilder: featureBuilder) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(
			                    service: { _ in
			                        let service: any Api = LiveApi()
			                        return service
			                    },
			                    step: { _ in __safeDI_apiBuilder_Feature_Step_Scope() }
			                )
			            }
			            func __safeDI_apiBuilder_Feature_Step_Scope() -> Feature.SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<any Api> {
			                .init(featureBuilder: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            _ = Feature.__safeDI_Feature_mock_54BF86ACC74B5A85.self\(Self.featureCallComment)
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachRootEnumInTheCasesThatBuildTheMockedTypeAgain_whenPublicMockInstantiatesItselfInSendableFunction() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureOpeningItselfInSendableFunction, api: Self.sendableApi),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.next.instantiate().next.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct service_Values {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built

			            public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                self.service = service
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableMockScope_Api {
			        nonisolated public struct next_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let next: @Sendable (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(next: @escaping @Sendable (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.next = next
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(next: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            next: __safeDI_Feature_Feature_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                next: next
			            )
			        }

			        public var next: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.next }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                next: __safeDI_Feature_Feature_MockConfiguration
			            ) {
			                self.next = next
			            }

			            let next: __safeDI_Feature_Feature_MockConfiguration
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        apiSendableBuilder: @escaping @Sendable () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), apiSendableBuilder: .init(__safeDI_noScope: apiSendableBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        apiSendableBuilder __safeDI_apiSendableBuilder: Feature.SafeDISendableMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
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
			        let service: any Api = __safeDI_apiBuilder.service(SafeDIMockScope_Api.service_Values())
			        let __safeDI_next__overrides = safeDIOverrides.next
			        @Sendable nonisolated func __safeDI_next(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let __safeDI_apiSendableBuilder_next = __safeDI_apiSendableBuilder.next(SafeDISendableMockScope_Api.next_Values())
			            let service: any Api = __safeDI_apiSendableBuilder_next.service(SafeDIMockScope_Api.service_Values())
			            let next = SendableInstantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Feature_MockConfiguration(), nearestOfType: true)) }
			            return Feature.__safeDI_init(service: service, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let next = SendableInstantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_next__overrides, nearestOfType: true)) }
			        return Feature(service: service, next: next)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_FDA6FCC2E103CC22 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration: Sendable {
			    public init(
			        _ safeDIBuilder: (@Sendable (any Api, SendableInstantiator<Feature>) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (any Api, SendableInstantiator<Feature>) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            safeDIBuilder: (@Sendable (any Api, SendableInstantiator<Feature>) -> Feature)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: (@Sendable (any Api, SendableInstantiator<Feature>) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(service: any Api, next: SendableInstantiator<Feature>, safeDIBuilder: (@Sendable (any Api, SendableInstantiator<Feature>) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(service, next) } else { Feature(service: service, next: next) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        apiSendableBuilder: (@Sendable () -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            @Sendable nonisolated func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(service: { _ in
			                    let service: any Api = LiveApi()
			                    return service
			                })
			            }
			            @Sendable nonisolated func __safeDI_apiSendableBuilder_Feature() -> Feature.SafeDISendableMockScope_Api.__safeDI_Builder<any Api> {
			                .init(next: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            _ = Feature.__safeDI_Feature_mock_FDA6FCC2E103CC22.self\(Self.featureCallComment)
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), apiSendableBuilder: apiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiSendableBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEachBuildOfTheMockedTypeWithThatBuildsValues_whenPublicMockInstantiatesItself() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureBindingATokenAndOpeningItself, api: Self.apiAndToken, liveApi: Self.liveApiReceivingAToken),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.next.instantiate().next.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct service_Values {
			            public let token: Token
			        }

			        nonisolated public struct next_Values {
			            public let token: Token
			            public let service: any Api
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built
			            public let next: (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(service: @escaping (service_Values) -> __safeDI_Built, next: @escaping (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.service = service
			                self.next = next
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() }, next: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            token: (() -> Token)? = nil,
			            next: __safeDI_Feature_Feature_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                token: token,
			                next: next
			            )
			        }

			        public var token: (() -> Token)? { __safeDI_storage.token }
			        public var next: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.next }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                token: (() -> Token)?,
			                next: __safeDI_Feature_Feature_MockConfiguration
			            ) {
			                self.token = token
			                self.next = next
			            }

			            let token: (() -> Token)?
			            let next: __safeDI_Feature_Feature_MockConfiguration
			        }
			    }

			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
			        let service: any Api = __safeDI_apiBuilder.service(SafeDIMockScope_Api.service_Values(token: token))
			        let __safeDI_apiBuilder_next = __safeDI_apiBuilder.next(SafeDIMockScope_Api.next_Values(token: token, service: service))
			        func __safeDI_next(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let token = if let safeDIBuilder = __safeDI_entered.configuration.token { safeDIBuilder() } else { Token() }
			            let service: any Api = __safeDI_apiBuilder_next.service(SafeDIMockScope_Api.service_Values(token: token))
			            let next = Instantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Feature_MockConfiguration(), nearestOfType: true)) }
			            return Feature.__safeDI_init(token: token, service: service, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let next = Instantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.next, nearestOfType: true)) }
			        return Feature(token: token, service: service, next: next)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_0C6E5276DEE99EF1 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration {
			    public init(
			        token: (() -> Token)? = nil,
			        _ safeDIBuilder: ((Token, any Api, Instantiator<Feature>) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            token: token,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var token: (() -> Token)? { __safeDI_storage.token }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Token, any Api, Instantiator<Feature>) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            token: (() -> Token)?,
			            safeDIBuilder: ((Token, any Api, Instantiator<Feature>) -> Feature)?
			        ) {
			            self.token = token
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let token: (() -> Token)?
			        let safeDIBuilder: ((Token, any Api, Instantiator<Feature>) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(token: Token, service: any Api, next: Instantiator<Feature>, safeDIBuilder: ((Token, any Api, Instantiator<Feature>) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(token, service, next) } else { Feature(token: token, service: service, next: next) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(
			                    service: { scope in
			                        let token = scope.token
			                        let service: any Api = LiveApi(token: token)
			                        return service
			                    },
			                    next: { _ in __safeDI_apiBuilder_Feature() }
			                )
			            }
			            _ = Feature.__safeDI_Feature_mock_0C6E5276DEE99EF1.self\(Self.featureCallComment)
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsThePartsPlaceAtEachBuildOfTheMockedType_whenPublicMockBuildsItselfAgainBesideAConfiguredPartHoldingAPlace() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureOpeningAStepThatOpensItBesideAConfiguredPart),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.step.featureBuilder.instantiate().part.service")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct part_Values {}

			        nonisolated public struct step_Values {
			            public let part: Part
			        }

			        nonisolated public enum Part_Scope {
			            nonisolated public struct service_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let service: (service_Values) -> __safeDI_Built

			                public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                    self.service = service
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(service: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        nonisolated public enum Step_Scope {
			            nonisolated public struct featureBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let featureBuilder: (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			                public init(featureBuilder: @escaping (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                    self.featureBuilder = featureBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(featureBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let part: (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>
			            public let step: (step_Values) -> SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(part: @escaping (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>, step: @escaping (step_Values) -> SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.part = part
			                self.step = step
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(part: { _ in .init(__safeDI_noScope: __safeDI_builder) }, step: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            part: __safeDI_Feature_Part_MockConfiguration = .init(),
			            step: __safeDI_Feature_Step_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                part: part,
			                step: step
			            )
			        }

			        public var part: __safeDI_Feature_Part_MockConfiguration { __safeDI_storage.part }
			        public var step: __safeDI_Feature_Step_MockConfiguration { __safeDI_storage.step }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                part: __safeDI_Feature_Part_MockConfiguration,
			                step: __safeDI_Feature_Step_MockConfiguration
			            ) {
			                self.part = part
			                self.step = step
			            }

			            let part: __safeDI_Feature_Part_MockConfiguration
			            let step: __safeDI_Feature_Step_MockConfiguration
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_apiBuilder_part = __safeDI_apiBuilder.part(SafeDIMockScope_Api.part_Values())
			        func __safeDI_part(__safeDI_apiBuilder_part: SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api>, __safeDI_entered: __safeDI_Entered<__safeDI_Feature_Part_MockConfiguration>) -> Part {
			            let service: any Api = __safeDI_apiBuilder_part.service(SafeDIMockScope_Api.Part_Scope.service_Values())
			            return Part.__safeDI_init(service: service, label: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.label, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let part: Part = __safeDI_part(__safeDI_apiBuilder_part: __safeDI_apiBuilder_part, __safeDI_entered: __safeDI_entered.passing(safeDIOverrides.part))
			        let __safeDI_apiBuilder_step = __safeDI_apiBuilder.step(SafeDIMockScope_Api.step_Values(part: part))
			        func __safeDI_step(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Step_MockConfiguration>) -> Step {
			            let __safeDI_apiBuilder_featureBuilder = __safeDI_apiBuilder_step.featureBuilder(SafeDIMockScope_Api.Step_Scope.featureBuilder_Values())
			            let featureBuilder = Instantiator<Feature> { __safeDI_featureBuilder(__safeDI_apiBuilder_featureBuilder: __safeDI_apiBuilder_featureBuilder, __safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_Feature_Feature_MockConfiguration())) }
			            return Step.__safeDI_init(featureBuilder: featureBuilder, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_featureBuilder(__safeDI_apiBuilder_featureBuilder: SafeDIMockScope_Api.__safeDI_Builder<any Api>, __safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let __safeDI_apiBuilder_part = __safeDI_apiBuilder_featureBuilder.part(SafeDIMockScope_Api.part_Values())
			            let part: Part = __safeDI_part(__safeDI_apiBuilder_part: __safeDI_apiBuilder_part, __safeDI_entered: __safeDI_entered.passing(__safeDI_Feature_Part_MockConfiguration()))
			            let step: Step = __safeDI_step(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Step_MockConfiguration()))
			            return Feature.__safeDI_init(part: part, step: step, safeDIBuilder: nil)
			        }
			        let step: Step = __safeDI_step(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.step))
			        return Feature(part: part, step: step)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_479832C2E0C9AA93 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Part` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Part_MockConfiguration {
			    public init(
			        label: String? = nil,
			        _ safeDIBuilder: ((any Api, String) -> Part)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            label: label,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// `nil` keeps the default of `Part`’s `label`.
			    public var label: String? { __safeDI_storage.label }
			    /// Overrides how `Part` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((any Api, String) -> Part)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            label: String?,
			            safeDIBuilder: ((any Api, String) -> Part)?
			        ) {
			            self.label = label
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let label: String?
			        let safeDIBuilder: ((any Api, String) -> Part)?
			    }
			}

			extension Part {
			    static func __safeDI_init(service: any Api, label: String?, safeDIBuilder: ((any Api, String) -> Part)?) -> Part {
			        let label = label ?? ("part")
			        return if let safeDIBuilder { safeDIBuilder(service, label) } else { Part(service: service, label: label) }
			    }
			}

			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration {
			    public init(
			        part: __safeDI_Feature_Part_MockConfiguration = .init(),
			        step: __safeDI_Feature_Step_MockConfiguration = .init(),
			        _ safeDIBuilder: ((Part, Step) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            part: part,
			            step: step,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var part: __safeDI_Feature_Part_MockConfiguration { __safeDI_storage.part }
			    public var step: __safeDI_Feature_Step_MockConfiguration { __safeDI_storage.step }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Part, Step) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            part: __safeDI_Feature_Part_MockConfiguration,
			            step: __safeDI_Feature_Step_MockConfiguration,
			            safeDIBuilder: ((Part, Step) -> Feature)?
			        ) {
			            self.part = part
			            self.step = step
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let part: __safeDI_Feature_Part_MockConfiguration
			        let step: __safeDI_Feature_Step_MockConfiguration
			        let safeDIBuilder: ((Part, Step) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(part: Part, step: Step, safeDIBuilder: ((Part, Step) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(part, step) } else { Feature(part: part, step: step) }
			    }
			}

			/// Configuration for how `Step` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Step_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Feature>) -> Step)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Step` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Feature>) -> Step)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Feature>) -> Step)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Feature>) -> Step)?
			    }
			}

			extension Step {
			    static func __safeDI_init(featureBuilder: Instantiator<Feature>, safeDIBuilder: ((Instantiator<Feature>) -> Step)?) -> Step {
			        if let safeDIBuilder { safeDIBuilder(featureBuilder) } else { Step(featureBuilder: featureBuilder) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(part: { _ in __safeDI_apiBuilder_Feature_Part_Scope() }, step: { _ in __safeDI_apiBuilder_Feature_Step_Scope() })
			            }
			            func __safeDI_apiBuilder_Feature_Part_Scope() -> Feature.SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api> {
			                .init(service: { _ in
			                    let service: any Api = LiveApi()
			                    return service
			                })
			            }
			            func __safeDI_apiBuilder_Feature_Step_Scope() -> Feature.SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<any Api> {
			                .init(featureBuilder: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            _ = Feature.__safeDI_Feature_mock_479832C2E0C9AA93.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEachFieldOfTheExtractionInSendableFunction_whenPublicMockBuildsAgainAPartItsConfigurationOverrides() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureBuildingAConfiguredPartReceivingASendableBuilderOfIt, api: Self.sendableApiAndStamp),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.part.featureBuilder.instantiate().part.featureBuilder.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            featureBuilder: __safeDI_Feature_Feature_MockConfiguration = .init(),
			            part: __safeDI_Feature_Part_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                featureBuilder: featureBuilder,
			                part: part
			            )
			        }

			        public var featureBuilder: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.featureBuilder }
			        public var part: __safeDI_Feature_Part_MockConfiguration { __safeDI_storage.part }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                featureBuilder: __safeDI_Feature_Feature_MockConfiguration,
			                part: __safeDI_Feature_Part_MockConfiguration
			            ) {
			                self.featureBuilder = featureBuilder
			                self.part = part
			            }

			            let featureBuilder: __safeDI_Feature_Feature_MockConfiguration
			            let part: __safeDI_Feature_Part_MockConfiguration
			        }
			    }

			    // SafeDI counts `Stamp` as `public`: no module it reads declares it narrower. If `Stamp` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        stamp: Stamp? = nil,
			        featureBuilder: SendableInstantiator<Feature>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(stamp: stamp, featureBuilder: featureBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        stamp: Stamp? = nil,
			        featureBuilder: SendableInstantiator<Feature>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        let stamp = stamp ?? (Stamp())
			        let __safeDI_featureBuilder__featureBuilder_part_safeDIBuilder = safeDIOverrides.featureBuilder.part.safeDIBuilder
			        let __safeDI_featureBuilder__featureBuilder_part_stamp = safeDIOverrides.featureBuilder.part.stamp
			        let __safeDI_featureBuilder__featureBuilder_stamp = safeDIOverrides.featureBuilder.stamp
			        let __safeDI_featureBuilder__safeDIBuilder = safeDIOverrides.featureBuilder.safeDIBuilder
			        @Sendable nonisolated func __safeDI_featureBuilder() -> Feature {
			            let featureBuilder = if let featureBuilder { featureBuilder } else { SendableInstantiator<Feature>(__safeDI_featureBuilder) }
			            let part: Part = __safeDI_part(featureBuilder: featureBuilder, safeDIBuilder: __safeDI_featureBuilder__featureBuilder_part_safeDIBuilder, stamp: __safeDI_featureBuilder__featureBuilder_part_stamp)
			            return Feature.__safeDI_init(part: part, stamp: __safeDI_featureBuilder__featureBuilder_stamp(), safeDIBuilder: __safeDI_featureBuilder__safeDIBuilder)
			        }
			        @Sendable nonisolated func __safeDI_part(featureBuilder: SendableInstantiator<Feature>, safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)?, stamp: @escaping @Sendable () -> Stamp?) -> Part {
			            return Part.__safeDI_init(featureBuilder: featureBuilder, stamp: stamp(), safeDIBuilder: safeDIBuilder)
			        }
			        let featureBuilder = if let featureBuilder { featureBuilder } else { SendableInstantiator<Feature>(__safeDI_featureBuilder) }
			        func __safeDI_part_(safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)?, stamp: @escaping @Sendable () -> Stamp?) -> Part {
			            return Part.__safeDI_init(featureBuilder: featureBuilder, stamp: stamp(), safeDIBuilder: safeDIBuilder)
			        }
			        let part: Part = __safeDI_part_(safeDIBuilder: safeDIOverrides.part.safeDIBuilder, stamp: safeDIOverrides.part.stamp)
			        return Feature(part: part, stamp: stamp)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_9EC515889208C1C5 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Part` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Part_MockConfiguration: Sendable {
			    public init(
			        stamp: @autoclosure @escaping @Sendable () -> Stamp? = nil,
			        _ safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            stamp: stamp,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// `nil` keeps the default of `Part`’s `stamp`.
			    public var stamp: @Sendable () -> Stamp? { __safeDI_storage.stamp }
			    /// Overrides how `Part` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            stamp: @escaping @Sendable () -> Stamp?,
			            safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)?
			        ) {
			            self.stamp = stamp
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let stamp: @Sendable () -> Stamp?
			        let safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)?
			    }
			}

			extension Part {
			    static func __safeDI_init(featureBuilder: SendableInstantiator<Feature>, stamp: Stamp?, safeDIBuilder: (@Sendable (SendableInstantiator<Feature>, Stamp) -> Part)?) -> Part {
			        let stamp = stamp ?? (Stamp())
			        return if let safeDIBuilder { safeDIBuilder(featureBuilder, stamp) } else { Part(featureBuilder: featureBuilder, stamp: stamp) }
			    }
			}

			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration: Sendable {
			    public init(
			        part: __safeDI_Feature_Part_MockConfiguration = .init(),
			        stamp: @autoclosure @escaping @Sendable () -> Stamp? = nil,
			        _ safeDIBuilder: (@Sendable (Part, Stamp) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            part: part,
			            stamp: stamp,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var part: __safeDI_Feature_Part_MockConfiguration { __safeDI_storage.part }
			    /// `nil` keeps the default of `Feature`’s `stamp`.
			    public var stamp: @Sendable () -> Stamp? { __safeDI_storage.stamp }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Part, Stamp) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            part: __safeDI_Feature_Part_MockConfiguration,
			            stamp: @escaping @Sendable () -> Stamp?,
			            safeDIBuilder: (@Sendable (Part, Stamp) -> Feature)?
			        ) {
			            self.part = part
			            self.stamp = stamp
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let part: __safeDI_Feature_Part_MockConfiguration
			        let stamp: @Sendable () -> Stamp?
			        let safeDIBuilder: (@Sendable (Part, Stamp) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(part: Part, stamp: Stamp?, safeDIBuilder: (@Sendable (Part, Stamp) -> Feature)?) -> Feature {
			        let stamp = stamp ?? (Stamp())
			        return if let safeDIBuilder { safeDIBuilder(part, stamp) } else { Feature(part: part, stamp: stamp) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)? = nil,
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                featureBuilder: featureBuilder,
			                feature: feature
			            )
			        }

			        var featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)? { __safeDI_storage.featureBuilder }
			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)?,
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.featureBuilder = featureBuilder
			                self.feature = feature
			            }

			            let featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)?
			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        let __safeDI_featureBuilder__safeDIBuilder = safeDIOverrides.featureBuilder
			        _ = Feature.__safeDI_Feature_mock_9EC515889208C1C5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			        @Sendable nonisolated func __safeDI_featureBuilder() -> Feature {
			            let featureBuilder = SendableInstantiator<Feature>(__safeDI_featureBuilder)
			            return Feature.__safeDI_mock(featureBuilder: featureBuilder, safeDIOverrides: __safeDI_featureBuilder__safeDIBuilder?() ?? .init())
			        }
			        let featureBuilder = SendableInstantiator<Feature>(__safeDI_featureBuilder)
			        _ = Feature.__safeDI_Feature_mock_9EC515889208C1C5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			        let feature = Feature.__safeDI_mock(featureBuilder: featureBuilder, safeDIOverrides: safeDIOverrides.feature)
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The comment a generated call of `Feature`'s public mock carries.
	private static let featureCallComment = MultiModuleIntegration.moduleInfo.seamCallComment(type: "Feature", declaringModule: "Feature")

	/// A public mock's `SafeDIOverrides` is never `Sendable`, so a mock that builds itself again in a `@Sendable` function hands
	/// that function its `Sendable` configuration with the places entered (`__safeDI_Feature_Feature_MockConfiguration`), read
	/// from the overrides before the function: the mock compiles, and its values equal the inline build's.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenPublicMockWithNoPlaceInstantiatesItselfInSendableFunction() async throws {
		let feature = Self.featureOpeningItselfInSendableFunction.replacingOccurrences(of: "any Api", with: "FeatureService") + """

		@Instantiable
		public final class FeatureService: Instantiable, Sendable {
		    public init() {}
		}
		"""
		try await expectOutput(
			of: Self.modules(feature: feature, api: Self.sendableApi),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.next.instantiate().next.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            service: (() -> FeatureService)? = nil,
			            next: __safeDI_Feature_Feature_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                service: service,
			                next: next
			            )
			        }

			        public var service: (() -> FeatureService)? { __safeDI_storage.service }
			        public var next: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.next }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                service: (() -> FeatureService)?,
			                next: __safeDI_Feature_Feature_MockConfiguration
			            ) {
			                self.service = service
			                self.next = next
			            }

			            let service: (() -> FeatureService)?
			            let next: __safeDI_Feature_Feature_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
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
			        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { FeatureService() }
			        let __safeDI_next__overrides = safeDIOverrides.next
			        @Sendable nonisolated func __safeDI_next(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let service = if let safeDIBuilder = __safeDI_entered.configuration.service { safeDIBuilder() } else { FeatureService() }
			            let next = SendableInstantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Feature_MockConfiguration())) }
			            return Feature.__safeDI_init(service: service, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let next = SendableInstantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_next__overrides)) }
			        return Feature(service: service, next: next)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_51799E6AA5E7B634 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration: Sendable {
			    public init(
			        service: (@Sendable () -> FeatureService)? = nil,
			        _ safeDIBuilder: (@Sendable (FeatureService, SendableInstantiator<Feature>) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            service: service,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var service: (@Sendable () -> FeatureService)? { __safeDI_storage.service }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (FeatureService, SendableInstantiator<Feature>) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            service: (@Sendable () -> FeatureService)?,
			            safeDIBuilder: (@Sendable (FeatureService, SendableInstantiator<Feature>) -> Feature)?
			        ) {
			            self.service = service
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let service: (@Sendable () -> FeatureService)?
			        let safeDIBuilder: (@Sendable (FeatureService, SendableInstantiator<Feature>) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(service: FeatureService, next: SendableInstantiator<Feature>, safeDIBuilder: (@Sendable (FeatureService, SendableInstantiator<Feature>) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(service, next) } else { Feature(service: service, next: next) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        _ = Feature.__safeDI_Feature_mock_51799E6AA5E7B634.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			        let feature = Feature.__safeDI_mock(safeDIOverrides: safeDIOverrides.feature)
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceBeneathEachBuildOfTheMockedTypeWithThatBuildsValues_whenPublicMockInstantiatesItself() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureBindingATokenAndAPartAndOpeningItself, api: Self.apiAndToken, liveApi: Self.liveApiReceivingAToken),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.next.instantiate().next.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct part_Values {
			            public let token: Token
			        }

			        nonisolated public struct next_Values {
			            public let token: Token
			            public let part: Part
			        }

			        nonisolated public enum Part_Scope {
			            nonisolated public struct service_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let service: (service_Values) -> __safeDI_Built

			                public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                    self.service = service
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(service: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let part: (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>
			            public let next: (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(part: @escaping (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>, next: @escaping (next_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.part = part
			                self.next = next
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(part: { _ in .init(__safeDI_noScope: __safeDI_builder) }, next: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            token: (() -> Token)? = nil,
			            part: ((any Api) -> Part)? = nil,
			            next: __safeDI_Feature_Feature_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                token: token,
			                part: part,
			                next: next
			            )
			        }

			        public var token: (() -> Token)? { __safeDI_storage.token }
			        public var part: ((any Api) -> Part)? { __safeDI_storage.part }
			        public var next: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.next }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                token: (() -> Token)?,
			                part: ((any Api) -> Part)?,
			                next: __safeDI_Feature_Feature_MockConfiguration
			            ) {
			                self.token = token
			                self.part = part
			                self.next = next
			            }

			            let token: (() -> Token)?
			            let part: ((any Api) -> Part)?
			            let next: __safeDI_Feature_Feature_MockConfiguration
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
			        let __safeDI_apiBuilder_part = __safeDI_apiBuilder.part(SafeDIMockScope_Api.part_Values(token: token))
			        func __safeDI_part(__safeDI_apiBuilder_part: SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api>, safeDIOverrides: ((any Api) -> Part)?) -> Part {
			            let service: any Api = __safeDI_apiBuilder_part.service(SafeDIMockScope_Api.Part_Scope.service_Values())
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service) } else { Part(service: service) }
			        }
			        let part: Part = __safeDI_part(__safeDI_apiBuilder_part: __safeDI_apiBuilder_part, safeDIOverrides: safeDIOverrides.part)
			        let __safeDI_apiBuilder_next = __safeDI_apiBuilder.next(SafeDIMockScope_Api.next_Values(token: token, part: part))
			        func __safeDI_next(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let token = if let safeDIBuilder = __safeDI_entered.configuration.token { safeDIBuilder() } else { Token() }
			            let __safeDI_apiBuilder_part = __safeDI_apiBuilder_next.part(SafeDIMockScope_Api.part_Values(token: token))
			            let part: Part = __safeDI_part(__safeDI_apiBuilder_part: __safeDI_apiBuilder_part, safeDIOverrides: __safeDI_entered.configuration.part)
			            let next = Instantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Feature_MockConfiguration())) }
			            return Feature.__safeDI_init(token: token, part: part, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let next = Instantiator<Feature> { __safeDI_next(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.next)) }
			        return Feature(token: token, part: part, next: next)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_50A5E46DF3F806E3 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration {
			    public init(
			        token: (() -> Token)? = nil,
			        part: ((any Api) -> Part)? = nil,
			        _ safeDIBuilder: ((Token, Part, Instantiator<Feature>) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            token: token,
			            part: part,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var token: (() -> Token)? { __safeDI_storage.token }
			    public var part: ((any Api) -> Part)? { __safeDI_storage.part }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Token, Part, Instantiator<Feature>) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            token: (() -> Token)?,
			            part: ((any Api) -> Part)?,
			            safeDIBuilder: ((Token, Part, Instantiator<Feature>) -> Feature)?
			        ) {
			            self.token = token
			            self.part = part
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let token: (() -> Token)?
			        let part: ((any Api) -> Part)?
			        let safeDIBuilder: ((Token, Part, Instantiator<Feature>) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(token: Token, part: Part, next: Instantiator<Feature>, safeDIBuilder: ((Token, Part, Instantiator<Feature>) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(token, part, next) } else { Feature(token: token, part: part, next: next) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(part: { values in __safeDI_apiBuilder_Feature_Part_Scope(token: values.token) }, next: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            func __safeDI_apiBuilder_Feature_Part_Scope(token: Token) -> Feature.SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api> {
			                .init(service: { _ in
			                    let service: any Api = LiveApi(token: token)
			                    return service
			                })
			            }
			            _ = Feature.__safeDI_Feature_mock_50A5E46DF3F806E3.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceBeneathEachBuildOfTheMockedTypeWithThatBuildsValues_whenATypeThePublicMockBuildsInstantiatesTheMockedType() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureBindingATokenAndAPartAndOpeningAStepThatOpensIt, api: Self.apiAndToken, liveApi: Self.liveApiReceivingAToken),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.step.featureBuilder.instantiate().step.featureBuilder.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct part_Values {
			            public let token: Token
			        }

			        nonisolated public struct step_Values {
			            public let token: Token
			            public let part: Part
			        }

			        nonisolated public enum Part_Scope {
			            nonisolated public struct service_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let service: (service_Values) -> __safeDI_Built

			                public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                    self.service = service
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(service: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        nonisolated public enum Step_Scope {
			            nonisolated public struct featureBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let featureBuilder: (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			                public init(featureBuilder: @escaping (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                    self.featureBuilder = featureBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(featureBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let part: (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>
			            public let step: (step_Values) -> SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(part: @escaping (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>, step: @escaping (step_Values) -> SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.part = part
			                self.step = step
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(part: { _ in .init(__safeDI_noScope: __safeDI_builder) }, step: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            token: (() -> Token)? = nil,
			            part: ((any Api) -> Part)? = nil,
			            step: __safeDI_Feature_Step_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                token: token,
			                part: part,
			                step: step
			            )
			        }

			        public var token: (() -> Token)? { __safeDI_storage.token }
			        public var part: ((any Api) -> Part)? { __safeDI_storage.part }
			        public var step: __safeDI_Feature_Step_MockConfiguration { __safeDI_storage.step }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                token: (() -> Token)?,
			                part: ((any Api) -> Part)?,
			                step: __safeDI_Feature_Step_MockConfiguration
			            ) {
			                self.token = token
			                self.part = part
			                self.step = step
			            }

			            let token: (() -> Token)?
			            let part: ((any Api) -> Part)?
			            let step: __safeDI_Feature_Step_MockConfiguration
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
			        let __safeDI_apiBuilder_part = __safeDI_apiBuilder.part(SafeDIMockScope_Api.part_Values(token: token))
			        func __safeDI_part(__safeDI_apiBuilder_part: SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api>, safeDIOverrides: ((any Api) -> Part)?) -> Part {
			            let service: any Api = __safeDI_apiBuilder_part.service(SafeDIMockScope_Api.Part_Scope.service_Values())
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service) } else { Part(service: service) }
			        }
			        let part: Part = __safeDI_part(__safeDI_apiBuilder_part: __safeDI_apiBuilder_part, safeDIOverrides: safeDIOverrides.part)
			        let __safeDI_apiBuilder_step = __safeDI_apiBuilder.step(SafeDIMockScope_Api.step_Values(token: token, part: part))
			        func __safeDI_step(__safeDI_entered: __safeDI_Entered<__safeDI_Feature_Step_MockConfiguration>) -> Step {
			            let __safeDI_apiBuilder_featureBuilder = __safeDI_apiBuilder_step.featureBuilder(SafeDIMockScope_Api.Step_Scope.featureBuilder_Values())
			            let featureBuilder = Instantiator<Feature> { __safeDI_featureBuilder(__safeDI_apiBuilder_featureBuilder: __safeDI_apiBuilder_featureBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Feature_Feature_MockConfiguration())) }
			            return Step.__safeDI_init(featureBuilder: featureBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_featureBuilder(__safeDI_apiBuilder_featureBuilder: SafeDIMockScope_Api.__safeDI_Builder<any Api>, __safeDI_entered: __safeDI_Entered<__safeDI_Feature_Feature_MockConfiguration>) -> Feature {
			            let token = Token()
			            let __safeDI_apiBuilder_part = __safeDI_apiBuilder_featureBuilder.part(SafeDIMockScope_Api.part_Values(token: token))
			            let part: Part = __safeDI_part(__safeDI_apiBuilder_part: __safeDI_apiBuilder_part, safeDIOverrides: nil)
			            let step: Step = __safeDI_step(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Feature_Step_MockConfiguration()))
			            return Feature.__safeDI_init(token: token, part: part, step: step, safeDIBuilder: nil)
			        }
			        let step: Step = __safeDI_step(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.step))
			        return Feature(token: token, part: part, step: step)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_CEE476DB6A85B313 {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration {
			    public init(
			        token: (() -> Token)? = nil,
			        part: ((any Api) -> Part)? = nil,
			        step: __safeDI_Feature_Step_MockConfiguration = .init(),
			        _ safeDIBuilder: ((Token, Part, Step) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            token: token,
			            part: part,
			            step: step,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var token: (() -> Token)? { __safeDI_storage.token }
			    public var part: ((any Api) -> Part)? { __safeDI_storage.part }
			    public var step: __safeDI_Feature_Step_MockConfiguration { __safeDI_storage.step }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Token, Part, Step) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            token: (() -> Token)?,
			            part: ((any Api) -> Part)?,
			            step: __safeDI_Feature_Step_MockConfiguration,
			            safeDIBuilder: ((Token, Part, Step) -> Feature)?
			        ) {
			            self.token = token
			            self.part = part
			            self.step = step
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let token: (() -> Token)?
			        let part: ((any Api) -> Part)?
			        let step: __safeDI_Feature_Step_MockConfiguration
			        let safeDIBuilder: ((Token, Part, Step) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(token: Token, part: Part, step: Step, safeDIBuilder: ((Token, Part, Step) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(token, part, step) } else { Feature(token: token, part: part, step: step) }
			    }
			}

			/// Configuration for how `Step` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Step_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Feature>) -> Step)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Step` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Feature>) -> Step)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Feature>) -> Step)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Feature>) -> Step)?
			    }
			}

			extension Step {
			    static func __safeDI_init(featureBuilder: Instantiator<Feature>, safeDIBuilder: ((Instantiator<Feature>) -> Step)?) -> Step {
			        if let safeDIBuilder { safeDIBuilder(featureBuilder) } else { Step(featureBuilder: featureBuilder) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature
			            )
			        }

			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.feature = feature
			            }

			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        func __safeDI_feature() -> Feature {
			            func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(part: { values in __safeDI_apiBuilder_Feature_Part_Scope(token: values.token) }, step: { _ in __safeDI_apiBuilder_Feature_Step_Scope() })
			            }
			            func __safeDI_apiBuilder_Feature_Part_Scope(token: Token) -> Feature.SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api> {
			                .init(service: { _ in
			                    let service: any Api = LiveApi(token: token)
			                    return service
			                })
			            }
			            func __safeDI_apiBuilder_Feature_Step_Scope() -> Feature.SafeDIMockScope_Api.Step_Scope.__safeDI_Builder<any Api> {
			                .init(featureBuilder: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            _ = Feature.__safeDI_Feature_mock_CEE476DB6A85B313.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceBeneathEachBuildOfTheMockedTypeWithThatBuildsValues_whenPublicMockBuildsItselfInSendableFunctionItsPartReceives() async throws {
		try await expectOutput(
			of: Self.modules(feature: Self.featureBindingATokenAndAPartReceivingASendableBuilderOfIt, api: Self.sendableApiAndToken, liveApi: Self.liveApiReceivingAToken),
			probes: [DifferentialValueProbe("FeatureScreen.mock().feature.part.featureBuilder.instantiate().part.featureBuilder.instantiate()")],
			expectedFeature: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Feature {
			    nonisolated public enum SafeDIMockScope_Api {
			        nonisolated public struct part_Values {
			            public let token: Token
			            public let featureBuilder: SendableInstantiator<Feature>
			        }

			        nonisolated public enum Part_Scope {
			            nonisolated public struct service_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let service: (service_Values) -> __safeDI_Built

			                public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                    self.service = service
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(service: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let part: (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(part: @escaping (part_Values) -> SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.part = part
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(part: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableMockScope_Api {
			        nonisolated public struct featureBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let featureBuilder: @Sendable (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

			            public init(featureBuilder: @escaping @Sendable (featureBuilder_Values) -> SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
			                self.featureBuilder = featureBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(featureBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            token: (() -> Token)? = nil,
			            featureBuilder: __safeDI_Feature_Feature_MockConfiguration = .init(),
			            part: ((any Api, SendableInstantiator<Feature>) -> Part)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                token: token,
			                featureBuilder: featureBuilder,
			                part: part
			            )
			        }

			        public var token: (() -> Token)? { __safeDI_storage.token }
			        public var featureBuilder: __safeDI_Feature_Feature_MockConfiguration { __safeDI_storage.featureBuilder }
			        public var part: ((any Api, SendableInstantiator<Feature>) -> Part)? { __safeDI_storage.part }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                token: (() -> Token)?,
			                featureBuilder: __safeDI_Feature_Feature_MockConfiguration,
			                part: ((any Api, SendableInstantiator<Feature>) -> Part)?
			            ) {
			                self.token = token
			                self.featureBuilder = featureBuilder
			                self.part = part
			            }

			            let token: (() -> Token)?
			            let featureBuilder: __safeDI_Feature_Feature_MockConfiguration
			            let part: ((any Api, SendableInstantiator<Feature>) -> Part)?
			        }
			    }

			    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    public static func mock(
			        apiBuilder: @escaping () -> any Api,
			        apiSendableBuilder: @escaping @Sendable () -> any Api,
			        featureBuilder: SendableInstantiator<Feature>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        Feature.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), apiSendableBuilder: .init(__safeDI_noScope: apiSendableBuilder), featureBuilder: featureBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        apiBuilder __safeDI_apiBuilder: Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
			        apiSendableBuilder __safeDI_apiSendableBuilder: Feature.SafeDISendableMockScope_Api.__safeDI_Builder<any Api>,
			        featureBuilder: SendableInstantiator<Feature>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Feature {
			        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
			        let __safeDI_featureBuilder__featureBuilder_token_safeDIBuilder = safeDIOverrides.featureBuilder.token
			        let __safeDI_featureBuilder__featureBuilder_part_safeDIBuilder = safeDIOverrides.featureBuilder.part
			        let __safeDI_featureBuilder__safeDIBuilder = safeDIOverrides.featureBuilder.safeDIBuilder
			        @Sendable nonisolated func __safeDI_featureBuilder() -> Feature {
			            let __safeDI_apiSendableBuilder_featureBuilder = __safeDI_apiSendableBuilder.featureBuilder(SafeDISendableMockScope_Api.featureBuilder_Values())
			            let featureBuilder = if let featureBuilder { featureBuilder } else { SendableInstantiator<Feature>(__safeDI_featureBuilder) }
			            let token = if let safeDIBuilder = __safeDI_featureBuilder__featureBuilder_token_safeDIBuilder { safeDIBuilder() } else { Token() }
			            let __safeDI_apiSendableBuilder_part = __safeDI_apiSendableBuilder_featureBuilder.part(SafeDIMockScope_Api.part_Values(token: token, featureBuilder: featureBuilder))
			            let part: Part = __safeDI_part(featureBuilder: featureBuilder, __safeDI_apiSendableBuilder_part: __safeDI_apiSendableBuilder_part, safeDIOverrides: __safeDI_featureBuilder__featureBuilder_part_safeDIBuilder)
			            return Feature.__safeDI_init(token: token, part: part, safeDIBuilder: __safeDI_featureBuilder__safeDIBuilder)
			        }
			        @Sendable nonisolated func __safeDI_part(featureBuilder: SendableInstantiator<Feature>, __safeDI_apiSendableBuilder_part: SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api>, safeDIOverrides: ((any Api, SendableInstantiator<Feature>) -> Part)?) -> Part {
			            let service: any Api = __safeDI_apiSendableBuilder_part.service(SafeDIMockScope_Api.Part_Scope.service_Values())
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service, featureBuilder) } else { Part(service: service, featureBuilder: featureBuilder) }
			        }
			        let featureBuilder = if let featureBuilder { featureBuilder } else { SendableInstantiator<Feature>(__safeDI_featureBuilder) }
			        let __safeDI_apiBuilder_part = __safeDI_apiBuilder.part(SafeDIMockScope_Api.part_Values(token: token, featureBuilder: featureBuilder))
			        func __safeDI_part_(safeDIOverrides: ((any Api, SendableInstantiator<Feature>) -> Part)?) -> Part {
			            let service: any Api = __safeDI_apiBuilder_part.service(SafeDIMockScope_Api.Part_Scope.service_Values())
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service, featureBuilder) } else { Part(service: service, featureBuilder: featureBuilder) }
			        }
			        let part: Part = __safeDI_part_(safeDIOverrides: safeDIOverrides.part)
			        return Feature(token: token, part: part)
			    }
			}

			extension Feature {
			    public enum __safeDI_Feature_mock_5F54FDD9DA8EBFAB {}
			}
			#endif

			#if DEBUG
			/// Configuration for how `Feature` is constructed within the public mock trees of module `Feature`.
			nonisolated public struct __safeDI_Feature_Feature_MockConfiguration: Sendable {
			    public init(
			        token: (@Sendable () -> Token)? = nil,
			        part: (@Sendable (any Api, SendableInstantiator<Feature>) -> Part)? = nil,
			        _ safeDIBuilder: (@Sendable (Token, Part) -> Feature)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            token: token,
			            part: part,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var token: (@Sendable () -> Token)? { __safeDI_storage.token }
			    public var part: (@Sendable (any Api, SendableInstantiator<Feature>) -> Part)? { __safeDI_storage.part }
			    /// Overrides how `Feature` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Token, Part) -> Feature)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            token: (@Sendable () -> Token)?,
			            part: (@Sendable (any Api, SendableInstantiator<Feature>) -> Part)?,
			            safeDIBuilder: (@Sendable (Token, Part) -> Feature)?
			        ) {
			            self.token = token
			            self.part = part
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let token: (@Sendable () -> Token)?
			        let part: (@Sendable (any Api, SendableInstantiator<Feature>) -> Part)?
			        let safeDIBuilder: (@Sendable (Token, Part) -> Feature)?
			    }
			}

			extension Feature {
			    static func __safeDI_init(token: Token, part: Part, safeDIBuilder: (@Sendable (Token, Part) -> Feature)?) -> Feature {
			        if let safeDIBuilder { safeDIBuilder(token, part) } else { Feature(token: token, part: part) }
			    }
			}
			#endif

			""",
			expectedApp: """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension FeatureScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)? = nil,
			            feature: Feature.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                featureBuilder: featureBuilder,
			                feature: feature
			            )
			        }

			        var featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)? { __safeDI_storage.featureBuilder }
			        var feature: Feature.SafeDIOverrides { __safeDI_storage.feature }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)?,
			                feature: Feature.SafeDIOverrides
			            ) {
			                self.featureBuilder = featureBuilder
			                self.feature = feature
			            }

			            let featureBuilder: (@Sendable () -> Feature.SafeDIOverrides)?
			            let feature: Feature.SafeDIOverrides
			        }
			    }

			    static func mock(
			        apiBuilder: (() -> any Api)? = nil,
			        apiSendableBuilder: (@Sendable () -> any Api)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> FeatureScreen {
			        let __safeDI_featureBuilder__safeDIBuilder = safeDIOverrides.featureBuilder
			        @Sendable nonisolated func __safeDI_featureBuilder() -> Feature {
			            let featureBuilder = SendableInstantiator<Feature>(__safeDI_featureBuilder)
			            @Sendable nonisolated func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(part: { values in __safeDI_apiBuilder_Feature_Part_Scope(token: values.token) })
			            }
			            @Sendable nonisolated func __safeDI_apiBuilder_Feature_Part_Scope(token: Token) -> Feature.SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api> {
			                .init(service: { _ in
			                    let service: any Api = LiveApi(token: token)
			                    return service
			                })
			            }
			            @Sendable nonisolated func __safeDI_apiSendableBuilder_Feature() -> Feature.SafeDISendableMockScope_Api.__safeDI_Builder<any Api> {
			                .init(featureBuilder: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            _ = Feature.__safeDI_Feature_mock_5F54FDD9DA8EBFAB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Feature.__safeDI_mock(apiBuilder: apiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), apiSendableBuilder: apiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiSendableBuilder_Feature(), featureBuilder: featureBuilder, safeDIOverrides: __safeDI_featureBuilder__safeDIBuilder?() ?? .init())
			        }
			        let featureBuilder = SendableInstantiator<Feature>(__safeDI_featureBuilder)
			        func __safeDI_feature() -> Feature {
			            @Sendable nonisolated func __safeDI_apiBuilder_Feature() -> Feature.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
			                .init(part: { values in __safeDI_apiBuilder_Feature_Part_Scope(token: values.token) })
			            }
			            @Sendable nonisolated func __safeDI_apiBuilder_Feature_Part_Scope(token: Token) -> Feature.SafeDIMockScope_Api.Part_Scope.__safeDI_Builder<any Api> {
			                .init(service: { _ in
			                    let service: any Api = LiveApi(token: token)
			                    return service
			                })
			            }
			            @Sendable nonisolated func __safeDI_apiSendableBuilder_Feature() -> Feature.SafeDISendableMockScope_Api.__safeDI_Builder<any Api> {
			                .init(featureBuilder: { _ in __safeDI_apiBuilder_Feature() })
			            }
			            _ = Feature.__safeDI_Feature_mock_5F54FDD9DA8EBFAB.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Feature.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_Feature(), apiSendableBuilder: apiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiSendableBuilder_Feature(), featureBuilder: featureBuilder, safeDIOverrides: safeDIOverrides.feature)
			        }
			        let feature: Feature = __safeDI_feature()
			        return FeatureScreen(feature: feature)
			    }
			}
			#endif
			""",
		)
	}

	/// Expects `Feature`'s and `App`'s generated files to be exactly `expectedFeature` and `expectedApp`, each after the file
	/// header, every module to compile, and `App`'s mock to build, for each of `probes`, the values the same graph's mock
	/// builds inline: every declaration in one module, every public mock internal.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectOutput(
		of modules: [ModuleFixture],
		probes: [DifferentialValueProbe],
		expectedFeature: String,
		expectedApp: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		for (module, expected) in [("Feature", expectedFeature), ("App", expectedApp)] {
			let generated = output.modules[module]?.generatedFiles["\(module).swift"]
			#expect(generated == generatedFileHeader + expected, sourceLocation: sourceLocation)
			if let generated, generated != generatedFileHeader + expected {
				Issue.record(Comment(rawValue: "=== \(module).swift\n" + generated.dropFirst(generatedFileHeader.count)), sourceLocation: sourceLocation)
			}
		}
		guard compileVerificationIsEnabled else { return }
		let inlineModules = [ModuleFixture(
			name: "Feature",
			packageName: "feature",
			swiftFileContent: modules.flatMap(\.swiftFileContent).map {
				$0.replacingOccurrences(of: "import Core\n", with: "")
					.replacingOccurrences(of: "import Feature\n", with: "")
					.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true")
			},
		)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Core`, which declares the hole's protocol, `api`; `Feature`, which declares the public mock in `feature`; and `App`,
	/// another package, whose `FeatureScreen` mock calls it and whose `LiveApi` fills every place of it.
	private static func modules(feature: String, api: String = api, liveApi: String = liveApi) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "core", swiftFileContent: [api]),
			ModuleFixture(name: "Feature", packageName: "feature", swiftFileContent: [feature], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContent: [featureScreen, liveApi], dependencies: ["Core", "Feature"]),
		]
	}

	private static let api = """
	public protocol Api {}
	"""

	/// A public mock that builds itself again through `next`, with a place, `service`, nothing in `Feature` fulfills.
	private static let featureOpeningItself = """
	import Core
	import SafeDI

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable {
	    init(service: any Api, next: Instantiator<Feature>) {
	        self.service = service
	        self.next = next
	    }

	    @Instantiated let service: any Api
	    @Instantiated let next: Instantiator<Feature>
	}
	"""

	/// `api`, its protocol `Sendable`, so that a `Sendable` type can hold an `Api`.
	private static let sendableApi = """
	public protocol Api: Sendable {}
	"""

	/// `featureOpeningItself`, building itself again inside the `@Sendable` function of a `SendableInstantiator`.
	private static let featureOpeningItselfInSendableFunction = """
	import Core
	import SafeDI

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable, Sendable {
	    init(service: any Api, next: SendableInstantiator<Feature>) {
	        self.service = service
	        self.next = next
	    }

	    @Instantiated let service: any Api
	    @Instantiated let next: SendableInstantiator<Feature>
	}
	"""

	/// A public mock with a place, `service`, that builds a `Step` whose `featureBuilder` builds the mocked type again.
	private static let featureOpeningAStepThatOpensIt = """
	import Core
	import SafeDI

	@Instantiable
	public final class Step: Instantiable {
	    init(featureBuilder: Instantiator<Feature>) {
	        self.featureBuilder = featureBuilder
	    }

	    @Instantiated let featureBuilder: Instantiator<Feature>
	}

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable {
	    init(service: any Api, step: Step) {
	        self.service = service
	        self.step = step
	    }

	    @Instantiated let service: any Api
	    @Instantiated let step: Step
	}
	"""

	/// `featureOpeningAStepThatOpensIt`, its place, `service`, beneath a `Part` with a default-valued parameter, which its
	/// configuration holds: the mock's records would hand the places the cycle enters to one function of `Part` shared by
	/// both builds of `Feature`, where each build binds the place's builder of its own.
	private static let featureOpeningAStepThatOpensItBesideAConfiguredPart = """
	import Core
	import SafeDI

	@Instantiable
	public final class Part: Instantiable {
	    init(service: any Api, label: String = "part") {
	        self.service = service
	        self.label = label
	    }

	    @Instantiated let service: any Api
	    let label: String
	}

	@Instantiable
	public final class Step: Instantiable {
	    init(featureBuilder: Instantiator<Feature>) {
	        self.featureBuilder = featureBuilder
	    }

	    @Instantiated let featureBuilder: Instantiator<Feature>
	}

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable {
	    init(part: Part, step: Step) {
	        self.part = part
	        self.step = step
	    }

	    @Instantiated let part: Part
	    @Instantiated let step: Step
	}
	"""

	/// `api`, and a `Token`, a class, so that two builds of it differ by identity.
	private static let apiAndToken = """
	import SafeDI

	public protocol Api {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}
	"""

	/// `featureOpeningItself`, binding a `Token` of its own before its place, which reads it.
	private static let featureBindingATokenAndOpeningItself = """
	import Core
	import SafeDI

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable {
	    init(token: Token, service: any Api, next: Instantiator<Feature>) {
	        self.token = token
	        self.service = service
	        self.next = next
	    }

	    @Instantiated let token: Token
	    @Instantiated let service: any Api
	    @Instantiated let next: Instantiator<Feature>
	}
	"""

	/// A public mock that binds a `Token` and builds a `Part`, whose place reads the token, and builds itself again through
	/// `next`: each build of `Feature` fills its own `Part`'s place with its own token.
	private static let featureBindingATokenAndAPartAndOpeningItself = """
	import Core
	import SafeDI

	@Instantiable
	public final class Part: Instantiable {
	    init(service: any Api) {
	        self.service = service
	    }

	    @Instantiated let service: any Api
	}

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable {
	    init(token: Token, part: Part, next: Instantiator<Feature>) {
	        self.token = token
	        self.part = part
	        self.next = next
	    }

	    @Instantiated let token: Token
	    @Instantiated let part: Part
	    @Instantiated let next: Instantiator<Feature>
	}
	"""

	/// `featureBindingATokenAndAPartAndOpeningItself`, building itself again through a `Step`'s `featureBuilder` instead.
	private static let featureBindingATokenAndAPartAndOpeningAStepThatOpensIt = """
	import Core
	import SafeDI

	@Instantiable
	public final class Part: Instantiable {
	    init(service: any Api) {
	        self.service = service
	    }

	    @Instantiated let service: any Api
	}

	@Instantiable
	public final class Step: Instantiable {
	    init(featureBuilder: Instantiator<Feature>) {
	        self.featureBuilder = featureBuilder
	    }

	    @Instantiated let featureBuilder: Instantiator<Feature>
	}

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable {
	    init(token: Token, part: Part, step: Step) {
	        self.token = token
	        self.part = part
	        self.step = step
	    }

	    @Instantiated let token: Token
	    @Instantiated let part: Part
	    @Instantiated let step: Step
	}
	"""

	/// A public mock that binds a `Token` and builds a `Part`, whose place reads the token, and whose `featureBuilder`, a
	/// `SendableInstantiator` nothing in `Feature` builds, the mock builds: it builds `Feature` again inside its `@Sendable`
	/// function.
	private static let featureBindingATokenAndAPartReceivingASendableBuilderOfIt = """
	import Core
	import SafeDI

	@Instantiable
	public final class Part: Instantiable, Sendable {
	    init(service: any Api, featureBuilder: SendableInstantiator<Feature>) {
	        self.service = service
	        self.featureBuilder = featureBuilder
	    }

	    @Instantiated let service: any Api
	    @Received let featureBuilder: SendableInstantiator<Feature>
	}

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable, Sendable {
	    init(token: Token, part: Part) {
	        self.token = token
	        self.part = part
	    }

	    @Instantiated let token: Token
	    @Instantiated let part: Part
	}
	"""

	/// `apiAndToken`, both `Sendable`.
	private static let sendableApiAndToken = """
	import SafeDI

	public protocol Api: Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}
	"""

	/// A type in `App` whose mock calls `Feature`'s public mock.
	private static let featureScreen = """
	import Core
	import Feature
	import SafeDI

	@Instantiable(generateMock: true)
	public struct FeatureScreen: Instantiable {
	    public init(feature: Feature) {
	        self.feature = feature
	    }

	    @Instantiated let feature: Feature
	}
	"""

	/// `App`'s fulfiller of `Api`, which fills every place of `Feature`'s mock.
	private static let liveApi = """
	import Core
	import SafeDI

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public struct LiveApi: Api, Instantiable {
	    public init() {}
	}
	"""

	/// `liveApi`, receiving the `Token` of the build of `Feature` whose place it fills, which it stores.
	private static let liveApiReceivingAToken = """
	import Core
	import SafeDI

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public struct LiveApi: Api, Instantiable {
	    public init(token: Token) {
	        self.token = token
	    }

	    @Received let token: Token
	}
	"""

	private static let featureBuildingAConfiguredPartReceivingASendableBuilderOfIt = """
	import Core
	import SafeDI

	@Instantiable
	public final class Part: Instantiable, Sendable {
	    init(featureBuilder: SendableInstantiator<Feature>, stamp: Stamp = Stamp()) {
	        self.featureBuilder = featureBuilder
	    }

	    @Received let featureBuilder: SendableInstantiator<Feature>
	}

	@Instantiable(generateMock: .public)
	public final class Feature: Instantiable, Sendable {
	    init(part: Part, stamp: Stamp = Stamp()) {
	        self.part = part
	    }

	    @Instantiated let part: Part
	}
	"""

	private static let sendableApiAndStamp = """
	public protocol Api: Sendable {}

	public struct Stamp: Sendable {
	    public init() {}
	}
	"""
}
