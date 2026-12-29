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
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, safeDIOverrides.name) } else { HoleImpl(token: token, name: safeDIOverrides.name) }
		    }
		}

		extension Token {
		    static func __safeDI_mockBuilder(safeDIOverrides: Token.SafeDIMockConfiguration) -> Token {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.name) } else { Token(name: safeDIOverrides.name) }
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
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let gadget: Gadget = Gadget.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.gadget)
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
		let output = try await executeSafeDIToolTest(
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
	mutating func mock_keepsRowLocal_whenRowIsBuiltInsideSendableFunction() async throws {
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
		        @Sendable nonisolated func __safeDI_featureBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Feature(token: token, leaf: leaf) }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let __safeDI_featureBuilder__overrides = safeDIOverrides.featureBuilder
		            let featureBuilder = SendableInstantiator<Feature> {
		                __safeDI_featureBuilder(safeDIOverrides: __safeDI_featureBuilder__overrides)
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
		        let panel: Panel = Panel.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.panel)
		        return Feature(token: token, panel: panel)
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
	mutating func mock_compilesHomeThatSendsCapturedValueToActor_whenCapturedValueIsSendable() async throws {
		// The cell of condition 6, kept as a compile test (lead, 11-29): a home that takes a captured value as a parameter
		// and sends it to an actor's initializer. With `Worker` not `Sendable`, Swift 6.2.1 reports "sending 'worker'
		// risks causing data races" in today's mock, in the mock that calls homes, and in production's tree alike, so
		// homes change nothing there and keep no row local for it; with `Worker: Sendable`, every form compiles, which
		// this test's compile check shows. To recheck on Swift 6.4.
		let output = try await executeSafeDIToolTest(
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
		        let store = if let safeDIBuilder = safeDIOverrides.store { safeDIBuilder(worker) } else { Store(worker: worker) }
		        return Screen(store: store)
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOneFunctionOfEachTypeTheMocksShare_whenTwoMocksBuildScreenOfEveryKindOfFeature() async throws {
		// Two mocks build `Screen`, which holds a feature of each kind. `Feature`, `ErasedFeature` and `UnmockedFeature` are written
		// once, in an extension of the type, and called from each mock. Each mock writes its own function of the others: a type
		// whose initializer is nonisolated, one with only a hand-written mock, one declared in an extension, one built for a
		// `SendableInstantiator`, and one whose function takes no configuration.
		let output = try await executeSafeDIToolTest(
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
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(token: Token, feature: Feature, quietFeature: QuietFeature, unmockedFeature: UnmockedFeature, handMockedFeature: HandMockedFeature, extendedFeature: ExtendedFeature, anyFeature: any FeatureProtocol, sendableFeatureBuilder: SendableInstantiator<SendableFeature>, leafBuilder: Instantiator<Leaf>) {
				        self.token = token
				        self.feature = feature
				        self.quietFeature = quietFeature
				        self.unmockedFeature = unmockedFeature
				        self.handMockedFeature = handMockedFeature
				        self.extendedFeature = extendedFeature
				        self.anyFeature = anyFeature
				        self.sendableFeatureBuilder = sendableFeatureBuilder
				        self.leafBuilder = leafBuilder
				    }

				    @Received let token: Token
				    @Instantiated let feature: Feature
				    @Instantiated let quietFeature: QuietFeature
				    @Instantiated let unmockedFeature: UnmockedFeature
				    @Instantiated let handMockedFeature: HandMockedFeature
				    @Instantiated let extendedFeature: ExtendedFeature
				    @Instantiated(fulfilledByType: "ErasedFeature") let anyFeature: any FeatureProtocol
				    @Instantiated let sendableFeatureBuilder: SendableInstantiator<SendableFeature>
				    @Instantiated let leafBuilder: Instantiator<Leaf>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Token: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct Leaf: Instantiable, Sendable {
				    public init() {}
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
				public struct QuietFeature: Instantiable {
				    nonisolated public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public struct UnmockedFeature: Instantiable {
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
				public struct HandMockedFeature: Instantiable {
				    public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    public static func mock(token: Token, leaf: Leaf) -> HandMockedFeature {
				        HandMockedFeature(token: token, leaf: leaf)
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				public struct ExtendedFeature {
				    let token: Token
				    let leaf: Leaf
				}

				@Instantiable
				extension ExtendedFeature: Instantiable {
				    public static func instantiate(token: Token, leaf: Leaf) -> ExtendedFeature {
				        ExtendedFeature(token: token, leaf: leaf)
				    }
				}
				""",
				"""
				public protocol FeatureProtocol {}

				@Instantiable(generateMock: true)
				public struct ErasedFeature: Instantiable, FeatureProtocol {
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
				public struct SendableFeature: Instantiable, Sendable {
				    public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["AlphaRoot+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            leaf: (() -> Leaf)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                leaf: leaf,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                leaf: (() -> Leaf)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.leaf = leaf
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let leaf: (() -> Leaf)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_quietFeature(safeDIOverrides: QuietFeature.SafeDIMockConfiguration) -> QuietFeature {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { QuietFeature(token: token, leaf: leaf) }
		        }
		        func __safeDI_handMockedFeature(safeDIOverrides: HandMockedFeature.SafeDIMockConfiguration) -> HandMockedFeature {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { HandMockedFeature.mock(token: token, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_sendableFeatureBuilder(safeDIOverrides: SendableFeature.SafeDIMockConfiguration) -> SendableFeature {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { SendableFeature(token: token, leaf: leaf) }
		        }
		        func __safeDI_leafBuilder(safeDIBuilder: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.feature)
		            let quietFeature: QuietFeature = __safeDI_quietFeature(safeDIOverrides: safeDIOverrides.quietFeature)
		            let unmockedFeature: UnmockedFeature = UnmockedFeature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.unmockedFeature)
		            let handMockedFeature: HandMockedFeature = __safeDI_handMockedFeature(safeDIOverrides: safeDIOverrides.handMockedFeature)
		            let extendedFeature: ExtendedFeature = if let safeDIBuilder = safeDIOverrides.extendedFeature { safeDIBuilder(token, leaf) } else { ExtendedFeature.instantiate(token: token, leaf: leaf) }
		            let anyFeature: any FeatureProtocol = ErasedFeature.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.anyFeature)
		            let __safeDI_sendableFeatureBuilder__overrides = safeDIOverrides.sendableFeatureBuilder
		            let sendableFeatureBuilder = SendableInstantiator<SendableFeature> {
		                __safeDI_sendableFeatureBuilder(safeDIOverrides: __safeDI_sendableFeatureBuilder__overrides)
		            }
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIBuilder: safeDIOverrides.leafBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, feature, quietFeature, unmockedFeature, handMockedFeature, extendedFeature, anyFeature, sendableFeatureBuilder, leafBuilder) } else { Screen(token: token, feature: feature, quietFeature: quietFeature, unmockedFeature: unmockedFeature, handMockedFeature: handMockedFeature, extendedFeature: extendedFeature, anyFeature: anyFeature, sendableFeatureBuilder: sendableFeatureBuilder, leafBuilder: leafBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension UnmockedFeature {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: UnmockedFeature.SafeDIMockConfiguration) -> UnmockedFeature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { UnmockedFeature(token: token, leaf: leaf) }
		    }
		}
		#endif
		""")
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

	/// What `body` returns with mock roots laid out from records, sharing on and homes written.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresRowsHomeCannotCallAsItsLocalFunctions_whenHomedTypeBuildsUnmockedTypeInSendableFunction() async throws {
		let output = try await Self.withHomesWritten {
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
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feature(token: token, panelBuilder: panelBuilder)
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
		        @Sendable nonisolated func __safeDI_panelBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Panel(token: token, leaf: leaf) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(token: token, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, panelBuilder) } else { Feature(token: token, panelBuilder: panelBuilder) }
		    }
		}
		""")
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
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return Feature(mark: mark)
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
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return Feature(token: token, mark: mark)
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
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return Feature(session: session, mark: mark)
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
		        func __safeDI_viewModel(safeDIOverrides: ViewModel.SafeDIMockConfiguration) -> ViewModel {
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(network, mark) } else { ViewModel(network: network, mark: mark) }
		        }
		        let viewModel: ViewModel = __safeDI_viewModel(safeDIOverrides: safeDIOverrides.viewModel)
		        return ScreenB(viewModel: viewModel)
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
	mutating func mock_buildsReleasedValues_whenRootCallsItsOwnHomeAfterItsPromotedCaptures() async throws {
		let output = try await Self.withHomesWritten {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.promotedFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		try await RecordedMockValues.expect(
			.text("""
			probe ScreenB.mock()
			<1> ScreenB
			  viewModel: <2> ViewModel
			    network: <3> Network
			      id: Int 0
			    mark: <4> Mark
			      id: Int 0
			probe ScreenB.mock(safeDIOverrides: .init(network: { Network.tagged(1) }))
			<1> ScreenB
			  viewModel: <2> ViewModel
			    network: <3> Network
			      id: Int 1
			    mark: <4> Mark
			      id: Int 0
			probe ScreenB.mock(safeDIOverrides: .init(network: { Network.tagged(1) }, viewModel: .init(mark: { Mark.tagged(2) })))
			<1> ScreenB
			  viewModel: <2> ViewModel
			    network: <3> Network
			      id: Int 1
			    mark: <4> Mark
			      id: Int 2
			probe ScreenB.mock(safeDIOverrides: .init(viewModel: .init(mark: { Mark.tagged(2) }, { ViewModel(network: Network.tagged(3), mark: $1) })))
			<1> ScreenB
			  viewModel: <2> ViewModel
			    network: <3> Network
			      id: Int 3
			    mark: <4> Mark
			      id: Int 2
			probe RootScreen.mock().screenA.screenBBuilder.instantiate()
			<1> ScreenB
			  viewModel: <2> ViewModel
			    network: <3> Network
			      id: Int 0
			    mark: <4> Mark
			      id: Int 0

			"""),
			of: DifferentialValuePath(fixtureFiles: Self.promotedFirstFixture, generatedFiles: #require(output.generatedFiles)),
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
		        func __safeDI_filter(safeDIBuilder: (() -> any FilterProtocol)?) -> any FilterProtocol {
		            if let safeDIBuilder { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol> {
		            __safeDI_filter(safeDIBuilder: safeDIOverrides.filter)
		        }
		        func __safeDI_userService(safeDIOverrides: DefaultUserService.SafeDIMockConfiguration) -> DefaultUserService {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(analytics, cache) } else { DefaultUserService(analytics: analytics, cache: cache) }
		        }
		        func __safeDI_service(safeDIOverrides: Service.SafeDIMockConfiguration) -> Service {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            let userService = AnyUserService(__safeDI_userService(safeDIOverrides: safeDIOverrides.userService))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(analytics, session, userService) } else { Service(analytics: analytics, session: session, userService: userService) }
		        }
		        let service: Service = __safeDI_service(safeDIOverrides: safeDIOverrides.service)
		        func __safeDI_widget(safeDIOverrides: DefaultWidget.SafeDIMockConfiguration) -> DefaultWidget {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cache) } else { DefaultWidget(cache: cache) }
		        }
		        func __safeDI_board(safeDIOverrides: Board.SafeDIMockConfiguration) -> Board {
		            let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		            let widget = AnyWidget(__safeDI_widget(safeDIOverrides: safeDIOverrides.widget))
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
		        func __safeDI_filter(safeDIBuilder: (() -> any FilterProtocol)?) -> any FilterProtocol {
		            if let safeDIBuilder { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol> {
		            __safeDI_filter(safeDIBuilder: safeDIOverrides.filter)
		        }
		        func __safeDI_widget(safeDIOverrides: DefaultWidget.SafeDIMockConfiguration) -> DefaultWidget {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cache) } else { DefaultWidget(cache: cache) }
		        }
		        let widget = AnyWidget(__safeDI_widget(safeDIOverrides: safeDIOverrides.widget))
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
		        func __safeDI_filter(safeDIBuilder: (() -> any FilterProtocol)?) -> any FilterProtocol {
		            if let safeDIBuilder { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol> {
		            __safeDI_filter(safeDIBuilder: safeDIOverrides.filter)
		        }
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
		        func __safeDI_filter(safeDIBuilder: (() -> any FilterProtocol)?) -> any FilterProtocol {
		            if let safeDIBuilder { safeDIBuilder() } else { CoreFilter() }
		        }
		        let filter = LazilyInstantiated<any FilterProtocol> {
		            __safeDI_filter(safeDIBuilder: safeDIOverrides.filter)
		        }
		        func __safeDI_userService(safeDIOverrides: DefaultUserService.SafeDIMockConfiguration) -> DefaultUserService {
		            let cache: Cache = Cache.__safeDI_mockBuilder(filter: filter, safeDIOverrides: safeDIOverrides.cache)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(analytics, cache) } else { DefaultUserService(analytics: analytics, cache: cache) }
		        }
		        let userService = AnyUserService(__safeDI_userService(safeDIOverrides: safeDIOverrides.userService))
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
		try await RecordedMockValues.expect(
			.digest("ccfcaf246605c913"),
			of: DifferentialValuePath(fixtureFiles: Self.leavesBuildingHomedTypeFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Screen.mock()"),
				DifferentialValueProbe("Screen.mock(safeDIOverrides: .init(filter: { ProbeFilter() }))"),
			],
			filesToDelete: &filesToDelete,
		)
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
		        func __safeDI_poller(safeDIOverrides: Poller.SafeDIMockConfiguration) -> Poller {
		            let __safeDI_interval__default = safeDIOverrides.interval
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(__safeDI_interval__default()) } else { Poller.instantiate(interval: __safeDI_interval__default()) }
		        }
		        let poller: Poller = __safeDI_poller(safeDIOverrides: safeDIOverrides.poller)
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

		#if DEBUG
		extension Screen {
		    static func __safeDI_mockBuilder(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		        func __safeDI_poller(safeDIOverrides: Poller.SafeDIMockConfiguration) -> Poller {
		            let __safeDI_interval__default = safeDIOverrides.interval
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(__safeDI_interval__default()) } else { Poller.instantiate(interval: __safeDI_interval__default()) }
		        }
		        let poller: Poller = __safeDI_poller(safeDIOverrides: safeDIOverrides.poller)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(poller) } else { Screen(poller: poller) }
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
		        @Sendable nonisolated func __safeDI_banner(safeDIOverrides: Banner.SafeDIMockConfiguration) -> Banner {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title()) } else { Banner.instantiate(title: safeDIOverrides.title()) }
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let banner: Banner = __safeDI_banner(safeDIOverrides: safeDIOverrides.banner)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(banner) } else { Screen(banner: banner) }
		        }
		        let __safeDI_screenBuilder__overrides = safeDIOverrides.screenBuilder
		        let screenBuilder = SendableInstantiator<Screen> {
		            __safeDI_screenBuilder(safeDIOverrides: __safeDI_screenBuilder__overrides)
		        }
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
		        func __safeDI_x0(safeDIBuilder: (() -> X0)?) -> X0 {
		            if let safeDIBuilder { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIBuilder: safeDIOverrides.x0)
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
		        let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		        let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0, r1) } else { M0(r0: r0, r1: r1) }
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
		        func __safeDI_x0(safeDIBuilder: (() -> X0)?) -> X0 {
		            if let safeDIBuilder { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIBuilder: safeDIOverrides.x0)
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
		        let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		        let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r1, r0) } else { M0(r1: r1, r0: r0) }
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
		        func __safeDI_x0(safeDIBuilder: (() -> X0)?) -> X0 {
		            if let safeDIBuilder { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIBuilder: safeDIOverrides.x0)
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
		        func __safeDI_r0Builder(x0: Instantiator<X0>?, safeDIBuilder: ((Instantiator<X0>?) -> R0)?) -> R0 {
		            if let safeDIBuilder { safeDIBuilder(x0) } else { R0(x0: x0) }
		        }
		        let r0Builder = Instantiator<R0> {
		            __safeDI_r0Builder(x0: x0, safeDIBuilder: safeDIOverrides.r0Builder)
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
		        func __safeDI_r0(x0: Instantiator<X0>?, safeDIBuilder: ((Instantiator<X0>?) -> R0)?) -> R0 {
		            let renamedX0: Instantiator<X0>? = x0 // Declared as R0.renamedX0
		            return if let safeDIBuilder { safeDIBuilder(renamedX0) } else { R0(renamedX0: renamedX0) }
		        }
		        let r0: R0 = __safeDI_r0(x0: x0, safeDIBuilder: safeDIOverrides.r0)
		        func __safeDI_x0(safeDIBuilder: (() -> X0)?) -> X0 {
		            if let safeDIBuilder { safeDIBuilder() } else { X0() }
		        }
		        func __safeDI_m0(x0: Instantiator<X0>?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		            let r0: R0 = __safeDI_r0(x0: x0, safeDIBuilder: safeDIOverrides.r0)
		            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0, r1) } else { M0(r0: r0, r1: r1) }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let x0 = Instantiator<X0> {
		                __safeDI_x0(safeDIBuilder: safeDIOverrides.x0)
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
		        @Sendable nonisolated func __safeDI_x0(safeDIBuilder: (() -> X0)?) -> X0 {
		            if let safeDIBuilder { safeDIBuilder() } else { X0() }
		        }
		        @Sendable nonisolated func __safeDI_m0Builder(x0: SendableInstantiator<X0>?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {
		            let r0 = if let safeDIBuilder = safeDIOverrides.r0 { safeDIBuilder(x0) } else { R0(x0: x0) }
		            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r0, r1) } else { M0(r0: r0, r1: r1) }
		        }
		        func __safeDI_m1(safeDIOverrides: M1.SafeDIMockConfiguration) -> M1 {
		            let __safeDI_x0__overrides = safeDIOverrides.x0
		            let x0 = SendableInstantiator<X0> {
		                __safeDI_x0(safeDIBuilder: __safeDI_x0__overrides)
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
		#expect(homeDeclarations == (isSendable && !concreteCaller ? [] : ["    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {"]), "\(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesNoHomeOfMockedTypeNothingCalls_whenMockedTypeIsBuiltOnlyInsideFillsWithDefaultValuedArgument() async throws {
		// `Cache`'s own `mock()` takes its default-valued argument, and the module builds `Cache` otherwise only inside the fill
		// of `Screen`'s call, which reads no configuration. So nothing calls a home of `Cache` and no mock reads
		// `Cache.SafeDIMockConfiguration`: neither is written.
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
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Cache {
		    static func mock(
		        stamp: Stamp = Stamp()
		    ) -> Cache {
		        return Cache(stamp: stamp)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: ((@escaping () -> Service) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: ((@escaping () -> Service) -> Screen)?
		            ) {
		                self.screen = screen
		            }

		            let screen: ((@escaping () -> Service) -> Screen)?
		        }
		    }

		    static func mock(
		        serviceBuilder: (() -> Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_serviceBuilder() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
		            .init(service: { _ in __safeDI_service() })
		        }
		        func __safeDI_service() -> DefaultService {
		            let store: Store = __safeDI_store()
		            return DefaultService(store: store)
		        }
		        func __safeDI_store() -> Store {
		            let cache = Cache()
		            return Store(cache: cache)
		        }
		        func __safeDI_screen(safeDIBuilder: ((@escaping () -> Service) -> Screen)?) -> Screen {
		            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let serviceBuilder { serviceBuilder() } else { __safeDI_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder()) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIBuilder: safeDIOverrides.screen)
		        return Root(screen: screen)
		    }
		}
		#endif
		"""])
	}

	private static func withHomesWritten<T>(_ body: () async throws -> T) async throws -> T {
		try await body()
	}
}
