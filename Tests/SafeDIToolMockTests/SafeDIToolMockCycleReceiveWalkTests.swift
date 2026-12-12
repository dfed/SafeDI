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

/// A mock root binds every value its tree receives from above it, wherever in the tree the receive is. In a graph of
/// screens that open one another, the walk that finds those values reaches a screen again through another path, and
/// must not reuse what an earlier, unfinished walk of it found: here `Screen7` is walked first beneath `Screen4`, before
/// `Screen4`'s walk has found that `Screen6`, beneath `Screen2`, receives `context`, and again as `Screen0`'s own child.
struct SafeDIToolMockCycleReceiveWalkTests: ~Copyable {
	// MARK: Initialization

	init() throws {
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
	mutating func mock_passesItsOverrideToTheScreenBuiltAgain_whenTheScreenReceivesItOnlyIfAvailableThroughACycleWalkedEarlier() async throws {
		// `Screen0` → `Screen7` → `Screen4` → `Screen2` → `Screen6` declares no `context`, so `Screen6` reads the one the mock
		// root binds. A mock that judged `Screen7`'s tree by the walk of it beneath `Screen4` passed `Screen7`'s builder
		// function `nil`, and the binding went unread.
		let fixture = Self.screens(screen6ReceivesContext: "@Received(onlyIfAvailable: true) let context: Context?")
			+ [
				"""
				public func screen6ReceivesTheOverride() -> String {
				    let context = Context()
				    let screen6 = Screen0.mock(safeDIOverrides: .init(context: context))
				        .screen7Builder.instantiate()
				        .screen4Builder.instantiate()
				        .screen2Builder.instantiate()
				        .screen6Builder.instantiate()
				    return "\\(screen6.context === context)"
				}
				""",
			]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Screen0+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen0 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen5Builder: Screen5.SafeDIMockConfiguration = .init(),
		            screen7Builder: Screen7.SafeDIMockConfiguration = .init(),
		            context: Context? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen5Builder: screen5Builder,
		                screen7Builder: screen7Builder
		            )
		            self.context = context
		        }

