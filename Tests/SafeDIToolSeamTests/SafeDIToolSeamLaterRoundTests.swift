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

/// A place of `Screen`, a seam, filled by a type that opens `Screen` again, so that a graph of builders goes around a loop
/// through the seam: each round reads what its own round is handed, as in the same types built in one module.
struct SafeDIToolSeamLaterRoundTests: ~Copyable {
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
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenPlainFillOpensItsSeamAgain() async throws {
		// `ScreenPanel` fills a place of `Screen` and builds `Screen` again, so the later call reads `badge` of the struct of the
		// fill’s own level: `nil` there would leave every later `Screen` without its badge.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: ErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: ErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct screenBuilder_Values: Sendable {}

		        nonisolated public struct screenBuilder_screenPanel_PanelBuilder_Values {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelBuilder: (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelBuilder: @escaping (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.screenBuilder = screenBuilder
		                    self.screenBuilder_screenPanel_PanelBuilder = screenBuilder_screenPanel_PanelBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let screenBuilder_screenPanel_PanelBuilder: (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelBuilder: @escaping (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.screenBuilder = screenBuilder
		                self.screenBuilder_screenPanel_PanelBuilder = screenBuilder_screenPanel_PanelBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_badgeOptionalBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.screenBuilder_screenPanel_PanelBuilder_Values())
		        @inline(never) func __safeDI_screenBuilder() -> Screen {
		            _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_screenBuilder_screenPanel_PanelBuilder: @escaping ErasedInstantiator<(), SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>.Builder) -> ErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_screenBuilder_screenPanel_PanelBuilder = __safeDI_screenBuilder_screenPanel_PanelBuilder(())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder_ = __safeDI_screenBuilder_screenPanel_PanelBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_screenBuilder_screenPanel_PanelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder_))
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                .init(panelBuilder: { values_badge in __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_screenBuilder_screenPanel_PanelBuilder: up.panelBuilder(values_badge)) })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screenBuilder(SafeDIScope_BadgeOptional.screenBuilder_Values()), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder))
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        self.init(screenBuilder: screenBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_0F6F8116A462FF0F {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.feature.screenBuilder.instantiate(), (root.feature.screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), ((root.feature.screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenSendableFillOpensItsSeamAgain() async throws {
		// As above, where every builder is `Sendable`: the closure over the struct is `@Sendable` too.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct screenBuilder_Values: Sendable {}

		        nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder: @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder: @escaping @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                    self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let screenBuilder: @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(screenBuilder: @escaping @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.screenBuilder = screenBuilder
		                self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelSendableBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.screenBuilder_screenPanel_PanelSendableBuilder_Sendable(SafeDISendableScope_BadgeOptional.screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values())
		            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { @Sendable in __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelSendableBuilder_Sendable.screenBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                    }
		                    let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalSendableBuilder.screenBuilder(SafeDISendableScope_BadgeOptional.screenBuilder_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        self.init(screenBuilder: screenBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_9A6C00A9AF33E130 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.feature.screenBuilder.instantiate(), (root.feature.screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), ((root.feature.screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenPlainAndSendableBuildersOpenSeam() async throws {
		// `Feature` opens `Screen` by a value and by a `Sendable` builder, whose place takes `Sendable` code, while the fill opens
		// `Screen` again by a plain builder: each copy of the fill reads the plain struct its own route returns.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(screen: Screen, screenBuilder: SendableInstantiator<Screen>) { self.screen = screen; self.screenBuilder = screenBuilder }
			    @Instantiated public let screen: Screen
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct screen_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screen: (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		            public init(screen: @escaping (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                self.screen = screen
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		        nonisolated public struct screenBuilder_Values: Sendable {}

		        nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Values: Sendable {}

		        nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder_screenPanel_PanelSendableBuilder: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder_screenPanel_PanelSendableBuilder: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder_screenPanel_PanelSendableBuilder = screenBuilder_screenPanel_PanelSendableBuilder
		                    self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let screen_screenPanel_PanelSendableBuilder: @Sendable (screen_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screen_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screenBuilder: @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let screenBuilder_screenPanel_PanelSendableBuilder: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(screen_screenPanel_PanelSendableBuilder: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screen_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder: @escaping @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.screen_screenPanel_PanelSendableBuilder = screen_screenPanel_PanelSendableBuilder
		                self.screen_screenPanel_PanelSendableBuilder_Sendable = screen_screenPanel_PanelSendableBuilder_Sendable
		                self.screenBuilder = screenBuilder
		                self.screenBuilder_screenPanel_PanelSendableBuilder = screenBuilder_screenPanel_PanelSendableBuilder
		                self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>, __safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        @inline(never) func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder.screen_screenPanel_PanelSendableBuilder(SafeDISendableScope_BadgeOptional.screen_screenPanel_PanelSendableBuilder_Values())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screen(SafeDIScope_BadgeOptional.screen_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder.screenBuilder_screenPanel_PanelSendableBuilder(SafeDISendableScope_BadgeOptional.screenBuilder_screenPanel_PanelSendableBuilder_Values())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalSendableBuilder.screenBuilder(SafeDISendableScope_BadgeOptional.screenBuilder_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        self.init(screen: screen, screenBuilder: screenBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_39A907056BA7C1D7 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, (root.feature.screen.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), (root.feature.screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenPlainFillOfSendablePlaceIsBuiltAtRootToo() async throws {
		// The place in `Screen` takes `Sendable` code, while `Feature` also opens `ScreenPanel` by a plain builder: that builder’s
		// function stays plain, as the fill calls a copy of its own.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(screen: Screen, panelBuilder: Instantiator<ScreenPanel>) { self.screen = screen; self.panelBuilder = panelBuilder }
			    @Instantiated public let screen: Screen
			    @Instantiated public let panelBuilder: Instantiator<ScreenPanel>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct screen_Values: Sendable {}

		        nonisolated public struct panelBuilder_Values {
		            public let screen: Screen
		        }

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screen: (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let panelBuilder: (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(screen: @escaping (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, panelBuilder: @escaping (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.screen = screen
		                self.panelBuilder = panelBuilder
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		        nonisolated public struct panelBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder_screenPanel_PanelSendableBuilder: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder_screenPanel_PanelSendableBuilder: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder_screenPanel_PanelSendableBuilder = screenBuilder_screenPanel_PanelSendableBuilder
		                    self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let screen_screenPanel_PanelSendableBuilder: @Sendable (screen_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screen_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let panelBuilder_Sendable: @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(screen_screenPanel_PanelSendableBuilder: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screen_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, panelBuilder_Sendable: @escaping @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.screen_screenPanel_PanelSendableBuilder = screen_screenPanel_PanelSendableBuilder
		                self.screen_screenPanel_PanelSendableBuilder_Sendable = screen_screenPanel_PanelSendableBuilder_Sendable
		                self.panelBuilder_Sendable = panelBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>, __safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        @inline(never) func __safeDI_screen() -> Screen {
		            let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level = { @Sendable in __safeDI_badgeOptionalSendableBuilder.screen_screenPanel_PanelSendableBuilder(.init()) }
		            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level()
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screen(SafeDIScope_BadgeOptional.screen_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        let __safeDI_badgeOptionalBuilder_panelBuilder = __safeDI_badgeOptionalBuilder.panelBuilder(SafeDIScope_BadgeOptional.panelBuilder_Values(screen: screen))
		        let __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.panelBuilder_Sendable(SafeDISendableScope_BadgeOptional.panelBuilder_Sendable_Values())
		        @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		            @inline(never) func __safeDI_screenBuilder() -> Screen {
		                let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level = { @Sendable in __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable.screenBuilder_screenPanel_PanelSendableBuilder(.init()) }
		                _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                    @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                        let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level()
		                        let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                        @inline(never) func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        return ScreenPanel(screenBuilder: screenBuilder)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_panelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return ScreenPanel(screenBuilder: screenBuilder)
		        }
		        let panelBuilder = Instantiator<ScreenPanel>(__safeDI_panelBuilder)
		        self.init(screen: screen, panelBuilder: panelBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_35270E91F1AB7BA6 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, (root.feature.screen.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), root.feature.panelBuilder.instantiate().screenBuilder.instantiate(), (root.feature.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenPlainFillOfSendablePlaceIsBuiltAtRootFirst() async throws {
		// As above, where `Feature` declares the builder before `screen`: the order decides nothing.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(panelBuilder: Instantiator<ScreenPanel>, screen: Screen) { self.panelBuilder = panelBuilder; self.screen = screen }
			    @Instantiated public let panelBuilder: Instantiator<ScreenPanel>
			    @Instantiated public let screen: Screen
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct panelBuilder_Values {}

		        nonisolated public struct screen_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let panelBuilder: (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screen: (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		            public init(panelBuilder: @escaping (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screen: @escaping (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                self.panelBuilder = panelBuilder
		                self.screen = screen
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct panelBuilder_Sendable_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder_screenPanel_PanelSendableBuilder: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder_screenPanel_PanelSendableBuilder: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder_screenPanel_PanelSendableBuilder = screenBuilder_screenPanel_PanelSendableBuilder
		                    self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let panelBuilder_Sendable: @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screen_screenPanel_PanelSendableBuilder: @Sendable (screen_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screen_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(panelBuilder_Sendable: @escaping @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screen_screenPanel_PanelSendableBuilder: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screen_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.panelBuilder_Sendable = panelBuilder_Sendable
		                self.screen_screenPanel_PanelSendableBuilder = screen_screenPanel_PanelSendableBuilder
		                self.screen_screenPanel_PanelSendableBuilder_Sendable = screen_screenPanel_PanelSendableBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>, __safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        let __safeDI_badgeOptionalBuilder_panelBuilder = __safeDI_badgeOptionalBuilder.panelBuilder(SafeDIScope_BadgeOptional.panelBuilder_Values())
		        let __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.panelBuilder_Sendable(SafeDISendableScope_BadgeOptional.panelBuilder_Sendable_Values())
		        @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		            @inline(never) func __safeDI_screenBuilder() -> Screen {
		                let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level = { @Sendable in __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable.screenBuilder_screenPanel_PanelSendableBuilder(.init()) }
		                _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                    @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                        let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level()
		                        let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                        @inline(never) func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        return ScreenPanel(screenBuilder: screenBuilder)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_panelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return ScreenPanel(screenBuilder: screenBuilder)
		        }
		        let panelBuilder = Instantiator<ScreenPanel>(__safeDI_panelBuilder)
		        @inline(never) func __safeDI_screen() -> Screen {
		            let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level = { @Sendable in __safeDI_badgeOptionalSendableBuilder.screen_screenPanel_PanelSendableBuilder(.init()) }
		            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_level()
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screen(SafeDIScope_BadgeOptional.screen_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(panelBuilder: panelBuilder, screen: screen)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_4E6E5B558C477605 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, (root.feature.screen.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), root.feature.panelBuilder.instantiate().screenBuilder.instantiate(), (root.feature.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesLevelOfReenteredFillAlike_whenSeamAndItsFillAreBothBuiltAtRoot() async throws {
		// `Feature` opens `ScreenPanel` through `Screen` and by itself: the one body of the fill reads its level under one name,
		// whichever call opens it.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: ErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: ErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(screen: Screen, panelBuilder: Instantiator<ScreenPanel>) { self.screen = screen; self.panelBuilder = panelBuilder }
			    @Instantiated public let screen: Screen
			    @Instantiated public let panelBuilder: Instantiator<ScreenPanel>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct screen_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelBuilder_Values {}

		        nonisolated public struct panelBuilder_Values {
		            public let screen: Screen
		        }

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelBuilder: (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelBuilder: @escaping (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.screenBuilder = screenBuilder
		                    self.screenBuilder_screenPanel_PanelBuilder = screenBuilder_screenPanel_PanelBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screen: (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let screen_screenPanel_PanelBuilder: (screen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let panelBuilder: (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(screen: @escaping (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screen_screenPanel_PanelBuilder: @escaping (screen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>, panelBuilder: @escaping (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.screen = screen
		                self.screen_screenPanel_PanelBuilder = screen_screenPanel_PanelBuilder
		                self.panelBuilder = panelBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        let __safeDI_badgeOptionalBuilder_screen_screenPanel_PanelBuilder = __safeDI_badgeOptionalBuilder.screen_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.screen_screenPanel_PanelBuilder_Values())
		        @inline(never) func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_screen_screenPanel_PanelBuilder: @escaping ErasedInstantiator<(), SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>.Builder) -> ErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_screen_screenPanel_PanelBuilder = __safeDI_screen_screenPanel_PanelBuilder(())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_screen_screenPanel_PanelBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_screen_screenPanel_PanelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder))
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                .init(panelBuilder: { values_badge in __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_screen_screenPanel_PanelBuilder: up.panelBuilder(values_badge)) })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screen(SafeDIScope_BadgeOptional.screen_Values()), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screen_screenPanel_PanelBuilder))
		        }
		        let screen: Screen = __safeDI_screen()
		        let __safeDI_badgeOptionalBuilder_panelBuilder = __safeDI_badgeOptionalBuilder.panelBuilder(SafeDIScope_BadgeOptional.panelBuilder_Values(screen: screen))
		        @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		            let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_badgeOptionalBuilder_panelBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		            @inline(never) func __safeDI_screenBuilder() -> Screen {
		                _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_screen_screenPanel_PanelBuilder: @escaping ErasedInstantiator<(), SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>.Builder) -> ErasedInstantiator<(), any Panel>.Builder {
		                    @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		                        let __safeDI_screen_screenPanel_PanelBuilder = __safeDI_screen_screenPanel_PanelBuilder(())
		                        let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_screen_screenPanel_PanelBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		                        let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_screen_screenPanel_PanelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                        @inline(never) func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder))
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        return ScreenPanel(screenBuilder: screenBuilder)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                    .init(panelBuilder: { values_badge in __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_screen_screenPanel_PanelBuilder: up.panelBuilder(values_badge)) })
		                }
		                return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_panelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder))
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return ScreenPanel(screenBuilder: screenBuilder)
		        }
		        let panelBuilder = Instantiator<ScreenPanel>(__safeDI_panelBuilder)
		        self.init(screen: screen, panelBuilder: panelBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_201C39C24EAA5C0B {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, (root.feature.screen.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), root.feature.panelBuilder.instantiate().screenBuilder.instantiate(), (root.feature.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesLevelOfReenteredFillAlike_whenSendableBuildersOpenSeamAndItsFill() async throws {
		// As above, where the fill and the seam it opens again are built by `Sendable` builders: the level is bound in a `@Sendable`
		// function outside the fill, under one name too.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(screen: Screen, panelBuilder: SendableInstantiator<ScreenPanel>) { self.screen = screen; self.panelBuilder = panelBuilder }
			    @Instantiated public let screen: Screen
			    @Instantiated public let panelBuilder: SendableInstantiator<ScreenPanel>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct screen_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screen: (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		            public init(screen: @escaping (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                self.screen = screen
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct screen_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		        nonisolated public struct panelBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder: @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder: @escaping @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                    self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let screen_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let panelBuilder_Sendable: @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(screen_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screen_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, panelBuilder_Sendable: @escaping @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.screen_screenPanel_PanelSendableBuilder_Sendable = screen_screenPanel_PanelSendableBuilder_Sendable
		                self.panelBuilder_Sendable = panelBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>, __safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        @inline(never) func __safeDI_screen() -> Screen {
		            let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.screen_screenPanel_PanelSendableBuilder_Sendable(SafeDISendableScope_BadgeOptional.screen_screenPanel_PanelSendableBuilder_Sendable_Values())
		            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { @Sendable in __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_Sendable.screenBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                    }
		                    let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screen(SafeDIScope_BadgeOptional.screen_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		            let __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.panelBuilder_Sendable(SafeDISendableScope_BadgeOptional.panelBuilder_Sendable_Values())
		            @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable.screenBuilder_screenPanel_PanelSendableBuilder_Sendable(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values())
		                _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                    @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                        let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { @Sendable in __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelSendableBuilder_Sendable.screenBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_83D95D938E394650.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                        }
		                        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		                        return ScreenPanel(screenBuilder: screenBuilder)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable.screenBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		            }
		            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		            return ScreenPanel(screenBuilder: screenBuilder)
		        }
		        let panelBuilder = SendableInstantiator<ScreenPanel>(__safeDI_panelBuilder)
		        self.init(screen: screen, panelBuilder: panelBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_CA980B5BE72BFC54 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, (root.feature.screen.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), root.feature.panelBuilder.instantiate().screenBuilder.instantiate(), (root.feature.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRouteItsOwnStruct_whenLazyAndEagerSeamsShareFillThatOpensThemAgain() async throws {
		// `Feature` reaches the later call of `Screen` along two routes, each with a struct of its own, while the call has one
		// body: the code around each place binds the struct its route returns before it.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, panelBuilder: ErasedInstantiator<(), any Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: ErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable {
			    public init(lazyScreen: LazilyInstantiated<Screen>, screen: Screen) { self.lazyScreen = lazyScreen; self.screen = screen }
			    @Instantiated public let lazyScreen: LazilyInstantiated<Screen>
			    @Instantiated public let screen: Screen
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public struct lazyScreen_Values: Sendable {}

		        nonisolated public struct lazyScreen_screenPanel_PanelBuilder_Values {}

		        nonisolated public struct screen_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelBuilder_Values {
		            public let lazyScreen: LazilyInstantiated<Screen>
		        }

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelBuilder: (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_screenPanel_PanelBuilder: @escaping (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.screenBuilder = screenBuilder
		                    self.screenBuilder_screenPanel_PanelBuilder = screenBuilder_screenPanel_PanelBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let lazyScreen: (lazyScreen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let lazyScreen_screenPanel_PanelBuilder: (lazyScreen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let screen: (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		            public let screen_screenPanel_PanelBuilder: (screen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(lazyScreen: @escaping (lazyScreen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, lazyScreen_screenPanel_PanelBuilder: @escaping (lazyScreen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>, screen: @escaping (screen_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screen_screenPanel_PanelBuilder: @escaping (screen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.lazyScreen = lazyScreen
		                self.lazyScreen_screenPanel_PanelBuilder = lazyScreen_screenPanel_PanelBuilder
		                self.screen = screen
		                self.screen_screenPanel_PanelBuilder = screen_screenPanel_PanelBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalBuilder: SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        let __safeDI_badgeOptionalBuilder_lazyScreen_screenPanel_PanelBuilder = __safeDI_badgeOptionalBuilder.lazyScreen_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.lazyScreen_screenPanel_PanelBuilder_Values())
		        @inline(never) func __safeDI_lazyScreen() -> Screen {
		            _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_lazyScreen_screenPanel_PanelBuilder: @escaping ErasedInstantiator<(), SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>.Builder) -> ErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_lazyScreen_screenPanel_PanelBuilder = __safeDI_lazyScreen_screenPanel_PanelBuilder(())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_lazyScreen_screenPanel_PanelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_lazyScreen_screenPanel_PanelBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder))
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                .init(panelBuilder: { values_badge in __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_lazyScreen_screenPanel_PanelBuilder: up.panelBuilder(values_badge)) })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.lazyScreen(SafeDIScope_BadgeOptional.lazyScreen_Values()), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_lazyScreen_screenPanel_PanelBuilder))
		        }
		        let lazyScreen = LazilyInstantiated<Screen>(__safeDI_lazyScreen)
		        let __safeDI_badgeOptionalBuilder_screen_screenPanel_PanelBuilder = __safeDI_badgeOptionalBuilder.screen_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.screen_screenPanel_PanelBuilder_Values(lazyScreen: lazyScreen))
		        @inline(never) func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_lazyScreen_screenPanel_PanelBuilder: @escaping ErasedInstantiator<(), SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>.Builder) -> ErasedInstantiator<(), any Panel>.Builder {
		                @inline(never) func __safeDI_panelBuilder() -> ScreenPanel {
		                    let __safeDI_lazyScreen_screenPanel_PanelBuilder = __safeDI_lazyScreen_screenPanel_PanelBuilder(())
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_lazyScreen_screenPanel_PanelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                    let __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_lazyScreen_screenPanel_PanelBuilder.screenBuilder_screenPanel_PanelBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		                    @inline(never) func __safeDI_screenBuilder() -> Screen {
		                        _ = Screen.__safeDI_Screen_D89BB8E73901892C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screenBuilder_screenPanel_PanelBuilder))
		                    }
		                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                    return ScreenPanel(screenBuilder: screenBuilder)
		                }
		                return { _ in __safeDI_panelBuilder() }
		            }
		            @inline(never) func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                .init(panelBuilder: { values_badge in __safeDI_screenPanel_PanelBuilder_Screen_panelBuilder(__safeDI_lazyScreen_screenPanel_PanelBuilder: up.panelBuilder(values_badge)) })
		            }
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder.screen(SafeDIScope_BadgeOptional.screen_Values()), __safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalBuilder_screen_screenPanel_PanelBuilder))
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(lazyScreen: lazyScreen, screen: screen)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_42D95181AB37C645 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, (root.feature.lazyScreen.instance.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), (root.feature.screen.panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenOneTypeFillsTwoPlacesOfSeam() async throws {
		// `ScreenPanel` fills a value and a lazy place of `Screen`, and `Feature` a place of `ScreenPanel`: both places are one case
		// of `Feature`’s structs, so `Feature` is made again on one route and reads that route’s struct.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Footer {}

			public protocol Panel: AnyObject {}

			@Instantiable
			public final class Header: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?) { self.badge = badge }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(panel: any Panel, headerBuilder: Instantiator<Header>, lazyPanel: LazilyInstantiated<any Panel>) { self.panel = panel; self.headerBuilder = headerBuilder; self.lazyPanel = lazyPanel }
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panel: any Panel
			    @Instantiated public let headerBuilder: Instantiator<Header>
			    @Instantiated(fulfilledByType: "ScreenPanel") public let lazyPanel: LazilyInstantiated<any Panel>
			}

			@Instantiable(fulfillingAdditionalTypes: [Panel.self])
			public final class ScreenPanel: Instantiable, Panel {
			    public init(footerBuilder: ErasedInstantiator<(), any Footer>) { self.footerBuilder = footerBuilder }
			    @Instantiated(fulfilledByType: "Feature") public let footerBuilder: ErasedInstantiator<(), any Footer>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable
			public final class Coordinator: Instantiable, @unchecked Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable, Footer {
			    public init(coordinatorBuilder: Instantiator<Coordinator>) { self.coordinatorBuilder = coordinatorBuilder }
			    @Instantiated public let coordinatorBuilder: Instantiator<Coordinator>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct coordinatorBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum Coordinator_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_feature_FooterBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder: @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>
		                public let screenBuilder_feature_FooterBuilder_Sendable: @Sendable (screenBuilder_feature_FooterBuilder_Sendable_Values) -> Feature.SafeDISendableScope_BadgeOptional.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder: @escaping @Sendable (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>, screenBuilder_feature_FooterBuilder_Sendable: @escaping @Sendable (screenBuilder_feature_FooterBuilder_Sendable_Values) -> Feature.SafeDISendableScope_BadgeOptional.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                    self.screenBuilder_feature_FooterBuilder_Sendable = screenBuilder_feature_FooterBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let coordinatorBuilder_Sendable: @Sendable (coordinatorBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.Coordinator_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(coordinatorBuilder_Sendable: @escaping @Sendable (coordinatorBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.Coordinator_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.coordinatorBuilder_Sendable = coordinatorBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        let __safeDI_badgeOptionalSendableBuilder_coordinatorBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.coordinatorBuilder_Sendable(SafeDISendableScope_BadgeOptional.coordinatorBuilder_Sendable_Values())
		        @inline(never) func __safeDI_coordinatorBuilder() -> Coordinator {
		            @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                _ = Screen.__safeDI_Screen_1FBFB0497C0DD6C2.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) func __safeDI_feature_FooterBuilder_Screen_ScreenPanel_Scope_footerBuilder() -> ErasedInstantiator<(), any Footer>.Builder {
		                    @inline(never) func __safeDI_footerBuilder() -> Feature {
		                        let __safeDI_badgeOptionalSendableBuilder_screenBuilder_feature_FooterBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder_coordinatorBuilder_Sendable.screenBuilder_feature_FooterBuilder_Sendable(SafeDISendableScope_BadgeOptional.Coordinator_Scope.screenBuilder_feature_FooterBuilder_Sendable_Values())
		                        _ = Feature.__safeDI_Feature_FD8F3992BB6CCC56.self
		                        return Feature(__safeDI_badgeOptionalSendableBuilder: __safeDI_badgeOptionalSendableBuilder_screenBuilder_feature_FooterBuilder_Sendable)
		                    }
		                    return { _ in __safeDI_footerBuilder() }
		                }
		                @inline(never) func __safeDI_feature_FooterBuilder_Screen() -> Screen.__safeDI_Feature_FooterCarrier<any Footer> {
		                    .init(panel: __safeDI_feature_FooterBuilder_Screen_ScreenPanel_Scope(), lazyPanel: { values_panel, values_headerBuilder in __safeDI_feature_FooterBuilder_Screen_ScreenPanel_Scope() })
		                }
		                @inline(never) func __safeDI_feature_FooterBuilder_Screen_ScreenPanel_Scope() -> Screen.__safeDI_Feature_FooterCarrier_ScreenPanel<any Footer> {
		                    .init(footerBuilder: { __safeDI_feature_FooterBuilder_Screen_ScreenPanel_Scope_footerBuilder() })
		                }
		                return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalSendableBuilder_coordinatorBuilder_Sendable.screenBuilder(SafeDISendableScope_BadgeOptional.Coordinator_Scope.screenBuilder_Values()), __safeDI_feature_FooterBuilder: __safeDI_feature_FooterBuilder_Screen())
		            }
		            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		            return Coordinator(screenBuilder: screenBuilder)
		        }
		        let coordinatorBuilder = Instantiator<Coordinator>(__safeDI_coordinatorBuilder)
		        self.init(coordinatorBuilder: coordinatorBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_FD8F3992BB6CCC56 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.feature.coordinatorBuilder.instantiate().screenBuilder.instantiate().headerBuilder.instantiate(), ((root.feature.coordinatorBuilder.instantiate().screenBuilder.instantiate().panel as! ScreenPanel).footerBuilder.instantiate() as! Feature).coordinatorBuilder.instantiate().screenBuilder.instantiate().headerBuilder.instantiate(), ((root.feature.coordinatorBuilder.instantiate().screenBuilder.instantiate().lazyPanel.instance as! ScreenPanel).footerBuilder.instantiate() as! Feature).coordinatorBuilder.instantiate().screenBuilder.instantiate().headerBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsCallMadeAgainTheBuilderOfItsOwnRound_whenSeamsPlacesAreFilledByTwoTypesThatOpenIt() async throws {
		// `ScreenPanel` and `ScreenFooter` each fill a place of `Screen` and open `Screen` again: a call inside a fill is written
		// from the call it closes on, so the code around each binds its own round’s struct under the one name both read.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Footer: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(badge: (any Badge)?, footerBuilder: SendableErasedInstantiator<(), any Footer>, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.footerBuilder = footerBuilder; self.panelBuilder = panelBuilder }
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			    @Instantiated(fulfilledByType: "ScreenFooter") public let footerBuilder: SendableErasedInstantiator<(), any Footer>
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable, @unchecked Sendable {
			    public init(panelBuilder: SendableInstantiator<ScreenPanel>) { self.panelBuilder = panelBuilder }
			    @Instantiated public let panelBuilder: SendableInstantiator<ScreenPanel>
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}

			@Instantiable
			public final class ScreenFooter: Instantiable, Footer, @unchecked Sendable {
			    public init(innerScreenBuilder: Instantiator<Screen>) { self.innerScreenBuilder = innerScreenBuilder }
			    @Instantiated public let innerScreenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screenBuilder: (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		                public init(screenBuilder: @escaping (screenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                    self.screenBuilder = screenBuilder
		                }
		            }
		        }

		        nonisolated public enum ScreenFooter_Scope {
		            nonisolated public struct innerScreenBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let innerScreenBuilder: (innerScreenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>

		                public init(innerScreenBuilder: @escaping (innerScreenBuilder_Values) -> Screen.__safeDI_BadgeOptionalCarrier<__safeDI_Built>) {
		                    self.innerScreenBuilder = innerScreenBuilder
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct panelBuilder_Values: Sendable {}

		        nonisolated public struct panelBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_screenFooter_FooterSendableBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenFooter_FooterSendableBuilder_Sendable_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder_screenFooter_FooterSendableBuilder: @Sendable (screenBuilder_screenFooter_FooterSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenBuilder_screenFooter_FooterSendableBuilder_Sendable: @Sendable (screenBuilder_screenFooter_FooterSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		                public let screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder_screenFooter_FooterSendableBuilder: @escaping @Sendable (screenBuilder_screenFooter_FooterSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenFooter_FooterSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenFooter_FooterSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder_screenFooter_FooterSendableBuilder = screenBuilder_screenFooter_FooterSendableBuilder
		                    self.screenBuilder_screenFooter_FooterSendableBuilder_Sendable = screenBuilder_screenFooter_FooterSendableBuilder_Sendable
		                    self.screenBuilder_screenPanel_PanelSendableBuilder = screenBuilder_screenPanel_PanelSendableBuilder
		                    self.screenBuilder_screenPanel_PanelSendableBuilder_Sendable = screenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        nonisolated public enum ScreenFooter_Scope {
		            nonisolated public struct innerScreenBuilder_screenFooter_FooterSendableBuilder_Values: Sendable {}

		            nonisolated public struct innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable_Values: Sendable {}

		            nonisolated public struct innerScreenBuilder_screenPanel_PanelSendableBuilder_Values: Sendable {}

		            nonisolated public struct innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let innerScreenBuilder_screenFooter_FooterSendableBuilder: @Sendable (innerScreenBuilder_screenFooter_FooterSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>
		                public let innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable: @Sendable (innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>
		                public let innerScreenBuilder_screenPanel_PanelSendableBuilder: @Sendable (innerScreenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		                public let innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable: @Sendable (innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(innerScreenBuilder_screenFooter_FooterSendableBuilder: @escaping @Sendable (innerScreenBuilder_screenFooter_FooterSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>, innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable: @escaping @Sendable (innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenFooter_Scope.__safeDI_Builder<__safeDI_Built>, innerScreenBuilder_screenPanel_PanelSendableBuilder: @escaping @Sendable (innerScreenBuilder_screenPanel_PanelSendableBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable: @escaping @Sendable (innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.innerScreenBuilder_screenFooter_FooterSendableBuilder = innerScreenBuilder_screenFooter_FooterSendableBuilder
		                    self.innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable = innerScreenBuilder_screenFooter_FooterSendableBuilder_Sendable
		                    self.innerScreenBuilder_screenPanel_PanelSendableBuilder = innerScreenBuilder_screenPanel_PanelSendableBuilder
		                    self.innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable = innerScreenBuilder_screenPanel_PanelSendableBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let panelBuilder: @Sendable (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let panelBuilder_Sendable: @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(panelBuilder: @escaping @Sendable (panelBuilder_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, panelBuilder_Sendable: @escaping @Sendable (panelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.panelBuilder = panelBuilder
		                self.panelBuilder_Sendable = panelBuilder_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		            let __safeDI_badgeOptionalSendableBuilder_panelBuilder = __safeDI_badgeOptionalSendableBuilder.panelBuilder(SafeDISendableScope_BadgeOptional.panelBuilder_Values())
		            let __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.panelBuilder_Sendable(SafeDISendableScope_BadgeOptional.panelBuilder_Sendable_Values())
		            let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_panelBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		            @inline(never) func __safeDI_screenBuilder() -> Screen {
		                _ = Screen.__safeDI_Screen_8E5532155A1A402F.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) @Sendable nonisolated func __safeDI_screenFooter_FooterSendableBuilder_Screen_footerBuilder() -> SendableErasedInstantiator<(), any Footer>.Builder {
		                    @inline(never) @Sendable nonisolated func __safeDI_footerBuilder() -> ScreenFooter {
		                        let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenFooter_FooterSendableBuilder = __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable.screenBuilder_screenFooter_FooterSendableBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenFooter_FooterSendableBuilder_Values())
		                        @inline(never) func __safeDI_innerScreenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_8E5532155A1A402F.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenFooter_FooterSendableBuilder.innerScreenBuilder(SafeDIScope_BadgeOptional.ScreenFooter_Scope.innerScreenBuilder_Values()), __safeDI_screenFooter_FooterSendableBuilder: __safeDI_screenFooter_FooterSendableBuilder_Screen(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                        }
		                        let innerScreenBuilder = Instantiator<Screen>(__safeDI_innerScreenBuilder)
		                        return ScreenFooter(innerScreenBuilder: innerScreenBuilder)
		                    }
		                    return { _ in __safeDI_footerBuilder() }
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() -> SendableErasedInstantiator<(), any Panel>.Builder {
		                    @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> ScreenPanel {
		                        let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelSendableBuilder = __safeDI_badgeOptionalSendableBuilder_panelBuilder_Sendable.screenBuilder_screenPanel_PanelSendableBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelSendableBuilder_Values())
		                        let __safeDI_badgeOptionalBuilder_screenBuilder_passedUp = { __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelSendableBuilder.screenBuilder(SafeDIScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_Values()) }
		                        @inline(never) func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_8E5532155A1A402F.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenFooter_FooterSendableBuilder: __safeDI_screenFooter_FooterSendableBuilder_Screen(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        return ScreenPanel(screenBuilder: screenBuilder)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenFooter_FooterSendableBuilder_Screen() -> Screen.__safeDI_ScreenFooter_FooterSendableCarrier<any Footer> {
		                    .init(footerBuilder: { __safeDI_screenFooter_FooterSendableBuilder_Screen_footerBuilder() })
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelSendableBuilder_Screen() -> Screen.__safeDI_ScreenPanel_PanelSendableCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_screenPanel_PanelSendableBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder_screenBuilder_passedUp(), __safeDI_screenFooter_FooterSendableBuilder: __safeDI_screenFooter_FooterSendableBuilder_Screen(), __safeDI_screenPanel_PanelSendableBuilder: __safeDI_screenPanel_PanelSendableBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return ScreenPanel(screenBuilder: screenBuilder)
		        }
		        let panelBuilder = SendableInstantiator<ScreenPanel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_3392955D2C520332 {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.feature.panelBuilder.instantiate().screenBuilder.instantiate(), (root.feature.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate() as! ScreenPanel).screenBuilder.instantiate(), (root.feature.panelBuilder.instantiate().screenBuilder.instantiate().footerBuilder.instantiate() as! ScreenFooter).innerScreenBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsLevelOfReenteredFillOnlyWhereItIsRead_whenLazyFillIsBuiltAtRootToo() async throws {
		// `ScreenPanel` fills a lazy place of `Feature` and one of `Screen`, which it opens again: a round whose own fill is called
		// by the function an earlier round declares binds no level of its own.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Badge: Sendable {}

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(lazyPanel: LazilyInstantiated<any Panel>) { self.lazyPanel = lazyPanel }
			    @Instantiated(fulfilledByType: "ScreenPanel") public let lazyPanel: LazilyInstantiated<any Panel>
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Feature: Instantiable, @unchecked Sendable {
			    public init(panel: SendableLazilyInstantiated<any Panel>, screen: Screen) { self.panel = panel; self.screen = screen }
			    @Instantiated(fulfilledByType: "ScreenPanel") public let panel: SendableLazilyInstantiated<any Panel>
			    @Instantiated public let screen: Screen
			}

			@Instantiable
			public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
			    public init(panel: SendableLazilyInstantiated<any Panel>?, screenBuilder: SendableInstantiator<Screen>, badge: (any Badge)?) { self.panel = panel; self.screenBuilder = screenBuilder; self.badge = badge }
			    @Received(onlyIfAvailable: true) public let panel: SendableLazilyInstantiated<any Panel>?
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			}
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Badge.self])
			public final class GoldBadge: Instantiable, Badge, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated public let feature: Feature
			}
			"""], dependencies: ["Feature", "Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Feature {
		    nonisolated public enum SafeDIScope_BadgeOptional {
		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct badge_Values {
		                public let screenBuilder: SendableInstantiator<Screen>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let badge: (badge_Values) -> __safeDI_Built

		                public init(badge: @escaping (badge_Values) -> __safeDI_Built) {
		                    self.badge = badge
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_BadgeOptional {
		        nonisolated public struct panel_Values: Sendable {}

		        nonisolated public struct panel_Sendable_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelBuilder_Values: Sendable {}

		        nonisolated public struct screen_screenPanel_PanelBuilder_Sendable_Values: Sendable {}

		        nonisolated public enum ScreenPanel_Scope {
		            nonisolated public struct screenBuilder_screenPanel_PanelBuilder_Values: Sendable {}

		            nonisolated public struct screenBuilder_screenPanel_PanelBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let screenBuilder_screenPanel_PanelBuilder: @Sendable (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let screenBuilder_screenPanel_PanelBuilder_Sendable: @Sendable (screenBuilder_screenPanel_PanelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(screenBuilder_screenPanel_PanelBuilder: @escaping @Sendable (screenBuilder_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>, screenBuilder_screenPanel_PanelBuilder_Sendable: @escaping @Sendable (screenBuilder_screenPanel_PanelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.screenBuilder_screenPanel_PanelBuilder = screenBuilder_screenPanel_PanelBuilder
		                    self.screenBuilder_screenPanel_PanelBuilder_Sendable = screenBuilder_screenPanel_PanelBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let panel: @Sendable (panel_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let panel_Sendable: @Sendable (panel_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>
		            public let screen_screenPanel_PanelBuilder: @Sendable (screen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let screen_screenPanel_PanelBuilder_Sendable: @Sendable (screen_screenPanel_PanelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(panel: @escaping @Sendable (panel_Values) -> SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, panel_Sendable: @escaping @Sendable (panel_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>, screen_screenPanel_PanelBuilder: @escaping @Sendable (screen_screenPanel_PanelBuilder_Values) -> Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>>, screen_screenPanel_PanelBuilder_Sendable: @escaping @Sendable (screen_screenPanel_PanelBuilder_Sendable_Values) -> SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.panel = panel
		                self.panel_Sendable = panel_Sendable
		                self.screen_screenPanel_PanelBuilder = screen_screenPanel_PanelBuilder
		                self.screen_screenPanel_PanelBuilder_Sendable = screen_screenPanel_PanelBuilder_Sendable
		            }
		        }
		    }

		    // SafeDI counts `Badge` as `public`: no module it reads declares it narrower. If `Badge` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeOptionalSendableBuilder: SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?>) {
		        @inline(never) @Sendable nonisolated func __safeDI_panel() -> ScreenPanel {
		            let __safeDI_badgeOptionalSendableBuilder_panel = __safeDI_badgeOptionalSendableBuilder.panel(SafeDISendableScope_BadgeOptional.panel_Values())
		            let __safeDI_badgeOptionalSendableBuilder_panel_Sendable = __safeDI_badgeOptionalSendableBuilder.panel_Sendable(SafeDISendableScope_BadgeOptional.panel_Sendable_Values())
		            @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_badgeOptionalSendableBuilder_panel_Sendable.screenBuilder_screenPanel_PanelBuilder(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Values())
		                let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder_panel_Sendable.screenBuilder_screenPanel_PanelBuilder_Sendable(SafeDISendableScope_BadgeOptional.ScreenPanel_Scope.screenBuilder_screenPanel_PanelBuilder_Sendable_Values())
		                _ = Screen.__safeDI_Screen_C4B24C7DC1FF9D64.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelBuilder_Screen_lazyPanel(__safeDI_screen_screenPanel_PanelBuilder: SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>) -> any Panel {
		                    @inline(never) func __safeDI_lazyPanel() -> ScreenPanel {
		                        let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder_level = { @Sendable in __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelBuilder_Sendable.screenBuilder_screenPanel_PanelBuilder(.init()) }
		                        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                            let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder_level()
		                            _ = Screen.__safeDI_Screen_C4B24C7DC1FF9D64.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder))
		                        }
		                        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		                        let badge: (any Badge)? = __safeDI_screen_screenPanel_PanelBuilder.badge(SafeDIScope_BadgeOptional.ScreenPanel_Scope.badge_Values(screenBuilder: screenBuilder))
		                        return ScreenPanel(panel: nil, screenBuilder: screenBuilder, badge: badge)
		                    }
		                    return __safeDI_lazyPanel()
		                }
		                @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                    .init(lazyPanel: { __safeDI_screenPanel_PanelBuilder_Screen_lazyPanel(__safeDI_screen_screenPanel_PanelBuilder: up.lazyPanel()) })
		                }
		                return Screen(__safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder))
		            }
		            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		            let badge: (any Badge)? = __safeDI_badgeOptionalSendableBuilder_panel.badge(SafeDIScope_BadgeOptional.ScreenPanel_Scope.badge_Values(screenBuilder: screenBuilder))
		            return ScreenPanel(panel: nil, screenBuilder: screenBuilder, badge: badge)
		        }
		        let panel = SendableLazilyInstantiated<any Panel>(__safeDI_panel)
		        @inline(never) func __safeDI_screen() -> Screen {
		            let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelBuilder = __safeDI_badgeOptionalSendableBuilder.screen_screenPanel_PanelBuilder(SafeDISendableScope_BadgeOptional.screen_screenPanel_PanelBuilder_Values())
		            let __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelBuilder_Sendable = __safeDI_badgeOptionalSendableBuilder.screen_screenPanel_PanelBuilder_Sendable(SafeDISendableScope_BadgeOptional.screen_screenPanel_PanelBuilder_Sendable_Values())
		            _ = Screen.__safeDI_Screen_C4B24C7DC1FF9D64.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelBuilder_Screen_lazyPanel(__safeDI_screen_screenPanel_PanelBuilder: SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>) -> any Panel {
		                @inline(never) func __safeDI_lazyPanel() -> ScreenPanel {
		                    let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder_level = { @Sendable in __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelBuilder_Sendable.screenBuilder_screenPanel_PanelBuilder(.init()) }
		                    @inline(never) @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                        let __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder = __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder_level()
		                        _ = Screen.__safeDI_Screen_C4B24C7DC1FF9D64.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Screen(__safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalSendableBuilder_screenBuilder_screenPanel_PanelBuilder))
		                    }
		                    let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		                    let badge: (any Badge)? = __safeDI_screen_screenPanel_PanelBuilder.badge(SafeDIScope_BadgeOptional.ScreenPanel_Scope.badge_Values(screenBuilder: screenBuilder))
		                    return ScreenPanel(panel: panel, screenBuilder: screenBuilder, badge: badge)
		                }
		                return __safeDI_lazyPanel()
		            }
		            @inline(never) @Sendable nonisolated func __safeDI_screenPanel_PanelBuilder_Screen(up: Screen.__safeDI_ScreenPanel_PanelCarrier<SafeDIScope_BadgeOptional.ScreenPanel_Scope.__safeDI_Builder<(any Badge)?>>) -> Screen.__safeDI_ScreenPanel_PanelCarrier<any Panel> {
		                .init(lazyPanel: { __safeDI_screenPanel_PanelBuilder_Screen_lazyPanel(__safeDI_screen_screenPanel_PanelBuilder: up.lazyPanel()) })
		            }
		            return Screen(__safeDI_screenPanel_PanelBuilder: __safeDI_screenPanel_PanelBuilder_Screen(up: __safeDI_badgeOptionalSendableBuilder_screen_screenPanel_PanelBuilder))
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(panel: panel, screen: screen)
		    }
		}

		extension Feature {
		    public enum __safeDI_Feature_378979753109577E {}
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.feature.panel.instance as! ScreenPanel, (root.feature.screen.lazyPanel.instance as! ScreenPanel), ((root.feature.screen.lazyPanel.instance as! ScreenPanel).screenBuilder.instantiate().lazyPanel.instance as! ScreenPanel))")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsValueOfItsOwnCaller_whenTypeInLoopBesideSeamReceivesItOnSomeRoutes() async throws {
		// `Courier` receives `note` only if available: beneath `Holder` it is there on every lap, and beneath `Root` on none. Both
		// calls of `Widget` share the function that fills the place, which reads the value of the call it is made in.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(panelBuilder: ErasedInstantiator<(), any Panel>) { self.panelBuilder = panelBuilder }
			    @Instantiated(fulfilledByType: "Widget") public let panelBuilder: ErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable
			public final class Note: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Widget: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>, courier: Courier) { self.screenBuilder = screenBuilder; self.courier = courier }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			    @Instantiated public let courier: Courier
			}

			@Instantiable
			public final class Courier: Instantiable {
			    public init(gatewayBuilder: Instantiator<Gateway>, note: Note?) { self.gatewayBuilder = gatewayBuilder; self.note = note }
			    @Instantiated public let gatewayBuilder: Instantiator<Gateway>
			    @Received(onlyIfAvailable: true) public let note: Note?
			}

			@Instantiable
			public final class Gateway: Instantiable {
			    public init(innerWidgetBuilder: Instantiator<Widget>) { self.innerWidgetBuilder = innerWidgetBuilder }
			    @Instantiated public let innerWidgetBuilder: Instantiator<Widget>
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(note: Note, holderWidgetBuilder: Instantiator<Widget>) { self.note = note; self.holderWidgetBuilder = holderWidgetBuilder }
			    @Instantiated public let note: Note
			    @Instantiated public let holderWidgetBuilder: Instantiator<Widget>
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(holder: Holder, plainWidgetBuilder: Instantiator<Widget>) { self.holder = holder; self.plainWidgetBuilder = plainWidgetBuilder }
			    @Instantiated public let holder: Holder
			    @Instantiated public let plainWidgetBuilder: Instantiator<Widget>
			}
			"""], dependencies: ["Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_holderWidgetBuilder(note: Note?) -> Widget {
		            func __safeDI_screenBuilder() -> Screen {
		                _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_widget_PanelBuilder_Screen_panelBuilder() -> ErasedInstantiator<(), any Panel>.Builder {
		                    func __safeDI_panelBuilder() -> Widget {
		                        func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        func __safeDI_courier() -> Courier {
		                            func __safeDI_gatewayBuilder() -> Gateway {
		                                let innerWidgetBuilder = Instantiator<Widget>(__safeDI_panelBuilder)
		                                return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		                            }
		                            let gatewayBuilder = Instantiator<Gateway>(__safeDI_gatewayBuilder)
		                            return Courier(gatewayBuilder: gatewayBuilder, note: note)
		                        }
		                        let courier: Courier = __safeDI_courier()
		                        return Widget(screenBuilder: screenBuilder, courier: courier)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                func __safeDI_widget_PanelBuilder_Screen() -> Screen.__safeDI_Widget_PanelCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_widget_PanelBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            let courier: Courier = __safeDI_courier(note: note)
		            return Widget(screenBuilder: screenBuilder, courier: courier)
		        }
		        func __safeDI_courier(note: Note?) -> Courier {
		            let gatewayBuilder = Instantiator<Gateway> {
		                __safeDI_gatewayBuilder(note: note)
		            }
		            return Courier(gatewayBuilder: gatewayBuilder, note: note)
		        }
		        func __safeDI_gatewayBuilder(note: Note?) -> Gateway {
		            let innerWidgetBuilder = Instantiator<Widget> {
		                __safeDI_holderWidgetBuilder(note: note)
		            }
		            return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		        }
		        func __safeDI_holder() -> Holder {
		            let note = Note()
		            let holderWidgetBuilder = Instantiator<Widget> {
		                __safeDI_holderWidgetBuilder(note: note)
		            }
		            return Holder(note: note, holderWidgetBuilder: holderWidgetBuilder)
		        }
		        let holder: Holder = __safeDI_holder()
		        func __safeDI_plainWidgetBuilder() -> Widget {
		            func __safeDI_screenBuilder() -> Screen {
		                let note: Note? = nil
		                _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_widget_PanelBuilder_Screen_panelBuilder() -> ErasedInstantiator<(), any Panel>.Builder {
		                    func __safeDI_panelBuilder() -> Widget {
		                        func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        func __safeDI_courier() -> Courier {
		                            func __safeDI_gatewayBuilder() -> Gateway {
		                                let innerWidgetBuilder = Instantiator<Widget>(__safeDI_panelBuilder)
		                                return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		                            }
		                            let gatewayBuilder = Instantiator<Gateway>(__safeDI_gatewayBuilder)
		                            return Courier(gatewayBuilder: gatewayBuilder, note: note)
		                        }
		                        let courier: Courier = __safeDI_courier()
		                        return Widget(screenBuilder: screenBuilder, courier: courier)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                func __safeDI_widget_PanelBuilder_Screen() -> Screen.__safeDI_Widget_PanelCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_widget_PanelBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            let courier: Courier = __safeDI_courier_()
		            return Widget(screenBuilder: screenBuilder, courier: courier)
		        }
		        func __safeDI_courier_() -> Courier {
		            let gatewayBuilder = Instantiator<Gateway>(__safeDI_gatewayBuilder_)
		            return Courier(gatewayBuilder: gatewayBuilder, note: nil)
		        }
		        func __safeDI_gatewayBuilder_() -> Gateway {
		            let innerWidgetBuilder = Instantiator<Widget>(__safeDI_plainWidgetBuilder)
		            return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		        }
		        let plainWidgetBuilder = Instantiator<Widget>(__safeDI_plainWidgetBuilder)
		        self.init(holder: holder, plainWidgetBuilder: plainWidgetBuilder)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.holder.holderWidgetBuilder.instantiate(), root.plainWidgetBuilder.instantiate(), root.holder.holderWidgetBuilder.instantiate().courier.gatewayBuilder.instantiate().innerWidgetBuilder.instantiate(), root.plainWidgetBuilder.instantiate().courier.gatewayBuilder.instantiate().innerWidgetBuilder.instantiate(), root.holder.holderWidgetBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate(), root.plainWidgetBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsValueOfItsOwnCaller_whenFillInLoopBesideSeamReceivesItOnSomeRoutes() async throws {
		// As above, where the fill itself receives `note`.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Panel: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(panelBuilder: ErasedInstantiator<(), any Panel>) { self.panelBuilder = panelBuilder }
			    @Instantiated(fulfilledByType: "Widget") public let panelBuilder: ErasedInstantiator<(), any Panel>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Kit
			import SafeDI

			@Instantiable
			public final class Note: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Widget: Instantiable, Panel, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>, courier: Courier, note: Note?) { self.screenBuilder = screenBuilder; self.courier = courier; self.note = note }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			    @Instantiated public let courier: Courier
			    @Received(onlyIfAvailable: true) public let note: Note?
			}

			@Instantiable
			public final class Courier: Instantiable {
			    public init(gatewayBuilder: Instantiator<Gateway>) { self.gatewayBuilder = gatewayBuilder }
			    @Instantiated public let gatewayBuilder: Instantiator<Gateway>
			}

			@Instantiable
			public final class Gateway: Instantiable {
			    public init(innerWidgetBuilder: Instantiator<Widget>) { self.innerWidgetBuilder = innerWidgetBuilder }
			    @Instantiated public let innerWidgetBuilder: Instantiator<Widget>
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(note: Note, holderWidgetBuilder: Instantiator<Widget>) { self.note = note; self.holderWidgetBuilder = holderWidgetBuilder }
			    @Instantiated public let note: Note
			    @Instantiated public let holderWidgetBuilder: Instantiator<Widget>
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(holder: Holder, plainWidgetBuilder: Instantiator<Widget>) { self.holder = holder; self.plainWidgetBuilder = plainWidgetBuilder }
			    @Instantiated public let holder: Holder
			    @Instantiated public let plainWidgetBuilder: Instantiator<Widget>
			}
			"""], dependencies: ["Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_holderWidgetBuilder(note: Note?) -> Widget {
		            func __safeDI_screenBuilder() -> Screen {
		                _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_widget_PanelBuilder_Screen_panelBuilder() -> ErasedInstantiator<(), any Panel>.Builder {
		                    func __safeDI_panelBuilder() -> Widget {
		                        func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        func __safeDI_courier() -> Courier {
		                            func __safeDI_gatewayBuilder() -> Gateway {
		                                let innerWidgetBuilder = Instantiator<Widget>(__safeDI_panelBuilder)
		                                return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		                            }
		                            let gatewayBuilder = Instantiator<Gateway>(__safeDI_gatewayBuilder)
		                            return Courier(gatewayBuilder: gatewayBuilder)
		                        }
		                        let courier: Courier = __safeDI_courier()
		                        return Widget(screenBuilder: screenBuilder, courier: courier, note: note)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                func __safeDI_widget_PanelBuilder_Screen() -> Screen.__safeDI_Widget_PanelCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_widget_PanelBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            let courier: Courier = __safeDI_courier(note: note)
		            return Widget(screenBuilder: screenBuilder, courier: courier, note: note)
		        }
		        func __safeDI_courier(note: Note?) -> Courier {
		            let gatewayBuilder = Instantiator<Gateway> {
		                __safeDI_gatewayBuilder(note: note)
		            }
		            return Courier(gatewayBuilder: gatewayBuilder)
		        }
		        func __safeDI_gatewayBuilder(note: Note?) -> Gateway {
		            let innerWidgetBuilder = Instantiator<Widget> {
		                __safeDI_holderWidgetBuilder(note: note)
		            }
		            return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		        }
		        func __safeDI_holder() -> Holder {
		            let note = Note()
		            let holderWidgetBuilder = Instantiator<Widget> {
		                __safeDI_holderWidgetBuilder(note: note)
		            }
		            return Holder(note: note, holderWidgetBuilder: holderWidgetBuilder)
		        }
		        let holder: Holder = __safeDI_holder()
		        func __safeDI_plainWidgetBuilder() -> Widget {
		            func __safeDI_screenBuilder() -> Screen {
		                let note: Note? = nil
		                _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_widget_PanelBuilder_Screen_panelBuilder() -> ErasedInstantiator<(), any Panel>.Builder {
		                    func __safeDI_panelBuilder() -> Widget {
		                        func __safeDI_screenBuilder() -> Screen {
		                            _ = Screen.__safeDI_Screen_F12B68A660EA9E94.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		                        }
		                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                        func __safeDI_courier() -> Courier {
		                            func __safeDI_gatewayBuilder() -> Gateway {
		                                let innerWidgetBuilder = Instantiator<Widget>(__safeDI_panelBuilder)
		                                return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		                            }
		                            let gatewayBuilder = Instantiator<Gateway>(__safeDI_gatewayBuilder)
		                            return Courier(gatewayBuilder: gatewayBuilder)
		                        }
		                        let courier: Courier = __safeDI_courier()
		                        return Widget(screenBuilder: screenBuilder, courier: courier, note: note)
		                    }
		                    return { _ in __safeDI_panelBuilder() }
		                }
		                func __safeDI_widget_PanelBuilder_Screen() -> Screen.__safeDI_Widget_PanelCarrier<any Panel> {
		                    .init(panelBuilder: { __safeDI_widget_PanelBuilder_Screen_panelBuilder() })
		                }
		                return Screen(__safeDI_widget_PanelBuilder: __safeDI_widget_PanelBuilder_Screen())
		            }
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            let courier: Courier = __safeDI_courier_()
		            return Widget(screenBuilder: screenBuilder, courier: courier, note: nil)
		        }
		        func __safeDI_courier_() -> Courier {
		            let gatewayBuilder = Instantiator<Gateway>(__safeDI_gatewayBuilder_)
		            return Courier(gatewayBuilder: gatewayBuilder)
		        }
		        func __safeDI_gatewayBuilder_() -> Gateway {
		            let innerWidgetBuilder = Instantiator<Widget>(__safeDI_plainWidgetBuilder)
		            return Gateway(innerWidgetBuilder: innerWidgetBuilder)
		        }
		        let plainWidgetBuilder = Instantiator<Widget>(__safeDI_plainWidgetBuilder)
		        self.init(holder: holder, plainWidgetBuilder: plainWidgetBuilder)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, builtBeside: "(root, root.holder.holderWidgetBuilder.instantiate(), root.plainWidgetBuilder.instantiate(), root.holder.holderWidgetBuilder.instantiate().courier.gatewayBuilder.instantiate().innerWidgetBuilder.instantiate(), root.plainWidgetBuilder.instantiate().courier.gatewayBuilder.instantiate().innerWidgetBuilder.instantiate(), root.holder.holderWidgetBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate(), root.plainWidgetBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsRefusal_whenRoutesHandCallThatFillsPlacesStructsNoOneBodyReads() async {
		// `Screen` opens itself again through `next`, which `Wrapper` hands on, and each of its two fills opens it too. The one
		// body of the call beneath a fill cannot read the struct of every route, and `nil` there would leave a later `Screen`
		// without its badge, so the seam is refused.
		await assertThrowsMultiModuleError(inModule: "Feature", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Feature.swift"]):4:1: error: SafeDI cannot yet generate code for `Feature`: seam own root tree (fillHoldsCall). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: [
				ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContentByFilePath: ["Kit.swift": """
				import SafeDI

				public protocol Badge: Sendable {}

				public protocol Footer: Sendable {}

				public protocol Panel: Sendable {}

				@Instantiable(generateDependencyTree: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(next: SendableInstantiator<Screen>?, panelBuilder: ErasedInstantiator<(), any Panel>, footerBuilder: SendableErasedInstantiator<(), any Footer>, badge: (any Badge)?) { self.next = next; self.panelBuilder = panelBuilder; self.footerBuilder = footerBuilder; self.badge = badge }
				    @Received(onlyIfAvailable: true) public let next: SendableInstantiator<Screen>?
				    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: ErasedInstantiator<(), any Panel>
				    @Instantiated(fulfilledByType: "ScreenFooter") public let footerBuilder: SendableErasedInstantiator<(), any Footer>
				    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
				}
				"""]),
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Feature.swift": """
				import Kit
				import SafeDI

				@Instantiable(generateDependencyTree: true)
				public final class Feature: Instantiable {
				    public init(wrapper: Wrapper) { self.wrapper = wrapper }
				    @Instantiated public let wrapper: Wrapper
				}

				@Instantiable
				public final class Wrapper: Instantiable {
				    public init(next: SendableInstantiator<Screen>, screen: Screen) { self.next = next; self.screen = screen }
				    @Instantiated public let next: SendableInstantiator<Screen>
				    @Instantiated public let screen: Screen
				}

				@Instantiable
				public final class ScreenPanel: Instantiable, Panel, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				    @Instantiated public let screenBuilder: Instantiator<Screen>
				}

				@Instantiable
				public final class ScreenFooter: Instantiable, Footer, @unchecked Sendable {
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				    @Instantiated public let screenBuilder: Instantiator<Screen>
				}
				"""], dependencies: ["Kit"]),
			], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsLabelsAnsweredApartInWorkLinearInLoops_whenEachLoopReadsLabelOfItsOwn() async throws {
		// Four, eight and sixteen copies of the loop beside a seam above, each with a label of its own: a label’s walk reads only
		// the calls of its own loop, so the work grows with the loops and not with the loops times the labels.
		try await expectWorkGrowsLinearly(in: Self.stepsOfLabelsAnsweredApart) { loops in
			Self.modules(loopsBesideSeams: (0..<loops).map { Self.loopBesideSeam(suffix: "\($0)", notes: 1) }.joined(separator: "\n\n"), loops: loops)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsLabelsAnsweredApartInWorkLinearInLabels_whenOneLoopReadsMoreLabels() async throws {
		// One loop whose `Courier` receives four, eight and sixteen labels only if available: each is walked once.
		try await expectWorkGrowsLinearly(in: Self.stepsOfLabelsAnsweredApart.subtracting([.gatheringCallersOfVariants])) { notes in
			Self.modules(loopsBesideSeams: Self.loopBesideSeam(suffix: "0", notes: notes), loops: 1)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReenteredFillLevelsInWorkLinearInCalls_whenRootOpensMoreSeamsThatAreOpenedAgain() async throws {
		// `Feature` opens four, eight and sixteen seams, each filled by a type that opens its seam again and that `Feature`
		// builds too: each call is read once, whatever the others.
		try await expectWorkGrowsLinearly(in: Self.stepsOfReenteredFills) { Self.modules(seamsOpenedAgain: $0, placesEach: 1) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsReenteredFillLevelsInWorkOfRoutesOfSignature_whenOneTypeFillsMorePlaces() async throws {
		// One seam with four, eight and sixteen places that one type fills, which opens the seam again: from each place a route
		// leads to each. The fills of the call are read once, and the routes in step with the signature’s pass over their places.
		var counts = [[GenerationWork.Step: Int]]()
		for places in [4, 8, 16] {
			try await counts.append(work(of: Self.modules(seamsOpenedAgain: 1, placesEach: places)))
		}
		for step in [GenerationWork.Step.findingFillsOfGeneratedCases, .findingParentsThatReenterFill] {
			let work = counts.map { $0[step, default: 0] }
			#expect(work[0] > 0, "\(step)")
			#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(step): \(work)")
		}
		for step in [GenerationWork.Step.findingReenteredFillLevels, .followingSitePathsOfCalls, .namingReenteredFillLevelsAlike] {
			let workPerPlace = counts.map { Double($0[step, default: 0]) / Double($0[.readingPlacesOfEveryHoleType, default: 0]) }
			#expect(workPerPlace[0] > 0, "\(step)")
			#expect(workPerPlace[2] < 1.3 * workPerPlace[0], "\(step): \(workPerPlace)")
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_joinsCallsThatCloseOnOneAnotherInWorkLinearInSeams_whenTwoTypesFillEachAndOpenItAgain() async throws {
		// Four, eight and sixteen seams, each with two places whose fills open it again: a call is joined with the calls its own
		// routes enter alone.
		try await expectWorkGrowsLinearly(in: [.joiningReadsOfCallsClosedOn], Self.modules(seamsFilledByTwoTypes:))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `rounds`, an expression that reads `root`, a `Root`, and instantiates what later rounds of its builders build,
	/// to build the same values in `output`, the run of `modules`, as in one module, which builds every seam’s tree inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValues(of output: MultiModuleTestOutput, modules: [ModuleFixture], builtBeside rounds: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		guard compileVerificationIsEnabled else { return }
		let declarations = modules.map { module in
			module.swiftFileContent.joined(separator: "\n\n").components(separatedBy: "\n").filter { !$0.hasPrefix("import ") }.joined(separator: "\n")
		}
		let inlineModules = [ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["import SafeDI\n" + declarations.joined(separator: "\n")])]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(name: "root beside what later rounds build", expression: "{ () -> Any in\n\tlet root = Root()\n\treturn \(rounds)\n}()")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// What finding the declarations of the labels a call’s callers answer apart counts.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *) private static let stepsOfLabelsAnsweredApart: Set<GenerationWork.Step> = [.findingLabelsAnsweredApart, .findingNearestDeclarationsOnRoutes, .findingRoutesNothingDeclaresLabelOn, .gatheringCallersOfVariants, .walkingRoutesOfLabelsAnsweredApart]

	/// What finding the fills that a call beneath them enters again counts.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *) private static let stepsOfReenteredFills: Set<GenerationWork.Step> = [.findingReenteredFillLevels, .followingSitePathsOfCalls, .namingReenteredFillLevelsAlike]

	/// Expects each of `steps` to count work in the runs of `modules(4)`, `modules(8)` and `modules(16)`, and to grow by the
	/// same count for each unit added: a count that grew with a product or a power would add more from eight to sixteen than
	/// twice what it adds from four to eight.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectWorkGrowsLinearly(in steps: Set<GenerationWork.Step>, _ modules: (Int) -> [ModuleFixture], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		var counts = [[GenerationWork.Step: Int]]()
		for size in [4, 8, 16] {
			try await counts.append(work(of: modules(size)))
		}
		for step in steps {
			let work = counts.map { $0[step, default: 0] }
			#expect(work[0] > 0, "\(step)", sourceLocation: sourceLocation)
			#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(step): \(work)", sourceLocation: sourceLocation)
		}
	}

	/// The elements each step counts in a run of `modules`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of modules: [ModuleFixture]) async throws -> [GenerationWork.Step: Int] {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		return workTotals.recorded.reduce(into: [:]) { $0[$1.step, default: 0] += $1.elementCount }
	}

	/// A library of the seams the loops of `app` call (`loopBesideSeam(suffix:notes:)`), and an app that opens the loops.
	private static func modules(loopsBesideSeams app: String, loops: Int) -> [ModuleFixture] {
		let seams = (0..<loops).map { """
		@Instantiable(generateDependencyTree: true)
		public final class Screen\($0): Instantiable {
		    public init(panelBuilder: ErasedInstantiator<(), any Panel>) { self.panelBuilder = panelBuilder }
		    @Instantiated(fulfilledByType: "Widget\($0)") public let panelBuilder: ErasedInstantiator<(), any Panel>
		}
		""" }
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["import SafeDI\n\npublic protocol Panel: Sendable {}\n\n" + seams.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["import Kit\nimport SafeDI\n\n" + app + "\n\n" + root(loops: loops)], dependencies: ["Kit"]),
		]
	}

	/// A library of `seams` seams, each with `placesEach` places that one type of the second module fills, and a seam of the
	/// second module that opens each and builds that type, which opens its seam again.
	private static func modules(seamsOpenedAgain seams: Int, placesEach: Int) -> [ModuleFixture] {
		let places = (0..<placesEach).map { "panelBuilder\($0)" }
		let kit = (0..<seams).map { seam in """
		@Instantiable(generateDependencyTree: true)
		public final class Screen\(seam): Instantiable, @unchecked Sendable {
		    public init(badge: (any Badge)?, \(places.map { "\($0): SendableErasedInstantiator<(), any Panel>" }.joined(separator: ", "))) { self.badge = badge; \(places.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
		    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		    \(places.map { "@Instantiated(fulfilledByType: \"ScreenPanel\(seam)\") public let \($0): SendableErasedInstantiator<(), any Panel>" }.joined(separator: "\n    "))
		}
		""" }
		let panels = (0..<seams).map { seam in """
		@Instantiable
		public final class ScreenPanel\(seam): Instantiable, Panel, @unchecked Sendable {
		    public init(screenBuilder\(seam): Instantiator<Screen\(seam)>) { self.screenBuilder\(seam) = screenBuilder\(seam) }
		    @Instantiated public let screenBuilder\(seam): Instantiator<Screen\(seam)>
		}
		""" }
		let properties = (0..<seams).flatMap { [(name: "screen\($0)", type: "Screen\($0)"), (name: "openedPanelBuilder\($0)", type: "Instantiator<ScreenPanel\($0)>")] }
		let feature = """
		@Instantiable(generateDependencyTree: true)
		public final class Feature: Instantiable {
		    public init(\(properties.map { "\($0.name): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.name) = \($0.name)" }.joined(separator: "; ")) }
		    \(properties.map { "@Instantiated public let \($0.name): \($0.type)" }.joined(separator: "\n    "))
		}
		"""
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["import SafeDI\n\npublic protocol Badge: Sendable {}\n\npublic protocol Panel: Sendable {}\n\n" + kit.joined(separator: "\n\n")]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Kit\nimport SafeDI\n\n" + ([feature] + panels).joined(separator: "\n\n")], dependencies: ["Kit"]),
		]
	}

	/// A library of `seams` seams, each with two places that two types of the second module fill, each of which opens the seam
	/// again, and a seam of the second module that builds one of the two for each.
	private static func modules(seamsFilledByTwoTypes seams: Int) -> [ModuleFixture] {
		let kit = (0..<seams).map { seam in """
		@Instantiable(generateDependencyTree: true)
		public final class Screen\(seam): Instantiable, @unchecked Sendable {
		    public init(badge: (any Badge)?, footerBuilder: SendableErasedInstantiator<(), any Panel>, panelBuilder: SendableErasedInstantiator<(), any Panel>) { self.badge = badge; self.footerBuilder = footerBuilder; self.panelBuilder = panelBuilder }
		    @Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		    @Instantiated(fulfilledByType: "ScreenFooter\(seam)") public let footerBuilder: SendableErasedInstantiator<(), any Panel>
		    @Instantiated(fulfilledByType: "ScreenPanel\(seam)") public let panelBuilder: SendableErasedInstantiator<(), any Panel>
		}
		""" }
		let fills = (0..<seams).flatMap { seam in [(name: "ScreenFooter\(seam)", label: "innerScreenBuilder"), (name: "ScreenPanel\(seam)", label: "screenBuilder")].map { """
		@Instantiable
		public final class \($0.name): Instantiable, Panel, @unchecked Sendable {
		    public init(\($0.label): Instantiator<Screen\(seam)>) { self.\($0.label) = \($0.label) }
		    @Instantiated public let \($0.label): Instantiator<Screen\(seam)>
		}
		""" } }
		let labels = (0..<seams).map { "openedPanelBuilder\($0)" }
		let feature = """
		@Instantiable(generateDependencyTree: true)
		public final class Feature: Instantiable {
		    public init(\(labels.enumerated().map { "\($1): SendableInstantiator<ScreenPanel\($0)>" }.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
		    \(labels.enumerated().map { "@Instantiated public let \($1): SendableInstantiator<ScreenPanel\($0)>" }.joined(separator: "\n    "))
		}
		"""
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["import SafeDI\n\npublic protocol Badge: Sendable {}\n\npublic protocol Panel: Sendable {}\n\n" + kit.joined(separator: "\n\n")]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Kit\nimport SafeDI\n\n" + ([feature] + fills).joined(separator: "\n\n")], dependencies: ["Kit"]),
		]
	}

	/// The types of a loop beside the seam `Screen<suffix>`, whose `Courier<suffix>` receives `notes` values only if available:
	/// they are there beneath `Holder<suffix>`, and not beneath the root.
	private static func loopBesideSeam(suffix: String, notes: Int) -> String {
		let names = (0..<notes).map { "\(suffix)x\($0)" }
		return names.map { """
		@Instantiable
		public final class Note\($0): Instantiable {
		    public init() {}
		}

		""" }.joined(separator: "\n") + """

		@Instantiable
		public final class Widget\(suffix): Instantiable, Panel, @unchecked Sendable {
		    public init(screenBuilder\(suffix): Instantiator<Screen\(suffix)>, courier\(suffix): Courier\(suffix)) { self.screenBuilder\(suffix) = screenBuilder\(suffix); self.courier\(suffix) = courier\(suffix) }
		    @Instantiated public let screenBuilder\(suffix): Instantiator<Screen\(suffix)>
		    @Instantiated public let courier\(suffix): Courier\(suffix)
		}

		@Instantiable
		public final class Courier\(suffix): Instantiable {
		    public init(gatewayBuilder\(suffix): Instantiator<Gateway\(suffix)>, \(names.map { "note\($0): Note\($0)?" }.joined(separator: ", "))) { self.gatewayBuilder\(suffix) = gatewayBuilder\(suffix); \(names.map { "self.note\($0) = note\($0)" }.joined(separator: "; ")) }
		    @Instantiated public let gatewayBuilder\(suffix): Instantiator<Gateway\(suffix)>
		    \(names.map { "@Received(onlyIfAvailable: true) public let note\($0): Note\($0)?" }.joined(separator: "\n    "))
		}

		@Instantiable
		public final class Gateway\(suffix): Instantiable {
		    public init(innerWidgetBuilder\(suffix): Instantiator<Widget\(suffix)>) { self.innerWidgetBuilder\(suffix) = innerWidgetBuilder\(suffix) }
		    @Instantiated public let innerWidgetBuilder\(suffix): Instantiator<Widget\(suffix)>
		}

		@Instantiable
		public final class Holder\(suffix): Instantiable {
		    public init(\(names.map { "note\($0): Note\($0)" }.joined(separator: ", ")), holderWidgetBuilder\(suffix): Instantiator<Widget\(suffix)>) { \(names.map { "self.note\($0) = note\($0)" }.joined(separator: "; ")); self.holderWidgetBuilder\(suffix) = holderWidgetBuilder\(suffix) }
		    \(names.map { "@Instantiated public let note\($0): Note\($0)" }.joined(separator: "\n    "))
		    @Instantiated public let holderWidgetBuilder\(suffix): Instantiator<Widget\(suffix)>
		}
		"""
	}

	/// A root that opens each of `loops` loops of `loopBesideSeam(suffix:notes:)` once through its holder and once by itself.
	private static func root(loops: Int) -> String {
		let properties = (0..<loops).flatMap { [(name: "holder\($0)", type: "Holder\($0)"), (name: "plainWidgetBuilder\($0)", type: "Instantiator<Widget\($0)>")] }
		return """
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(\(properties.map { "\($0.name): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.name) = \($0.name)" }.joined(separator: "; ")) }
		    \(properties.map { "@Instantiated public let \($0.name): \($0.type)" }.joined(separator: "\n    "))
		}
		"""
	}
}
