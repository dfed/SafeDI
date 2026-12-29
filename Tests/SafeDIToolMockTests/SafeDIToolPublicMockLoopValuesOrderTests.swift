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
	mutating func mock_bindsPageBuilderBeforeToken_whenPanelDeclaresItFirstAndLeadsBackToMockedPageWhosePlaceIsHandedToken() async throws {
		// `Engine` can’t be built, so it is the mock’s place, and `mock()` binds the `token` that `Twin` receives before its
		// tree. A `Page` that a `Panel` opens hands the place a `token` too. The panel builds its properties in the order it
		// declares them all the same, as SafeDI 2.4.6 does, so that page hands on the mock’s `token`.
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
		#if DEBUG
		extension Page {
		    nonisolated public enum SafeDIMockScope_Engine {
		        nonisolated public struct panelBuilder_Values {
		            public let token: Token
		            public let twin: Twin
		        }

		        nonisolated public enum Panel_Scope {
		            nonisolated public struct engine_Values {
		                public let pageBuilder: Instantiator<Page>
		                public let token: Token
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let engine: (engine_Values) -> __safeDI_Built

		                public init(engine: @escaping (engine_Values) -> __safeDI_Built) {
		                    self.engine = engine
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(engine: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let panelBuilder: (panelBuilder_Values) -> SafeDIMockScope_Engine.Panel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(panelBuilder: @escaping (panelBuilder_Values) -> SafeDIMockScope_Engine.Panel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.panelBuilder = panelBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(panelBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            token: (() -> Token)? = nil,
		            twin: ((Token) -> Twin)? = nil,
		            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                twin: twin,
		                panelBuilder: panelBuilder
		            )
		        }

		        public var token: (() -> Token)? { __safeDI_storage.token }
		        public var twin: ((Token) -> Twin)? { __safeDI_storage.twin }
		        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                twin: ((Token) -> Twin)?,
		                panelBuilder: __safeDI_App_Panel_MockConfiguration
		            ) {
		                self.token = token
		                self.twin = twin
		                self.panelBuilder = panelBuilder
		            }

		            let token: (() -> Token)?
		            let twin: ((Token) -> Twin)?
		            let panelBuilder: __safeDI_App_Panel_MockConfiguration
		        }
		    }

		    public static func mock(
		        engineBuilder: @escaping () -> Engine,
		        token: Token? = nil,
		        twin: Twin? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Page {
		        Page.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), token: token, twin: twin, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        engineBuilder __safeDI_engineBuilder: Page.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
		        token: Token? = nil,
		        twin: Twin? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Page {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let token = if let token { token } else { if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() } }
		        let twin = if let twin { twin } else { if let safeDIBuilder = safeDIOverrides.twin { safeDIBuilder(token) } else { Twin(token: token) } }
		        func __safeDI_panelBuilder(up: SafeDIMockScope_Engine.Panel_Scope.__safeDI_Builder<Engine>, token_above: Token, up_above: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Panel_MockConfiguration>) -> Panel {
		            let pageBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder(up: up_above, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_Page_MockConfiguration()))
		            }
		            let token = if let safeDIBuilder = __safeDI_entered.configuration.token { safeDIBuilder() } else { Token() }
		            let engine: Engine = up.engine(SafeDIMockScope_Engine.Panel_Scope.engine_Values(pageBuilder: pageBuilder, token: token))
		            return Panel.__safeDI_init(pageBuilder: pageBuilder, token: token, engine: engine, twin: twin, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_pageBuilder(up: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Page_MockConfiguration>) -> Page {
		            let up_panelBuilder = up.panelBuilder(SafeDIMockScope_Engine.panelBuilder_Values(token: token, twin: twin))
		            let panelBuilder = Instantiator<Panel> {
		                __safeDI_panelBuilder(up: up_panelBuilder, token_above: token, up_above: up, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.panelBuilder))
		            }
		            return Page.__safeDI_init(panelBuilder: panelBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let __safeDI_engineBuilder_panelBuilder = __safeDI_engineBuilder.panelBuilder(SafeDIMockScope_Engine.panelBuilder_Values(token: token, twin: twin))
		        let __safeDI_engineBuilder_panelBuilder2 = SafeDIMockScope_Engine.__safeDI_Builder<Engine>(panelBuilder: { [level = __safeDI_engineBuilder.panelBuilder(SafeDIMockScope_Engine.panelBuilder_Values(token: token, twin: twin))] _ in level })
		        let panelBuilder = Instantiator<Panel> {
		            __safeDI_panelBuilder(up: __safeDI_engineBuilder_panelBuilder, token_above: token, up_above: __safeDI_engineBuilder_panelBuilder2, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.panelBuilder))
		        }
		        return Page(panelBuilder: panelBuilder)
		    }
		}

		extension Page {
		    public enum __safeDI_Page_mock_6AC985C02427FE1B {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration {
		    public init(
		        token: (() -> Token)? = nil,
		        _ safeDIBuilder: ((Instantiator<Page>, Token, Engine, Twin) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            token: token,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var token: (() -> Token)? { __safeDI_storage.token }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Page>, Token, Engine, Twin) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            token: (() -> Token)?,
		            safeDIBuilder: ((Instantiator<Page>, Token, Engine, Twin) -> Panel)?
		        ) {
		            self.token = token
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let token: (() -> Token)?
		        let safeDIBuilder: ((Instantiator<Page>, Token, Engine, Twin) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(pageBuilder: Instantiator<Page>, token: Token, engine: Engine, twin: Twin, safeDIBuilder: ((Instantiator<Page>, Token, Engine, Twin) -> Panel)?) -> Panel {
		        if let safeDIBuilder { safeDIBuilder(pageBuilder, token, engine, twin) } else { Panel(pageBuilder: pageBuilder, token: token, engine: engine, twin: twin) }
		    }
		}

		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration {
		    public init(
		        panelBuilder: __safeDI_App_Panel_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Instantiator<Panel>) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            panelBuilder: panelBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Panel>) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            panelBuilder: __safeDI_App_Panel_MockConfiguration,
		            safeDIBuilder: ((Instantiator<Panel>) -> Page)?
		        ) {
		            self.panelBuilder = panelBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let panelBuilder: __safeDI_App_Panel_MockConfiguration
		        let safeDIBuilder: ((Instantiator<Panel>) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(panelBuilder: Instantiator<Panel>, safeDIBuilder: ((Instantiator<Panel>) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(panelBuilder) } else { Page(panelBuilder: panelBuilder) }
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
		#if DEBUG
		extension Page {
		    nonisolated public enum SafeDIMockScope_Engine {
		        nonisolated public struct panelBuilder_Values {
		            public let token: Token?
		            public let twin: Twin
		        }

		        nonisolated public struct gate_Values {
		            public let token: Token?
		            public let twin: Twin
		            public let panelBuilder: Instantiator<Panel>
		        }

		        nonisolated public enum Panel_Scope {
		            nonisolated public struct pageBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let pageBuilder: (pageBuilder_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>

		                public init(pageBuilder: @escaping (pageBuilder_Values) -> SafeDIMockScope_Engine.__safeDI_Builder<__safeDI_Built>) {
		                    self.pageBuilder = pageBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let panelBuilder: (panelBuilder_Values) -> SafeDIMockScope_Engine.Panel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let gate: (gate_Values) -> __safeDI_Built

		            public init(panelBuilder: @escaping (panelBuilder_Values) -> SafeDIMockScope_Engine.Panel_Scope.__safeDI_Builder<__safeDI_Built>, gate: @escaping (gate_Values) -> __safeDI_Built) {
		                self.panelBuilder = panelBuilder
		                self.gate = gate
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(panelBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, gate: { _ in __safeDI_builder() })
		            }
		        }
		    }

		    nonisolated public enum SafeDIMockScope_Gear {
		        nonisolated public struct panelBuilder_Values {
		            public let token: Token?
		            public let twin: Twin
		        }

		        nonisolated public enum Panel_Scope {
		            nonisolated public struct token_Values {
		                public let pageBuilder: Instantiator<Page>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let token: (token_Values) -> SafeDIMockScope_Gear.Token_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(token: @escaping (token_Values) -> SafeDIMockScope_Gear.Token_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.token = token
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(token: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Token_Scope {
		            nonisolated public struct gear_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let gear: (gear_Values) -> __safeDI_Built

		                public init(gear: @escaping (gear_Values) -> __safeDI_Built) {
		                    self.gear = gear
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(gear: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let panelBuilder: (panelBuilder_Values) -> SafeDIMockScope_Gear.Panel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(panelBuilder: @escaping (panelBuilder_Values) -> SafeDIMockScope_Gear.Panel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.panelBuilder = panelBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(panelBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            twin: ((Token?) -> Twin)? = nil,
		            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                twin: twin,
		                panelBuilder: panelBuilder
		            )
		        }

		        public var twin: ((Token?) -> Twin)? { __safeDI_storage.twin }
		        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                twin: ((Token?) -> Twin)?,
		                panelBuilder: __safeDI_App_Panel_MockConfiguration
		            ) {
		                self.twin = twin
		                self.panelBuilder = panelBuilder
		            }

		            let twin: ((Token?) -> Twin)?
		            let panelBuilder: __safeDI_App_Panel_MockConfiguration
		        }
		    }

		    public static func mock(
		        engineBuilder: @escaping () -> Engine,
		        gearBuilder: @escaping () -> Gear,
		        token: Token? = nil,
		        twin: Twin? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Page {
		        Page.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), gearBuilder: .init(__safeDI_noScope: gearBuilder), token: token, twin: twin, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        engineBuilder __safeDI_engineBuilder: Page.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
		        gearBuilder __safeDI_gearBuilder: Page.SafeDIMockScope_Gear.__safeDI_Builder<Gear>,
		        token: Token? = nil,
		        twin: Twin? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Page {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let twin = if let twin { twin } else { if let safeDIBuilder = safeDIOverrides.twin { safeDIBuilder(token) } else { Twin(token: token) } }
		        func __safeDI_panelBuilder(up: SafeDIMockScope_Gear.Panel_Scope.__safeDI_Builder<Gear>, token_above: Token?, up_above: SafeDIMockScope_Engine.Panel_Scope.__safeDI_Builder<Engine>, up_above2: SafeDIMockScope_Gear.__safeDI_Builder<Gear>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Panel_MockConfiguration>) -> Panel {
		            let pageBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder(up: up_above.pageBuilder(SafeDIMockScope_Engine.Panel_Scope.pageBuilder_Values()), up_above: up_above2, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_Page_MockConfiguration()))
		            }
		            let token: Token = __safeDI_token(up: up.token(SafeDIMockScope_Gear.Panel_Scope.token_Values(pageBuilder: pageBuilder)), safeDIBuilder: __safeDI_entered.configuration.token)
		            return Panel.__safeDI_init(pageBuilder: pageBuilder, token: token, twin: twin, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_pageBuilder(up: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Gear.__safeDI_Builder<Gear>, __safeDI_entered: __safeDI_Entered<__safeDI_App_Page_MockConfiguration>) -> Page {
		            let up_above_panelBuilder = up_above.panelBuilder(SafeDIMockScope_Gear.panelBuilder_Values(token: token, twin: twin))
		            let up_panelBuilder = up.panelBuilder(SafeDIMockScope_Engine.panelBuilder_Values(token: token, twin: twin))
		            let panelBuilder = Instantiator<Panel> {
		                __safeDI_panelBuilder(up: up_above_panelBuilder, token_above: token, up_above: up_panelBuilder, up_above2: up_above, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.panelBuilder))
		            }
		            let gate: Engine = up.gate(SafeDIMockScope_Engine.gate_Values(token: token, twin: twin, panelBuilder: panelBuilder))
		            return Page.__safeDI_init(panelBuilder: panelBuilder, gate: gate, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_token(up: SafeDIMockScope_Gear.Token_Scope.__safeDI_Builder<Gear>, safeDIBuilder: ((Gear) -> Token)?) -> Token {
		            let gear: Gear = up.gear(SafeDIMockScope_Gear.Token_Scope.gear_Values())
		            return if let safeDIBuilder { safeDIBuilder(gear) } else { Token(gear: gear) }
		        }
		        let __safeDI_engineBuilder_panelBuilder = __safeDI_engineBuilder.panelBuilder(SafeDIMockScope_Engine.panelBuilder_Values(token: token, twin: twin))
		        let __safeDI_gearBuilder_panelBuilder = __safeDI_gearBuilder.panelBuilder(SafeDIMockScope_Gear.panelBuilder_Values(token: token, twin: twin))
		        let __safeDI_gearBuilder_panelBuilder2 = SafeDIMockScope_Gear.__safeDI_Builder<Gear>(panelBuilder: { [level = __safeDI_gearBuilder.panelBuilder(SafeDIMockScope_Gear.panelBuilder_Values(token: token, twin: twin))] _ in level })
		        let panelBuilder = Instantiator<Panel> {
		            __safeDI_panelBuilder(up: __safeDI_gearBuilder_panelBuilder, token_above: token, up_above: __safeDI_engineBuilder_panelBuilder, up_above2: __safeDI_gearBuilder_panelBuilder2, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.panelBuilder))
		        }
		        let gate: Engine = __safeDI_engineBuilder.gate(SafeDIMockScope_Engine.gate_Values(token: token, twin: twin, panelBuilder: panelBuilder))
		        return Page(panelBuilder: panelBuilder, gate: gate)
		    }
		}

		extension Page {
		    public enum __safeDI_Page_mock_197C311620DFE35C {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration {
		    public init(
		        token: ((Gear) -> Token)? = nil,
		        _ safeDIBuilder: ((Instantiator<Page>, Token, Twin) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            token: token,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var token: ((Gear) -> Token)? { __safeDI_storage.token }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Page>, Token, Twin) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            token: ((Gear) -> Token)?,
		            safeDIBuilder: ((Instantiator<Page>, Token, Twin) -> Panel)?
		        ) {
		            self.token = token
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let token: ((Gear) -> Token)?
		        let safeDIBuilder: ((Instantiator<Page>, Token, Twin) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(pageBuilder: Instantiator<Page>, token: Token, twin: Twin, safeDIBuilder: ((Instantiator<Page>, Token, Twin) -> Panel)?) -> Panel {
		        if let safeDIBuilder { safeDIBuilder(pageBuilder, token, twin) } else { Panel(pageBuilder: pageBuilder, token: token, twin: twin) }
		    }
		}

		/// Configuration for how `Page` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Page_MockConfiguration {
		    public init(
		        panelBuilder: __safeDI_App_Panel_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Instantiator<Panel>, Engine) -> Page)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            panelBuilder: panelBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }
		    /// Overrides how `Page` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Panel>, Engine) -> Page)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            panelBuilder: __safeDI_App_Panel_MockConfiguration,
		            safeDIBuilder: ((Instantiator<Panel>, Engine) -> Page)?
		        ) {
		            self.panelBuilder = panelBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let panelBuilder: __safeDI_App_Panel_MockConfiguration
		        let safeDIBuilder: ((Instantiator<Panel>, Engine) -> Page)?
		    }
		}

		extension Page {
		    static func __safeDI_init(panelBuilder: Instantiator<Panel>, gate: Engine, safeDIBuilder: ((Instantiator<Panel>, Engine) -> Page)?) -> Page {
		        if let safeDIBuilder { safeDIBuilder(panelBuilder, gate) } else { Page(panelBuilder: panelBuilder, gate: gate) }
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

	/// The mock takes a builder for `Engine`, whose places are handed a `token`, the label of the panel’s badge too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_createsPropertiesInDeclaredOrder_whenOneLeadsBackToMockedTypeAndOneHasLabelOfPlacesValue(declaresDrawerFirst: Bool) async throws {
		let drawer = "@Instantiated public let drawer: Drawer"
		let token = "@Instantiated public let token: Badge"
		try await expectReleasedValues(
			of: [
				"""
				public final class Creations: @unchecked Sendable {
				    public static let shared = Creations()
				    public var names = [String]()
				}
				""",
				"""
				public final class Engine {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Badge: Instantiable {
				    public init() {
				        Creations.shared.names.append("badge")
				    }
				}
				""",
				"""
				@Instantiable
				public final class Twin: Instantiable {
				    public init(token: Token) {
				        self.token = token
				    }
				    @Received public let token: Token
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Page: Instantiable {
				    public init(panelBuilder: Instantiator<Panel>) {
				        self.panelBuilder = panelBuilder
				    }
				    @Instantiated public let panelBuilder: Instantiator<Panel>
				}
				""",
				"""
				@Instantiable
				public final class Drawer: Instantiable {
				    public init(pageBuilder: Instantiator<Page>) {
				        self.pageBuilder = pageBuilder
				        Creations.shared.names.append("drawer")
				    }
				    @Instantiated public let pageBuilder: Instantiator<Page>
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable {
				    public init(drawer: Drawer, token: Badge, engine: Engine, twin: Twin) {
				        self.drawer = drawer
				        self.token = token
				        self.engine = engine
				        self.twin = twin
				    }
				    \(declaresDrawerFirst ? drawer : token)
				    \(declaresDrawerFirst ? token : drawer)
				    @Instantiated public let engine: Engine
				    @Received public let twin: Twin
				}
				""",
			],
			showing: """
			let page = Page.mock(engineBuilder: { Engine() })
			let panel = page.panelBuilder.instantiate()
			walk.show("the first round", Creations.shared.names)
			Creations.shared.names = []
			_ = panel.drawer.pageBuilder.instantiate().panelBuilder.instantiate()
			walk.show("the second round", Creations.shared.names)
			""",
			printed: """
			the first round = \(declaresDrawerFirst ? #"["drawer", "badge"]"# : #"["badge", "drawer"]"#)
			the second round = \(declaresDrawerFirst ? #"["drawer", "badge"]"# : #"["badge", "drawer"]"#)
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// The second album’s own `artist` is still being built where its caption reads one, so it hides the artist of the mock.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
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

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPlaceTheMocksTokenInEachRound_whenPanelBindsItsOwnTokenAfterBuilderOfPage() async throws {
		// No type reads `token` from the page that a panel opens, only the place is handed it, and the panel’s own one isn’t
		// bound yet where the panel builds its `pageBuilder`.
		try await expectReleasedValues(
			of: [ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["App.swift": """
			public final class Engine {
			    public init() {}
			}

			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Twin: Instantiable {
			    public init(token: Token?) { self.token = token }
			    @Received(onlyIfAvailable: true) public let token: Token?
			}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
			    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
			    @Instantiated public let panelBuilder: Instantiator<Panel>
			}

			@Instantiable
			public final class Panel: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, engine: Engine, token: Token, twin: Twin) { self.pageBuilder = pageBuilder; self.engine = engine; self.token = token; self.twin = twin }
			    @Instantiated public let pageBuilder: Instantiator<Page>
			    @Instantiated public let engine: Engine
			    @Instantiated public let token: Token
			    @Received public let twin: Twin
			}
			"""])],
			showing: """
			nonisolated(unsafe) let token = Token()
			nonisolated(unsafe) var handed = [Bool]()
			nonisolated func level() -> Page.SafeDIMockScope_Engine.__safeDI_Builder<Engine> {
			    .init(panelBuilder: { values in
			        handed.append(values.token === token)
			        return .init(engine: { _ in Engine() })
			    })
			}
			let first = Page.__safeDI_mock(engineBuilder: level(), token: token)
			let second = first.panelBuilder.instantiate().pageBuilder.instantiate()
			_ = second.panelBuilder.instantiate().pageBuilder.instantiate()
			walk.show("mock’s token", Array(Set(handed)))
			""",
			printed: "mock’s token = [true]",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
