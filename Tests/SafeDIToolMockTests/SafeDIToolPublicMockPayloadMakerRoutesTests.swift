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

/// A public mock's hole whose scope carrier only some routes of a cycle bind. `Two`'s public mock builds `X` and `Z`
/// through instantiators, each of which builds `Two` again, and `X` builds `Engine`, which the module cannot build (a hole
/// filled through `engineBuilder`). The carrier of an `X`'s engine is the `Two` whose `x` builds it: a `Two` that `Z`
/// builds makes it from `Z`'s carrier, and the mock root's own `Two` holds no carrier of its own, so its `X` reads the
/// root's builder. Inline (2.4.5), a lap that reaches a `Two` through no `Z` closes on the function above it and hands on
/// the carrier that function was given. The function that builds `Two` takes the maker of its carrier as an optional,
/// which a route that never binds `Z`'s carrier passes `nil`, and hands on the maker of the `X` carrier it was given; a
/// function every route of which binds its source keeps its maker non-optional. Each order of `Two`'s and `X`'s
/// properties generates, and a builder whose carriers tag each value with their scope path reads 2.4.5's carrier on every
/// route.
struct SafeDIToolPublicMockPayloadMakerRoutesTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Behavior Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilCarrierMakerOnRoutesThatNeverBindIt_whenTwoBuildsXBeforeZAndXBuildsTwoBeforeEngine() async throws {
		let output = try await generatedFiles(twoBuildsXFirst: true, xBuildsTwoFirst: true)
		#expect(output == [
			"Two+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Two {
			    nonisolated public enum SafeDIMockScope_Engine {
			        nonisolated public struct x_Values {}

			        nonisolated public struct z_Values {
			            public let x: Instantiator<X>
			        }

			        nonisolated public enum X_Scope {
			            nonisolated public struct two_Values {}

			            nonisolated public struct engine_Values {
			                public let two: Instantiator<Two>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>
			                public let engine: (engine_Values) -> __safeDI_Built

			                public init(two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>, engine: @escaping (engine_Values) -> __safeDI_Built) {
			                    self.two = two
			                    self.engine = engine
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(two: { _ in .init(__safeDI_noScope: __safeDI_builder) }, engine: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        nonisolated public enum Z_Scope {
			            nonisolated public struct two_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

			                public init(two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
			                    self.two = two
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(two: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let x: (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>
			            public let z: (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(x: @escaping (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>, z: @escaping (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.x = x
			                self.z = z
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(x: { _ in .init(__safeDI_noScope: __safeDI_builder) }, z: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            x: __safeDI_X_MockConfiguration = .init(),
			            z: __safeDI_Z_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                x: x,
			                z: z
			            )
			        }

			        public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }
			        public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                x: __safeDI_X_MockConfiguration,
			                z: __safeDI_Z_MockConfiguration
			            ) {
			                self.x = x
			                self.z = z
			            }

			            let x: __safeDI_X_MockConfiguration
			            let z: __safeDI_Z_MockConfiguration
			        }
			    }

			    public static func mock(
			        engineBuilder: @escaping () -> Engine,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
			        Two.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        engineBuilder __safeDI_engineBuilder: Two.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_engineBuilder_x = __safeDI_engineBuilder.x(SafeDIMockScope_Engine.x_Values())
			        let __safeDI_engineBuilder_x_make: () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_x }
			        func __safeDI_x(__safeDI_engineBuilder_x_make: @escaping () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x: SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_X_MockConfiguration>) -> X {
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            let engine: Engine = __safeDI_engineBuilder_x.engine(SafeDIMockScope_Engine.X_Scope.engine_Values(two: two))
			            return X.__safeDI_init(two: two, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_two(__safeDI_engineBuilder_x_make: @escaping () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
			            let __safeDI_engineBuilder_x = __safeDI_engineBuilder_x_make()
			            let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_X_MockConfiguration(), nearestOfType: true)) }
			            let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_Z_MockConfiguration())) }
			            return Two.__safeDI_init(x: x, z: z, safeDIBuilder: nil)
			        }
			        func __safeDI_z(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Z_MockConfiguration>) -> Z {
			            let __safeDI_engineBuilder_two = __safeDI_engineBuilder_two_make.map { make in make() }
			            let __safeDI_engineBuilder_x_make: () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = __safeDI_engineBuilder_two.map { __safeDI_engineBuilder_two in { () in __safeDI_engineBuilder_two.x(SafeDIMockScope_Engine.x_Values()) } } ?? __safeDI_engineBuilder_x_make
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            return Z.__safeDI_init(two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: nil, __safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.x, nearestOfType: true)) }
			        let __safeDI_engineBuilder_z = __safeDI_engineBuilder.z(SafeDIMockScope_Engine.z_Values(x: x))
			        let __safeDI_engineBuilder_two_make: () -> SafeDIMockScope_Engine.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_z.two(SafeDIMockScope_Engine.Z_Scope.two_Values()) }
			        let __safeDI_engineBuilder_x_makeThrough: () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_x }
			        let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_makeThrough, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.z)) }
			        return Two(x: x, z: z)
			    }
			}

			extension Two {
			    public enum __safeDI_Two_mock_E0B386A751E96FD4 {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Z` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Z_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Two>) -> Z)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Z` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Two>) -> Z)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Two>) -> Z)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Two>) -> Z)?
			    }
			}

			extension Z {
			    static func __safeDI_init(two: Instantiator<Two>, safeDIBuilder: ((Instantiator<Two>) -> Z)?) -> Z {
			        if let safeDIBuilder { safeDIBuilder(two) } else { Z(two: two) }
			    }
			}

			/// Configuration for how `Two` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Two_MockConfiguration {
			    public init(
			        x: __safeDI_X_MockConfiguration = .init(),
			        z: __safeDI_Z_MockConfiguration = .init(),
			        _ safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            x: x,
			            z: z,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }
			    public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }
			    /// Overrides how `Two` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            x: __safeDI_X_MockConfiguration,
			            z: __safeDI_Z_MockConfiguration,
			            safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)?
			        ) {
			            self.x = x
			            self.z = z
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let x: __safeDI_X_MockConfiguration
			        let z: __safeDI_Z_MockConfiguration
			        let safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)?
			    }
			}

			extension Two {
			    static func __safeDI_init(x: Instantiator<X>, z: Instantiator<Z>, safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)?) -> Two {
			        if let safeDIBuilder { safeDIBuilder(x, z) } else { Two(x: x, z: z) }
			    }
			}

			/// Configuration for how `X` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_X_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Two>, Engine) -> X)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Two>, Engine) -> X)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Two>, Engine) -> X)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Two>, Engine) -> X)?
			    }
			}

			extension X {
			    static func __safeDI_init(two: Instantiator<Two>, engine: Engine, safeDIBuilder: ((Instantiator<Two>, Engine) -> X)?) -> X {
			        if let safeDIBuilder { safeDIBuilder(two, engine) } else { X(two: two, engine: engine) }
			    }
			}
			#endif

			""",
		], "Unexpected output \(output ?? [:])")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilCarrierMakerOnRoutesThatNeverBindIt_whenTwoBuildsXBeforeZAndXBuildsEngineBeforeTwo() async throws {
		let output = try await generatedFiles(twoBuildsXFirst: true, xBuildsTwoFirst: false)
		#expect(output == [
			"Two+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Two {
			    nonisolated public enum SafeDIMockScope_Engine {
			        nonisolated public struct x_Values {}

			        nonisolated public struct z_Values {
			            public let x: Instantiator<X>
			        }

			        nonisolated public enum X_Scope {
			            nonisolated public struct engine_Values {}

			            nonisolated public struct two_Values {
			                public let engine: Engine
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let engine: (engine_Values) -> __safeDI_Built
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

			                public init(engine: @escaping (engine_Values) -> __safeDI_Built, two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
			                    self.engine = engine
			                    self.two = two
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(engine: { _ in __safeDI_builder() }, two: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum Z_Scope {
			            nonisolated public struct two_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

			                public init(two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
			                    self.two = two
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(two: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let x: (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>
			            public let z: (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(x: @escaping (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>, z: @escaping (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.x = x
			                self.z = z
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(x: { _ in .init(__safeDI_noScope: __safeDI_builder) }, z: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            x: __safeDI_X_MockConfiguration = .init(),
			            z: __safeDI_Z_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                x: x,
			                z: z
			            )
			        }

			        public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }
			        public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                x: __safeDI_X_MockConfiguration,
			                z: __safeDI_Z_MockConfiguration
			            ) {
			                self.x = x
			                self.z = z
			            }

			            let x: __safeDI_X_MockConfiguration
			            let z: __safeDI_Z_MockConfiguration
			        }
			    }

			    public static func mock(
			        engineBuilder: @escaping () -> Engine,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
			        Two.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        engineBuilder __safeDI_engineBuilder: Two.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_engineBuilder_x = __safeDI_engineBuilder.x(SafeDIMockScope_Engine.x_Values())
			        let __safeDI_engineBuilder_x_make: () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_x }
			        func __safeDI_x(__safeDI_engineBuilder_x: SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_x_make: @escaping () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_entered: __safeDI_Entered<__safeDI_X_MockConfiguration>) -> X {
			            let engine: Engine = __safeDI_engineBuilder_x.engine(SafeDIMockScope_Engine.X_Scope.engine_Values())
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            return X.__safeDI_init(engine: engine, two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_two(__safeDI_engineBuilder_x_make: @escaping () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
			            let __safeDI_engineBuilder_x = __safeDI_engineBuilder_x_make()
			            let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_X_MockConfiguration(), nearestOfType: true)) }
			            let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_Z_MockConfiguration())) }
			            return Two.__safeDI_init(x: x, z: z, safeDIBuilder: nil)
			        }
			        func __safeDI_z(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Z_MockConfiguration>) -> Z {
			            let __safeDI_engineBuilder_two = __safeDI_engineBuilder_two_make.map { make in make() }
			            let __safeDI_engineBuilder_x_make: () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = __safeDI_engineBuilder_two.map { __safeDI_engineBuilder_two in { () in __safeDI_engineBuilder_two.x(SafeDIMockScope_Engine.x_Values()) } } ?? __safeDI_engineBuilder_x_make
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            return Z.__safeDI_init(two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_two_make: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.x, nearestOfType: true)) }
			        let __safeDI_engineBuilder_z = __safeDI_engineBuilder.z(SafeDIMockScope_Engine.z_Values(x: x))
			        let __safeDI_engineBuilder_two_make: () -> SafeDIMockScope_Engine.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_z.two(SafeDIMockScope_Engine.Z_Scope.two_Values()) }
			        let __safeDI_engineBuilder_x_makeThrough: () -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_x }
			        let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_makeThrough, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.z)) }
			        return Two(x: x, z: z)
			    }
			}

			extension Two {
			    public enum __safeDI_Two_mock_6852EBCDAE31F4C8 {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Z` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Z_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Two>) -> Z)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Z` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Two>) -> Z)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Two>) -> Z)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Two>) -> Z)?
			    }
			}

			extension Z {
			    static func __safeDI_init(two: Instantiator<Two>, safeDIBuilder: ((Instantiator<Two>) -> Z)?) -> Z {
			        if let safeDIBuilder { safeDIBuilder(two) } else { Z(two: two) }
			    }
			}

			/// Configuration for how `Two` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Two_MockConfiguration {
			    public init(
			        x: __safeDI_X_MockConfiguration = .init(),
			        z: __safeDI_Z_MockConfiguration = .init(),
			        _ safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            x: x,
			            z: z,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }
			    public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }
			    /// Overrides how `Two` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            x: __safeDI_X_MockConfiguration,
			            z: __safeDI_Z_MockConfiguration,
			            safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)?
			        ) {
			            self.x = x
			            self.z = z
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let x: __safeDI_X_MockConfiguration
			        let z: __safeDI_Z_MockConfiguration
			        let safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)?
			    }
			}

			extension Two {
			    static func __safeDI_init(x: Instantiator<X>, z: Instantiator<Z>, safeDIBuilder: ((Instantiator<X>, Instantiator<Z>) -> Two)?) -> Two {
			        if let safeDIBuilder { safeDIBuilder(x, z) } else { Two(x: x, z: z) }
			    }
			}

			/// Configuration for how `X` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_X_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Engine, Instantiator<Two>) -> X)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Engine, Instantiator<Two>) -> X)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Engine, Instantiator<Two>) -> X)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Engine, Instantiator<Two>) -> X)?
			    }
			}

			extension X {
			    static func __safeDI_init(engine: Engine, two: Instantiator<Two>, safeDIBuilder: ((Engine, Instantiator<Two>) -> X)?) -> X {
			        if let safeDIBuilder { safeDIBuilder(engine, two) } else { X(engine: engine, two: two) }
			    }
			}
			#endif

			""",
		], "Unexpected output \(output ?? [:])")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilCarrierMakerOnRoutesThatNeverBindIt_whenTwoBuildsZBeforeXAndXBuildsTwoBeforeEngine() async throws {
		let output = try await generatedFiles(twoBuildsXFirst: false, xBuildsTwoFirst: true)
		#expect(output == [
			"Two+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Two {
			    nonisolated public enum SafeDIMockScope_Engine {
			        nonisolated public struct z_Values {}

			        nonisolated public struct x_Values {
			            public let z: Instantiator<Z>
			        }

			        nonisolated public enum Z_Scope {
			            nonisolated public struct two_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

			                public init(two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
			                    self.two = two
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(two: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum X_Scope {
			            nonisolated public struct two_Values {}

			            nonisolated public struct engine_Values {
			                public let two: Instantiator<Two>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>
			                public let engine: (engine_Values) -> __safeDI_Built

			                public init(two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>, engine: @escaping (engine_Values) -> __safeDI_Built) {
			                    self.two = two
			                    self.engine = engine
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(two: { _ in .init(__safeDI_noScope: __safeDI_builder) }, engine: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let z: (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>
			            public let x: (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(z: @escaping (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>, x: @escaping (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.z = z
			                self.x = x
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(z: { _ in .init(__safeDI_noScope: __safeDI_builder) }, x: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            z: __safeDI_Z_MockConfiguration = .init(),
			            x: __safeDI_X_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                z: z,
			                x: x
			            )
			        }

			        public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }
			        public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                z: __safeDI_Z_MockConfiguration,
			                x: __safeDI_X_MockConfiguration
			            ) {
			                self.z = z
			                self.x = x
			            }

			            let z: __safeDI_Z_MockConfiguration
			            let x: __safeDI_X_MockConfiguration
			        }
			    }

			    public static func mock(
			        engineBuilder: @escaping () -> Engine,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
			        Two.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        engineBuilder __safeDI_engineBuilder: Two.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_engineBuilder_z = __safeDI_engineBuilder.z(SafeDIMockScope_Engine.z_Values())
			        let __safeDI_engineBuilder_two_make: () -> SafeDIMockScope_Engine.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_z.two(SafeDIMockScope_Engine.Z_Scope.two_Values()) }
			        let __safeDI_engineBuilder_x_makeThrough: (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { (z: Instantiator<Z>) in let __safeDI_engineBuilder_two = __safeDI_engineBuilder_two_make(); return __safeDI_engineBuilder_two.x(SafeDIMockScope_Engine.x_Values(z: z)) }
			        func __safeDI_z(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Z_MockConfiguration>) -> Z {
			            let __safeDI_engineBuilder_two = __safeDI_engineBuilder_two_make.map { make in make() }
			            let __safeDI_engineBuilder_x_make: (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = __safeDI_engineBuilder_two.map { __safeDI_engineBuilder_two in { (z: Instantiator<Z>) in __safeDI_engineBuilder_two.x(SafeDIMockScope_Engine.x_Values(z: z)) } } ?? __safeDI_engineBuilder_x_make
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            return Z.__safeDI_init(two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_two(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
			            let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_Z_MockConfiguration())) }
			            let __safeDI_engineBuilder_x = __safeDI_engineBuilder_x_make(z)
			            let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_X_MockConfiguration(), nearestOfType: true)) }
			            return Two.__safeDI_init(z: z, x: x, safeDIBuilder: nil)
			        }
			        func __safeDI_x(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_x: SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_X_MockConfiguration>) -> X {
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            let engine: Engine = __safeDI_engineBuilder_x.engine(SafeDIMockScope_Engine.X_Scope.engine_Values(two: two))
			            return X.__safeDI_init(two: two, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_makeThrough, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.z)) }
			        let __safeDI_engineBuilder_x = __safeDI_engineBuilder.x(SafeDIMockScope_Engine.x_Values(z: z))
			        let __safeDI_engineBuilder_x_make: (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { (_: Instantiator<Z>) in __safeDI_engineBuilder_x }
			        let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_two_make: nil, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.x, nearestOfType: true)) }
			        return Two(z: z, x: x)
			    }
			}

			extension Two {
			    public enum __safeDI_Two_mock_D4FE9C9C61504C82 {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `X` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_X_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Two>, Engine) -> X)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Two>, Engine) -> X)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Two>, Engine) -> X)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Two>, Engine) -> X)?
			    }
			}

			extension X {
			    static func __safeDI_init(two: Instantiator<Two>, engine: Engine, safeDIBuilder: ((Instantiator<Two>, Engine) -> X)?) -> X {
			        if let safeDIBuilder { safeDIBuilder(two, engine) } else { X(two: two, engine: engine) }
			    }
			}

			/// Configuration for how `Two` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Two_MockConfiguration {
			    public init(
			        z: __safeDI_Z_MockConfiguration = .init(),
			        x: __safeDI_X_MockConfiguration = .init(),
			        _ safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            z: z,
			            x: x,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }
			    public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }
			    /// Overrides how `Two` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            z: __safeDI_Z_MockConfiguration,
			            x: __safeDI_X_MockConfiguration,
			            safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)?
			        ) {
			            self.z = z
			            self.x = x
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let z: __safeDI_Z_MockConfiguration
			        let x: __safeDI_X_MockConfiguration
			        let safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)?
			    }
			}

			extension Two {
			    static func __safeDI_init(z: Instantiator<Z>, x: Instantiator<X>, safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)?) -> Two {
			        if let safeDIBuilder { safeDIBuilder(z, x) } else { Two(z: z, x: x) }
			    }
			}

			/// Configuration for how `Z` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Z_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Two>) -> Z)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Z` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Two>) -> Z)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Two>) -> Z)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Two>) -> Z)?
			    }
			}

			extension Z {
			    static func __safeDI_init(two: Instantiator<Two>, safeDIBuilder: ((Instantiator<Two>) -> Z)?) -> Z {
			        if let safeDIBuilder { safeDIBuilder(two) } else { Z(two: two) }
			    }
			}
			#endif

			""",
		], "Unexpected output \(output ?? [:])")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilCarrierMakerOnRoutesThatNeverBindIt_whenTwoBuildsZBeforeXAndXBuildsEngineBeforeTwo() async throws {
		let output = try await generatedFiles(twoBuildsXFirst: false, xBuildsTwoFirst: false)
		#expect(output == [
			"Two+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Two {
			    nonisolated public enum SafeDIMockScope_Engine {
			        nonisolated public struct z_Values {}

			        nonisolated public struct x_Values {
			            public let z: Instantiator<Z>
			        }

			        nonisolated public enum Z_Scope {
			            nonisolated public struct two_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

			                public init(two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
			                    self.two = two
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(two: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum X_Scope {
			            nonisolated public struct engine_Values {}

			            nonisolated public struct two_Values {
			                public let engine: Engine
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let engine: (engine_Values) -> __safeDI_Built
			                public let two: (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

			                public init(engine: @escaping (engine_Values) -> __safeDI_Built, two: @escaping (two_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
			                    self.engine = engine
			                    self.two = two
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(engine: { _ in __safeDI_builder() }, two: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let z: (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>
			            public let x: (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(z: @escaping (z_Values) -> SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<__safeDI_Built>, x: @escaping (x_Values) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.z = z
			                self.x = x
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(z: { _ in .init(__safeDI_noScope: __safeDI_builder) }, x: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            z: __safeDI_Z_MockConfiguration = .init(),
			            x: __safeDI_X_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                z: z,
			                x: x
			            )
			        }

			        public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }
			        public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                z: __safeDI_Z_MockConfiguration,
			                x: __safeDI_X_MockConfiguration
			            ) {
			                self.z = z
			                self.x = x
			            }

			            let z: __safeDI_Z_MockConfiguration
			            let x: __safeDI_X_MockConfiguration
			        }
			    }

			    public static func mock(
			        engineBuilder: @escaping () -> Engine,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
			        Two.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        engineBuilder __safeDI_engineBuilder: Two.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Two {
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
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_engineBuilder_z = __safeDI_engineBuilder.z(SafeDIMockScope_Engine.z_Values())
			        let __safeDI_engineBuilder_two_make: () -> SafeDIMockScope_Engine.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_z.two(SafeDIMockScope_Engine.Z_Scope.two_Values()) }
			        let __safeDI_engineBuilder_x_makeThrough: (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { (z: Instantiator<Z>) in let __safeDI_engineBuilder_two = __safeDI_engineBuilder_two_make(); return __safeDI_engineBuilder_two.x(SafeDIMockScope_Engine.x_Values(z: z)) }
			        func __safeDI_z(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Z_MockConfiguration>) -> Z {
			            let __safeDI_engineBuilder_two = __safeDI_engineBuilder_two_make.map { make in make() }
			            let __safeDI_engineBuilder_x_make: (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = __safeDI_engineBuilder_two.map { __safeDI_engineBuilder_two in { (z: Instantiator<Z>) in __safeDI_engineBuilder_two.x(SafeDIMockScope_Engine.x_Values(z: z)) } } ?? __safeDI_engineBuilder_x_make
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            return Z.__safeDI_init(two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_two(__safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
			            let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_Z_MockConfiguration())) }
			            let __safeDI_engineBuilder_x = __safeDI_engineBuilder_x_make(z)
			            let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_X_MockConfiguration(), nearestOfType: true)) }
			            return Two.__safeDI_init(z: z, x: x, safeDIBuilder: nil)
			        }
			        func __safeDI_x(__safeDI_engineBuilder_x: SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_two_make: (() -> SafeDIMockScope_Engine.__safeDI_Builder<Engine>)?, __safeDI_engineBuilder_x_make: @escaping (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_X_MockConfiguration>) -> X {
			            let engine: Engine = __safeDI_engineBuilder_x.engine(SafeDIMockScope_Engine.X_Scope.engine_Values())
			            let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_Two_MockConfiguration())) }
			            return X.__safeDI_init(engine: engine, two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let z = Instantiator<Z> { __safeDI_z(__safeDI_engineBuilder_two_make: __safeDI_engineBuilder_two_make, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_makeThrough, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.z)) }
			        let __safeDI_engineBuilder_x = __safeDI_engineBuilder.x(SafeDIMockScope_Engine.x_Values(z: z))
			        let __safeDI_engineBuilder_x_make: (Instantiator<Z>) -> SafeDIMockScope_Engine.X_Scope.__safeDI_Builder<Engine> = { (_: Instantiator<Z>) in __safeDI_engineBuilder_x }
			        let x = Instantiator<X> { __safeDI_x(__safeDI_engineBuilder_x: __safeDI_engineBuilder_x, __safeDI_engineBuilder_two_make: nil, __safeDI_engineBuilder_x_make: __safeDI_engineBuilder_x_make, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.x, nearestOfType: true)) }
			        return Two(z: z, x: x)
			    }
			}

			extension Two {
			    public enum __safeDI_Two_mock_D25C23122F7BAD8E {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `X` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_X_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Engine, Instantiator<Two>) -> X)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Engine, Instantiator<Two>) -> X)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Engine, Instantiator<Two>) -> X)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Engine, Instantiator<Two>) -> X)?
			    }
			}

			extension X {
			    static func __safeDI_init(engine: Engine, two: Instantiator<Two>, safeDIBuilder: ((Engine, Instantiator<Two>) -> X)?) -> X {
			        if let safeDIBuilder { safeDIBuilder(engine, two) } else { X(engine: engine, two: two) }
			    }
			}

			/// Configuration for how `Two` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Two_MockConfiguration {
			    public init(
			        z: __safeDI_Z_MockConfiguration = .init(),
			        x: __safeDI_X_MockConfiguration = .init(),
			        _ safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            z: z,
			            x: x,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var z: __safeDI_Z_MockConfiguration { __safeDI_storage.z }
			    public var x: __safeDI_X_MockConfiguration { __safeDI_storage.x }
			    /// Overrides how `Two` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            z: __safeDI_Z_MockConfiguration,
			            x: __safeDI_X_MockConfiguration,
			            safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)?
			        ) {
			            self.z = z
			            self.x = x
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let z: __safeDI_Z_MockConfiguration
			        let x: __safeDI_X_MockConfiguration
			        let safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)?
			    }
			}

			extension Two {
			    static func __safeDI_init(z: Instantiator<Z>, x: Instantiator<X>, safeDIBuilder: ((Instantiator<Z>, Instantiator<X>) -> Two)?) -> Two {
			        if let safeDIBuilder { safeDIBuilder(z, x) } else { Two(z: z, x: x) }
			    }
			}

			/// Configuration for how `Z` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Z_MockConfiguration {
			    public init(
			        _ safeDIBuilder: ((Instantiator<Two>) -> Z)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Z` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((Instantiator<Two>) -> Z)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            safeDIBuilder: ((Instantiator<Two>) -> Z)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: ((Instantiator<Two>) -> Z)?
			    }
			}

			extension Z {
			    static func __safeDI_init(two: Instantiator<Two>, safeDIBuilder: ((Instantiator<Two>) -> Z)?) -> Z {
			        if let safeDIBuilder { safeDIBuilder(two) } else { Z(two: two) }
			    }
			}
			#endif

			""",
		], "Unexpected output \(output ?? [:])")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsCarrierMakersWithWorkLinearInTangles_whenPublicMockBuildsTanglesWhoseCarriersSomeRoutesNeverBind() async throws {
		// `Hub`'s public mock builds each tangle's `Two` by value, so a route through no `Z` reaches each tangle's `X`, and
		// every tangle's `Two` takes its carrier's maker as an optional. Doubling the tangles doubles the work of folding the
		// makers, never more.
		var work = [Int: Int]()
		for tangleCount in [8, 16] {
			var files = ["public final class Engine {}"]
			for tangle in 0..<tangleCount {
				files.append(Self.type(named: "X\(tangle)", attribute: "@Instantiable", properties: [("t\(tangle)", "Instantiator<Two\(tangle)>"), ("engine", "Engine")]))
				files.append(Self.type(named: "Z\(tangle)", attribute: "@Instantiable", properties: [("t\(tangle)", "Instantiator<Two\(tangle)>")]))
				files.append(Self.type(named: "Two\(tangle)", attribute: "@Instantiable", properties: [("z\(tangle)", "Instantiator<Z\(tangle)>"), ("x\(tangle)", "Instantiator<X\(tangle)>")]))
			}
			files.append(Self.type(named: "Hub", attribute: "@Instantiable(generateMock: .public)", properties: (0..<tangleCount).map { ("two\($0)", "Two\($0)") }))
			let workTotals = GenerationWorkTotals()
			let output = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			#expect(output.generatedFiles?["Hub+SafeDIMock.swift"]?.components(separatedBy: "_make.map { make in make() }").count == tangleCount + 1, "\(tangleCount) tangles")
			for recorded in workTotals.recorded where recorded.step == .foldingEdgeBindingParameters {
				work[tangleCount, default: 0] += recorded.elementCount
			}
		}
		#expect(work[8, default: 0] > 0)
		#expect(Double(work[16, default: 0]) <= 2.25 * Double(work[8, default: 0]), "\(work)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedFiles(twoBuildsXFirst: Bool, xBuildsTwoFirst: Bool) async throws -> [String: String]? {
		let xProperties = xBuildsTwoFirst ? [("two", "Instantiator<Two>"), ("engine", "Engine")] : [("engine", "Engine"), ("two", "Instantiator<Two>")]
		let twoProperties = twoBuildsXFirst ? [("x", "Instantiator<X>"), ("z", "Instantiator<Z>")] : [("z", "Instantiator<Z>"), ("x", "Instantiator<X>")]
		return try await executeSafeDIToolTest(
			swiftFileContent: [
				"public final class Engine {}",
				Self.type(named: "X", attribute: "@Instantiable", properties: xProperties),
				Self.type(named: "Z", attribute: "@Instantiable", properties: [("two", "Instantiator<Two>")]),
				Self.type(named: "Two", attribute: "@Instantiable(generateMock: .public)", properties: twoProperties),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		).generatedFiles
	}

	private static func type(named name: String, attribute: String, properties: [(label: String, type: String)]) -> String {
		"""
		\(attribute)
		public final class \(name): Instantiable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}
}
