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

/// The module's pass of one builder per mocked type: which rows a mocked type's extension builds once (its home), with the
/// parameters the home takes, and which rows every world keeps as a local function, and why.
struct SafeDIToolMockBuilderHomesTests: ~Copyable {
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
	mutating func homes_takeCapturedReadsBeforeConfiguration_whenMockedTypeReceivesValueMockRootBuilds() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: Feature home(captured token: Token | own safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenMockedTypesInitializerIsNonisolated() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    nonisolated public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: local, nonisolated initializer",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_takeReadAsOwnParameter_whenFunctionAboveRowForwardsIt() async throws {
		let rows = try await Self.homesReport { try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct AlphaRoot: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct BetaRoot: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable {
				    public init(token: Token, feature: Feature) {
				        self.token = token
				        self.feature = feature
				    }

				    @Forwarded let token: Token
				    @Instantiated let feature: Feature
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct Feature: Instantiable {
				    public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public struct Leaf: Instantiable {
				    public init() {}
				}
				""",
				"""
				public struct Token {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		) }
		#expect(rows == [
			"0 feature: Feature: Feature home(captured  | own token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenRowsFunctionIsHandedNoConfiguration() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: Instantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init() {}
		}
		""")
		#expect(rows == [
			"0 featureBuilder: Instantiator<Feature>: local, not handed its configuration",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_giveRowAHome_whenTypeHasNoMock() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable
		public struct Feature: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: Feature home(captured token: Token | own safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_homeTakesLabelOnce_whenModulesPassTakesValueRowCapturesAsParameter() async throws {
		// `HoleImpl`'s row captures `token`, but the module's pass places its function beside `FeaturePanel`'s, whose calls
		// hand it `token`, so the pass's text takes `token` as a parameter: the home takes it once, as that parameter.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class AppHub: Instantiable, Sendable {
				    public init(appScreen: AppScreen) {
				        self.appScreen = appScreen
				    }

				    @Instantiated let appScreen: AppScreen
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class AppScreen: Instantiable, Sendable {
				    public init(widget: Widget, featureSeam: FeatureSeam) {
				        self.widget = widget
				        self.featureSeam = featureSeam
				    }

				    @Instantiated let widget: Widget
				    @Instantiated let featureSeam: FeatureSeam
				}
				""",
				"""
				@Instantiable
				public final class FeaturePanel: Instantiable, Sendable {
				    public init(holeApi: any HoleApi, token: Token?) {
				        self.holeApi = holeApi
				        self.token = token
				    }

				    @Instantiated let holeApi: any HoleApi
				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable
				public final class FeatureSeam: Instantiable, Sendable {
				    public init(featurePanel: FeaturePanel) {
				        self.featurePanel = featurePanel
				    }

				    @Instantiated let featurePanel: FeaturePanel
				}
				""",
				"""
				public protocol HoleApi: Sendable {}

				@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
				public final class HoleImpl: Instantiable, HoleApi, Sendable {
				    public init(token: Token?, name: String = "") {
				        self.token = token
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable, Sendable {
				    public init(name: String = "") {}
				}
				""",
				"""
				@Instantiable
				public final class Widget: Instantiable, Sendable {
				    public init(token: Token) {
				        self.token = token
				    }

				    @Instantiated let token: Token
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["AppScreen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AppScreen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            widget: Widget.SafeDIMockConfiguration = .init(),
		            featureSeam: FeatureSeam.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                widget: widget,
		                featureSeam: featureSeam
		            )
		            self.token = token
		        }

		        var widget: Widget.SafeDIMockConfiguration { __safeDI_storage.widget }
		        var featureSeam: FeatureSeam.SafeDIMockConfiguration { __safeDI_storage.featureSeam }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                widget: Widget.SafeDIMockConfiguration,
		                featureSeam: FeatureSeam.SafeDIMockConfiguration
		            ) {
		                self.widget = widget
		                self.featureSeam = featureSeam
		            }

		            let widget: Widget.SafeDIMockConfiguration
		            let featureSeam: FeatureSeam.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AppScreen {
		        let token: Token? = safeDIOverrides.token
		        func __safeDI_widget(safeDIOverrides: Widget.SafeDIMockConfiguration) -> Widget {
		            let token: Token = Token.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.token)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token) } else { Widget(token: token) }
		        }
		        let widget: Widget = __safeDI_widget(safeDIOverrides: safeDIOverrides.widget)
		        func __safeDI_featureSeam(safeDIOverrides: FeatureSeam.SafeDIMockConfiguration) -> FeatureSeam {
		            let featurePanel: FeaturePanel = FeaturePanel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.featurePanel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(featurePanel) } else { FeatureSeam(featurePanel: featurePanel) }
		        }
		        let featureSeam: FeatureSeam = __safeDI_featureSeam(safeDIOverrides: safeDIOverrides.featureSeam)
		        return AppScreen(widget: widget, featureSeam: featureSeam)
		    }
		}
		#endif

		#if DEBUG
		extension AppScreen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            widget: Widget.SafeDIMockConfiguration = .init(),
		            featureSeam: FeatureSeam.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Widget, FeatureSeam) -> AppScreen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                widget: widget,
		                featureSeam: featureSeam,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var widget: Widget.SafeDIMockConfiguration { __safeDI_storage.widget }
		        var featureSeam: FeatureSeam.SafeDIMockConfiguration { __safeDI_storage.featureSeam }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Widget, FeatureSeam) -> AppScreen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                widget: Widget.SafeDIMockConfiguration,
		                featureSeam: FeatureSeam.SafeDIMockConfiguration,
		                safeDIBuilder: ((Widget, FeatureSeam) -> AppScreen)?
		            ) {
		                self.widget = widget
		                self.featureSeam = featureSeam
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let widget: Widget.SafeDIMockConfiguration
		            let featureSeam: FeatureSeam.SafeDIMockConfiguration
		            let safeDIBuilder: ((Widget, FeatureSeam) -> AppScreen)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension FeaturePanel {
		    static func __safeDI_mockBuilder(token: Token?, safeDIOverrides: FeaturePanel.SafeDIMockConfiguration) -> FeaturePanel {
		        let holeApi: any HoleApi = HoleImpl.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.holeApi)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holeApi, token) } else { FeaturePanel(holeApi: holeApi, token: token) }
		    }
		}

		extension HoleImpl {
		    static func __safeDI_mockBuilder(token: Token?, safeDIOverrides: HoleImpl.SafeDIMockConfiguration) -> HoleImpl {
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, safeDIOverrides.name) } else { HoleImpl(token: token, name: safeDIOverrides.name) }
		    }
		}

		extension Token {
		    static func __safeDI_mockBuilder(safeDIOverrides: Token.SafeDIMockConfiguration) -> Token {
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.name) } else { Token(name: safeDIOverrides.name) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AppScreen+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["AppHub+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AppHub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            appScreen: AppScreen.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                appScreen: appScreen
		            )
		            self.token = token
		        }

		        var appScreen: AppScreen.SafeDIMockConfiguration { __safeDI_storage.appScreen }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                appScreen: AppScreen.SafeDIMockConfiguration
		            ) {
		                self.appScreen = appScreen
		            }

		            let appScreen: AppScreen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AppHub {
		        let token: Token? = safeDIOverrides.token
		        func __safeDI_appScreen(safeDIOverrides: AppScreen.SafeDIMockConfiguration) -> AppScreen {
		            let widget: Widget = Widget.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.widget)
		            let featureSeam: FeatureSeam = FeatureSeam.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.featureSeam)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(widget, featureSeam) } else { AppScreen(widget: widget, featureSeam: featureSeam) }
		        }
		        let appScreen: AppScreen = __safeDI_appScreen(safeDIOverrides: safeDIOverrides.appScreen)
		        return AppHub(appScreen: appScreen)
		    }
		}
		#endif

		#if DEBUG
		extension FeatureSeam {
		    static func __safeDI_mockBuilder(token: Token?, safeDIOverrides: FeatureSeam.SafeDIMockConfiguration) -> FeatureSeam {
		        let featurePanel: FeaturePanel = FeaturePanel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.featurePanel)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(featurePanel) } else { FeatureSeam(featurePanel: featurePanel) }
		    }
		}

		extension Widget {
		    static func __safeDI_mockBuilder(safeDIOverrides: Widget.SafeDIMockConfiguration) -> Widget {
		        let token: Token = Token.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.token)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token) } else { Widget(token: token) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AppHub+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_hostsHomeOfTypeWithNoMockInFirstCallerInSourceOrder_whenCallersSortOtherwiseByName() async throws {
		// `ZetaRoot`'s file comes first by path and `AlphaRoot` first by name: the home of `Panel`, which has no mock,
		// sits in `ZetaRoot`'s file, and both mocks call it.
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"A/ZetaRoot.swift": """
					@Instantiable(generateMock: true)
					public struct ZetaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"B/AlphaRoot.swift": """
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"C/Screen.swift": """
					@Instantiable
					public struct Screen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"C/Panel.swift": """
					@Instantiable
					public struct Panel: Instantiable {
					    public init(token: Token, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Token
					    @Instantiated let leaf: Leaf
					}
					""",
					"D/Leaf.swift": """
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"D/Token.swift": """
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["ZetaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension ZetaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ZetaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let panel: Panel = Panel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Screen(panel: panel) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return ZetaRoot(token: token, screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["ZetaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let panel: Panel = Panel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Screen(panel: panel) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AlphaRoot+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeHasPublicMock() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: .public)
		public struct Feature: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		// The public mock's world is built over a scope map of its own, so its records of `Leaf` are no twins of the internal
		// mocks' (`TypeFactsGraph.cycleIdentitiesAndTwins(count:declaration:)`), and the worlds share them.
		#expect(rows == [
			"0 feature: Feature: local, no generated internal mock",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeHasHandWrittenMockAndNoGeneratedOne() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable
		public struct Feature: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    public static func mock(token: Token, leaf: Leaf) -> Feature {
		        Feature(token: token, leaf: leaf)
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: local, no generated internal mock",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeWithNoMockIsDeclaredInAnotherModule() async throws {
		let featureModuleOutput = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public struct Feature: Instantiable {
				    public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public struct Leaf: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public struct Token: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: false,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "FeatureModule", "--package-name", "Example"],
		)
		let rows = try await Self.homesReport { try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct AlphaRoot: Instantiable {
				    public init(token: Token, screen: Screen) {
				        self.token = token
				        self.screen = screen
				    }

				    @Instantiated let token: Token
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct BetaRoot: Instantiable {
				    public init(token: Token, screen: Screen) {
				        self.token = token
				        self.screen = screen
				    }

				    @Instantiated let token: Token
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable {
				    public init(feature: Feature) {
				        self.feature = feature
				    }

				    @Instantiated let feature: Feature
				}
				""",
			],
			dependentModuleInfoPaths: [featureModuleOutput.writtenModuleInfoOutputPath],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// Cross-module fixture: the other module's types are not visible to the standalone compile verifier.
			skipCompileVerification: true,
		) }
		#expect(rows == [
			"0 feature: Feature: local, not a type declaration of this module",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeWithNoMockIsDeclaredByExtension() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		public struct Feature {
		    let token: Token
		    let leaf: Leaf
		}

		@Instantiable
		extension Feature: Instantiable {
		    public static func instantiate(token: Token, leaf: Leaf, name: String = "") -> Feature {
		        Feature(token: token, leaf: leaf)
		    }
		}
		""")
		#expect(rows == [
			"0 feature: Feature: local, not a type declaration of this module",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeWithNoMockIsGeneric() async throws {
		// A world that builds a generic type has no rows, so no generic type is offered a home.
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "feature: Feature<Leaf>", featureDeclaration: """
		@Instantiable
		public struct Feature<Value>: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeWithNoMockIsBuiltErased() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable
		public struct Feature: Instantiable {
		    public init(token: Token, panel: AnyPanel) {
		        self.token = token
		        self.panel = panel
		    }

		    @Received let token: Token
		    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let panel: AnyPanel
		}

		public protocol PanelProtocol {}

		public struct AnyPanel: PanelProtocol {
		    public init(_ panel: some PanelProtocol) {}
		}

		@Instantiable
		public struct Panel: Instantiable, PanelProtocol {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: Feature home(captured token: Token | own safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 panel: AnyPanel: local, erased",
			"2 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_takeCapturedReadsBeforeForwardedValue_whenInstantiatorBuildsMockedType() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: Instantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(name: String, token: Token, leaf: Leaf) {
		        self.name = name
		        self.token = token
		        self.leaf = leaf
		    }

		    @Forwarded let name: String
		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 featureBuilder: Instantiator<Feature>: Feature home(captured token: Token | own name: String, safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_giveRowSendableHome_whenMockedTypeIsBuiltInSendableFamily() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: SendableInstantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable, Sendable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 featureBuilder: SendableInstantiator<Feature>: Feature Sendable home(captured token: Token | own safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenMockedTypeBuiltInSendableFamilySpellsMockAttributes() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: SendableInstantiator<Feature>", featureDeclaration: """
		@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)
		public struct Feature: Instantiable, Sendable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 featureBuilder: SendableInstantiator<Feature>: local, built in the Sendable family with mock attributes",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenRowCallsRowWithNoRecord() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: Instantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(client: Client) {
		        self.client = client
		    }

		    @Instantiated let client: Client
		}

		@Instantiable
		extension Client: Instantiable {
		    public static func instantiate(retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> Client {
		        Client()
		    }
		}

		public struct Client {
		    public init() {}
		}
		""")
		#expect(rows == [
			"0 featureBuilder: Instantiator<Feature>: local, calls a row with no record",
			"1 client: Client: local, no function",
		])
	}

	@Test
	mutating func homes_keepRowLocal_whenRowCallsRowThatCallsRename() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(client: Client) {
		        self.client = client
		    }

		    @Instantiated let client: Client
		}

		@Instantiable
		public struct Client: Instantiable {
		    public init(leaf: Leaf, leafAlias: Leaf) {
		        self.leaf = leaf
		        self.leafAlias = leafAlias
		    }

		    @Instantiated let leaf: Leaf
		    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let leafAlias: Leaf

		    #if DEBUG
		    public static func mock(leaf: Leaf, leafAlias: Leaf) -> Client {
		        Client(leaf: leaf, leafAlias: leafAlias)
		    }
		    #endif
		}
		""")
		#expect(rows == [
			"0 feature: Feature: local, calls a row each world spells",
			"1 client: Client: local, no generated internal mock",
			"2 leaf: Leaf: local, no function",
			"3 leafAlias: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenAnotherModuleWritesMockedTypesMock() async throws {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Feature.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct Feature: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public struct Leaf: Instantiable {
			    public init() {}
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Roots.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: true)
			public struct AlphaRoot: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(generateMock: true)
			public struct BetaRoot: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: Feature) {
			        self.feature = feature
			    }