		        var screen5Builder: Screen5.SafeDIMockConfiguration { __safeDI_storage.screen5Builder }
		        var screen7Builder: Screen7.SafeDIMockConfiguration { __safeDI_storage.screen7Builder }
		        let context: Context?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen5Builder: Screen5.SafeDIMockConfiguration,
		                screen7Builder: Screen7.SafeDIMockConfiguration
		            ) {
		                self.screen5Builder = screen5Builder
		                self.screen7Builder = screen7Builder
		            }

		            let screen5Builder: Screen5.SafeDIMockConfiguration
		            let screen7Builder: Screen7.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen0 {
		        let context: Context? = safeDIOverrides.context
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_screen5Builder(__safeDI_entered: __safeDI_Entered<Screen5.SafeDIMockConfiguration>) -> Screen5 {
		            let context = if let safeDIBuilder = __safeDI_entered.configuration.context { safeDIBuilder() } else { Context() }
		            let screen3Builder = Instantiator<Screen3> { __safeDI_screen3Builder(context: context, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screen3Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(context, screen3Builder) } else { Screen5(context: context, screen3Builder: screen3Builder) }
		        }
		        func __safeDI_screen3Builder(context: Context?, __safeDI_entered: __safeDI_Entered<Screen3.SafeDIMockConfiguration>) -> Screen3 {
		            let screen6Builder = Instantiator<Screen6> { __safeDI_screen6Builder(context: context, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.screen6Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen6Builder) } else { Screen3(screen6Builder: screen6Builder) }
		        }
		        func __safeDI_screen6Builder(context: Context?, __safeDI_entered: __safeDI_Entered<Screen6.SafeDIMockConfiguration>) -> Screen6 {
		            let screen4Builder = Instantiator<Screen4> { __safeDI_screen4Builder(context: context, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.screen4Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(context, screen4Builder) } else { Screen6(context: context, screen4Builder: screen4Builder) }
		        }
		        func __safeDI_screen4Builder(context: Context?, __safeDI_entered: __safeDI_Entered<Screen4.SafeDIMockConfiguration>) -> Screen4 {
		            let screen2Builder = Instantiator<Screen2> { __safeDI_screen2Builder(context: context, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.screen2Builder)) }
		            let screen7Builder = Instantiator<Screen7> { __safeDI_screen7Builder(context: context, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.screen7Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen2Builder, screen7Builder) } else { Screen4(screen2Builder: screen2Builder, screen7Builder: screen7Builder) }
		        }
		        func __safeDI_screen2Builder(context: Context?, __safeDI_entered: __safeDI_Entered<Screen2.SafeDIMockConfiguration>) -> Screen2 {
		            let screen6Builder = Instantiator<Screen6> { __safeDI_screen6Builder(context: context, __safeDI_entered: __safeDI_entered.entering(2, Screen6.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen6Builder) } else { Screen2(screen6Builder: screen6Builder) }
		        }
		        func __safeDI_screen7Builder(context: Context?, __safeDI_entered: __safeDI_Entered<Screen7.SafeDIMockConfiguration>) -> Screen7 {
		            let screen0Builder = Instantiator<Screen0> { __safeDI_screen0Builder(context: context, __safeDI_entered: __safeDI_entered.entering(6, Screen0.SafeDIMockConfiguration())) }
		            let screen4Builder = Instantiator<Screen4> { __safeDI_screen4Builder(context: context, __safeDI_entered: __safeDI_entered.entering(3, Screen4.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen0Builder, screen4Builder) } else { Screen7(screen0Builder: screen0Builder, screen4Builder: screen4Builder) }
		        }
		        func __safeDI_screen0Builder(context: Context?, __safeDI_entered: __safeDI_Entered<Screen0.SafeDIMockConfiguration>) -> Screen0 {
		            let screen5Builder = Instantiator<Screen5> { __safeDI_screen5Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.screen5Builder)) }
		            let screen7Builder = Instantiator<Screen7> { __safeDI_screen7Builder(context: context, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.screen7Builder)) }
		            return Screen0(screen5Builder: screen5Builder, screen7Builder: screen7Builder)
		        }
		        let screen5Builder = Instantiator<Screen5> { __safeDI_screen5Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screen5Builder)) }
		        let screen7Builder = Instantiator<Screen7> { __safeDI_screen7Builder(context: context, __safeDI_entered: __safeDI_entered.entering(5, safeDIOverrides.screen7Builder)) }
		        return Screen0(screen5Builder: screen5Builder, screen7Builder: screen7Builder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen0 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen5Builder: Screen5.SafeDIMockConfiguration = .init(),
		            screen7Builder: Screen7.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen5Builder: screen5Builder,
		                screen7Builder: screen7Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen5Builder: Screen5.SafeDIMockConfiguration { __safeDI_storage.screen5Builder }
		        var screen7Builder: Screen7.SafeDIMockConfiguration { __safeDI_storage.screen7Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen5Builder: Screen5.SafeDIMockConfiguration,
		                screen7Builder: Screen7.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)?
		            ) {
		                self.screen5Builder = screen5Builder
		                self.screen7Builder = screen7Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen5Builder: Screen5.SafeDIMockConfiguration
		            let screen7Builder: Screen7.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen0+SafeDIMock.swift"] ?? "")")
		let fixtureFiles = Dictionary(uniqueKeysWithValues: fixture.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("screen6ReceivesTheOverride()")],
			filesToDelete: &filesToDelete,
		)
		if compileVerificationIsEnabled {
			#expect(description == "probe screen6ReceivesTheOverride()\nString \"true\"\n")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheValueAsAnOverride_whenAScreenRequiresItThroughACycleWalkedEarlier() async throws {
		// The mock builds a value its tree requires as an override, as it builds one a child requires outside a cycle. A
		// mock that judged `Screen7`'s tree by the walk of it beneath `Screen4` took `context` as a parameter instead.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.screens(screen6ReceivesContext: "@Received let context: Context"),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Screen0+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen0 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen5Builder: Screen5.SafeDIMockConfiguration = .init(),
		            context: (() -> Context)? = nil,
		            screen7Builder: Screen7.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen5Builder: screen5Builder,
		                context: context,
		                screen7Builder: screen7Builder
		            )
		        }

		        var screen5Builder: Screen5.SafeDIMockConfiguration { __safeDI_storage.screen5Builder }
		        var context: (() -> Context)? { __safeDI_storage.context }
		        var screen7Builder: Screen7.SafeDIMockConfiguration { __safeDI_storage.screen7Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen5Builder: Screen5.SafeDIMockConfiguration,
		                context: (() -> Context)?,
		                screen7Builder: Screen7.SafeDIMockConfiguration
		            ) {
		                self.screen5Builder = screen5Builder
		                self.context = context
		                self.screen7Builder = screen7Builder
		            }

		            let screen5Builder: Screen5.SafeDIMockConfiguration
		            let context: (() -> Context)?
		            let screen7Builder: Screen7.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen0 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_screen5Builder(__safeDI_entered: __safeDI_Entered<Screen5.SafeDIMockConfiguration>) -> Screen5 {
		            let context = if let safeDIBuilder = __safeDI_entered.configuration.context { safeDIBuilder() } else { Context() }
		            let screen3Builder = Instantiator<Screen3> { __safeDI_screen3Builder(context: context, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screen3Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(context, screen3Builder) } else { Screen5(context: context, screen3Builder: screen3Builder) }
		        }
		        func __safeDI_screen3Builder(context: Context, __safeDI_entered: __safeDI_Entered<Screen3.SafeDIMockConfiguration>) -> Screen3 {
		            let screen6Builder = Instantiator<Screen6> { __safeDI_screen6Builder(context: context, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.screen6Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen6Builder) } else { Screen3(screen6Builder: screen6Builder) }
		        }
		        func __safeDI_screen6Builder(context: Context, __safeDI_entered: __safeDI_Entered<Screen6.SafeDIMockConfiguration>) -> Screen6 {
		            let screen4Builder = Instantiator<Screen4> { __safeDI_screen4Builder(context: context, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.screen4Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(context, screen4Builder) } else { Screen6(context: context, screen4Builder: screen4Builder) }
		        }
		        func __safeDI_screen4Builder(context: Context, __safeDI_entered: __safeDI_Entered<Screen4.SafeDIMockConfiguration>) -> Screen4 {
		            let screen2Builder = Instantiator<Screen2> { __safeDI_screen2Builder(context: context, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.screen2Builder)) }
		            let screen7Builder = Instantiator<Screen7> { __safeDI_screen7Builder(context: context, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.screen7Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen2Builder, screen7Builder) } else { Screen4(screen2Builder: screen2Builder, screen7Builder: screen7Builder) }
		        }
		        func __safeDI_screen2Builder(context: Context, __safeDI_entered: __safeDI_Entered<Screen2.SafeDIMockConfiguration>) -> Screen2 {
		            let screen6Builder = Instantiator<Screen6> { __safeDI_screen6Builder(context: context, __safeDI_entered: __safeDI_entered.entering(2, Screen6.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen6Builder) } else { Screen2(screen6Builder: screen6Builder) }
		        }
		        func __safeDI_screen7Builder(context: Context, __safeDI_entered: __safeDI_Entered<Screen7.SafeDIMockConfiguration>) -> Screen7 {
		            let screen0Builder = Instantiator<Screen0> { __safeDI_screen0Builder(context: context, __safeDI_entered: __safeDI_entered.entering(6, Screen0.SafeDIMockConfiguration())) }
		            let screen4Builder = Instantiator<Screen4> { __safeDI_screen4Builder(context: context, __safeDI_entered: __safeDI_entered.entering(3, Screen4.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screen0Builder, screen4Builder) } else { Screen7(screen0Builder: screen0Builder, screen4Builder: screen4Builder) }
		        }
		        func __safeDI_screen0Builder(context: Context, __safeDI_entered: __safeDI_Entered<Screen0.SafeDIMockConfiguration>) -> Screen0 {
		            let screen5Builder = Instantiator<Screen5> { __safeDI_screen5Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.screen5Builder)) }
		            let screen7Builder = Instantiator<Screen7> { __safeDI_screen7Builder(context: context, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.screen7Builder)) }
		            return Screen0(screen5Builder: screen5Builder, screen7Builder: screen7Builder)
		        }
		        let screen5Builder = Instantiator<Screen5> { __safeDI_screen5Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screen5Builder)) }
		        let context = if let safeDIBuilder = safeDIOverrides.context { safeDIBuilder() } else { Context() }
		        let screen7Builder = Instantiator<Screen7> { __safeDI_screen7Builder(context: context, __safeDI_entered: __safeDI_entered.entering(5, safeDIOverrides.screen7Builder)) }
		        return Screen0(screen5Builder: screen5Builder, screen7Builder: screen7Builder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen0 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen5Builder: Screen5.SafeDIMockConfiguration = .init(),
		            screen7Builder: Screen7.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen5Builder: screen5Builder,
		                screen7Builder: screen7Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen5Builder: Screen5.SafeDIMockConfiguration { __safeDI_storage.screen5Builder }
		        var screen7Builder: Screen7.SafeDIMockConfiguration { __safeDI_storage.screen7Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen5Builder: Screen5.SafeDIMockConfiguration,
		                screen7Builder: Screen7.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)?
		            ) {
		                self.screen5Builder = screen5Builder
		                self.screen7Builder = screen7Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen5Builder: Screen5.SafeDIMockConfiguration
		            let screen7Builder: Screen7.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Screen5>, Instantiator<Screen7>) -> Screen0)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen0+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_passesTheBindingAroundTheRing_whenAThousandScreensOfARingEachReceiveItOnAHalfMegabyteStack() async throws {
		// Each screen's builder function, which the root's two entries into the ring share, reads `context` from the function
		// of the screen before it, which reads it from the one before that: a fold that asked each caller by calling itself
		// overflowed a thread of half a megabyte about sixty screens in.
		let output = try await withHalfMegabyteStack {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.ring(of: 1_000),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The ring of five below is compiled instead.
				skipCompileVerification: true,
			)
		}
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == Self.ringRootMock(of: 1_000))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_passesTheBindingAroundTheRing_whenFiveScreensOfARingEachReceiveItOnAHalfMegabyteStack() async throws {
		let output = try await withHalfMegabyteStack {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.ring(of: 5),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == Self.ringRootMock(of: 5), "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesRootsValueToReaderBeneathSendableBuilder_whenReaderOnCycleClosingOnSendableBuilderOfTypeRootAlsoHoldsPlain() async throws {
		// `Root` holds `Middle` plain and behind a `@Sendable` builder, and `Middle`'s `Reader` closes the cycle on that builder.
		// The plain `Middle`'s `Reader` finds `middle` only hidden by the scope being built around it, and the `Reader` beneath
		// the builder finds the root's `middle`: one `@Sendable` function builds both, takes `middle`, and must read it, as
		// 2.4.5's mock passes the root's `middle` there and `nil` beneath the plain one.
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(middle: Middle, middleBuilder: SendableInstantiator<Middle>) {
			        self.middle = middle
			        self.middleBuilder = middleBuilder
			    }
			    @Instantiated let middle: Middle
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Middle: Instantiable, Sendable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Reader: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>, middle: Middle?) {
			        self.middleBuilder = middleBuilder
			        self.middle = middle
			    }
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			    @Received(onlyIfAvailable: true) let middle: Middle?
			}
			""",
			"""
			public func readersReceiveTheirMiddle() -> String {
			    let root = Root.mock()
			    let beneathBuilder = root.middleBuilder.instantiate().reader.middle === root.middle
			    let beneathPlain = root.middle.reader.middle == nil
			    return "\\(beneathBuilder) \\(beneathPlain)"
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle,
		                middleBuilder: middleBuilder
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                middle: Middle.SafeDIMockConfiguration,
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		                self.middleBuilder = middleBuilder
		            }

		            let middle: Middle.SafeDIMockConfiguration
		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_reader(middle: Middle?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(middle: middle, __safeDI_entered: __safeDI_entered.entering(1, Middle.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(middleBuilder, middle) } else { Reader(middleBuilder: middleBuilder, middle: middle) }
		        }
		        @Sendable nonisolated func __safeDI_middleBuilder(middle: Middle?, __safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
		            let reader: Reader = __safeDI_reader(middle: middle, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.reader))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader) } else { Middle(reader: reader) }
		        }
		        func __safeDI_middle(__safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
		            let reader: Reader = __safeDI_reader(middle: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.reader))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader) } else { Middle(reader: reader) }
		        }
		        let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.middle))
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(middle: middle, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_middleBuilder__overrides, nearestOfType: true)) }
		        return Root(middle: middle, middleBuilder: middleBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let fixtureFiles = Dictionary(uniqueKeysWithValues: fixture.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("readersReceiveTheirMiddle()")],
			filesToDelete: &filesToDelete,
		)
		if compileVerificationIsEnabled {
			#expect(description == "probe readersReceiveTheirMiddle()\nString \"true true\"\n")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNilToRenameInSendableFunction_whenOtherCallerOfRenameFindsLazyWrapper() async throws {
		// `Screen` renames `screen` to `parent`. The plain `Screen` beneath `Detail` finds the root’s lazy wrapper and
		// reads its instance; the `@Sendable` function building the lazy `screen` finds no declaration above it, so it
		// binds `nil`, as 2.4.5’s mock does, instead of the wrapper the other call found.
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(screen: SendableLazilyInstantiated<Screen>, detail: Detail) {
			        self.screen = screen
			        self.detail = detail
			    }

			    @Instantiated let screen: SendableLazilyInstantiated<Screen>
			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(parent: Screen?, detailBuilder: Instantiator<Detail>) {
			        self.parent = parent
			        self.detailBuilder = detailBuilder
			    }

			    @Received(fulfilledByDependencyNamed: "screen", ofType: Screen.self, onlyIfAvailable: true) let parent: Screen?
			    @Instantiated let detailBuilder: Instantiator<Detail>
			}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            detail: Detail.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                detail: detail
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                detail: Detail.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		                self.detail = detail
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let detail: Detail.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_screen__overrides = safeDIOverrides.screen
		        @Sendable nonisolated func __safeDI_screen(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let parent: Screen? = nil // Declared as Screen.parent
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(0, Detail.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(parent, detailBuilder) } else { Screen(parent: parent, detailBuilder: detailBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screen(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
		        }
		        let screen = SendableLazilyInstantiated<Screen> { __safeDI_screen(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_screen__overrides)) }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let parent: Screen? = screen.instance // Declared as Screen.parent
		            let detailBuilder = Instantiator<Detail> { __safeDI_detail(__safeDI_entered: __safeDI_entered.entering(0, Detail.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(parent, detailBuilder) } else { Screen(parent: parent, detailBuilder: detailBuilder) }
		        }
		        let detail: Detail = __safeDI_detail(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.detail))
		        return Root(screen: screen, detail: detail)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesRootsValueToRenameBeneathSendableBuilder_whenReaderOnCycleClosingOnSendableBuilderOfTypeRootAlsoHoldsPlain() async throws {
		// As above, but `Reader` renames `middle` to `other`: the one `@Sendable` function that builds both `Reader`s takes
		// `middle` and binds the rename from it, as 2.4.5's mock binds the root's `middle` beneath the builder and `nil`
		// beneath the plain `Middle`.
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(middle: Middle, middleBuilder: SendableInstantiator<Middle>) {
			        self.middle = middle
			        self.middleBuilder = middleBuilder
			    }
			    @Instantiated let middle: Middle
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Middle: Instantiable, Sendable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Reader: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>, other: Middle?) {
			        self.middleBuilder = middleBuilder
			        self.other = other
			    }
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			    @Received(fulfilledByDependencyNamed: "middle", ofType: Middle.self, onlyIfAvailable: true) let other: Middle?
			}
			""",
			"""
			public func renamesReceiveTheirMiddle() -> String {
			    let root = Root.mock()
			    let beneathBuilder = root.middleBuilder.instantiate().reader.other === root.middle
			    let beneathPlain = root.middle.reader.other == nil
			    return "\\(beneathBuilder) \\(beneathPlain)"
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            middleBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle,
		                middleBuilder: middleBuilder
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                middle: Middle.SafeDIMockConfiguration,
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		                self.middleBuilder = middleBuilder
		            }

		            let middle: Middle.SafeDIMockConfiguration
		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_reader(middle: Middle?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(middle: middle, __safeDI_entered: __safeDI_entered.entering(1, Middle.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let other: Middle? = middle // Declared as Reader.other
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(middleBuilder, other) } else { Reader(middleBuilder: middleBuilder, other: other) }
		        }
		        @Sendable nonisolated func __safeDI_middleBuilder(middle: Middle?, __safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
		            let reader: Reader = __safeDI_reader(middle: middle, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.reader, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader) } else { Middle(reader: reader) }
		        }
		        func __safeDI_middle(__safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
		            let reader: Reader = __safeDI_reader(middle: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.reader, nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader) } else { Middle(reader: reader) }
		        }
		        let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.middle))
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(middle: middle, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_middleBuilder__overrides, nearestOfType: true)) }
		        return Root(middle: middle, middleBuilder: middleBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let fixtureFiles = Dictionary(uniqueKeysWithValues: fixture.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("renamesReceiveTheirMiddle()")],
			filesToDelete: &filesToDelete,
		)
		if compileVerificationIsEnabled {
			#expect(description == "probe renamesReceiveTheirMiddle()\nString \"true true\"\n")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverriddenValueToReaderBeneathSendableBuilder_whenOnlyTheMockRootsOverrideDeclaresTheLabelAndAPlainCallerBuildsTheSameReader() async throws {
		// `Reader` is built by one `@Sendable` function from two places: beneath `Holder`'s plain `middle`, where the
		// `middle` being built hides the label, and beneath `Root`'s `middleBuilder`, where only the mock root's
		// `middle` override declares it. The function takes `middle`, the plain route passes `nil`, and the builder
		// passes the override, as 2.4.5's mock does.
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(holder: Holder, middleBuilder: SendableInstantiator<Middle>) {
			        self.holder = holder
			        self.middleBuilder = middleBuilder
			    }
			    @Instantiated let holder: Holder
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Holder: Instantiable, Sendable {
			    public init(middle: Middle) {
			        self.middle = middle
			    }
			    @Instantiated let middle: Middle
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Middle: Instantiable, Sendable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Reader: Instantiable, Sendable {
			    public init(middleBuilder: SendableInstantiator<Middle>, middle: Middle?) {
			        self.middleBuilder = middleBuilder
			        self.middle = middle
			    }
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			    @Received(onlyIfAvailable: true) let middle: Middle?
			}
			""",
			"""
			public func middleReachesRenamesReader() -> String {
			    let given = Middle.mock()
			    let root = Root.mock(safeDIOverrides: .init(middle: given))
			    let beneathBuilder = root.middleBuilder.instantiate().reader.middle === given
			    let beneathPlain = root.holder.middle.reader.middle == nil
			    return "\\(beneathBuilder) \\(beneathPlain)"
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            middleBuilder: Middle.SafeDIMockConfiguration = .init(),
		            middle: Middle? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                middleBuilder: middleBuilder
		            )
		            self.middle = middle
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }
		        let middle: Middle?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                middleBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		                self.middleBuilder = middleBuilder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let middleBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let middle: Middle? = safeDIOverrides.middle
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_middle(__safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
		            let reader: Reader = __safeDI_reader(middle: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.reader))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader) } else { Middle(reader: reader) }
		        }
		        @Sendable nonisolated func __safeDI_reader(middle: Middle?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(middle: middle, __safeDI_entered: __safeDI_entered.entering(1, Middle.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(middleBuilder, middle) } else { Reader(middleBuilder: middleBuilder, middle: middle) }
		        }
		        @Sendable nonisolated func __safeDI_middleBuilder(middle: Middle?, __safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
		            let reader: Reader = __safeDI_reader(middle: middle, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.reader))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader) } else { Middle(reader: reader) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let middle: Middle = __safeDI_middle(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.middle))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Holder(middle: middle) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
		        let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(middle: middle, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_middleBuilder__overrides, nearestOfType: true)) }
		        return Root(holder: holder, middleBuilder: middleBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let fixtureFiles = Dictionary(uniqueKeysWithValues: fixture.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("middleReachesRenamesReader()")],
			filesToDelete: &filesToDelete,
		)
		if compileVerificationIsEnabled {
			#expect(description == "probe middleReachesRenamesReader()\nString \"true true\"\n")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverriddenWrapperToTypeBuiltBeneathItsOwnSendableBuilder_whenTheTypeIsAlsoBuiltBeneathTheLabelBeingBuilt() async throws {
		// `Order`'s mock builds `Basket` beneath its own lazy `basket`, where the mock root's `order` override declares the
		// lazy `order` `Basket` receives only if available, and again beneath `Courier`'s lazy `order` being built, which
		// hides it. The two calls land on two variants of `Basket` that one function serves, inside `courierBuilder`'s
		// `@Sendable` closure: the function takes the wrapper, the mock root passes its own and the hidden call `nil`, as
		// 2.4.5's mock does, and no `@Sendable` closure captures the wrapper.
		let fixture = [
			"""
			@Instantiable(isRoot: true)
			public final class Shop: Instantiable, @unchecked Sendable {
			    public init(orderBuilder: Instantiator<Order>, shelf: Shelf, basket: LazilyInstantiated<Basket>) {
			        self.orderBuilder = orderBuilder
			        self.shelf = shelf
			        self.basket = basket
			    }
			    @Instantiated let orderBuilder: Instantiator<Order>
			    @Instantiated let shelf: Shelf
			    @Instantiated let basket: LazilyInstantiated<Basket>
			}
			""",
			"""
			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(orderBuilder: Instantiator<Order>?) {
			        self.orderBuilder = orderBuilder
			    }
			    @Received(onlyIfAvailable: true) let orderBuilder: Instantiator<Order>?
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Order: Instantiable, @unchecked Sendable {
			    public init(basket: LazilyInstantiated<Basket>) {
			        self.basket = basket
			    }
			    @Instantiated let basket: LazilyInstantiated<Basket>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Basket: Instantiable, @unchecked Sendable {
			    public init(courierBuilder: SendableInstantiator<Courier>, order: LazilyInstantiated<Order>?) {
			        self.courierBuilder = courierBuilder
			        self.order = order
			    }
			    @Instantiated let courierBuilder: SendableInstantiator<Courier>
			    @Received(onlyIfAvailable: true) let order: LazilyInstantiated<Order>?
			}
			""",
			"""
			@Instantiable
			public final class Courier: Instantiable, @unchecked Sendable {
			    public init(order: LazilyInstantiated<Order>, basket: Basket?) {
			        self.order = order
			        self.basket = basket
			    }
			    @Instantiated let order: LazilyInstantiated<Order>
			    @Received(onlyIfAvailable: true) let basket: Basket?
			}
			""",
			"""
			public func orderReachesBaskets() -> String {
			    let given = Order.mock()
			    let order = Order.mock(safeDIOverrides: .init(order: given))
			    let basket = order.basket.instance
			    let beneathOverride = basket.order?.instance === given
			    let beneathCourier = basket.courierBuilder.instantiate().order.instance.basket.instance.order == nil
			    return "\\(beneathOverride) \\(beneathCourier)"
			}
			""",
		]
		// The world's capture fold (`WorldCaptureFold`) finds a capture of the override inside `courierBuilder`'s function,
		// which the tree's check clears: the fold does not see `Courier`'s `order` being built hide the override. The fold
		// is the side that is wrong, as this test's compile of the mock and its probe show: no `@Sendable` function captures
		// the wrapper, as 2.4.5's mock captures none. The oracle records the same issue before this mock was fixed. The
		// fold's fix deletes this known issue, which fails once the oracle no longer records it.
		var outputFilesToDelete = [URL]()
		var recordedOutput: TestOutput?
		try await withKnownIssue("The world's capture fold finds a capture the tree's check clears") {
			recordedOutput = try await executeSafeDIToolTest(
				swiftFileContent: fixture,
				buildSwiftOutputDirectory: true,
				filesToDelete: &outputFilesToDelete,
			)
		} matching: { issue in
			issue.comments.contains { $0.rawValue == "The fold clears the Sendable capture check of the mock of Order, whose world finds a capture" }
		}
		filesToDelete += outputFilesToDelete
		let output = try #require(recordedOutput)
		#expect(output.mockFiles["Order+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Order {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            basket: Basket.SafeDIMockConfiguration = .init(),
		            order: Order? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                basket: basket
		            )
		            self.order = order
		        }

		        var basket: Basket.SafeDIMockConfiguration { __safeDI_storage.basket }
		        let order: Order?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                basket: Basket.SafeDIMockConfiguration
		            ) {
		                self.basket = basket
		            }

		            let basket: Basket.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Order {
		        let order: Order? = safeDIOverrides.order
		        let order_lazilyInstantiated = order.map { instance in LazilyInstantiated<Order> { instance } }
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
		        @Sendable nonisolated func __safeDI_basket(order_lazilyInstantiated: LazilyInstantiated<Order>?, __safeDI_entered: __safeDI_Entered<Basket.SafeDIMockConfiguration>) -> Basket {
		            let courierBuilder = SendableInstantiator<Courier> { __safeDI_courierBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.courierBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(courierBuilder, order_lazilyInstantiated) } else { Basket(courierBuilder: courierBuilder, order: order_lazilyInstantiated) }
		        }
		        @Sendable nonisolated func __safeDI_courierBuilder(__safeDI_entered: __safeDI_Entered<Courier.SafeDIMockConfiguration>) -> Courier {
		            let order = LazilyInstantiated<Order> { __safeDI_order(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.order)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(order, nil) } else { Courier(order: order, basket: nil) }
		        }
		        @Sendable nonisolated func __safeDI_order(__safeDI_entered: __safeDI_Entered<Order.SafeDIMockConfiguration>) -> Order {
		            let basket = LazilyInstantiated<Basket> {
		                __safeDI_basket(order_lazilyInstantiated: nil, __safeDI_entered: __safeDI_entered.entering(0, Basket.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(basket) } else { Order(basket: basket) }
		        }
		        let basket = LazilyInstantiated<Basket> {
		            __safeDI_basket(order_lazilyInstantiated: order_lazilyInstantiated, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.basket))
		        }
		        return Order(basket: basket)
		    }
		}
		#endif

		#if DEBUG
		extension Order {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (LazilyInstantiated<Basket>) -> Order)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (LazilyInstantiated<Basket>) -> Order)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (LazilyInstantiated<Basket>) -> Order)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (LazilyInstantiated<Basket>) -> Order)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Order+SafeDIMock.swift"] ?? "")")
		let fixtureFiles = Dictionary(uniqueKeysWithValues: fixture.enumerated().map { ("File\($0.offset).swift", $0.element) })
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("orderReachesBaskets()")],
			filesToDelete: &filesToDelete,
		)
		if compileVerificationIsEnabled {
			#expect(description == "probe orderReachesBaskets()\nString \"true true\"\n")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A ring of `count` screens, each of which receives `context` only if available and builds the next, the last
	/// building `Screen0`; and `Root`, which generates its mock, and builds the first and the last screen.
	private static func ring(of count: Int) -> [String] {
		let screens = (0..<count).map { index in
			let next = (index + 1) % count
			return """
			@Instantiable
			public final class Screen\(index): Instantiable {
			    public init(context: Context?, screen\(next)Builder: Instantiator<Screen\(next)>) {
			        self.context = context
			        self.screen\(next)Builder = screen\(next)Builder
			    }
			    @Received(onlyIfAvailable: true) let context: Context?
			    @Instantiated let screen\(next)Builder: Instantiator<Screen\(next)>
			}
			"""
		}
		return screens + [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(firstBuilder: Instantiator<Screen0>, lastBuilder: Instantiator<Screen\(count - 1)>) {
			        self.firstBuilder = firstBuilder
			        self.lastBuilder = lastBuilder
			    }
			    @Instantiated let firstBuilder: Instantiator<Screen0>
			    @Instantiated let lastBuilder: Instantiator<Screen\(count - 1)>
			}
			""",
			"""
			@Instantiable
			public final class Context: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	/// `Root`'s mock of the ring of `count` screens: one function per screen, each passing `context` on, the first named
	/// after the root's `firstBuilder`, and the last two entering the ring's slot of their screen's type by its nearest.
	private static func ringRootMock(of count: Int) -> String {
		let last = count - 1
		func functionName(of index: Int) -> String {
			index == 0 ? "__safeDI_firstBuilder" : "__safeDI_screen\(index)Builder"
		}
		let functions = (0..<count).map { index in
			let next = (index + 1) % count
			let configuration = next == 0 ? "Screen0.SafeDIMockConfiguration()" : "__safeDI_entered.configuration.screen\(next)Builder"
			let nearestOfType = index >= count - 2 ? ", nearestOfType: true" : ""
			return """
			        func \(functionName(of: index))(__safeDI_entered: __safeDI_Entered<Screen\(index).SafeDIMockConfiguration>) -> Screen\(index) {
			            let screen\(next)Builder = Instantiator<Screen\(next)> { \(functionName(of: next))(__safeDI_entered: __safeDI_entered.entering(\(index), \(configuration)\(nearestOfType))) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(context, screen\(next)Builder) } else { Screen\(index)(context: context, screen\(next)Builder: screen\(next)Builder) }
			        }
			"""
		}
		return generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            firstBuilder: Screen0.SafeDIMockConfiguration = .init(),
		            lastBuilder: Screen\(last).SafeDIMockConfiguration = .init(),
		            context: Context? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                firstBuilder: firstBuilder,
		                lastBuilder: lastBuilder
		            )
		            self.context = context
		        }

		        var firstBuilder: Screen0.SafeDIMockConfiguration { __safeDI_storage.firstBuilder }
		        var lastBuilder: Screen\(last).SafeDIMockConfiguration { __safeDI_storage.lastBuilder }
		        let context: Context?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                firstBuilder: Screen0.SafeDIMockConfiguration,
		                lastBuilder: Screen\(last).SafeDIMockConfiguration
		            ) {
		                self.firstBuilder = firstBuilder
		                self.lastBuilder = lastBuilder
		            }

		            let firstBuilder: Screen0.SafeDIMockConfiguration
		            let lastBuilder: Screen\(last).SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let context: Context? = safeDIOverrides.context
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		\(functions.joined(separator: "\n"))
		        let firstBuilder = Instantiator<Screen0> { __safeDI_firstBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.firstBuilder)) }
		        let lastBuilder = Instantiator<Screen\(last)> { \(functionName(of: last))(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.lastBuilder)) }
		        return Root(firstBuilder: firstBuilder, lastBuilder: lastBuilder)
		    }
		}
		#endif
		"""
	}

	/// The screens: `Screen0`, which generates its mock, opens `Screen5`, which declares `context`, and `Screen7`; the
	/// screens beneath open one another, and `Screen6` receives `context` with `screen6ReceivesContext`.
	private static func screens(screen6ReceivesContext: String) -> [String] {
		[
			screen("Screen0", attributes: "(generateMock: true)", "@Instantiated let screen5Builder: Instantiator<Screen5>", "@Instantiated let screen7Builder: Instantiator<Screen7>"),
			screen("Screen2", "@Instantiated let screen6Builder: Instantiator<Screen6>"),
			screen("Screen3", "@Instantiated let screen6Builder: Instantiator<Screen6>"),
			screen("Screen4", "@Instantiated let screen2Builder: Instantiator<Screen2>", "@Instantiated let screen7Builder: Instantiator<Screen7>"),
			screen("Screen5", "@Instantiated let context: Context", "@Instantiated let screen3Builder: Instantiator<Screen3>"),
			screen("Screen6", screen6ReceivesContext, "@Instantiated let screen4Builder: Instantiator<Screen4>"),
			screen("Screen7", "@Instantiated let screen0Builder: Instantiator<Screen0>", "@Instantiated let screen4Builder: Instantiator<Screen4>"),
			"""
			@Instantiable
			public final class Context: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	/// A screen declaring `declarations`, each `<attribute> let <label>: <type>`, with an initializer that takes them all.
	private static func screen(_ name: String, attributes: String = "", _ declarations: String...) -> String {
		let parsed = declarations.map { declaration in
			let afterLet = declaration.components(separatedBy: " let ")[1]
			let parts = afterLet.components(separatedBy: ": ")
			return (label: parts[0], type: parts[1])
		}
		var lines = ["@Instantiable\(attributes)", "public final class \(name): Instantiable {"]
		lines.append("    public init(" + parsed.map { "\($0.label): \($0.type)" }.joined(separator: ", ") + ") {")
		lines += parsed.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += declarations.map { "    \($0)" }
		lines.append("}")
		return lines.joined(separator: "\n")
	}
}
