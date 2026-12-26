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

/// Which builder of a public mock’s place carries which sibling. A test that supplies the builder reads its values there, so
/// a mock keeps the declared order of its properties, also where one of them leads back to the place around a loop, unless the
/// way goes through a fill of a library’s place (`BuildsOnEveryWayToPlaces`).
struct SafeDIToolPublicMockLoopValuesOrderTests: ~Copyable {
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
	mutating func mock_carriesDrawerBuilderInLampsValues_whenLampLeadsBackToThePlaceThroughTheDeskAlone() async throws {
		// `Badge` can’t be built, so it is the mock’s place. `Lamp` reaches it only through another `Desk`.
		// The last release hands each builder the same values.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "App", packageName: "app", swiftFileContent: ["""
			@Instantiable(generateMock: .public)
			public final class Atrium: Instantiable {
				public init(deskBuilder: Instantiator<Desk>, lampBuilder: Instantiator<Lamp>) {
					self.deskBuilder = deskBuilder
					self.lampBuilder = lampBuilder
				}

				@Instantiated public let deskBuilder: Instantiator<Desk>
				@Instantiated public let lampBuilder: Instantiator<Lamp>
			}

			@Instantiable
			public final class Desk: Instantiable {
				public init(drawerBuilder: Instantiator<Drawer>, lampBuilder: Instantiator<Lamp>) {
					self.drawerBuilder = drawerBuilder
					self.lampBuilder = lampBuilder
				}

				@Instantiated public let drawerBuilder: Instantiator<Drawer>
				@Instantiated public let lampBuilder: Instantiator<Lamp>
			}

			@Instantiable
			public final class Drawer: Instantiable {
				public init(deskBuilder: Instantiator<Desk>, lampBuilder: Instantiator<Lamp>, badge: Badge) {
					self.deskBuilder = deskBuilder
					self.lampBuilder = lampBuilder
					self.badge = badge
				}

				@Instantiated public let deskBuilder: Instantiator<Desk>
				@Instantiated public let lampBuilder: Instantiator<Lamp>
				@Instantiated public let badge: Badge
			}

			@Instantiable
			public final class Lamp: Instantiable {
				public init(deskBuilder: Instantiator<Desk>) {
					self.deskBuilder = deskBuilder
				}

				@Instantiated public let deskBuilder: Instantiator<Desk>
			}

			public final class Badge {
				public init() {}
			}
			"""])],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Atrium {
		    nonisolated public enum SafeDIMockScope_Badge {
		        nonisolated public struct deskBuilder_Values {}

		        nonisolated public struct lampBuilder_Values {
		            public let deskBuilder: Instantiator<Desk>
		        }

		        nonisolated public enum Desk_Scope {
		            nonisolated public struct drawerBuilder_Values {}

		            nonisolated public struct lampBuilder_Values {
		                public let drawerBuilder: Instantiator<Drawer>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drawerBuilder: (drawerBuilder_Values) -> SafeDIMockScope_Badge.Drawer_Scope.__safeDI_Builder<__safeDI_Built>
		                public let lampBuilder: (lampBuilder_Values) -> SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(drawerBuilder: @escaping (drawerBuilder_Values) -> SafeDIMockScope_Badge.Drawer_Scope.__safeDI_Builder<__safeDI_Built>, lampBuilder: @escaping (lampBuilder_Values) -> SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.drawerBuilder = drawerBuilder
		                    self.lampBuilder = lampBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(drawerBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, lampBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Lamp_Scope {
		            nonisolated public struct deskBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let deskBuilder: (deskBuilder_Values) -> SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(deskBuilder: @escaping (deskBuilder_Values) -> SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.deskBuilder = deskBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(deskBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Drawer_Scope {
		            nonisolated public struct lampBuilder_Values {
		                public let deskBuilder: Instantiator<Desk>
		            }

		            nonisolated public struct badge_Values {
		                public let deskBuilder: Instantiator<Desk>
		                public let lampBuilder: Instantiator<Lamp>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let lampBuilder: (lampBuilder_Values) -> SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<__safeDI_Built>
		                public let badge: (badge_Values) -> __safeDI_Built

		                public init(lampBuilder: @escaping (lampBuilder_Values) -> SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<__safeDI_Built>, badge: @escaping (badge_Values) -> __safeDI_Built) {
		                    self.lampBuilder = lampBuilder
		                    self.badge = badge
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(lampBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, badge: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let deskBuilder: (deskBuilder_Values) -> SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<__safeDI_Built>
		            public let lampBuilder: (lampBuilder_Values) -> SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(deskBuilder: @escaping (deskBuilder_Values) -> SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<__safeDI_Built>, lampBuilder: @escaping (lampBuilder_Values) -> SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.deskBuilder = deskBuilder
		                self.lampBuilder = lampBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(deskBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, lampBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            deskBuilder: __safeDI_App_Desk_MockConfiguration = .init(),
		            lampBuilder: __safeDI_App_Lamp_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                deskBuilder: deskBuilder,
		                lampBuilder: lampBuilder
		            )
		        }

		        public var deskBuilder: __safeDI_App_Desk_MockConfiguration { __safeDI_storage.deskBuilder }
		        public var lampBuilder: __safeDI_App_Lamp_MockConfiguration { __safeDI_storage.lampBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                deskBuilder: __safeDI_App_Desk_MockConfiguration,
		                lampBuilder: __safeDI_App_Lamp_MockConfiguration
		            ) {
		                self.deskBuilder = deskBuilder
		                self.lampBuilder = lampBuilder
		            }

		            let deskBuilder: __safeDI_App_Desk_MockConfiguration
		            let lampBuilder: __safeDI_App_Lamp_MockConfiguration
		        }
		    }

		    public static func mock(
		        badgeBuilder: @escaping () -> Badge,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Atrium {
		        Atrium.__safeDI_mock(badgeBuilder: .init(__safeDI_noScope: badgeBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        badgeBuilder __safeDI_badgeBuilder: Atrium.SafeDIMockScope_Badge.__safeDI_Builder<Badge>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Atrium {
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
		        let __safeDI_badgeBuilder_deskBuilder = __safeDI_badgeBuilder.deskBuilder(SafeDIMockScope_Badge.deskBuilder_Values())
		        func __safeDI_deskBuilder(__safeDI_badgeBuilder_deskBuilder: SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<Badge>, __safeDI_lampBuilder_reenter: Instantiator<Lamp>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_Desk_MockConfiguration>) -> Desk {
		            let __safeDI_deskBuilder_reenter: Instantiator<Desk> = Instantiator<Desk> { __safeDI_deskBuilder(__safeDI_badgeBuilder_deskBuilder: __safeDI_badgeBuilder_deskBuilder, __safeDI_lampBuilder_reenter: __safeDI_lampBuilder_reenter, __safeDI_entered: __safeDI_entered) }
		            let __safeDI_badgeBuilder_drawerBuilder = __safeDI_badgeBuilder_deskBuilder.drawerBuilder(SafeDIMockScope_Badge.Desk_Scope.drawerBuilder_Values())
		            let drawerBuilder = Instantiator<Drawer> { __safeDI_drawerBuilder(__safeDI_deskBuilder_reenter: __safeDI_deskBuilder_reenter, __safeDI_badgeBuilder_drawerBuilder: __safeDI_badgeBuilder_drawerBuilder, __safeDI_lampBuilder_reenter: __safeDI_lampBuilder_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.drawerBuilder, nearestOfType: true)) }
		            let lampBuilder = if let __safeDI_lampBuilder_reenter { __safeDI_lampBuilder_reenter } else { Instantiator<Lamp> { __safeDI_lampBuilder(__safeDI_deskBuilder_reenter: __safeDI_deskBuilder_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.lampBuilder)) } }
		            return Desk.__safeDI_init(drawerBuilder: drawerBuilder, lampBuilder: lampBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_drawerBuilder(__safeDI_deskBuilder_reenter: Instantiator<Desk>, __safeDI_badgeBuilder_drawerBuilder: SafeDIMockScope_Badge.Drawer_Scope.__safeDI_Builder<Badge>, __safeDI_lampBuilder_reenter: Instantiator<Lamp>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_Drawer_MockConfiguration>) -> Drawer {
		            let deskBuilder = __safeDI_deskBuilder_reenter
		            let lampBuilder = if let __safeDI_lampBuilder_reenter { __safeDI_lampBuilder_reenter } else { Instantiator<Lamp> { __safeDI_lampBuilder(__safeDI_deskBuilder_reenter: __safeDI_deskBuilder_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.lampBuilder)) } }
		            let badge: Badge = __safeDI_badgeBuilder_drawerBuilder.badge(SafeDIMockScope_Badge.Drawer_Scope.badge_Values(deskBuilder: deskBuilder, lampBuilder: lampBuilder))
		            return Drawer.__safeDI_init(deskBuilder: deskBuilder, lampBuilder: lampBuilder, badge: badge, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_lampBuilder(__safeDI_deskBuilder_reenter: Instantiator<Desk>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Lamp_MockConfiguration>) -> Lamp {
		            let deskBuilder = __safeDI_deskBuilder_reenter
		            return Lamp.__safeDI_init(deskBuilder: deskBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let deskBuilder = Instantiator<Desk> { __safeDI_deskBuilder(__safeDI_badgeBuilder_deskBuilder: __safeDI_badgeBuilder_deskBuilder, __safeDI_lampBuilder_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.deskBuilder)) }
		        let __safeDI_badgeBuilder_lampBuilder = __safeDI_badgeBuilder.lampBuilder(SafeDIMockScope_Badge.lampBuilder_Values(deskBuilder: deskBuilder))
		        func __safeDI_lampBuilder_(__safeDI_entered: __safeDI_Entered<__safeDI_App_Lamp_MockConfiguration>) -> Lamp {
		            let __safeDI_lampBuilder_reenter: Instantiator<Lamp> = Instantiator<Lamp> { __safeDI_lampBuilder_(__safeDI_entered: __safeDI_entered) }
		            let __safeDI_badgeBuilder_deskBuilder = __safeDI_badgeBuilder_lampBuilder.deskBuilder(SafeDIMockScope_Badge.Lamp_Scope.deskBuilder_Values())
		            let deskBuilder = Instantiator<Desk> { __safeDI_deskBuilder(__safeDI_badgeBuilder_deskBuilder: __safeDI_badgeBuilder_deskBuilder, __safeDI_lampBuilder_reenter: __safeDI_lampBuilder_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Desk_MockConfiguration())) }
		            return Lamp.__safeDI_init(deskBuilder: deskBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let lampBuilder = Instantiator<Lamp> { __safeDI_lampBuilder_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.lampBuilder)) }
		        return Atrium(deskBuilder: deskBuilder, lampBuilder: lampBuilder)
		    }
		}

		extension Atrium {
		    public enum __safeDI_Atrium_mock_4849DE75DDEBC405 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Lamp` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Lamp_MockConfiguration {
		    public init(
		        _ safeDIBuilder: ((Instantiator<Desk>) -> Lamp)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Lamp` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Desk>) -> Lamp)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            safeDIBuilder: ((Instantiator<Desk>) -> Lamp)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: ((Instantiator<Desk>) -> Lamp)?
		    }
		}

		extension Lamp {
		    static func __safeDI_init(deskBuilder: Instantiator<Desk>, safeDIBuilder: ((Instantiator<Desk>) -> Lamp)?) -> Lamp {
		        if let safeDIBuilder { safeDIBuilder(deskBuilder) } else { Lamp(deskBuilder: deskBuilder) }
		    }
		}

		/// Configuration for how `Drawer` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Drawer_MockConfiguration {
		    public init(
		        lampBuilder: __safeDI_App_Lamp_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Instantiator<Desk>, Instantiator<Lamp>, Badge) -> Drawer)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            lampBuilder: lampBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var lampBuilder: __safeDI_App_Lamp_MockConfiguration { __safeDI_storage.lampBuilder }
		    /// Overrides how `Drawer` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Desk>, Instantiator<Lamp>, Badge) -> Drawer)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            lampBuilder: __safeDI_App_Lamp_MockConfiguration,
		            safeDIBuilder: ((Instantiator<Desk>, Instantiator<Lamp>, Badge) -> Drawer)?
		        ) {
		            self.lampBuilder = lampBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let lampBuilder: __safeDI_App_Lamp_MockConfiguration
		        let safeDIBuilder: ((Instantiator<Desk>, Instantiator<Lamp>, Badge) -> Drawer)?
		    }
		}

		extension Drawer {
		    static func __safeDI_init(deskBuilder: Instantiator<Desk>, lampBuilder: Instantiator<Lamp>, badge: Badge, safeDIBuilder: ((Instantiator<Desk>, Instantiator<Lamp>, Badge) -> Drawer)?) -> Drawer {
		        if let safeDIBuilder { safeDIBuilder(deskBuilder, lampBuilder, badge) } else { Drawer(deskBuilder: deskBuilder, lampBuilder: lampBuilder, badge: badge) }
		    }
		}

		/// Configuration for how `Desk` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Desk_MockConfiguration {
		    public init(
		        drawerBuilder: __safeDI_App_Drawer_MockConfiguration = .init(),
		        lampBuilder: __safeDI_App_Lamp_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Instantiator<Drawer>, Instantiator<Lamp>) -> Desk)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            drawerBuilder: drawerBuilder,
		            lampBuilder: lampBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var drawerBuilder: __safeDI_App_Drawer_MockConfiguration { __safeDI_storage.drawerBuilder }
		    public var lampBuilder: __safeDI_App_Lamp_MockConfiguration { __safeDI_storage.lampBuilder }
		    /// Overrides how `Desk` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Drawer>, Instantiator<Lamp>) -> Desk)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            drawerBuilder: __safeDI_App_Drawer_MockConfiguration,
		            lampBuilder: __safeDI_App_Lamp_MockConfiguration,
		            safeDIBuilder: ((Instantiator<Drawer>, Instantiator<Lamp>) -> Desk)?
		        ) {
		            self.drawerBuilder = drawerBuilder
		            self.lampBuilder = lampBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let drawerBuilder: __safeDI_App_Drawer_MockConfiguration
		        let lampBuilder: __safeDI_App_Lamp_MockConfiguration
		        let safeDIBuilder: ((Instantiator<Drawer>, Instantiator<Lamp>) -> Desk)?
		    }
		}

		extension Desk {
		    static func __safeDI_init(drawerBuilder: Instantiator<Drawer>, lampBuilder: Instantiator<Lamp>, safeDIBuilder: ((Instantiator<Drawer>, Instantiator<Lamp>) -> Desk)?) -> Desk {
		        if let safeDIBuilder { safeDIBuilder(drawerBuilder, lampBuilder) } else { Desk(drawerBuilder: drawerBuilder, lampBuilder: lampBuilder) }
		    }
		}
		#endif

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
