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

/// A mock’s `@Sendable` function reads its override from locals its parent’s body binds before it. A body that reads an
/// extraction’s locals holds no configuration to bind them from, and a call of another module’s public mock that takes no
/// overrides has no member of its configuration, so neither binds such a local from the configuration.
struct SafeDIToolMockSendableOverrideBindingTests: ~Copyable {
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
	mutating func mock_handsEachParentsLocalsToSharedSendableFunction_whenPublicMockRootAndActorInsideSendableExtractionBuildOneType() async throws {
		// `Log` is built under the root, which promotes it, and under `PanelActor` inside `Feed`’s `@Sendable` function, whose
		// body reads the extraction’s locals: that body hands `Log`’s one function those locals, never a member of a
		// configuration it does not hold.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable, Sendable {
				    public init(feedBuilder: SendableInstantiator<Feed>, title: String = "Root") {
				        self.feedBuilder = feedBuilder
				        self.title = title
				    }

				    @Instantiated let feedBuilder: SendableInstantiator<Feed>
				    let title: String
				}
				""",
				"""
				@Instantiable
				public final class Log: Instantiable, Sendable {
				    public init(title: String = "Log") {
				        self.title = title
				    }

				    let title: String
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable, Sendable {
				    public init(logBuilder: SendableInstantiator<Log>, panel: PanelActor, title: String = "Feed") {
				        self.logBuilder = logBuilder
				        self.panel = panel
				        self.title = title
				    }

				    @Received let logBuilder: SendableInstantiator<Log>
				    @Instantiated let panel: PanelActor
				    let title: String
				}
				""",
				"""
				@Instantiable
				public actor PanelActor: Instantiable {
				    public init(logBuilder: SendableInstantiator<Log>, title: String = "PanelActor") {
				        self.logBuilder = logBuilder
				        self.title = title
				    }

				    @Instantiated let logBuilder: SendableInstantiator<Log>
				    let title: String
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
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            logBuilder: __safeDI_Log_MockConfiguration = .init(),
		            feedBuilder: __safeDI_Feed_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                logBuilder: logBuilder,
		                feedBuilder: feedBuilder
		            )
		        }

		        public var logBuilder: __safeDI_Log_MockConfiguration { __safeDI_storage.logBuilder }
		        public var feedBuilder: __safeDI_Feed_MockConfiguration { __safeDI_storage.feedBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                logBuilder: __safeDI_Log_MockConfiguration,
		                feedBuilder: __safeDI_Feed_MockConfiguration
		            ) {
		                self.logBuilder = logBuilder
		                self.feedBuilder = feedBuilder
		            }

