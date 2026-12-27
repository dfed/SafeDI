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
/// a mock keeps the declared order of its properties, also where one of them leads back to the place around a loop.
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
	mutating func mock_bindsTokenBeforePageBuilder_whenPanelLeadsBackToMockedPageWhosePlaceIsHandedToken() async throws {
		// `Engine` can’t be built, so it is the mock’s place, and `mock()` binds the `token` that `Twin` receives before its
		// tree. A `Page` that a `Panel` opens hands the place that panel’s `token`, so the panel builds it first, though it
		// declares `pageBuilder` before it.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "App", packageName: "app", swiftFileContent: ["""
			public final class Engine {
				public init() {}
			}

			@Instantiable
			public final class Token: Instantiable {
				public init() {}
			}

			@Instantiable
			public final class Twin: Instantiable {
				public init(token: Token) {
					self.token = token
				}

				@Received public let token: Token
			}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
				public init(panelBuilder: Instantiator<Panel>) {
					self.panelBuilder = panelBuilder
				}

				@Instantiated public let panelBuilder: Instantiator<Panel>
			}

			@Instantiable
			public final class Panel: Instantiable {
				public init(pageBuilder: Instantiator<Page>, token: Token, engine: Engine, twin: Twin) {
					self.pageBuilder = pageBuilder
					self.token = token
					self.engine = engine
					self.twin = twin
				}

				@Instantiated public let pageBuilder: Instantiator<Page>
				@Instantiated public let token: Token
				@Instantiated public let engine: Engine
				@Received public let twin: Twin
			}
			"""])],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		PLACEHOLDER
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsItsOwnTokenToPagesPlaceInLaterRounds_whenPanelsTokenNeedsPlaceThatReadsThePageBuilder() async throws {
		// `Engine` and `Gear` can’t be built, so they are the mock’s places. The panel’s `token` needs `gear`, whose builder is
		// handed the panel’s `pageBuilder`, and a page opened again hands its `gate` a `token`: the panel’s stands after
		// `pageBuilder`, so the page’s place gets the one that `mock()` takes. It gets no `nil`, though `Twin` reads the token
		// only if available.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "App", packageName: "app", swiftFileContent: ["""
			public final class Engine {
				public init() {}
			}

			public final class Gear {
				public init() {}
			}

			@Instantiable
			public final class Token: Instantiable {
				public init(gear: Gear) {
					self.gear = gear
				}

				@Instantiated public let gear: Gear
			}

			@Instantiable
			public final class Twin: Instantiable {
				public init(token: Token?) {
					self.token = token
				}

				@Received(onlyIfAvailable: true) public let token: Token?
			}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
				public init(panelBuilder: Instantiator<Panel>, gate: Engine) {
					self.panelBuilder = panelBuilder
					self.gate = gate
				}

				@Instantiated public let panelBuilder: Instantiator<Panel>
				@Instantiated public let gate: Engine
			}

			@Instantiable
			public final class Panel: Instantiable {
				public init(pageBuilder: Instantiator<Page>, token: Token, twin: Twin) {
					self.pageBuilder = pageBuilder
					self.token = token
					self.twin = twin
				}

				@Instantiated public let pageBuilder: Instantiator<Page>
				@Instantiated public let token: Token
				@Received public let twin: Twin
			}
			"""])],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		PLACEHOLDER
		""")
	}

	/// The second album’s own `artist` is still being built where its caption reads one, so it hides the artist of the mock.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesOptionalReadOfLaterRoundEmpty_whenNearestDeclarationIsStillBeingBuilt(declaresCoverFirst: Bool) async throws {
		let cover = "@Instantiated public let cover: Cover"
		let artist = "@Instantiated public let artist: Artist"
		try await expectReleasedValues(
			of: [
				"""
				public final class Cover {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Artist: Instantiable {
				    public init(captionBuilder: Instantiator<Caption>, albumBuilder: Instantiator<Album>) {
				        self.captionBuilder = captionBuilder
				        self.albumBuilder = albumBuilder
				    }
				    @Instantiated public let captionBuilder: Instantiator<Caption>
				    @Instantiated public let albumBuilder: Instantiator<Album>
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Album: Instantiable {
				    public init(cover: Cover, artist: Artist) {
				        self.cover = cover
				        self.artist = artist
				    }
				    \(declaresCoverFirst ? cover : artist)
				    \(declaresCoverFirst ? artist : cover)
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Caption: Instantiable {
				    public init(artist: Artist?) {
				        self.artist = artist
				    }
				    @Received(onlyIfAvailable: true) public let artist: Artist?
				}
				""",
			],
			showing: """
			let passed = Artist.mock(coverBuilder: { Cover() })
			let first = Artist.mock(coverBuilder: { Cover() }, artist: passed)
			walk.show("the first round’s caption has the passed artist", first.captionBuilder.instantiate().artist === passed)
			let second = first.albumBuilder.instantiate().artist
			walk.show("the second round’s caption", second.captionBuilder.instantiate().artist as Any)
			walk.show("the third round’s caption", second.albumBuilder.instantiate().artist.captionBuilder.instantiate().artist as Any)
			""",
			printed: """
			the first round’s caption has the passed artist = true
			the second round’s caption = nil
			the third round’s caption = nil
			""",
			filesToDelete: &filesToDelete,
		)
	}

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
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_deskBuilder(up: SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<Badge>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Desk_MockConfiguration>) -> Desk {
		            let up_drawerBuilder = up.drawerBuilder(SafeDIMockScope_Badge.Desk_Scope.drawerBuilder_Values())
		            let drawerBuilder = Instantiator<Drawer> {
		                __safeDI_drawerBuilder(up: up_drawerBuilder, up_above: up, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.drawerBuilder))
		            }
		            let up_lampBuilder = up.lampBuilder(SafeDIMockScope_Badge.Desk_Scope.lampBuilder_Values(drawerBuilder: drawerBuilder))
		            let lampBuilder = Instantiator<Lamp> {
		                __safeDI_lampBuilder(up: up_lampBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.lampBuilder))
		            }
		            return Desk.__safeDI_init(drawerBuilder: drawerBuilder, lampBuilder: lampBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_drawerBuilder(up: SafeDIMockScope_Badge.Drawer_Scope.__safeDI_Builder<Badge>, up_above: SafeDIMockScope_Badge.Desk_Scope.__safeDI_Builder<Badge>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Drawer_MockConfiguration>) -> Drawer {
		            let deskBuilder = Instantiator<Desk> {
		                __safeDI_deskBuilder(up: up_above, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Desk_MockConfiguration()))
		            }
		            let up_lampBuilder = up.lampBuilder(SafeDIMockScope_Badge.Drawer_Scope.lampBuilder_Values(deskBuilder: deskBuilder))
		            let lampBuilder = Instantiator<Lamp> {
		                __safeDI_lampBuilder(up: up_lampBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.lampBuilder))
		            }
		            let badge: Badge = up.badge(SafeDIMockScope_Badge.Drawer_Scope.badge_Values(deskBuilder: deskBuilder, lampBuilder: lampBuilder))
		            return Drawer.__safeDI_init(deskBuilder: deskBuilder, lampBuilder: lampBuilder, badge: badge, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_lampBuilder(up: SafeDIMockScope_Badge.Lamp_Scope.__safeDI_Builder<Badge>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Lamp_MockConfiguration>) -> Lamp {
		            let deskBuilder = Instantiator<Desk> {
		                __safeDI_deskBuilder(up: up.deskBuilder(SafeDIMockScope_Badge.Lamp_Scope.deskBuilder_Values()), __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_Desk_MockConfiguration()))
		            }
		            return Lamp.__safeDI_init(deskBuilder: deskBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let __safeDI_badgeBuilder_deskBuilder = __safeDI_badgeBuilder.deskBuilder(SafeDIMockScope_Badge.deskBuilder_Values())
		        let deskBuilder = Instantiator<Desk> {
		            __safeDI_deskBuilder(up: __safeDI_badgeBuilder_deskBuilder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.deskBuilder))
		        }
		        let __safeDI_badgeBuilder_lampBuilder = __safeDI_badgeBuilder.lampBuilder(SafeDIMockScope_Badge.lampBuilder_Values(deskBuilder: deskBuilder))
		        let lampBuilder = Instantiator<Lamp> {
		            __safeDI_lampBuilder(up: __safeDI_badgeBuilder_lampBuilder, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.lampBuilder))
		        }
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
		nonisolated final class __safeDI_Place {
		    let slot: Int
		    let configured: AnyObject
		    let above: __safeDI_Place?
		    init(slot: Int, configured: AnyObject, above: __safeDI_Place?) {
		        self.slot = slot
		        self.configured = configured
		        self.above = above
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration) {
		        self.init(made: __safeDI_Made<Configuration>(configuration), top: nil)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func place(of slot: Int) -> __safeDI_Place? {
		        var next = top
		        while let place = next, place.slot != slot {
		            next = place.above
		        }
		        return next
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        if let place = place(of: slot), let found = place.configured as? __safeDI_Made<Handed> {
		            return __safeDI_Entered<Handed>(made: found, top: place)
		        }
		        let made = __safeDI_Made<Handed>(handed)
		        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, configured: made, above: top))
		    }
		}
		#endif

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