			    @Instantiated let feature: Feature
			}
			"""], dependencies: ["Feed"]),
		]
		let rows = try await Self.homesReport { try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete) }
		#expect(rows == [
			"0 feature: Feature: local, mock written by another module",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesNoHomes_whenTwoHomedTypesCaptureOneLabelUnderTwoTypes() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(token: Badge, panel: Panel) {
					        self.token = token
					        self.panel = panel
					    }

					    @Instantiated let token: Badge
					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(feature: Feature) {
					        self.feature = feature
					    }

					    @Instantiated let feature: Feature
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(gadget: Gadget) {
					        self.gadget = gadget
					    }

					    @Instantiated let gadget: Gadget
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(token: Token, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Token
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Gadget: Instantiable {
					    public init(token: Badge, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Badge
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Badge: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `token` is captured as a `Token` by `Feature` and as a `Badge` by `Gadget`, so neither type’s row has a home, and each
		// root declares the function it would otherwise call.
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Feature(token: token, leaf: leaf) }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Screen(feature: feature) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AlphaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["BetaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension BetaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Badge)? = nil,
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                panel: panel
		            )
		        }

		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Badge)?,
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.panel = panel
		            }

		            let token: (() -> Badge)?
		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BetaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_gadget(safeDIOverrides: Gadget.SafeDIMockConfiguration) -> Gadget {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Gadget(token: token, leaf: leaf) }
		        }
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let gadget: Gadget = __safeDI_gadget(safeDIOverrides: safeDIOverrides.gadget)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gadget) } else { Panel(gadget: gadget) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        return BetaRoot(token: token, panel: panel)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["BetaRoot+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOneHomeFromEachRoot_whenTwoRootsBuildMockedTypeWithCapturedValue() async throws {
		let output = try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(generateMock: true)
						public struct AlphaRoot: Instantiable {
						    public init(token: Token, screen: Screen) {
						        self.token = token
						        self.screen = screen
						    }

						    @Instantiated let token: Token
						    @Instantiated let screen: Screen
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public struct BetaRoot: Instantiable {
						    public init(token: Token, screen: Screen) {
						        self.token = token
						        self.screen = screen
						    }

						    @Instantiated let token: Token
						    @Instantiated let screen: Screen
						}
						""",
						"""
						@Instantiable
						public struct Screen: Instantiable {
						    public init(feature: Feature) {
						        self.feature = feature
						    }

						    @Instantiated let feature: Feature
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public struct Feature: Instantiable {
						    public init(token: Token, leaf: Leaf) {
						        self.token = token
						        self.leaf = leaf
						    }

						    @Received let token: Token
						    @Instantiated let leaf: Leaf
						}
						""",
						"""
						@Instantiable
						public struct Leaf: Instantiable, Sendable {
						    public init() {}
						}
						""",
						"""
						@Instantiable
						public struct Token: Instantiable, Sendable {
						    public init() {}
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Screen(feature: feature) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AlphaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["BetaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension BetaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BetaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Screen(feature: feature) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return BetaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["BetaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                token: token
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                token: (() -> Token)?
		            ) {
		                self.leaf = leaf
		                self.token = token
		            }

		            let leaf: (() -> Leaf)?
		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Feature(token: token, leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            _ safeDIBuilder: ((Token, Leaf) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Leaf) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                safeDIBuilder: ((Token, Leaf) -> Feature)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (() -> Leaf)?
		            let safeDIBuilder: ((Token, Leaf) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Feature(token: token, leaf: leaf) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsRowLocal_whenMockedTypesMockAttributesDifferFromCallers() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(feature: Feature) {
					        self.feature = feature
					    }

					    @Instantiated let feature: Feature
					}
					""",
					"""
					@Instantiable(mockAttributes: "@MainActor", generateMock: true)
					public struct Feature: Instantiable {
					    public init(token: Token, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Token
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Feature(token: token, leaf: leaf) }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Screen(feature: feature) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AlphaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                token: token
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                token: (() -> Token)?
		            ) {
		                self.leaf = leaf
		                self.token = token
		            }

		            let leaf: (() -> Leaf)?
		            let token: (() -> Token)?
		        }
		    }

		    @MainActor static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Feature(token: token, leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            _ safeDIBuilder: ((Token, Leaf) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Leaf) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                safeDIBuilder: ((Token, Leaf) -> Feature)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (() -> Leaf)?
		            let safeDIBuilder: ((Token, Leaf) -> Feature)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsSendableHome_whenRowIsBuiltInsideSendableFunction() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(featureBuilder: SendableInstantiator<Feature>) {
					        self.featureBuilder = featureBuilder
					    }

					    @Instantiated let featureBuilder: SendableInstantiator<Feature>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(token: Token, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Token
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let __safeDI_featureBuilder__overrides = safeDIOverrides.featureBuilder
		            let featureBuilder = SendableInstantiator<Feature> {
		                Feature.__safeDI_sendableMockBuilder(token: token, safeDIOverrides: __safeDI_featureBuilder__overrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(featureBuilder) } else { Screen(featureBuilder: featureBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AlphaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                token: token
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                token: (() -> Token)?
		            ) {
		                self.leaf = leaf
		                self.token = token
		            }

		            let leaf: (() -> Leaf)?
		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Feature(token: token, leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)? = nil,
		            _ safeDIBuilder: (@Sendable (Token, Leaf) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Token, Leaf) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leaf: (@Sendable () -> Leaf)?,
		                safeDIBuilder: (@Sendable (Token, Leaf) -> Feature)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (@Sendable () -> Leaf)?
		            let safeDIBuilder: (@Sendable (Token, Leaf) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    nonisolated static func __safeDI_sendableMockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Feature(token: token, leaf: leaf) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsChildsHomeFromHome_whenHomedTypeBuildsAnotherHomedType() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(feature: Feature) {
					        self.feature = feature
					    }

					    @Instantiated let feature: Feature
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(token: Token, panel: Panel) {
					        self.token = token
					        self.panel = panel
					    }

					    @Received let token: Token
					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Panel: Instantiable {
					    public init(token: Token, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Token
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Screen(feature: feature) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["AlphaRoot+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                panel: panel
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.panel = panel
		            }

		            let token: (() -> Token)?
		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: .init(panel: safeDIOverrides.panel))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token, Panel) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Panel) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token, Panel) -> Feature)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token, Panel) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let panel: Panel = Panel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.panel)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, panel) } else { Feature(token: token, panel: panel) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Panel+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                token: token
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                token: (() -> Token)?
		            ) {
		                self.leaf = leaf
		                self.token = token
		            }

		            let leaf: (() -> Leaf)?
		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Panel(token: token, leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            _ safeDIBuilder: ((Token, Leaf) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Leaf) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                safeDIBuilder: ((Token, Leaf) -> Panel)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (() -> Leaf)?
		            let safeDIBuilder: ((Token, Leaf) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Panel+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homeClaims_listWhatEachMockLeavesToHomes_whenHomeCallsChildsHome() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: [TypeDescription: MockHomeClaims].self)
		let on = try await MockHomeClaimsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await Self.withHomesWritten {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(generateMock: true)
						public struct AlphaRoot: Instantiable {
						    public init(token: Token, screen: Screen) {
						        self.token = token
						        self.screen = screen
						    }

						    @Instantiated let token: Token
						    @Instantiated let screen: Screen
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public struct BetaRoot: Instantiable {
						    public init(token: Token, screen: Screen) {
						        self.token = token
						        self.screen = screen
						    }

						    @Instantiated let token: Token
						    @Instantiated let screen: Screen
						}
						""",
						"""
						@Instantiable
						public struct Screen: Instantiable {
						    public init(feature: Feature) {
						        self.feature = feature
						    }

						    @Instantiated let feature: Feature
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public struct Feature: Instantiable {
						    public init(token: Token, panel: Panel) {
						        self.token = token
						        self.panel = panel
						    }

						    @Received let token: Token
						    @Instantiated let panel: Panel
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public struct Panel: Instantiable {
						    public init(token: Token, leaf: Leaf) {
						        self.token = token
						        self.leaf = leaf
						    }

						    @Received let token: Token
						    @Instantiated let leaf: Leaf
						}
						""",
						"""
						@Instantiable
						public struct Leaf: Instantiable, Sendable {
						    public init() {}
						}
						""",
						"""
						@Instantiable
						public struct Token: Instantiable, Sendable {
						    public init() {}
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		continuation.finish()
		var claims = [String: MockHomeClaims]()
		for await byType in stream {
			for (type, claim) in byType {
				claims[type.asSource] = claim
			}
		}
		let alphaRoot = try #require(on.mockFiles["AlphaRoot+SafeDIMock.swift"])
		let feature = try #require(on.mockFiles["Feature+SafeDIMock.swift"])
		// The review puts `Feature`'s home and the home it calls back as `AlphaRoot.mock()`'s local functions, under the
		// names `mock()` gives them without homes, before its screen's function.
		#expect(ExpectationRecording.homeClaims(of: alphaRoot, among: claims) == [ExpectationRecording.RecordedHomeClaims(
			order: [["S"], ["R", "__safeDI_feature"], ["R", "__safeDI_panel"], ["K", "__safeDI_screen"], ["S"]],
			calls: ["__safeDI_feature"],
			homes: [
				"__safeDI_feature": MockHomeClaims.Home(type: "Feature", home: "__safeDI_mockBuilder", declaration: "    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {\n        let panel: Panel = Panel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.panel)\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, panel) } else { Feature(token: token, panel: panel) }\n    }", captures: ["token"], calls: ["__safeDI_panel"], renamed: ["__safeDI_feature": "__safeDI_feature", "__safeDI_panel": "__safeDI_panel"]),
				"__safeDI_panel": MockHomeClaims.Home(type: "Panel", home: "__safeDI_mockBuilder", declaration: "    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {\n        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }\n    }", captures: ["token"], calls: [], renamed: ["__safeDI_panel": "__safeDI_panel"]),
			],
			prefix: 0,
		)])
		// `Feature.mock()` binds the `token` its home captures, then is one call of its own home, which claims nothing more.
		#expect(ExpectationRecording.homeClaims(of: feature, among: claims) == [ExpectationRecording.RecordedHomeClaims(order: [], calls: [], homes: [:], prefix: 0, callsOwnHome: true)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesHomeThatSendsCapturedValueToActor_whenCapturedValueIsSendable() async throws {
		// The cell of condition 6, kept as a compile test (lead, 11-29): a home that takes a captured value as a parameter
		// and sends it to an actor's initializer. With `Worker` not `Sendable`, Swift 6.2.1 reports "sending 'worker'
		// risks causing data races" in today's mock, in the mock that calls homes, and in production's tree alike, so
		// homes change nothing there and keep no row local for it; with `Worker: Sendable`, every form compiles, which
		// this test's compile check shows. To recheck on Swift 6.4.
		let output = try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable
						public final class Worker: Instantiable, Sendable {
						    public init() {}
						}
						""",
						"""
						@Instantiable
						public final class Label: Instantiable {
						    public init(worker: Worker) {
						        self.worker = worker
						    }

						    @Received let worker: Worker
						}
						""",
						"""
						@Instantiable
						public actor Store: Instantiable {
						    public init(worker: Worker) {
						        self.worker = worker
						    }

						    @Received let worker: Worker
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(store: Store) {
						        self.store = store
						    }

						    @Instantiated let store: Store
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public final class Feature: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public final class Banner: Instantiable {
						    public init(label: Label) {
						        self.label = label
						    }

						    @Instantiated let label: Label
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public final class Root: Instantiable {
						    public init(worker: Worker, feature: Feature, banner: Banner) {
						        self.worker = worker
						        self.feature = feature
						        self.banner = banner
						    }

						    @Instantiated let worker: Worker
						    @Instantiated let feature: Feature
						    @Instantiated let banner: Banner
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: (() -> Worker)? = nil,
		            feature: Feature.SafeDIMockConfiguration = .init(),
		            banner: Banner.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                feature: feature,
		                banner: banner
		            )
		        }

		        var worker: (() -> Worker)? { __safeDI_storage.worker }
		        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
		        var banner: Banner.SafeDIMockConfiguration { __safeDI_storage.banner }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                worker: (() -> Worker)?,
		                feature: Feature.SafeDIMockConfiguration,
		                banner: Banner.SafeDIMockConfiguration
		            ) {
		                self.worker = worker
		                self.feature = feature
		                self.banner = banner
		            }

		            let worker: (() -> Worker)?
		            let feature: Feature.SafeDIMockConfiguration
		            let banner: Banner.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let worker = if let safeDIBuilder = safeDIOverrides.worker { safeDIBuilder() } else { Worker() }
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let screen: Screen = Screen.__safeDI_mockBuilder(worker: worker, safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen) } else { Feature(screen: screen) }
		        }
		        let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.feature)
		        func __safeDI_banner(safeDIOverrides: Banner.SafeDIMockConfiguration) -> Banner {
		            let label = if let safeDIBuilder = safeDIOverrides.label { safeDIBuilder(worker) } else { Label(worker: worker) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(label) } else { Banner(label: label) }
		        }
		        let banner: Banner = __safeDI_banner(safeDIOverrides: safeDIOverrides.banner)
		        return Root(worker: worker, feature: feature, banner: banner)
		    }
		}
		#endif
		""")
		// `Screen`'s home takes the captured `worker` and sends it to `Store`'s initializer.
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: (() -> Worker)? = nil,
		            store: ((sending Worker) -> Store)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                store: store
		            )
		        }

		        var worker: (() -> Worker)? { __safeDI_storage.worker }
		        var store: ((sending Worker) -> Store)? { __safeDI_storage.store }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                worker: (() -> Worker)?,
		                store: ((sending Worker) -> Store)?
		            ) {
		                self.worker = worker
		                self.store = store
		            }

		            let worker: (() -> Worker)?
		            let store: ((sending Worker) -> Store)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let worker = if let safeDIBuilder = safeDIOverrides.worker { safeDIBuilder() } else { Worker() }
		        return Screen.__safeDI_mockBuilder(worker: worker, safeDIOverrides: .init(store: safeDIOverrides.store))
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            store: ((sending Worker) -> Store)? = nil,
		            _ safeDIBuilder: ((Store) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var store: ((sending Worker) -> Store)? { __safeDI_storage.store }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Store) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: ((sending Worker) -> Store)?,
		                safeDIBuilder: ((Store) -> Screen)?
		            ) {
		                self.store = store
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let store: ((sending Worker) -> Store)?
		            let safeDIBuilder: ((Store) -> Screen)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    static func __safeDI_mockBuilder(worker: Worker, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		        let store = if let safeDIBuilder = safeDIOverrides.store { safeDIBuilder(worker) } else { Store(worker: worker) }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(store) } else { Screen(store: store) }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTwoFourFivesValues_whenHomeReadsReceiveOnlyIfAvailableWhoseLabelOtherFormDeclares() async throws {
		// `Spot` receives `star: Shop?` only if available, and `Sign` builds a `Star` labelled `star`. A mock's homes are laid out
		// with the mock's overrides in scope, where `star` names the override `mock()` reads, never the `Star`: `Spot` reads that
		// override, as 2.4.5 reads it, and is never passed `nil`.
		let fixture = [
			"Root.swift": """
			import SafeDI

			public struct AnyStar {
			    public init(_ value: Star) {
			        self.value = value
			    }

			    public let value: Star
			}

			@Instantiable
			public final class Note: Instantiable {
			    public init(stamp: Int = 0) {}
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(shop: Shop, sign: Sign, stamp: Int = 0) {
			        self.shop = shop
			        self.sign = sign
			    }

			    @Instantiated public let shop: Shop
			    @Instantiated public let sign: Sign
			}

			@Instantiable(generateMock: true)
			public final class Shop: Instantiable {
			    public init(star_Shop: Note, slot: Slot, stamp: Int = 0) {
			        self.star_Shop = star_Shop
			        self.slot = slot
			    }

			    @Instantiated public let star_Shop: Note
			    @Instantiated public let slot: Slot
			}

			@Instantiable(generateMock: true)
			public final class Sign: Instantiable {
			    public init(star: Star, shop: Shop, stamp: Int = 0) {
			        self.star = star
			        self.shop = shop
			    }

			    @Instantiated public let star: Star
			    @Received public let shop: Shop
			}

			@Instantiable
			public final class Slot: Instantiable {
			    public init(star_Shop: Note, lazySpot: LazilyInstantiated<Spot>, spot: Spot, stamp: Int = 0) {
			        self.star_Shop = star_Shop
			        self.lazySpot = lazySpot
			        self.spot = spot
			    }

			    @Instantiated public let star_Shop: Note
			    @Instantiated public let lazySpot: LazilyInstantiated<Spot>
			    @Instantiated public let spot: Spot
			}

			@Instantiable
			public final class Spot: Instantiable {
			    public init(anyStar: AnyStar, star: Shop?, stamp: Int = 0) {
			        self.anyStar = anyStar
			        self.star = star
			    }

			    @Instantiated(fulfilledByType: "Star", erasedToConcreteExistential: true) public let anyStar: AnyStar
			    @Received(onlyIfAvailable: true) public let star: Shop?
			}

			@Instantiable(generateMock: true)
			public final class Star: Instantiable {
			    public init(stamp: Int = 0) {}
			}
			""",
		]
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: ["SafeDI.swift": Self.twoFourFiveOtherFormReadInHomeOutput]),
			probes: [
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(star: Shop.mock()))"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(star: Shop.mock())).shop.slot.spot.star != nil"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(star: Shop.mock())).shop.slot.lazySpot.instance.star != nil"),
				DifferentialValueProbe("Shop.mock(safeDIOverrides: .init(star: Shop.mock())).slot.spot.star != nil"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let twoFourFiveOtherFormReadInHomeOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_slot() -> Slot {
	            let star_Shop = Note()
	            let lazySpot = LazilyInstantiated<Spot>(__safeDI_lazySpot)
	            let spot: Spot = __safeDI_lazySpot()
	            return Slot(star_Shop: star_Shop, lazySpot: lazySpot, spot: spot)
	        }
	        func __safeDI_lazySpot() -> Spot {
	            let anyStar = AnyStar(Star())
	            return Spot(anyStar: anyStar, star: nil)
	        }
	        func __safeDI_shop() -> Shop {
	            let star_Shop = Note()
	            let slot: Slot = __safeDI_slot()
	            return Shop(star_Shop: star_Shop, slot: slot)
	        }
	        let shop: Shop = __safeDI_shop()
	        func __safeDI_sign() -> Sign {
	            let star = Star()
	            return Sign(star: star, shop: shop)
	        }
	        let sign: Sign = __safeDI_sign()
	        self.init(shop: shop, sign: sign)
	    }
	}

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            shop: Shop.SafeDIMockConfiguration = .init(),
	            sign: Sign.SafeDIMockConfiguration = .init(),
	            star: Shop? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                shop: shop,
	                sign: sign
	            )
	            self.star = star
	        }

	        var shop: Shop.SafeDIMockConfiguration { __safeDI_storage.shop }
	        var sign: Sign.SafeDIMockConfiguration { __safeDI_storage.sign }
	        let star: Shop?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                shop: Shop.SafeDIMockConfiguration,
	                sign: Sign.SafeDIMockConfiguration
	            ) {
	                self.shop = shop
	                self.sign = sign
	            }

	            let shop: Shop.SafeDIMockConfiguration
	            let sign: Sign.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        stamp: Int = 0,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let star: Shop? = safeDIOverrides.star
	        func __safeDI_shop() -> Shop {
	            func __safeDI_star_Shop() -> Note {
	                return if let safeDIBuilder = safeDIOverrides.shop.star_Shop.safeDIBuilder { safeDIBuilder(safeDIOverrides.shop.star_Shop.stamp) } else { Note(stamp: safeDIOverrides.shop.star_Shop.stamp) }
	            }
	            let star_Shop: Note = __safeDI_star_Shop()
	            func __safeDI_slot() -> Slot {
	                func __safeDI_star_Shop() -> Note {
	                    return if let safeDIBuilder = safeDIOverrides.shop.slot.star_Shop.safeDIBuilder { safeDIBuilder(safeDIOverrides.shop.slot.star_Shop.stamp) } else { Note(stamp: safeDIOverrides.shop.slot.star_Shop.stamp) }
	                }
	                let star_Shop: Note = __safeDI_star_Shop()
	                func __safeDI_lazySpot() -> Spot {
	                    func __safeDI_anyStar() -> AnyStar {
	                        return if let safeDIBuilder = safeDIOverrides.shop.slot.lazySpot.anyStar.safeDIBuilder { AnyStar(safeDIBuilder(safeDIOverrides.shop.slot.lazySpot.anyStar.stamp)) } else { AnyStar(Star(stamp: safeDIOverrides.shop.slot.lazySpot.anyStar.stamp)) }
	                    }
	                    let anyStar: AnyStar = __safeDI_anyStar()
	                    return if let safeDIBuilder = safeDIOverrides.shop.slot.lazySpot.safeDIBuilder { safeDIBuilder(anyStar, star, safeDIOverrides.shop.slot.lazySpot.stamp) } else { Spot(anyStar: anyStar, star: star, stamp: safeDIOverrides.shop.slot.lazySpot.stamp) }
	                }
	                let lazySpot = LazilyInstantiated<Spot>(__safeDI_lazySpot)
	                func __safeDI_spot() -> Spot {
	                    func __safeDI_anyStar() -> AnyStar {
	                        return if let safeDIBuilder = safeDIOverrides.shop.slot.spot.anyStar.safeDIBuilder { AnyStar(safeDIBuilder(safeDIOverrides.shop.slot.spot.anyStar.stamp)) } else { AnyStar(Star(stamp: safeDIOverrides.shop.slot.spot.anyStar.stamp)) }
	                    }
	                    let anyStar: AnyStar = __safeDI_anyStar()
	                    return if let safeDIBuilder = safeDIOverrides.shop.slot.spot.safeDIBuilder { safeDIBuilder(anyStar, star, safeDIOverrides.shop.slot.spot.stamp) } else { Spot(anyStar: anyStar, star: star, stamp: safeDIOverrides.shop.slot.spot.stamp) }
	                }
	                let spot: Spot = __safeDI_spot()
	                return if let safeDIBuilder = safeDIOverrides.shop.slot.safeDIBuilder { safeDIBuilder(star_Shop, lazySpot, spot, safeDIOverrides.shop.slot.stamp) } else { Slot(star_Shop: star_Shop, lazySpot: lazySpot, spot: spot, stamp: safeDIOverrides.shop.slot.stamp) }
	            }
	            let slot: Slot = __safeDI_slot()
	            return if let safeDIBuilder = safeDIOverrides.shop.safeDIBuilder { safeDIBuilder(star_Shop, slot, safeDIOverrides.shop.stamp) } else { Shop(star_Shop: star_Shop, slot: slot, stamp: safeDIOverrides.shop.stamp) }
	        }
	        let shop: Shop = __safeDI_shop()
	        func __safeDI_sign() -> Sign {
	            func __safeDI_star() -> Star {
	                return if let safeDIBuilder = safeDIOverrides.sign.star.safeDIBuilder { safeDIBuilder(safeDIOverrides.sign.star.stamp) } else { Star(stamp: safeDIOverrides.sign.star.stamp) }
	            }
	            let star: Star = __safeDI_star()
	            return if let safeDIBuilder = safeDIOverrides.sign.safeDIBuilder { safeDIBuilder(star, shop, safeDIOverrides.sign.stamp) } else { Sign(star: star, shop: shop, stamp: safeDIOverrides.sign.stamp) }
	        }
	        let sign: Sign = __safeDI_sign()
	        return Root(shop: shop, sign: sign, stamp: stamp)
	    }
	}
	#endif

	#if DEBUG
	extension Shop {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            star_Shop: Note.SafeDIMockConfiguration = .init(),
	            slot: Slot.SafeDIMockConfiguration = .init(),
	            star: Shop? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                star_Shop: star_Shop,
	                slot: slot
	            )
	            self.star = star
	        }

	        var star_Shop: Note.SafeDIMockConfiguration { __safeDI_storage.star_Shop }
	        var slot: Slot.SafeDIMockConfiguration { __safeDI_storage.slot }
	        let star: Shop?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                star_Shop: Note.SafeDIMockConfiguration,
	                slot: Slot.SafeDIMockConfiguration
	            ) {
	                self.star_Shop = star_Shop
	                self.slot = slot
	            }

	            let star_Shop: Note.SafeDIMockConfiguration
	            let slot: Slot.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        stamp: Int = 0,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Shop {
	        let star: Shop? = safeDIOverrides.star
	        func __safeDI_star_Shop() -> Note {
	            return if let safeDIBuilder = safeDIOverrides.star_Shop.safeDIBuilder { safeDIBuilder(safeDIOverrides.star_Shop.stamp) } else { Note(stamp: safeDIOverrides.star_Shop.stamp) }
	        }
	        let star_Shop: Note = __safeDI_star_Shop()
	        func __safeDI_slot() -> Slot {
	            func __safeDI_star_Shop() -> Note {
	                return if let safeDIBuilder = safeDIOverrides.slot.star_Shop.safeDIBuilder { safeDIBuilder(safeDIOverrides.slot.star_Shop.stamp) } else { Note(stamp: safeDIOverrides.slot.star_Shop.stamp) }
	            }
	            let star_Shop: Note = __safeDI_star_Shop()
	            func __safeDI_lazySpot() -> Spot {
	                func __safeDI_anyStar() -> AnyStar {
	                    return if let safeDIBuilder = safeDIOverrides.slot.lazySpot.anyStar.safeDIBuilder { AnyStar(safeDIBuilder(safeDIOverrides.slot.lazySpot.anyStar.stamp)) } else { AnyStar(Star(stamp: safeDIOverrides.slot.lazySpot.anyStar.stamp)) }
	                }
	                let anyStar: AnyStar = __safeDI_anyStar()
	                return if let safeDIBuilder = safeDIOverrides.slot.lazySpot.safeDIBuilder { safeDIBuilder(anyStar, star, safeDIOverrides.slot.lazySpot.stamp) } else { Spot(anyStar: anyStar, star: star, stamp: safeDIOverrides.slot.lazySpot.stamp) }
	            }
	            let lazySpot = LazilyInstantiated<Spot>(__safeDI_lazySpot)
	            func __safeDI_spot() -> Spot {
	                func __safeDI_anyStar() -> AnyStar {
	                    return if let safeDIBuilder = safeDIOverrides.slot.spot.anyStar.safeDIBuilder { AnyStar(safeDIBuilder(safeDIOverrides.slot.spot.anyStar.stamp)) } else { AnyStar(Star(stamp: safeDIOverrides.slot.spot.anyStar.stamp)) }
	                }
	                let anyStar: AnyStar = __safeDI_anyStar()
	                return if let safeDIBuilder = safeDIOverrides.slot.spot.safeDIBuilder { safeDIBuilder(anyStar, star, safeDIOverrides.slot.spot.stamp) } else { Spot(anyStar: anyStar, star: star, stamp: safeDIOverrides.slot.spot.stamp) }
	            }
	            let spot: Spot = __safeDI_spot()
	            return if let safeDIBuilder = safeDIOverrides.slot.safeDIBuilder { safeDIBuilder(star_Shop, lazySpot, spot, safeDIOverrides.slot.stamp) } else { Slot(star_Shop: star_Shop, lazySpot: lazySpot, spot: spot, stamp: safeDIOverrides.slot.stamp) }
	        }
	        let slot: Slot = __safeDI_slot()
	        return Shop(star_Shop: star_Shop, slot: slot, stamp: stamp)
	    }
	}
	#endif

	#if DEBUG
	extension Shop {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            star_Shop: Note.SafeDIMockConfiguration = .init(),
	            slot: Slot.SafeDIMockConfiguration = .init(),
	            stamp: Int = 0,
	            _ safeDIBuilder: ((Note, Slot, Int) -> Shop)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                star_Shop: star_Shop,
	                slot: slot,
	                stamp: stamp,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var star_Shop: Note.SafeDIMockConfiguration { __safeDI_storage.star_Shop }
	        var slot: Slot.SafeDIMockConfiguration { __safeDI_storage.slot }
	        var stamp: Int { __safeDI_storage.stamp }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Note, Slot, Int) -> Shop)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                star_Shop: Note.SafeDIMockConfiguration,
	                slot: Slot.SafeDIMockConfiguration,
	                stamp: Int,
	                safeDIBuilder: ((Note, Slot, Int) -> Shop)?
	            ) {
	                self.star_Shop = star_Shop
	                self.slot = slot
	                self.stamp = stamp
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let star_Shop: Note.SafeDIMockConfiguration
	            let slot: Slot.SafeDIMockConfiguration
	            let stamp: Int
	            let safeDIBuilder: ((Note, Slot, Int) -> Shop)?
	        }
	    }
	}
	#endif

	#if DEBUG
	extension Sign {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            star: Star.SafeDIMockConfiguration = .init(),
	            shop: Shop.SafeDIMockConfiguration = .init(),
	            star_Shop_: Shop? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                star: star,
	                shop: shop
	            )
	            self.star_Shop_ = star_Shop_
	        }

	        var star: Star.SafeDIMockConfiguration { __safeDI_storage.star }
	        var shop: Shop.SafeDIMockConfiguration { __safeDI_storage.shop }
	        let star_Shop_: Shop?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                star: Star.SafeDIMockConfiguration,
	                shop: Shop.SafeDIMockConfiguration
	            ) {
	                self.star = star
	                self.shop = shop
	            }

	            let star: Star.SafeDIMockConfiguration
	            let shop: Shop.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        stamp: Int = 0,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Sign {
	        let star_Shop_: Shop? = safeDIOverrides.star_Shop_
	        func __safeDI_star() -> Star {
	            return if let safeDIBuilder = safeDIOverrides.star.safeDIBuilder { safeDIBuilder(safeDIOverrides.star.stamp) } else { Star(stamp: safeDIOverrides.star.stamp) }
	        }
	        let star: Star = __safeDI_star()
	        func __safeDI_shop() -> Shop {
	            func __safeDI_star_Shop() -> Note {
	                return if let safeDIBuilder = safeDIOverrides.shop.star_Shop.safeDIBuilder { safeDIBuilder(safeDIOverrides.shop.star_Shop.stamp) } else { Note(stamp: safeDIOverrides.shop.star_Shop.stamp) }
	            }
	            let star_Shop: Note = __safeDI_star_Shop()
	            func __safeDI_slot() -> Slot {
	                func __safeDI_star_Shop() -> Note {
	                    return if let safeDIBuilder = safeDIOverrides.shop.slot.star_Shop.safeDIBuilder { safeDIBuilder(safeDIOverrides.shop.slot.star_Shop.stamp) } else { Note(stamp: safeDIOverrides.shop.slot.star_Shop.stamp) }
	                }
	                let star_Shop: Note = __safeDI_star_Shop()
	                func __safeDI_lazySpot() -> Spot {
	                    let star: Shop? = star_Shop_
	                    func __safeDI_anyStar() -> AnyStar {
	                        return if let safeDIBuilder = safeDIOverrides.shop.slot.lazySpot.anyStar.safeDIBuilder { AnyStar(safeDIBuilder(safeDIOverrides.shop.slot.lazySpot.anyStar.stamp)) } else { AnyStar(Star(stamp: safeDIOverrides.shop.slot.lazySpot.anyStar.stamp)) }
	                    }
	                    let anyStar: AnyStar = __safeDI_anyStar()
	                    return if let safeDIBuilder = safeDIOverrides.shop.slot.lazySpot.safeDIBuilder { safeDIBuilder(anyStar, star, safeDIOverrides.shop.slot.lazySpot.stamp) } else { Spot(anyStar: anyStar, star: star, stamp: safeDIOverrides.shop.slot.lazySpot.stamp) }
	                }
	                let lazySpot = LazilyInstantiated<Spot>(__safeDI_lazySpot)
	                func __safeDI_spot() -> Spot {
	                    let star: Shop? = star_Shop_
	                    func __safeDI_anyStar() -> AnyStar {
	                        return if let safeDIBuilder = safeDIOverrides.shop.slot.spot.anyStar.safeDIBuilder { AnyStar(safeDIBuilder(safeDIOverrides.shop.slot.spot.anyStar.stamp)) } else { AnyStar(Star(stamp: safeDIOverrides.shop.slot.spot.anyStar.stamp)) }
	                    }
	                    let anyStar: AnyStar = __safeDI_anyStar()
	                    return if let safeDIBuilder = safeDIOverrides.shop.slot.spot.safeDIBuilder { safeDIBuilder(anyStar, star, safeDIOverrides.shop.slot.spot.stamp) } else { Spot(anyStar: anyStar, star: star, stamp: safeDIOverrides.shop.slot.spot.stamp) }
	                }
	                let spot: Spot = __safeDI_spot()
	                return if let safeDIBuilder = safeDIOverrides.shop.slot.safeDIBuilder { safeDIBuilder(star_Shop, lazySpot, spot, safeDIOverrides.shop.slot.stamp) } else { Slot(star_Shop: star_Shop, lazySpot: lazySpot, spot: spot, stamp: safeDIOverrides.shop.slot.stamp) }
	            }
	            let slot: Slot = __safeDI_slot()
	            return if let safeDIBuilder = safeDIOverrides.shop.safeDIBuilder { safeDIBuilder(star_Shop, slot, safeDIOverrides.shop.stamp) } else { Shop(star_Shop: star_Shop, slot: slot, stamp: safeDIOverrides.shop.stamp) }
	        }
	        let shop: Shop = __safeDI_shop()
	        return Sign(star: star, shop: shop, stamp: stamp)
	    }
	}
	#endif

	#if DEBUG
	extension Sign {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            star: Star.SafeDIMockConfiguration = .init(),
	            stamp: Int = 0,
	            _ safeDIBuilder: ((Star, Shop, Int) -> Sign)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                star: star,
	                stamp: stamp,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var star: Star.SafeDIMockConfiguration { __safeDI_storage.star }
	        var stamp: Int { __safeDI_storage.stamp }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Star, Shop, Int) -> Sign)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                star: Star.SafeDIMockConfiguration,
	                stamp: Int,
	                safeDIBuilder: ((Star, Shop, Int) -> Sign)?
	            ) {
	                self.star = star
	                self.stamp = stamp
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let star: Star.SafeDIMockConfiguration
	            let stamp: Int
	            let safeDIBuilder: ((Star, Shop, Int) -> Sign)?
	        }
	    }
	}
	#endif

	#if DEBUG
	extension Star {
	    static func mock(
	        stamp: Int = 0
	    ) -> Star {
	        return Star(stamp: stamp)
	    }
	}
	#endif

	#if DEBUG
	extension Star {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            stamp: Int = 0,
	            _ safeDIBuilder: ((Int) -> Star)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                stamp: stamp,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var stamp: Int { __safeDI_storage.stamp }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Int) -> Star)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                stamp: Int,
	                safeDIBuilder: ((Int) -> Star)?
	            ) {
	                self.stamp = stamp
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let stamp: Int
	            let safeDIBuilder: ((Int) -> Star)?
	        }
	    }
	}
	#endif

	#if DEBUG
	extension Note {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            stamp: Int = 0,
	            _ safeDIBuilder: ((Int) -> Note)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                stamp: stamp,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var stamp: Int { __safeDI_storage.stamp }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Int) -> Note)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                stamp: Int,
	                safeDIBuilder: ((Int) -> Note)?
	            ) {
	                self.stamp = stamp
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let stamp: Int
	            let safeDIBuilder: ((Int) -> Note)?
	        }
	    }
	}

	extension Spot {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            anyStar: Star.SafeDIMockConfiguration = .init(),
	            stamp: Int = 0,
	            _ safeDIBuilder: ((AnyStar, Shop?, Int) -> Spot)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                anyStar: anyStar,
	                stamp: stamp,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var anyStar: Star.SafeDIMockConfiguration { __safeDI_storage.anyStar }
	        var stamp: Int { __safeDI_storage.stamp }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((AnyStar, Shop?, Int) -> Spot)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                anyStar: Star.SafeDIMockConfiguration,
	                stamp: Int,
	                safeDIBuilder: ((AnyStar, Shop?, Int) -> Spot)?
	            ) {
	                self.anyStar = anyStar
	                self.stamp = stamp
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let anyStar: Star.SafeDIMockConfiguration
	            let stamp: Int
	            let safeDIBuilder: ((AnyStar, Shop?, Int) -> Spot)?
	        }
	    }
	}

	extension Slot {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            star_Shop: Note.SafeDIMockConfiguration = .init(),
	            lazySpot: Spot.SafeDIMockConfiguration = .init(),
	            spot: Spot.SafeDIMockConfiguration = .init(),
	            stamp: Int = 0,
	            _ safeDIBuilder: ((Note, LazilyInstantiated<Spot>, Spot, Int) -> Slot)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                star_Shop: star_Shop,
	                lazySpot: lazySpot,
	                spot: spot,
	                stamp: stamp,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var star_Shop: Note.SafeDIMockConfiguration { __safeDI_storage.star_Shop }
	        var lazySpot: Spot.SafeDIMockConfiguration { __safeDI_storage.lazySpot }
	        var spot: Spot.SafeDIMockConfiguration { __safeDI_storage.spot }
	        var stamp: Int { __safeDI_storage.stamp }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Note, LazilyInstantiated<Spot>, Spot, Int) -> Slot)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                star_Shop: Note.SafeDIMockConfiguration,
	                lazySpot: Spot.SafeDIMockConfiguration,
	                spot: Spot.SafeDIMockConfiguration,
	                stamp: Int,
	                safeDIBuilder: ((Note, LazilyInstantiated<Spot>, Spot, Int) -> Slot)?
	            ) {
	                self.star_Shop = star_Shop
	                self.lazySpot = lazySpot
	                self.spot = spot
	                self.stamp = stamp
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let star_Shop: Note.SafeDIMockConfiguration
	            let lazySpot: Spot.SafeDIMockConfiguration
	            let spot: Spot.SafeDIMockConfiguration
	            let stamp: Int
	            let safeDIBuilder: ((Note, LazilyInstantiated<Spot>, Spot, Int) -> Slot)?
	        }
	    }
	}
	#endif
	"""

	/// The homes report of a module whose two mock roots, `AlphaRoot` and `BetaRoot`, each build a `token` and a `Screen`,
	/// which builds a `feature` declared by `featureDeclaration`, which builds a `Leaf`, laid out from records with sharing
	/// on. A world keeps what its mock root builds itself in its own graph (`MockWorldsTable`), so the rows start beneath
	/// the screen.
	private static func homes(filesToDelete: inout [URL], screenProperty: String = "feature: Feature", featureDeclaration: String) async throws -> [String] {
		let screenLabel = screenProperty.prefix { $0 != ":" }
		return try await homesReport {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(\(screenProperty)) {
					        self.\(screenLabel) = \(screenLabel)
					    }

					    @Instantiated let \(screenProperty)
					}
					""",
					featureDeclaration,
					"""
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// What `body` returns with mock roots laid out from records, sharing on and homes written.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsSendableHomeOfUnmockedType_whenHomedTypeBuildsUnmockedTypeInSendableFunction() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: [TypeDescription: MockHomeClaims].self)
		let output = try await MockHomeClaimsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration(
					    mockConditionalCompilation: nil
					)
					""",
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Instantiated let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(feature: Feature) {
					        self.feature = feature
					    }

					    @Instantiated let feature: Feature
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(token: Token, panelBuilder: SendableInstantiator<Panel>) {
					        self.token = token
					        self.panelBuilder = panelBuilder
					    }

					    @Received let token: Token
					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable, Sendable {
					    public init(token: Token, leaf: Leaf) {
					        self.token = token
					        self.leaf = leaf
					    }

					    @Received let token: Token
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		}
		continuation.finish()
		var claims = [String: MockHomeClaims]()
		for await byType in stream {
			for (type, claim) in byType {
				claims[type.asSource] = claim
			}
		}
		// The home calls the `@Sendable` row's own home, of the `@Sendable` family, which the review puts back as the home's
		// local function.
		#expect(ExpectationRecording.homeClaims(of: try #require(output.mockFiles["AlphaRoot+SafeDIMock.swift"]), among: claims) == [ExpectationRecording.RecordedHomeClaims(
			order: [["S"], ["R", "__safeDI_feature"], ["R", "__safeDI_panelBuilder"], ["K", "__safeDI_screen"], ["S"]],
			calls: ["__safeDI_feature"],
			homes: [
				"__safeDI_feature": MockHomeClaims.Home(type: "Feature", home: "__safeDI_mockBuilder", declaration: "    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {\n        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder\n        let panelBuilder = SendableInstantiator<Panel> {\n            Panel.__safeDI_sendableMockBuilder(token: token, safeDIOverrides: __safeDI_panelBuilder__overrides)\n        }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, panelBuilder) } else { Feature(token: token, panelBuilder: panelBuilder) }\n    }", captures: ["token"], calls: ["__safeDI_panelBuilder"], renamed: ["__safeDI_feature": "__safeDI_feature", "__safeDI_panelBuilder": "__safeDI_panelBuilder"]),
				"__safeDI_panelBuilder": MockHomeClaims.Home(type: "Panel", home: "__safeDI_sendableMockBuilder", declaration: "    nonisolated static func __safeDI_sendableMockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {\n        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }\n    }", captures: ["token"], calls: [], renamed: ["__safeDI_panelBuilder": "__safeDI_panelBuilder"]),
			],
			prefix: 0,
		)])
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == generatedFileHeader + """
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Screen(feature: feature) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		""")
		// With no mock condition, `Feature`'s home extension is written without `#if`.
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                panelBuilder: panelBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.panelBuilder = panelBuilder
		            }

		            let token: (() -> Token)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: .init(panelBuilder: safeDIOverrides.panelBuilder))
		    }
		}

		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token, SendableInstantiator<Panel>) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, SendableInstantiator<Panel>) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token, SendableInstantiator<Panel>) -> Feature)?
		            ) {
		                self.panelBuilder = panelBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token, SendableInstantiator<Panel>) -> Feature)?
		        }
		    }
		}

		extension Feature {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            Panel.__safeDI_sendableMockBuilder(token: token, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, panelBuilder) } else { Feature(token: token, panelBuilder: panelBuilder) }
		    }
		}

		extension Panel {
		    nonisolated static func __safeDI_sendableMockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesEachRowBeneathHomeOncePerRoot_whenRootsEachCallOneHomeOverChainOfRows() async throws {
		// A mock root that calls `Feature`'s home reads that row as the call (`TypeKeyLayout.readsRowAsCall`) and names
		// nothing beneath it: one name per root, whatever the links. `Feature`'s own mock, which calls `Link0`'s home, a
		// type with no mock, names one more row where the chain is longer than two, whatever the roots.
		var counts = [Int]()
		for (rootCount, linkCount) in [(2, 2), (4, 2), (2, 4), (4, 4)] {
			try await counts.append(namesClaimedBeneathHomes(rootCount: rootCount, linkCount: linkCount))
		}
		#expect(counts == [2, 4, 3, 5])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_isOneCallOfOwnHome_whenHomedRootTakesNothingButItsOverrides() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(screen: Screen) {
					        self.screen = screen
					    }

					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaRoot: Instantiable {
					    public init(screen: Screen) {
					        self.screen = screen
					    }

					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Screen: Instantiable {
					    public init(feature: Feature, mark: Mark) {
					        self.feature = feature
					        self.mark = mark
					    }

					    @Instantiated let feature: Feature
					    @Instantiated let mark: Mark
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(mark: Mark) {
					        self.mark = mark
					    }

					    @Instantiated let mark: Mark
					}
					""",
					"""
					@Instantiable
					public struct Mark: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?
		            ) {
		                self.mark = mark
		            }

		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        return Feature.__safeDI_mockBuilder(safeDIOverrides: .init(mark: safeDIOverrides.mark))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Mark) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Mark) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Mark) -> Feature)?
		            ) {
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Mark) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_isOneCallOfOwnHomeHandedItsParameter_whenHomedRootTakesValueNothingBuilds() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct Token {
					    public init() {}
					}

					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(token: Token, screen: Screen) {
					        self.token = token
					        self.screen = screen
					    }

					    @Received let token: Token
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(feature: Feature) {
					        self.feature = feature
					    }

					    @Instantiated let feature: Feature
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(token: Token, mark: Mark) {
					        self.token = token
					        self.mark = mark
					    }

					    @Received let token: Token
					    @Instantiated let mark: Mark
					}
					""",
					"""
					@Instantiable
					public struct Mark: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?
		            ) {
		                self.mark = mark
		            }

		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        token: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        return Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: .init(mark: safeDIOverrides.mark))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Token, Mark) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Mark) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Token, Mark) -> Feature)?
		            ) {
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Token, Mark) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, mark) } else { Feature(token: token, mark: mark) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_isOneCallOfOwnHomeHandedItsOverride_whenHomedRootReceivesValueOnlyIfAvailable() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct Session {
					    public init() {}
					}

					@Instantiable(generateMock: true)
					public struct AlphaRoot: Instantiable {
					    public init(session: Session?, screen: Screen) {
					        self.session = session
					        self.screen = screen
					    }

					    @Received(onlyIfAvailable: true) let session: Session?
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Screen: Instantiable {
					    public init(feature: Feature) {
					        self.feature = feature
					    }

					    @Instantiated let feature: Feature
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(session: Session?, mark: Mark) {
					        self.session = session
					        self.mark = mark
					    }

					    @Received(onlyIfAvailable: true) let session: Session?
					    @Instantiated let mark: Mark
					}
					""",
					"""
					@Instantiable
					public struct Mark: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil,
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark
		            )
		            self.session = session
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?
		            ) {
		                self.mark = mark
		            }

		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let session: Session? = safeDIOverrides.session
		        return Feature.__safeDI_mockBuilder(session: session, safeDIOverrides: .init(mark: safeDIOverrides.mark))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Session?, Mark) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session?, Mark) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Session?, Mark) -> Feature)?
		            ) {
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Session?, Mark) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(session: Session?, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, mark) } else { Feature(session: session, mark: mark) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Feature+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_reportsWhyHomedRootIsNoCallOfItsHome_whenHomeCapturesValueRootPromotes() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		_ = try await MockOneCallObservation.$observer.withValue(TaskLocalFunction { root, refusal in continuation.yield("\(root): \(refusal ?? "one call")") }) {
			try await Self.withHomesWritten {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(generateMock: true)
						public struct AlphaRoot: Instantiable {
						    public init(token: Token, screen: Screen) {
						        self.token = token
						        self.screen = screen
						    }

						    @Instantiated let token: Token
						    @Instantiated let screen: Screen
						}
						""",
						"""
						@Instantiable
						public struct Screen: Instantiable {
						    public init(feature: Feature) {
						        self.feature = feature
						    }

						    @Instantiated let feature: Feature
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public struct Feature: Instantiable {
						    public init(token: Token, mark: Mark) {
						        self.token = token
						        self.mark = mark
						    }

						    @Received let token: Token
						    @Instantiated let mark: Mark
						}
						""",
						"""
						@Instantiable
						public struct Mark: Instantiable {
						    public init() {}
						}
						""",
						"""
						@Instantiable
						public struct Token: Instantiable {
						    public init() {}
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		continuation.finish()
		var outcomes = [String]()
		for await outcome in stream {
			outcomes.append(outcome)
		}
		#expect(outcomes == ["Feature: captureBoundByNode"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_reportsWhyHomedRootIsNoCallOfItsHome_whenHomeCapturesWrapperOfValueRootPromotes() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		_ = try await MockOneCallObservation.$observer.withValue(TaskLocalFunction { root, refusal in continuation.yield("\(root): \(refusal ?? "one call")") }) {
			try await Self.withHomesWritten {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(token: LazilyInstantiated<Token>, panelBuilder: Instantiator<Panel>) {
						        self.token = token
						        self.panelBuilder = panelBuilder
						    }

						    @Instantiated let token: LazilyInstantiated<Token>
						    @Instantiated let panelBuilder: Instantiator<Panel>
						}
						""",
						"""
						@Instantiable
						public final class Panel: Instantiable, Sendable {
						    public init(detail: Detail) {
						        self.detail = detail
						    }

						    @Instantiated let detail: Detail
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public final class Detail: Instantiable, Sendable {
						    public init(token: Token, badge: Badge) {
						        self.token = token
						        self.badge = badge
						    }

						    @Received let token: Token
						    @Instantiated let badge: Badge
						}
						""",
						"""
						@Instantiable
						public final class Badge: Instantiable, Sendable {
						    public init(token: Token) {
						        self.token = token
						    }

						    @Received let token: Token
						}
						""",
						"""
						@Instantiable
						public final class Token: Instantiable, Sendable {
						    public init() {}
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		continuation.finish()
		var outcomes = [String]()
		for await outcome in stream {
			outcomes.append(outcome)
		}
		#expect(outcomes == ["Detail: captureOfAnotherForm"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsItsOwnHome_whenRootPromotesItsCapturesBeforeAnythingItBuilds() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.mockFiles["ScreenB+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension ScreenB {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            network: (() -> Network)? = nil,
		            viewModel: ViewModel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                network: network,
		                viewModel: viewModel
		            )
		        }

		        var network: (() -> Network)? { __safeDI_storage.network }
		        var viewModel: ViewModel.SafeDIMockConfiguration { __safeDI_storage.viewModel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                network: (() -> Network)?,
		                viewModel: ViewModel.SafeDIMockConfiguration
		            ) {
		                self.network = network
		                self.viewModel = viewModel
		            }

		            let network: (() -> Network)?
		            let viewModel: ViewModel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ScreenB {
		        let network = if let safeDIBuilder = safeDIOverrides.network { safeDIBuilder() } else { Network() }
		        return ScreenB.__safeDI_mockBuilder(network: network, safeDIOverrides: .init(viewModel: safeDIOverrides.viewModel))
		    }
		}
		#endif

		#if DEBUG
		extension ScreenB {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            viewModel: ViewModel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ViewModel) -> ScreenB)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                viewModel: viewModel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var viewModel: ViewModel.SafeDIMockConfiguration { __safeDI_storage.viewModel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ViewModel) -> ScreenB)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                viewModel: ViewModel.SafeDIMockConfiguration,
		                safeDIBuilder: ((ViewModel) -> ScreenB)?
		            ) {
		                self.viewModel = viewModel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let viewModel: ViewModel.SafeDIMockConfiguration
		            let safeDIBuilder: ((ViewModel) -> ScreenB)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension ScreenB {
		    static func __safeDI_mockBuilder(network: Network, safeDIOverrides: ScreenB.SafeDIMockConfiguration) -> ScreenB {
		        let viewModel: ViewModel = ViewModel.__safeDI_mockBuilder(network: network, safeDIOverrides: safeDIOverrides.viewModel)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(viewModel) } else { ScreenB(viewModel: viewModel) }
		    }
		}

		extension ViewModel {
		    static func __safeDI_mockBuilder(network: Network, safeDIOverrides: ViewModel.SafeDIMockConfiguration) -> ViewModel {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(network, mark) } else { ViewModel(network: network, mark: mark) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["ScreenB+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_reportsHomedRootAsOneCall_whenRootPromotesItsCapturesBeforeAnythingItBuilds() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		_ = try await MockOneCallObservation.$observer.withValue(TaskLocalFunction { root, refusal in continuation.yield("\(root): \(refusal ?? "one call")") }) {
			try await Self.withHomesWritten {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var outcomes = [String]()
		for await outcome in stream {
			outcomes.append(outcome)
		}
		#expect(outcomes.sorted() == ["ScreenB: one call"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homeClaims_restoreMockWithoutHomes_whenRootCallsItsOwnHomeAfterItsPromotedCaptures() async throws {
		let withoutHomes = try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let (withHomes, claims) = try await GraphFuzzerOracle.collectingHomeClaims(if: true) {
			try await Self.withHomesWritten {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		// The `mock()` that binds `network` and calls its home reads, with the home’s body put back after that binding, as
		// the `mock()` without homes, both read as the fuzzer compares them.
		func mockFunction(of text: String?) -> String? {
			guard let text, let start = text.range(of: "    static func mock("), let end = text.range(of: "\n    }\n", range: start.upperBound..<text.endIndex) else { return nil }
			return String(text[start.lowerBound..<end.upperBound])
		}
		let restored = GraphFuzzerRestoredHomes.restoring(withHomes.mockFiles, claimsByType: claims)
		#expect(withHomes.mockFiles["ScreenB+SafeDIMock.swift"]?.contains("return ScreenB.__safeDI_mockBuilder(network: network, ") == true)
		let restoredWithoutHomes = GraphFuzzerRestoredHomes.restoring(withoutHomes.mockFiles, claimsByType: [:])
		#expect(mockFunction(of: restored["ScreenB+SafeDIMock.swift"]) == mockFunction(of: restoredWithoutHomes["ScreenB+SafeDIMock.swift"]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootCallsItsOwnHomeAfterItsPromotedCaptures() async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The two write other text, so the comparison is of two programs.
		#expect(output.mockFiles["ScreenB+SafeDIMock.swift"] != walkOutput.mockFiles["ScreenB+SafeDIMock.swift"])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.promotedFirstFixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: Self.promotedFirstFixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("ScreenB.mock()"),
				DifferentialValueProbe("ScreenB.mock(safeDIOverrides: .init(network: { Network.tagged(1) }))"),
				DifferentialValueProbe("ScreenB.mock(safeDIOverrides: .init(network: { Network.tagged(1) }, viewModel: .init(mark: { Mark.tagged(2) })))"),
				DifferentialValueProbe("ScreenB.mock(safeDIOverrides: .init(viewModel: .init(mark: { Mark.tagged(2) }, { ViewModel(network: Network.tagged(3), mark: $1) })))"),
				DifferentialValueProbe("RootScreen.mock().screenA.screenBBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsHomeInsideEachLeafsFunction_whenTwoLeavesOfWorldBuildHomedType() async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.leavesBuildingHomedTypeFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		// Node records lay `Screen` out with `userService` and `widget` in the root's body, where the tree declares them in
		// `service` and `board`; the mock proof of the shipped text judges the two programs equal.
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.leavesBuildingHomedTypeFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            analytics: (() -> Analytics)? = nil,
		            filter: (() -> any FilterProtocol)? = nil,
		            service: Service.SafeDIMockConfiguration = .init(),
		            board: Board.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                analytics: analytics,
		                filter: filter,
		                service: service,
		                board: board
		            )
		        }

		        var analytics: (() -> Analytics)? { __safeDI_storage.analytics }
		        var filter: (() -> any FilterProtocol)? { __safeDI_storage.filter }
		        var service: Service.SafeDIMockConfiguration { __safeDI_storage.service }
		        var board: Board.SafeDIMockConfiguration { __safeDI_storage.board }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                analytics: (() -> Analytics)?,
		                filter: (() -> any FilterProtocol)?,
		                service: Service.SafeDIMockConfiguration,
		                board: Board.SafeDIMockConfiguration
		            ) {
		                self.analytics = analytics
		                self.filter = filter
		                self.service = service
		                self.board = board
		            }

		            let analytics: (() -> Analytics)?
		            let filter: (() -> any FilterProtocol)?
		            let service: Service.SafeDIMockConfiguration
		            let board: Board.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { Analytics() }
		        func __safeDI_filter() -> any FilterProtocol {
		            if let safeDIBuilder = safeDIOverrides.filter { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol>(__safeDI_filter)
		        func __safeDI_userService(safeDIOverrides: DefaultUserService.SafeDIMockConfiguration) -> AnyUserService {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { AnyUserService(safeDIBuilder(analytics, cache)) } else { AnyUserService(DefaultUserService(analytics: analytics, cache: cache)) }
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIMockConfiguration) -> Service {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            let userService: AnyUserService = __safeDI_userService(safeDIOverrides: safeDIOverrides.userService)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(analytics, session, userService) } else { Service(analytics: analytics, session: session, userService: userService) }
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        func __safeDI_widget(safeDIOverrides: DefaultWidget.SafeDIMockConfiguration) -> AnyWidget {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { AnyWidget(safeDIBuilder(cache)) } else { AnyWidget(DefaultWidget(cache: cache)) }
		        }
		        func __safeDI_board(safeDIOverrides: Board.SafeDIMockConfiguration) -> Board {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            let widget: AnyWidget = __safeDI_widget(safeDIOverrides: safeDIOverrides.widget)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, widget) } else { Board(session: session, widget: widget) }
		        }
		        let board: Board = __safeDI_board(safeDIOverrides: safeDIOverrides.board)
		        return Screen(analytics: analytics, service: service, board: board)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Core+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Board {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            filter: (() -> any FilterProtocol)? = nil,
		            widget: DefaultWidget.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                filter: filter,
		                widget: widget
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var filter: (() -> any FilterProtocol)? { __safeDI_storage.filter }
		        var widget: DefaultWidget.SafeDIMockConfiguration { __safeDI_storage.widget }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                filter: (() -> any FilterProtocol)?,
		                widget: DefaultWidget.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.filter = filter
		                self.widget = widget
		            }

		            let session: (() -> Session)?
		            let filter: (() -> any FilterProtocol)?
		            let widget: DefaultWidget.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Board {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_filter() -> any FilterProtocol {
		            if let safeDIBuilder = safeDIOverrides.filter { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol>(__safeDI_filter)
		        func __safeDI_widget(safeDIOverrides: DefaultWidget.SafeDIMockConfiguration) -> AnyWidget {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { AnyWidget(safeDIBuilder(cache)) } else { AnyWidget(DefaultWidget(cache: cache)) }
		        }
		        let widget: AnyWidget = __safeDI_widget(safeDIOverrides: safeDIOverrides.widget)
		        return Board(session: session, widget: widget)
		    }
		}
		#endif

		#if DEBUG
		extension Board {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            session: (() -> Session)? = nil,
		            widget: DefaultWidget.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Session, AnyWidget) -> Board)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                widget: widget,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var widget: DefaultWidget.SafeDIMockConfiguration { __safeDI_storage.widget }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session, AnyWidget) -> Board)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                widget: DefaultWidget.SafeDIMockConfiguration,
		                safeDIBuilder: ((Session, AnyWidget) -> Board)?
		            ) {
		                self.session = session
		                self.widget = widget
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (() -> Session)?
		            let widget: DefaultWidget.SafeDIMockConfiguration
		            let safeDIBuilder: ((Session, AnyWidget) -> Board)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Cache {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            filter: (() -> any FilterProtocol)? = nil,
		            tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                filter: filter,
		                tokenCache: tokenCache
		            )
		        }

		        var filter: (() -> any FilterProtocol)? { __safeDI_storage.filter }
		        var tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)? { __safeDI_storage.tokenCache }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                filter: (() -> any FilterProtocol)?,
		                tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)?
		            ) {
		                self.filter = filter
		                self.tokenCache = tokenCache
		            }

		            let filter: (() -> any FilterProtocol)?
		            let tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Cache {
		        func __safeDI_filter() -> any FilterProtocol {
		            if let safeDIBuilder = safeDIOverrides.filter { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol>(__safeDI_filter)
		        let tokenCache = if let safeDIBuilder = safeDIOverrides.tokenCache { safeDIBuilder(filter) } else { TokenCache(filter: filter) }
		        return Cache(tokenCache: tokenCache)
		    }
		}
		#endif

		#if DEBUG
		extension Cache {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)? = nil,
		            _ safeDIBuilder: ((TokenCache) -> Cache)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                tokenCache: tokenCache,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)? { __safeDI_storage.tokenCache }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((TokenCache) -> Cache)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)?,
		                safeDIBuilder: ((TokenCache) -> Cache)?
		            ) {
		                self.tokenCache = tokenCache
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let tokenCache: ((LazilyInstantiated<any FilterProtocol>) -> TokenCache)?
		            let safeDIBuilder: ((TokenCache) -> Cache)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Cache {
		    static func __safeDI_mockBuilder(filter: LazilyInstantiated<any FilterProtocol>, safeDIOverrides: Cache.SafeDIMockConfiguration) -> Cache {
		        let tokenCache = if let safeDIBuilder = safeDIOverrides.tokenCache { safeDIBuilder(filter) } else { TokenCache(filter: filter) }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(tokenCache) } else { Cache(tokenCache: tokenCache) }
		    }
		}
		#endif

		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            analytics: (() -> Analytics)? = nil,
		            filter: (() -> any FilterProtocol)? = nil,
		            userService: DefaultUserService.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                analytics: analytics,
		                filter: filter,
		                userService: userService
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var analytics: (() -> Analytics)? { __safeDI_storage.analytics }
		        var filter: (() -> any FilterProtocol)? { __safeDI_storage.filter }
		        var userService: DefaultUserService.SafeDIMockConfiguration { __safeDI_storage.userService }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                analytics: (() -> Analytics)?,
		                filter: (() -> any FilterProtocol)?,
		                userService: DefaultUserService.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.analytics = analytics
		                self.filter = filter
		                self.userService = userService
		            }

		            let session: (() -> Session)?
		            let analytics: (() -> Analytics)?
		            let filter: (() -> any FilterProtocol)?
		            let userService: DefaultUserService.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { Analytics() }
		        func __safeDI_filter() -> any FilterProtocol {
		            if let safeDIBuilder = safeDIOverrides.filter { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol>(__safeDI_filter)
		        func __safeDI_userService(safeDIOverrides: DefaultUserService.SafeDIMockConfiguration) -> AnyUserService {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { AnyUserService(safeDIBuilder(analytics, cache)) } else { AnyUserService(DefaultUserService(analytics: analytics, cache: cache)) }
		        }
		        let userService: AnyUserService = __safeDI_userService(safeDIOverrides: safeDIOverrides.userService)
		        return Service(analytics: analytics, session: session, userService: userService)
		    }
		}
		#endif

		#if DEBUG
		extension Service {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            session: (() -> Session)? = nil,
		            userService: DefaultUserService.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Analytics, Session, AnyUserService) -> Service)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                userService: userService,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var userService: DefaultUserService.SafeDIMockConfiguration { __safeDI_storage.userService }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Analytics, Session, AnyUserService) -> Service)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                userService: DefaultUserService.SafeDIMockConfiguration,
		                safeDIBuilder: ((Analytics, Session, AnyUserService) -> Service)?
		            ) {
		                self.session = session
		                self.userService = userService
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let session: (() -> Session)?
		            let userService: DefaultUserService.SafeDIMockConfiguration
		            let safeDIBuilder: ((Analytics, Session, AnyUserService) -> Service)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Core+SafeDIMock.swift"] ?? "")")
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.leavesBuildingHomedTypeFixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: Self.leavesBuildingHomedTypeFixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Screen.mock()"),
				DifferentialValueProbe("Screen.mock(safeDIOverrides: .init(filter: { ProbeFilter() }))"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	/// The names the module's mock roots claim beneath the homes they call (`GenerationWork.Step.claimingNamesBeneathHomes`),
	/// for `rootCount` mock roots that each build a `Screen`, which builds a homed `Feature` over a chain of `linkCount`
	/// types that each build the next, the last receiving the root's `token`.
	private mutating func namesClaimedBeneathHomes(rootCount: Int, linkCount: Int) async throws -> Int {
		var fixture = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Root\(index): Instantiable {
			    public init(token: Token, screen: Screen) {
			        self.token = token
			        self.screen = screen
			    }

			    @Instantiated let token: Token
			    @Instantiated let screen: Screen
			}
			"""
		}
		fixture.append("""
		@Instantiable
		public struct Screen: Instantiable {
		    public init(feature: Feature) {
		        self.feature = feature
		    }

		    @Instantiated let feature: Feature
		}
		""")
		fixture.append("""
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(token: Token, link0: Link0) {
		        self.token = token
		        self.link0 = link0
		    }

		    @Received let token: Token
		    @Instantiated let link0: Link0
		}
		""")
		for link in 0..<linkCount {
			let dependency = link + 1 < linkCount ? "link\(link + 1): Link\(link + 1)" : "token: Token"
			let label = String(dependency.prefix { $0 != ":" })
			let attribute = link + 1 < linkCount ? "@Instantiated" : "@Received"
			fixture.append("""
			@Instantiable
			public struct Link\(link): Instantiable {
			    public init(\(dependency)) {
			        self.\(label) = \(label)
			    }

			    \(attribute) let \(dependency)
			}
			""")
		}
		fixture.append("""
		@Instantiable
		public struct Token: Instantiable, Sendable {
		    public init() {}
		}
		""")
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await Self.withHomesWritten {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
			}
		}
		continuation.finish()
		var count = 0
		for await counted in stream where counted.step == .claimingNamesBeneathHomes {
			count += counted.elementCount
		}
		return count
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenMockedTypeIsBuiltErased() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(token: Token, panel: AnyPanel) {
		        self.token = token
		        self.panel = panel
		    }

		    @Received let token: Token
		    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let panel: AnyPanel
		}

		public protocol PanelProtocol {}

		public struct AnyPanel: PanelProtocol {
		    public init(_ panel: some PanelProtocol) {}
		}

		@Instantiable(generateMock: true)
		public struct Panel: Instantiable, PanelProtocol {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: Feature home(captured token: Token | own safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 panel: AnyPanel: local, erased",
			"2 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsChildOfMockedType_whenChildsRowIsRefusedBeneathInstantiator() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Holder: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(screenBuilder: Instantiator<Screen>) {
					        self.screenBuilder = screenBuilder
					    }

					    @Instantiated let screenBuilder: Instantiator<Screen>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Screen: Instantiable {
					    public init(poller: Poller) {
					        self.poller = poller
					    }

					    @Instantiated let poller: Poller
					}
					""",
					"""
					@Instantiable
					extension Poller: Instantiable {
					    public static func instantiate(interval: @autoclosure @escaping @Sendable () -> Int = 3) -> Poller {
					        Poller()
					    }
					}

					public struct Poller {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            poller: Poller.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                poller: poller
		            )
		        }

		        var poller: Poller.SafeDIMockConfiguration { __safeDI_storage.poller }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                poller: Poller.SafeDIMockConfiguration
		            ) {
		                self.poller = poller
		            }

		            let poller: Poller.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_poller__safeDIBuilder = safeDIOverrides.poller.safeDIBuilder
		        let __safeDI_poller__poller_interval = safeDIOverrides.poller.interval
		        func __safeDI_poller() -> Poller {
		            return if let safeDIBuilder = __safeDI_poller__safeDIBuilder { safeDIBuilder(__safeDI_poller__poller_interval()) } else { Poller.instantiate(interval: __safeDI_poller__poller_interval()) }
		        }
		        let poller: Poller = __safeDI_poller()
		        return Screen(poller: poller)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            poller: Poller.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Poller) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                poller: poller,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var poller: Poller.SafeDIMockConfiguration { __safeDI_storage.poller }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Poller) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                poller: Poller.SafeDIMockConfiguration,
		                safeDIBuilder: ((Poller) -> Screen)?
		            ) {
		                self.poller = poller
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let poller: Poller.SafeDIMockConfiguration
		            let safeDIBuilder: ((Poller) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsConfigurationAutoclosureThroughExtractedLocal_whenSendableBuilderBuildsConfiguredType() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Holder: Instantiable, Sendable {
					    public init(screenBuilder: SendableInstantiator<Screen>) {
					        self.screenBuilder = screenBuilder
					    }

					    @Instantiated let screenBuilder: SendableInstantiator<Screen>
					}
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable, Sendable {
					    public init(banner: Banner) {
					        self.banner = banner
					    }

					    @Instantiated let banner: Banner
					}
					""",
					"""
					@Instantiable
					extension Banner: Instantiable {
					    public static func instantiate(title: @autoclosure () -> String = "default") -> Banner {
					        Banner()
					    }
					}

					public final class Banner: Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Holder+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Holder {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Holder {
		        let __safeDI_screenBuilder__overrides = safeDIOverrides.screenBuilder
		        @Sendable nonisolated func __safeDI_banner() -> Banner {
		            return if let safeDIBuilder = __safeDI_screenBuilder__overrides.banner.safeDIBuilder { safeDIBuilder(__safeDI_screenBuilder__overrides.banner.title()) } else { Banner.instantiate(title: __safeDI_screenBuilder__overrides.banner.title()) }
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let banner: Banner = __safeDI_banner()
		            return if let safeDIBuilder = __safeDI_screenBuilder__overrides.safeDIBuilder { safeDIBuilder(banner) } else { Screen(banner: banner) }
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        return Holder(screenBuilder: screenBuilder)
		    }
		}
		#endif
		""")
	}

	/// Two leaves of `Screen`'s world, `DefaultUserService` beneath `service` and `DefaultWidget` beneath `board`, each
	/// build `Cache`, whose home takes the `LazilyInstantiated` filter the root builds.
	private static let leavesBuildingHomedTypeFixture: [String: String] = [
		"Core.swift": """
		public protocol FilterProtocol {}

		@Instantiable
		public struct TokenCache: Instantiable {
		    public init(filter: LazilyInstantiated<any FilterProtocol>) {
		        self.filter = filter
		    }

		    @Received let filter: LazilyInstantiated<any FilterProtocol>
		}

		@Instantiable(fulfillingAdditionalTypes: [FilterProtocol.self])
		public final class CoreFilter: FilterProtocol, Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: true)
		public struct Cache: Instantiable {
		    public init(tokenCache: TokenCache) {
		        self.tokenCache = tokenCache
		    }

		    @Instantiated let tokenCache: TokenCache
		}

		@Instantiable
		public final class Analytics: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Session: Instantiable {
		    public init() {}
		}

		public protocol UserService {}

		public struct AnyUserService: UserService {
		    public init(_ userService: any UserService) {
		        self.userService = userService
		    }

		    public let userService: any UserService
		}

		@Instantiable
		public struct Profile: Instantiable {
		    public init(userService: AnyUserService) {
		        self.userService = userService
		    }

		    @Received let userService: AnyUserService
		}

		@Instantiable(generateMock: true)
		public struct Service: Instantiable {
		    public init(analytics: Analytics, session: Session, userService: AnyUserService) {
		        self.analytics = analytics
		        self.session = session
		        self.userService = userService
		    }

		    @Received let analytics: Analytics
		    @Instantiated let session: Session
		    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
		}

		public protocol Widget {}

		public struct AnyWidget: Widget {
		    public init(_ widget: any Widget) {
		        self.widget = widget
		    }

		    public let widget: any Widget
		}

		@Instantiable
		public struct Panel: Instantiable {
		    public init(widget: AnyWidget) {
		        self.widget = widget
		    }

		    @Received let widget: AnyWidget
		}

		@Instantiable(generateMock: true)
		public struct Board: Instantiable {
		    public init(session: Session, widget: AnyWidget) {
		        self.session = session
		        self.widget = widget
		    }

		    @Instantiated let session: Session
		    @Instantiated(fulfilledByType: "DefaultWidget", erasedToConcreteExistential: true) let widget: AnyWidget
		}
		""",
		"Screen.swift": """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(analytics: Analytics, service: Service, board: Board) {
		        self.analytics = analytics
		        self.service = service
		        self.board = board
		    }

		    @Instantiated let analytics: Analytics
		    @Instantiated let service: Service
		    @Instantiated let board: Board
		}

		@Instantiable
		public final class DefaultUserService: UserService, Instantiable {
		    public init(analytics: Analytics, cache: Cache) {
		        self.analytics = analytics
		        self.cache = cache
		    }

		    @Received let analytics: Analytics
		    @Instantiated let cache: Cache
		}

		@Instantiable
		public final class DefaultWidget: Widget, Instantiable {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}

		public final class ProbeFilter: FilterProtocol {
		    public init() {}
		}
		""",
	]

	/// A root, `ScreenB`, whose home takes the one value it promotes, `network`, which it builds before anything else.
	private static let promotedFirstFixture: [String: String] = [
		"RootScreen.swift": """
		@Instantiable(generateMock: true)
		public final class RootScreen: Instantiable {
		    public init(network: Network, screenA: ScreenA) {
		        self.network = network
		        self.screenA = screenA
		    }

		    @Instantiated let network: Network
		    @Instantiated let screenA: ScreenA
		}
		""",
		"ScreenA.swift": """
		@Instantiable(generateMock: true)
		public final class ScreenA: Instantiable {
		    public init(screenBBuilder: Instantiator<ScreenB>) {
		        self.screenBBuilder = screenBBuilder
		    }

		    @Instantiated let screenBBuilder: Instantiator<ScreenB>
		}
		""",
		"ScreenB.swift": """
		@Instantiable(generateMock: true)
		public final class ScreenB: Instantiable {
		    public init(viewModel: ViewModel) {
		        self.viewModel = viewModel
		    }

		    @Instantiated let viewModel: ViewModel
		}
		""",
		"ViewModel.swift": """
		@Instantiable
		public final class ViewModel: Instantiable {
		    public init(network: Network, mark: Mark) {
		        self.network = network
		        self.mark = mark
		    }

		    @Received let network: Network
		    @Instantiated let mark: Mark
		}
		""",
		"Mark.swift": """
		@Instantiable
		public final class Mark: Instantiable {
		    public init() {
		        id = 0
		    }

		    private init(id: Int) {
		        self.id = id
		    }

		    static func tagged(_ id: Int) -> Mark {
		        Mark(id: id)
		    }

		    let id: Int
		}
		""",
		"Network.swift": """
		@Instantiable
		public final class Network: Instantiable {
		    public init() {
		        id = 0
		    }

		    private init(id: Int) {
		        self.id = id
		    }

		    static func tagged(_ id: Int) -> Network {
		        Network(id: id)
		    }

		    let id: Int
		}
		""",
	]

	/// A type whose mock is homed, received only if available, is built both by a mock root that cannot see the label and
	/// beneath a shared declaration whose own path provides it (corpus seed 29887): the shared declaration's home would build
	/// it with `nil` while it hands its own value to a sibling, so the world refuses the home and the root builds the shared
	/// declaration with its own parameter, as the walk does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSharedDeclarationWithItsOwnParameter_whenRootAndSharedDeclarationDisagreeAboutOnlyIfAvailableProperty() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable public final class X0: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R0: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R1: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable public final class M0: Instantiable {
					    public init(r0: R0, r1: R1) { self.r0 = r0; self.r1 = r1 }
					    @Instantiated let r0: R0
					    @Instantiated let r1: R1
					}
					""",
					"""
					@Instantiable public final class M1: Instantiable {
					    public init(m0: M0, x0: Instantiator<X0>) { self.m0 = m0; self.x0 = x0 }
					    @Instantiated let m0: M0
					    @Instantiated let x0: Instantiator<X0>
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class M2: Instantiable {
					    public init(r0: R0, m1: M1) { self.r0 = r0; self.m1 = m1 }
					    @Instantiated let r0: R0
					    @Instantiated let m1: M1
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["M2+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension M2 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            r0: ((Instantiator<X0>?) -> R0)? = nil,
		            m1: M1.SafeDIMockConfiguration = .init(),
		            x0: Instantiator<X0>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                r0: r0,
		                m1: m1
		            )
		            self.x0 = x0
		        }

		        var r0: ((Instantiator<X0>?) -> R0)? { __safeDI_storage.r0 }
		        var m1: M1.SafeDIMockConfiguration { __safeDI_storage.m1 }
		        let x0: Instantiator<X0>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                r0: ((Instantiator<X0>?) -> R0)?,
		                m1: M1.SafeDIMockConfiguration
		            ) {
		                self.r0 = r0
		                self.m1 = m1
		            }

		            let r0: ((Instantiator<X0>?) -> R0)?
		            let m1: M1.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> M2 {
		        let x0: Instantiator<X0>? = safeDIOverrides.x0
		        let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		        func __safeDI_x0(safeDIOverrides: (() -> X0)?) -> X0 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m0(x0: Instantiator<X0>?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		            let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0, r1) } else { M0(r0: r0, r1: r1) }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIOverrides: safeDIOverrides.x0)
		            }
		            let m0: M0 = __safeDI_m0(x0: x0, safeDIOverrides: safeDIOverrides.m0)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(m0, x0) } else { M1(m0: m0, x0: x0) }
		        }
		        let m1: M1 = __safeDI_m1(safeDIOverrides: safeDIOverrides.m1)
		        return M2(r0: r0, m1: m1)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["M2+SafeDIMock.swift"] ?? "")")
	}

	/// The same graph with its files and the shared declaration’s properties in the reverse order.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSharedDeclarationWithItsOwnParameter_whenDisagreeingDeclarationsAreReversed() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true) public final class M2: Instantiable {
					    public init(r0: R0, m1: M1) { self.r0 = r0; self.m1 = m1 }
					    @Instantiated let r0: R0
					    @Instantiated let m1: M1
					}
					""",
					"""
					@Instantiable public final class M1: Instantiable {
					    public init(m0: M0, x0: Instantiator<X0>) { self.m0 = m0; self.x0 = x0 }
					    @Instantiated let m0: M0
					    @Instantiated let x0: Instantiator<X0>
					}
					""",
					"""
					@Instantiable public final class M0: Instantiable {
					    public init(r1: R1, r0: R0) { self.r1 = r1; self.r0 = r0 }
					    @Instantiated let r0: R0
					    @Instantiated let r1: R1
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R1: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R0: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable public final class X0: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["M2+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension M2 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            r0: ((Instantiator<X0>?) -> R0)? = nil,
		            m1: M1.SafeDIMockConfiguration = .init(),
		            x0: Instantiator<X0>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                r0: r0,
		                m1: m1
		            )
		            self.x0 = x0
		        }

		        var r0: ((Instantiator<X0>?) -> R0)? { __safeDI_storage.r0 }
		        var m1: M1.SafeDIMockConfiguration { __safeDI_storage.m1 }
		        let x0: Instantiator<X0>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                r0: ((Instantiator<X0>?) -> R0)?,
		                m1: M1.SafeDIMockConfiguration
		            ) {
		                self.r0 = r0
		                self.m1 = m1
		            }

		            let r0: ((Instantiator<X0>?) -> R0)?
		            let m1: M1.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> M2 {
		        let x0: Instantiator<X0>? = safeDIOverrides.x0
		        let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		        func __safeDI_x0(safeDIOverrides: (() -> X0)?) -> X0 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m0(x0: Instantiator<X0>?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		            let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r1, r0) } else { M0(r1: r1, r0: r0) }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIOverrides: safeDIOverrides.x0)
		            }
		            let m0: M0 = __safeDI_m0(x0: x0, safeDIOverrides: safeDIOverrides.m0)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(m0, x0) } else { M1(m0: m0, x0: x0) }
		        }
		        let m1: M1 = __safeDI_m1(safeDIOverrides: safeDIOverrides.m1)
		        return M2(r0: r0, m1: m1)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["M2+SafeDIMock.swift"] ?? "")")
	}

	/// The shape of corpus seed 29887 with the shared declaration building the disagreeing type through an `Instantiator`: its
	/// home builds the wrapper with its own parameter.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSharedDeclarationsWrapperWithItsOwnParameter_whenSharedDeclarationBuildsDisagreeingTypeThroughInstantiator() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable public final class X0: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R0: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R1: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable public final class M0: Instantiable {
					    public init(r0Builder: Instantiator<R0>, r1: R1) { self.r0Builder = r0Builder; self.r1 = r1 }
					    @Instantiated let r0Builder: Instantiator<R0>
					    @Instantiated let r1: R1
					}
					""",
					"""
					@Instantiable public final class M1: Instantiable {
					    public init(m0: M0, x0: Instantiator<X0>) { self.m0 = m0; self.x0 = x0 }
					    @Instantiated let m0: M0
					    @Instantiated let x0: Instantiator<X0>
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class M2: Instantiable {
					    public init(r0: R0, m1: M1) { self.r0 = r0; self.m1 = m1 }
					    @Instantiated let r0: R0
					    @Instantiated let m1: M1
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["M2+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension M2 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            r0: ((Instantiator<X0>?) -> R0)? = nil,
		            m1: M1.SafeDIMockConfiguration = .init(),
		            x0: Instantiator<X0>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                r0: r0,
		                m1: m1
		            )
		            self.x0 = x0
		        }

		        var r0: ((Instantiator<X0>?) -> R0)? { __safeDI_storage.r0 }
		        var m1: M1.SafeDIMockConfiguration { __safeDI_storage.m1 }
		        let x0: Instantiator<X0>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                r0: ((Instantiator<X0>?) -> R0)?,
		                m1: M1.SafeDIMockConfiguration
		            ) {
		                self.r0 = r0
		                self.m1 = m1
		            }

		            let r0: ((Instantiator<X0>?) -> R0)?
		            let m1: M1.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> M2 {
		        let x0: Instantiator<X0>? = safeDIOverrides.x0
		        let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		        func __safeDI_x0(safeDIOverrides: (() -> X0)?) -> X0 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIOverrides: safeDIOverrides.x0)
		            }
		            let m0: M0 = M0.__safeDI_mockBuilder(x0: x0, safeDIOverrides: safeDIOverrides.m0)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(m0, x0) } else { M1(m0: m0, x0: x0) }
		        }
		        let m1: M1 = __safeDI_m1(safeDIOverrides: safeDIOverrides.m1)
		        return M2(r0: r0, m1: m1)
		    }
		}
		#endif

		#if DEBUG
		extension M0 {
		    static func __safeDI_mockBuilder(x0: Instantiator<X0>?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		        func __safeDI_r0Builder(x0: Instantiator<X0>?, safeDIOverrides: ((Instantiator<X0>?) -> R0)?) -> R0 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(x0) } else { R0(x0: x0) }
		        }
		        let r0Builder = Instantiator<R0> {
		            __safeDI_r0Builder(x0: x0, safeDIOverrides: safeDIOverrides.r0Builder)
		        }
		        let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0Builder, r1) } else { M0(r0Builder: r0Builder, r1: r1) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["M2+SafeDIMock.swift"] ?? "")")
	}

	/// The shape of corpus seed 29887 with the disagreeing type renaming the property it receives only if available: the
	/// shared declaration binds the rename from its own parameter.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameFromSharedDeclarationsOwnParameter_whenRootAndSharedDeclarationDisagreeAboutRenamedOnlyIfAvailableProperty() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable public final class X0: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R0: Instantiable {
					    public init(renamedX0: Instantiator<X0>?) { self.renamedX0 = renamedX0 }
					    @Received(fulfilledByDependencyNamed: "x0", ofType: Instantiator<X0>.self, onlyIfAvailable: true) let renamedX0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R1: Instantiable {
					    public init(x0: Instantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: Instantiator<X0>?
					}
					""",
					"""
					@Instantiable public final class M0: Instantiable {
					    public init(r0: R0, r1: R1) { self.r0 = r0; self.r1 = r1 }
					    @Instantiated let r0: R0
					    @Instantiated let r1: R1
					}
					""",
					"""
					@Instantiable public final class M1: Instantiable {
					    public init(m0: M0, x0: Instantiator<X0>) { self.m0 = m0; self.x0 = x0 }
					    @Instantiated let m0: M0
					    @Instantiated let x0: Instantiator<X0>
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class M2: Instantiable {
					    public init(r0: R0, m1: M1) { self.r0 = r0; self.m1 = m1 }
					    @Instantiated let r0: R0
					    @Instantiated let m1: M1
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["M2+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension M2 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            r0: ((Instantiator<X0>?) -> R0)? = nil,
		            m1: M1.SafeDIMockConfiguration = .init(),
		            x0: Instantiator<X0>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                r0: r0,
		                m1: m1
		            )
		            self.x0 = x0
		        }

		        var r0: ((Instantiator<X0>?) -> R0)? { __safeDI_storage.r0 }
		        var m1: M1.SafeDIMockConfiguration { __safeDI_storage.m1 }
		        let x0: Instantiator<X0>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                r0: ((Instantiator<X0>?) -> R0)?,
		                m1: M1.SafeDIMockConfiguration
		            ) {
		                self.r0 = r0
		                self.m1 = m1
		            }

		            let r0: ((Instantiator<X0>?) -> R0)?
		            let m1: M1.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> M2 {
		        let x0: Instantiator<X0>? = safeDIOverrides.x0
		        func __safeDI_r0(x0: Instantiator<X0>?, safeDIOverrides: ((Instantiator<X0>?) -> R0)?) -> R0 {
		            let renamedX0: Instantiator<X0>? = x0 // Declared as R0.renamedX0
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(renamedX0) } else { R0(renamedX0: renamedX0) }
		        }
		        let r0: R0 = __safeDI_r0(x0: x0, safeDIOverrides: safeDIOverrides.r0)
		        func __safeDI_x0(safeDIOverrides: (() -> X0)?) -> X0 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m0(x0: Instantiator<X0>, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		            let r0: R0 = __safeDI_r0(x0: x0, safeDIOverrides: safeDIOverrides.r0)
		            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0, r1) } else { M0(r0: r0, r1: r1) }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIOverrides: safeDIOverrides.x0)
		            }
		            let m0: M0 = __safeDI_m0(x0: x0, safeDIOverrides: safeDIOverrides.m0)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(m0, x0) } else { M1(m0: m0, x0: x0) }
		        }
		        let m1: M1 = __safeDI_m1(safeDIOverrides: safeDIOverrides.m1)
		        return M2(r0: r0, m1: m1)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["M2+SafeDIMock.swift"] ?? "")")
	}

	/// The shape of corpus seed 29887 with the shared declaration built in a `@Sendable` function: it builds the disagreeing
	/// type with its own parameter.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSharedDeclarationWithItsOwnParameter_whenSharedDeclarationIsBuiltInSendableFunction() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable public final class X0: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R0: Instantiable, Sendable {
					    public init(x0: SendableInstantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: SendableInstantiator<X0>?
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class R1: Instantiable, Sendable {
					    public init(x0: SendableInstantiator<X0>?) { self.x0 = x0 }
					    @Received(onlyIfAvailable: true) let x0: SendableInstantiator<X0>?
					}
					""",
					"""
					@Instantiable public final class M0: Instantiable, Sendable {
					    public init(r0: R0, r1: R1) { self.r0 = r0; self.r1 = r1 }
					    @Instantiated let r0: R0
					    @Instantiated let r1: R1
					}
					""",
					"""
					@Instantiable public final class M1: Instantiable, Sendable {
					    public init(m0Builder: SendableInstantiator<M0>, x0: SendableInstantiator<X0>) { self.m0Builder = m0Builder; self.x0 = x0 }
					    @Instantiated let m0Builder: SendableInstantiator<M0>
					    @Instantiated let x0: SendableInstantiator<X0>
					}
					""",
					"""
					@Instantiable(generateMock: true) public final class M2: Instantiable, Sendable {
					    public init(r0: R0, m1: M1) { self.r0 = r0; self.m1 = m1 }
					    @Instantiated let r0: R0
					    @Instantiated let m1: M1
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["M2+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension M2 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            r0: ((SendableInstantiator<X0>?) -> R0)? = nil,
		            m1: M1.SafeDIMockConfiguration = .init(),
		            x0: SendableInstantiator<X0>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                r0: r0,
		                m1: m1
		            )
		            self.x0 = x0
		        }

		        var r0: ((SendableInstantiator<X0>?) -> R0)? { __safeDI_storage.r0 }
		        var m1: M1.SafeDIMockConfiguration { __safeDI_storage.m1 }
		        let x0: SendableInstantiator<X0>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                r0: ((SendableInstantiator<X0>?) -> R0)?,
		                m1: M1.SafeDIMockConfiguration
		            ) {
		                self.r0 = r0
		                self.m1 = m1
		            }

		            let r0: ((SendableInstantiator<X0>?) -> R0)?
		            let m1: M1.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> M2 {
		        let x0: SendableInstantiator<X0>? = safeDIOverrides.x0
		        let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		        @Sendable nonisolated func __safeDI_x0(safeDIOverrides: (@Sendable () -> X0)?) -> X0 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { X0() }
		        }
		        @Sendable nonisolated func __safeDI_m0Builder(x0: SendableInstantiator<X0>?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		            let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0, r1) } else { M0(r0: r0, r1: r1) }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let __safeDI_x0__safeDIBuilder = safeDIOverrides.x0
		            let x0 = SendableInstantiator<X0> {
		                __safeDI_x0(safeDIOverrides: __safeDI_x0__safeDIBuilder)
		            }
		            let __safeDI_m0Builder__overrides = safeDIOverrides.m0Builder
		            let m0Builder = SendableInstantiator<M0> {
		                __safeDI_m0Builder(x0: x0, safeDIOverrides: __safeDI_m0Builder__overrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(m0Builder, x0) } else { M1(m0Builder: m0Builder, x0: x0) }
		        }
		        let m1: M1 = __safeDI_m1(safeDIOverrides: safeDIOverrides.m1)
		        return M2(r0: r0, m1: m1)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["M2+SafeDIMock.swift"] ?? "")")
	}

	@Test(arguments: [
		(wrapper: "ErasedInstantiator", erasedCallerFirst: true, concreteCaller: true),
		(wrapper: "ErasedInstantiator", erasedCallerFirst: false, concreteCaller: true),
		(wrapper: "ErasedInstantiator", erasedCallerFirst: true, concreteCaller: false),
		(wrapper: "SendableErasedInstantiator", erasedCallerFirst: true, concreteCaller: true),
		(wrapper: "SendableErasedInstantiator", erasedCallerFirst: false, concreteCaller: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresHomeReturningItsOwnType_whenErasedInstantiatorBuildsMockedType(wrapper: String, erasedCallerFirst: Bool, concreteCaller: Bool) async throws {
		// `Outer`'s world reaches `Feature`'s row through `Hub`'s erased instantiator, so the row is laid out for that place
		// first. `Feature`'s own `mock()` calls the home, which returns `Feature` all the same, and the erased place converts
		// the value it is handed. The generated mocks compile in every order of the callers.
		let isSendable = wrapper.hasPrefix("Sendable")
		let sendableConformance = isSendable ? ", Sendable" : ""
		let erasedCaller = """
		@Instantiable(generateMock: true)
		public final class Hub: Instantiable\(sendableConformance) {
		    public init(featureBuilder: \(wrapper)<(), any ScreenProtocol>) {
		        self.featureBuilder = featureBuilder
		    }

		    @Instantiated(fulfilledByType: "Feature") let featureBuilder: \(wrapper)<(), any ScreenProtocol>
		}
		"""
		let concrete = """
		@Instantiable(generateMock: true)
		public final class Shelf: Instantiable {
		    public init(feature: Feature) {
		        self.feature = feature
		    }

		    @Instantiated let feature: Feature
		}
		"""
		let callers = concreteCaller ? (erasedCallerFirst ? [erasedCaller, concrete] : [concrete, erasedCaller]) : [erasedCaller]
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(
				swiftFileContent: callers + [
					"""
					@Instantiable(generateMock: true)
					public final class Outer: Instantiable {
					    public init(hubBuilder: \(isSendable ? "SendableInstantiator" : "Instantiator")<Hub>) {
					        self.hubBuilder = hubBuilder
					    }

					    @Instantiated let hubBuilder: \(isSendable ? "SendableInstantiator" : "Instantiator")<Hub>
					}
					""",
					"""
					public protocol ScreenProtocol\(isSendable ? ": Sendable" : "") {}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Feature: Instantiable, ScreenProtocol\(sendableConformance) {
					    public init(part: Part) {
					        self.part = part
					    }

					    @Instantiated let part: Part
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Part: Instantiable\(sendableConformance) {
					    public init(token: Token) {
					        self.token = token
					    }

					    @Received let token: Token
					}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		let homeDeclarations = output.mockFiles.values.flatMap { $0.split(separator: "\n") }.filter { $0.contains("static func __safeDI_mockBuilder(") }.map(String.init).sorted()
		#expect(homeDeclarations == (isSendable ? [] : ["    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {"]), "\(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesNoHomeOfMockedTypeNothingCalls_whenMockedTypeIsBuiltOnlyInsideFillsWithDefaultValuedArgument() async throws {
		// `Cache`'s own `mock()` takes its default-valued argument, so it calls no home, and the module builds `Cache` only
		// inside the fill of `Screen`'s call, which reads no configuration: no mock reads `Cache.SafeDIMockConfiguration`,
		// which is then never generated, so a home of `Cache` taking it would not compile. The compile verifier compiles
		// App's files.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": """
			import SafeDI

			public protocol Service {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(service: Service) {
			        self.service = service
			    }

			    @Instantiated let service: Service
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class DefaultService: Service, Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }

			    @Instantiated let store: Store
			}

			@Instantiable
			public final class Store: Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Instantiated let cache: Cache
			}

			public struct Stamp {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Cache: Instantiable {
			    public init(stamp: Stamp = Stamp()) {
			        self.stamp = stamp
			    }

			    let stamp: Stamp
			}
			"""], dependencies: ["Feed"]),
		]
		let output = try await Self.withHomesWritten {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		let appFiles = output.modules["App"]?.generatedFiles ?? [:]
		let homeDeclarations = appFiles.values.flatMap { $0.split(separator: "\n") }.filter { $0.contains("static func __safeDI_mockBuilder(") }.map(String.init).sorted()
		#expect(homeDeclarations == [], "\(appFiles)")
	}

	private static func withHomesWritten<T>(_ body: () async throws -> T) async throws -> T {
		try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
				try await body()
			}
		}
	}

	/// The rows of the one homes report the module's mock generation hands the observer while `body` runs, with mock roots
	/// laid out from records and sharing on.
	private static func homesReport(_ body: () async throws -> some Any) async throws -> [String] {
		let (stream, continuation) = AsyncStream.makeStream(of: MockBuilderHomesReport.self)
		_ = try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await MockBuilderHomesObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body()
			}
		}
		continuation.finish()
		var reports = [MockBuilderHomesReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.count == 1, "The module’s mock generation handed the homes observer \(reports.count) reports")
		return try #require(reports.first).rows
	}
}