		            let logBuilder: __safeDI_Log_MockConfiguration
		            let feedBuilder: __safeDI_Feed_MockConfiguration
		        }
		    }

		    public static func mock(
		        title: String? = nil,
		        logBuilder: SendableInstantiator<Log>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(title: title, logBuilder: logBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        title: String? = nil,
		        logBuilder: SendableInstantiator<Log>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let title = title ?? ("Root")
		        let __safeDI_logBuilder__safeDIBuilder = safeDIOverrides.logBuilder.safeDIBuilder
		        let __safeDI_logBuilder__logBuilder_title = safeDIOverrides.logBuilder.title
		        @Sendable nonisolated func __safeDI_logBuilder(safeDIBuilder: (@Sendable (String) -> Log)?, title: @escaping @Sendable () -> String?) -> Log {
		            Log.__safeDI_init(title: title(), safeDIBuilder: safeDIBuilder)
		        }
		        let logBuilder = if let logBuilder { logBuilder } else { SendableInstantiator<Log> {
		            __safeDI_logBuilder(safeDIBuilder: __safeDI_logBuilder__safeDIBuilder, title: __safeDI_logBuilder__logBuilder_title)
		        } }
		        let __safeDI_feedBuilder__feedBuilder_panel_safeDIBuilder = safeDIOverrides.feedBuilder.panel.safeDIBuilder
		        let __safeDI_feedBuilder__feedBuilder_panel_title = safeDIOverrides.feedBuilder.panel.title
		        let __safeDI_feedBuilder__feedBuilder_panel_logBuilder_safeDIBuilder = safeDIOverrides.feedBuilder.panel.logBuilder.safeDIBuilder
		        let __safeDI_feedBuilder__feedBuilder_panel_logBuilder_title = safeDIOverrides.feedBuilder.panel.logBuilder.title
		        let __safeDI_feedBuilder__feedBuilder_title = safeDIOverrides.feedBuilder.title
		        let __safeDI_feedBuilder__safeDIBuilder = safeDIOverrides.feedBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_panel() -> PanelActor {
		            let logBuilder = SendableInstantiator<Log> {
		                __safeDI_logBuilder(safeDIBuilder: __safeDI_feedBuilder__feedBuilder_panel_logBuilder_safeDIBuilder, title: __safeDI_feedBuilder__feedBuilder_panel_logBuilder_title)
		            }
		            return PanelActor.__safeDI_init(logBuilder: logBuilder, title: __safeDI_feedBuilder__feedBuilder_panel_title(), safeDIBuilder: __safeDI_feedBuilder__feedBuilder_panel_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder() -> Feed {
		            let panel: PanelActor = __safeDI_panel()
		            return Feed.__safeDI_init(logBuilder: logBuilder, panel: panel, title: __safeDI_feedBuilder__feedBuilder_title(), safeDIBuilder: __safeDI_feedBuilder__safeDIBuilder)
		        }
		        let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
		        return Root(feedBuilder: feedBuilder, title: title)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_5AB25C1547A592CE {}
		}
		#endif
		""")
	}

	@Test
	mutating func mock_bindsNoOverrideLocal_whenSendableWrapperHoldsCallOfPublicMockThatTakesNoOverrides() async throws {
		// `Root` builds `Screen`, another module’s public mock that takes no overrides, in a `SendableLazilyInstantiated`, and
		// `Screen`’s `Service` builds `Screen` again: `Root`’s configuration has no member for the call, so its body binds
		// no local of one before the `@Sendable` function.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Screen.swift": """
			import SafeDI

			public protocol Service: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    init(service: any Service) {
			        self.service = service
			    }

			    @Instantiated let service: any Service
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": """
			import Feature
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(token: Token, screen: SendableLazilyInstantiated<Screen>) {
			        self.token = token
			        self.screen = screen
			    }

			    @Instantiated let token: Token
			    @Instantiated let screen: SendableLazilyInstantiated<Screen>
			}

			@Instantiable
			public final class Token: Instantiable, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable, @unchecked Sendable {
			    public init(token: Token, screenBuilder: Instantiator<Screen>) {
			        self.token = token
			        self.screenBuilder = screenBuilder
			    }

			    @Received let token: Token
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Feature"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let generated = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)

		#expect(generated.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?
		            ) {
		                self.token = token
		            }

		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        serviceSendableBuilder: (@Sendable () -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        @Sendable nonisolated func __safeDI_screen() -> Screen {
		            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values, token: Token) -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_screenBuilder() -> Screen {
		                        Screen.__safeDI_mock(serviceBuilder: serviceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(token: token))
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return DefaultService(token: token, screenBuilder: screenBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Screen(token: Token) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope, token: token) })
		            }
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(serviceBuilder: serviceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(token: token))
		        }
		        let screen = SendableLazilyInstantiated<Screen>(__safeDI_screen)
		        return Root(token: token, screen: screen)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_readsSharedNodesConfigurationExtractionBindsWhole_whenPlainParentInsideSendableExtractionAndPublicMockRootBuildOneType() async throws {
		// `Deck`, a public mock, promotes `Log`, which `Feed` receives, and `Panel`, built inside `Feed`’s `@Sendable`
		// extraction, builds `Log` too. `Log` builds another module’s public mock, so its one function takes its configuration
		// whole: `Panel`’s body reads the fields of the local `Feed`’s extraction binds whole along its path, as it holds no
		// configuration of its own to read them of.
		let modules = [
			ModuleFixture(name: "Core", packageName: "shop", swiftFileContentByFilePath: ["Core.swift": """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) { self.source = source }
			    @Instantiated public let source: any Source
			}
			"""]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": """
			import Core
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Deck: Instantiable, Sendable {
			    public init(feedBuilder: SendableInstantiator<Feed>, title: String = "Deck") { self.feedBuilder = feedBuilder; self.title = title }
			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			    let title: String
			}

			@Instantiable
			public final class Log: Instantiable, Sendable {
			    public init(card: Card, title: String = "Log") { self.card = card; self.title = title }
			    @Instantiated let card: Card
			    let title: String
			}

			@Instantiable
			public final class Feed: Instantiable, Sendable {
			    public init(logBuilder: SendableInstantiator<Log>, panel: Panel, title: String = "Feed") { self.logBuilder = logBuilder; self.panel = panel; self.title = title }
			    @Received let logBuilder: SendableInstantiator<Log>
			    @Instantiated let panel: Panel
			    let title: String
			}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(logBuilder: SendableInstantiator<Log>, title: String = "Panel") { self.logBuilder = logBuilder; self.title = title }
			    @Instantiated let logBuilder: SendableInstantiator<Log>
			    let title: String
			}
			"""], dependencies: ["Core"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let generated = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)

		#expect(generated.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            logBuilder: __safeDI_App_Log_MockConfiguration = .init(),
		            feedBuilder: __safeDI_App_Feed_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                logBuilder: logBuilder,
		                feedBuilder: feedBuilder
		            )
		        }

		        public var logBuilder: __safeDI_App_Log_MockConfiguration { __safeDI_storage.logBuilder }
		        public var feedBuilder: __safeDI_App_Feed_MockConfiguration { __safeDI_storage.feedBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                logBuilder: __safeDI_App_Log_MockConfiguration,
		                feedBuilder: __safeDI_App_Feed_MockConfiguration
		            ) {
		                self.logBuilder = logBuilder
		                self.feedBuilder = feedBuilder
		            }

		            let logBuilder: __safeDI_App_Log_MockConfiguration
		            let feedBuilder: __safeDI_App_Feed_MockConfiguration
		        }
		    }

		    public static func mock(
		        title: String? = nil,
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        logBuilder: SendableInstantiator<Log>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        Deck.__safeDI_mock(title: title, sourceSendableBuilder: sourceSendableBuilder, logBuilder: logBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        title: String? = nil,
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        logBuilder: SendableInstantiator<Log>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        let title = title ?? ("Deck")
		        let __safeDI_logBuilder__overrides = safeDIOverrides.logBuilder
		        let __safeDI_logBuilder__logBuilder_title = safeDIOverrides.logBuilder.title
		        let __safeDI_logBuilder__safeDIBuilder = safeDIOverrides.logBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_logBuilder(__safeDI_logBuilder__logBuilder_title: @escaping @Sendable () -> String?, __safeDI_logBuilder__safeDIBuilder: (@Sendable (Card, String) -> Log)?, safeDIOverrides: __safeDI_App_Log_MockConfiguration) -> Log {
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = safeDIOverrides.card { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let card: Card = __safeDI_card()
		            return Log.__safeDI_init(card: card, title: __safeDI_logBuilder__logBuilder_title(), safeDIBuilder: __safeDI_logBuilder__safeDIBuilder)
		        }
		        let logBuilder = if let logBuilder { logBuilder } else { SendableInstantiator<Log> {
		            __safeDI_logBuilder(__safeDI_logBuilder__logBuilder_title: __safeDI_logBuilder__logBuilder_title, __safeDI_logBuilder__safeDIBuilder: __safeDI_logBuilder__safeDIBuilder, safeDIOverrides: __safeDI_logBuilder__overrides)
		        } }
		        let __safeDI_feedBuilder__feedBuilder_panel_safeDIBuilder = safeDIOverrides.feedBuilder.panel.safeDIBuilder
		        let __safeDI_feedBuilder__feedBuilder_panel_title = safeDIOverrides.feedBuilder.panel.title
		        let __safeDI_feedBuilder__feedBuilder_panel_logBuilder = safeDIOverrides.feedBuilder.panel.logBuilder
		        let __safeDI_feedBuilder__feedBuilder_title = safeDIOverrides.feedBuilder.title
		        let __safeDI_feedBuilder__safeDIBuilder = safeDIOverrides.feedBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_panel() -> Panel {
		            let __safeDI_logBuilder__overrides = __safeDI_feedBuilder__feedBuilder_panel_logBuilder
		            let __safeDI_logBuilder__logBuilder_title = __safeDI_feedBuilder__feedBuilder_panel_logBuilder.title
		            let __safeDI_logBuilder__safeDIBuilder = __safeDI_feedBuilder__feedBuilder_panel_logBuilder.safeDIBuilder
		            let logBuilder = SendableInstantiator<Log> {
		                __safeDI_logBuilder(__safeDI_logBuilder__logBuilder_title: __safeDI_logBuilder__logBuilder_title, __safeDI_logBuilder__safeDIBuilder: __safeDI_logBuilder__safeDIBuilder, safeDIOverrides: __safeDI_logBuilder__overrides)
		            }
		            return Panel.__safeDI_init(logBuilder: logBuilder, title: __safeDI_feedBuilder__feedBuilder_panel_title(), safeDIBuilder: __safeDI_feedBuilder__feedBuilder_panel_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder() -> Feed {
		            let panel: Panel = __safeDI_panel()
		            return Feed.__safeDI_init(logBuilder: logBuilder, panel: panel, title: __safeDI_feedBuilder__feedBuilder_title(), safeDIBuilder: __safeDI_feedBuilder__safeDIBuilder)
		        }
		        let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
		        return Deck(feedBuilder: feedBuilder, title: title)
		    }
		}

		extension Deck {
		    public enum __safeDI_Deck_mock_1E6DDA73501E23BF {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Log` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Log_MockConfiguration: Sendable {
		    public init(
		        card: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		        title: @autoclosure @escaping @Sendable () -> String? = nil,
		        _ safeDIBuilder: (@Sendable (Card, String) -> Log)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            card: card,
		            title: title,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var card: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		    /// `nil` keeps the default of `Log`’s `title`.
		    public var title: @Sendable () -> String? { __safeDI_storage.title }
		    /// Overrides how `Log` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Card, String) -> Log)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            card: (@Sendable (@escaping () -> any Source) -> Card)?,
		            title: @escaping @Sendable () -> String?,
		            safeDIBuilder: (@Sendable (Card, String) -> Log)?
		        ) {
		            self.card = card
		            self.title = title
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let card: (@Sendable (@escaping () -> any Source) -> Card)?
		        let title: @Sendable () -> String?
		        let safeDIBuilder: (@Sendable (Card, String) -> Log)?
		    }
		}

		extension Log {
		    static func __safeDI_init(card: Card, title: String?, safeDIBuilder: (@Sendable (Card, String) -> Log)?) -> Log {
		        let title = title ?? ("Log")
		        return if let safeDIBuilder { safeDIBuilder(card, title) } else { Log(card: card, title: title) }
		    }
		}

		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        logBuilder: __safeDI_App_Log_MockConfiguration = .init(),
		        title: @autoclosure @escaping @Sendable () -> String? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Log>, String) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            logBuilder: logBuilder,
		            title: title,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var logBuilder: __safeDI_App_Log_MockConfiguration { __safeDI_storage.logBuilder }
		    /// `nil` keeps the default of `Panel`’s `title`.
		    public var title: @Sendable () -> String? { __safeDI_storage.title }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Log>, String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            logBuilder: __safeDI_App_Log_MockConfiguration,
		            title: @escaping @Sendable () -> String?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Log>, String) -> Panel)?
		        ) {
		            self.logBuilder = logBuilder
		            self.title = title
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let logBuilder: __safeDI_App_Log_MockConfiguration
		        let title: @Sendable () -> String?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Log>, String) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(logBuilder: SendableInstantiator<Log>, title: String?, safeDIBuilder: (@Sendable (SendableInstantiator<Log>, String) -> Panel)?) -> Panel {
		        let title = title ?? ("Panel")
		        return if let safeDIBuilder { safeDIBuilder(logBuilder, title) } else { Panel(logBuilder: logBuilder, title: title) }
		    }
		}

		/// Configuration for how `Feed` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Feed_MockConfiguration: Sendable {
		    public init(
		        panel: __safeDI_App_Panel_MockConfiguration = .init(),
		        title: @autoclosure @escaping @Sendable () -> String? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Log>, Panel, String) -> Feed)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            panel: panel,
		            title: title,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var panel: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panel }
		    /// `nil` keeps the default of `Feed`’s `title`.
		    public var title: @Sendable () -> String? { __safeDI_storage.title }
		    /// Overrides how `Feed` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Log>, Panel, String) -> Feed)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            panel: __safeDI_App_Panel_MockConfiguration,
		            title: @escaping @Sendable () -> String?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Log>, Panel, String) -> Feed)?
		        ) {
		            self.panel = panel
		            self.title = title
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let panel: __safeDI_App_Panel_MockConfiguration
		        let title: @Sendable () -> String?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Log>, Panel, String) -> Feed)?
		    }
		}

		extension Feed {
		    static func __safeDI_init(logBuilder: SendableInstantiator<Log>, panel: Panel, title: String?, safeDIBuilder: (@Sendable (SendableInstantiator<Log>, Panel, String) -> Feed)?) -> Feed {
		        let title = title ?? ("Feed")
		        return if let safeDIBuilder { safeDIBuilder(logBuilder, panel, title) } else { Feed(logBuilder: logBuilder, panel: panel, title: title) }
		    }
		}
		#endif

		""")
	}

	@Test
	mutating func mock_handsEachParentItsOwnPathsOverrides_whenActorBesideSendableExtractionBuildsSharedSendableNode() async throws {
		// `BoxActor`, an actor the root builds, and `Panel`, built inside `Feed`’s `@Sendable` extraction, each build `Log`,
		// which builds another module’s public mock: `Log` starts no extraction for the actor’s argument of its own, and
		// `Panel`’s body reads the fields of the configuration `Feed`’s extraction binds whole along its path.
		let modules = [
			ModuleFixture(name: "Core", packageName: "shop", swiftFileContentByFilePath: ["Core.swift": """
			import SafeDI

			public protocol Source: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable, Sendable {
			    init(source: any Source) { self.source = source }
			    @Instantiated public let source: any Source
			}
			"""]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": """
			import Core
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any Source).self])
			public final class DefaultSource: Source, Instantiable, Sendable {
			    public init() {}
			}
			@Instantiable
			public final class Log: Instantiable, Sendable {
			    public init(card: Card, title: String = "Log") { self.card = card; self.title = title }
			    @Instantiated let card: Card
			    let title: String
			}
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(box: BoxActor, feedBuilder: SendableInstantiator<Feed>) { self.box = box; self.feedBuilder = feedBuilder }
			    @Instantiated let box: BoxActor
			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			}

			@Instantiable
			public actor BoxActor: Instantiable {
			    public init(logBuilder: SendableInstantiator<Log>) { self.logBuilder = logBuilder }
			    @Instantiated let logBuilder: SendableInstantiator<Log>
			}

			@Instantiable
			public final class Feed: Instantiable, Sendable {
			    public init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(logBuilder: SendableInstantiator<Log>) { self.logBuilder = logBuilder }
			    @Instantiated let logBuilder: SendableInstantiator<Log>
			}
			"""], dependencies: ["Core"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let generated = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)

		#expect(generated.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            box: __safeDI_App_BoxActor_MockConfiguration = .init(),
		            feedBuilder: __safeDI_App_Feed_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                box: box,
		                feedBuilder: feedBuilder
		            )
		        }

		        public var box: __safeDI_App_BoxActor_MockConfiguration { __safeDI_storage.box }
		        public var feedBuilder: __safeDI_App_Feed_MockConfiguration { __safeDI_storage.feedBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                box: __safeDI_App_BoxActor_MockConfiguration,
		                feedBuilder: __safeDI_App_Feed_MockConfiguration
		            ) {
		                self.box = box
		                self.feedBuilder = feedBuilder
		            }

		            let box: __safeDI_App_BoxActor_MockConfiguration
		            let feedBuilder: __safeDI_App_Feed_MockConfiguration
		        }
		    }

		    public static func mock(
		        sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(sourceSendableBuilder: sourceSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        sourceSendableBuilder __safeDI_sourceSendableBuilder: (@Sendable () -> any Source)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        @Sendable nonisolated func __safeDI_logBuilder(__safeDI_logBuilder__logBuilder_title: @escaping @Sendable () -> String?, __safeDI_logBuilder__safeDIBuilder: (@Sendable (Card, String) -> Log)?, safeDIOverrides: __safeDI_App_Log_MockConfiguration) -> Log {
		            func __safeDI_card() -> Card {
		                func __safeDI_sourceBuilder_Card_source() -> any Source {
		                    let source: any Source = DefaultSource()
		                    return source
		                }
		                func __safeDI_sourceBuilder_Card() -> Card.SafeDIMockScope_Source.__safeDI_Builder<any Source> {
		                    .init(source: { _ in __safeDI_sourceBuilder_Card_source() })
		                }
		                _ = Card.__safeDI_Card_mock_4BB9C3C136C16C10.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = safeDIOverrides.card { safeDIBuilder({ if let __safeDI_sourceSendableBuilder { __safeDI_sourceSendableBuilder() } else { __safeDI_sourceBuilder_Card_source() } }) } else { Card.__safeDI_mock(sourceBuilder: __safeDI_sourceSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_sourceBuilder_Card()) }
		            }
		            let card: Card = __safeDI_card()
		            return Log.__safeDI_init(card: card, title: __safeDI_logBuilder__logBuilder_title(), safeDIBuilder: __safeDI_logBuilder__safeDIBuilder)
		        }
		        func __safeDI_box(safeDIOverrides: __safeDI_App_BoxActor_MockConfiguration) -> BoxActor {
		            let __safeDI_logBuilder__overrides = safeDIOverrides.logBuilder
		            let __safeDI_logBuilder__logBuilder_title = safeDIOverrides.logBuilder.title
		            let __safeDI_logBuilder__safeDIBuilder = safeDIOverrides.logBuilder.safeDIBuilder
		            let logBuilder = SendableInstantiator<Log> {
		                __safeDI_logBuilder(__safeDI_logBuilder__logBuilder_title: __safeDI_logBuilder__logBuilder_title, __safeDI_logBuilder__safeDIBuilder: __safeDI_logBuilder__safeDIBuilder, safeDIOverrides: __safeDI_logBuilder__overrides)
		            }
		            return BoxActor.__safeDI_init(logBuilder: logBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let box: BoxActor = __safeDI_box(safeDIOverrides: safeDIOverrides.box)
		        let __safeDI_feedBuilder__feedBuilder_panel_safeDIBuilder = safeDIOverrides.feedBuilder.panel.safeDIBuilder
		        let __safeDI_feedBuilder__feedBuilder_panel_logBuilder = safeDIOverrides.feedBuilder.panel.logBuilder
		        let __safeDI_feedBuilder__safeDIBuilder = safeDIOverrides.feedBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_panel() -> Panel {
		            let __safeDI_logBuilder__overrides = __safeDI_feedBuilder__feedBuilder_panel_logBuilder
		            let __safeDI_logBuilder__logBuilder_title = __safeDI_feedBuilder__feedBuilder_panel_logBuilder.title
		            let __safeDI_logBuilder__safeDIBuilder = __safeDI_feedBuilder__feedBuilder_panel_logBuilder.safeDIBuilder
		            let logBuilder = SendableInstantiator<Log> {
		                __safeDI_logBuilder(__safeDI_logBuilder__logBuilder_title: __safeDI_logBuilder__logBuilder_title, __safeDI_logBuilder__safeDIBuilder: __safeDI_logBuilder__safeDIBuilder, safeDIOverrides: __safeDI_logBuilder__overrides)
		            }
		            return Panel.__safeDI_init(logBuilder: logBuilder, safeDIBuilder: __safeDI_feedBuilder__feedBuilder_panel_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder() -> Feed {
		            let panel: Panel = __safeDI_panel()
		            return Feed.__safeDI_init(panel: panel, safeDIBuilder: __safeDI_feedBuilder__safeDIBuilder)
		        }
		        let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
		        return Root(box: box, feedBuilder: feedBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_E7ED9B92474E9FDF {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Log` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Log_MockConfiguration: Sendable {
		    public init(
		        card: (@Sendable (@escaping () -> any Source) -> Card)? = nil,
		        title: @autoclosure @escaping @Sendable () -> String? = nil,
		        _ safeDIBuilder: (@Sendable (Card, String) -> Log)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            card: card,
		            title: title,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var card: (@Sendable (@escaping () -> any Source) -> Card)? { __safeDI_storage.card }
		    /// `nil` keeps the default of `Log`’s `title`.
		    public var title: @Sendable () -> String? { __safeDI_storage.title }
		    /// Overrides how `Log` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Card, String) -> Log)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            card: (@Sendable (@escaping () -> any Source) -> Card)?,
		            title: @escaping @Sendable () -> String?,
		            safeDIBuilder: (@Sendable (Card, String) -> Log)?
		        ) {
		            self.card = card
		            self.title = title
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let card: (@Sendable (@escaping () -> any Source) -> Card)?
		        let title: @Sendable () -> String?
		        let safeDIBuilder: (@Sendable (Card, String) -> Log)?
		    }
		}

		extension Log {
		    static func __safeDI_init(card: Card, title: String?, safeDIBuilder: (@Sendable (Card, String) -> Log)?) -> Log {
		        let title = title ?? ("Log")
		        return if let safeDIBuilder { safeDIBuilder(card, title) } else { Log(card: card, title: title) }
		    }
		}

		/// Configuration for how `BoxActor` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_BoxActor_MockConfiguration {
		    public init(
		        logBuilder: __safeDI_App_Log_MockConfiguration = .init(),
		        _ safeDIBuilder: ((sending SendableInstantiator<Log>) -> BoxActor)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            logBuilder: logBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var logBuilder: __safeDI_App_Log_MockConfiguration { __safeDI_storage.logBuilder }
		    /// Overrides how `BoxActor` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((sending SendableInstantiator<Log>) -> BoxActor)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            logBuilder: __safeDI_App_Log_MockConfiguration,
		            safeDIBuilder: ((sending SendableInstantiator<Log>) -> BoxActor)?
		        ) {
		            self.logBuilder = logBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let logBuilder: __safeDI_App_Log_MockConfiguration
		        let safeDIBuilder: ((sending SendableInstantiator<Log>) -> BoxActor)?
		    }
		}

		extension BoxActor {
		    static func __safeDI_init(logBuilder: sending SendableInstantiator<Log>, safeDIBuilder: ((sending SendableInstantiator<Log>) -> BoxActor)?) -> BoxActor {
		        if let safeDIBuilder { safeDIBuilder(logBuilder) } else { BoxActor(logBuilder: logBuilder) }
		    }
		}

		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        logBuilder: __safeDI_App_Log_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Log>) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            logBuilder: logBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var logBuilder: __safeDI_App_Log_MockConfiguration { __safeDI_storage.logBuilder }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Log>) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            logBuilder: __safeDI_App_Log_MockConfiguration,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Log>) -> Panel)?
		        ) {
		            self.logBuilder = logBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let logBuilder: __safeDI_App_Log_MockConfiguration
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Log>) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(logBuilder: SendableInstantiator<Log>, safeDIBuilder: (@Sendable (SendableInstantiator<Log>) -> Panel)?) -> Panel {
		        if let safeDIBuilder { safeDIBuilder(logBuilder) } else { Panel(logBuilder: logBuilder) }
		    }
		}

		/// Configuration for how `Feed` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Feed_MockConfiguration: Sendable {
		    public init(
		        panel: __safeDI_App_Panel_MockConfiguration = .init(),
		        _ safeDIBuilder: (@Sendable (Panel) -> Feed)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            panel: panel,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var panel: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panel }
		    /// Overrides how `Feed` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Panel) -> Feed)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            panel: __safeDI_App_Panel_MockConfiguration,
		            safeDIBuilder: (@Sendable (Panel) -> Feed)?
		        ) {
		            self.panel = panel
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let panel: __safeDI_App_Panel_MockConfiguration
		        let safeDIBuilder: (@Sendable (Panel) -> Feed)?
		    }
		}

		extension Feed {
		    static func __safeDI_init(panel: Panel, safeDIBuilder: (@Sendable (Panel) -> Feed)?) -> Feed {
		        if let safeDIBuilder { safeDIBuilder(panel) } else { Feed(panel: panel) }
		    }
		}
		#endif

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
