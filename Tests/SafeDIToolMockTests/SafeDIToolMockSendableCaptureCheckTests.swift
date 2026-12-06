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

/// A mock root's world finds a capture of a wrapper that is not `Sendable` by a `@Sendable` function (`WorldCaptureFold`),
/// resolving each receive by label and type in the order generated code looks declarations up, and reports it as the
/// error. These tests pin what the world finds for the shapes where a lookup by spelling, by label alone, or before
/// promotion is final would answer otherwise; the executors' oracle (`MockRootTreeChecksOracle`) holds every other test
/// to the module's fold clearing no capture the world finds.
struct SafeDIToolMockSendableCaptureCheckTests: ~Copyable {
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

	@Test(.mocksByTheWalk)
	mutating func mock_findsNoCaptureOfForwardedValue_whenRootAlsoPromotesLazyWrapperOfItsLabelWhoseTypeSortsEitherSide() async {
		// Each root forwards `value` and promotes a `LazilyInstantiated` of the same label and type for the panel it
		// receives; the worker built in a `@Sendable` function reads the forwarded value, which the tree looks up first,
		// whichever way the type's name sorts against the wrapper's.
		let findings = await sendableCaptureFindingByRoot(of: ["Zeta", "Alpha"].flatMap(Self.forwardedValueBesideLazyWrapper(of:)))
		#expect(findings == [
			"ZetaRoot": SendableCaptureFinding(world: false),
			"AlphaRoot": SendableCaptureFinding(world: false),
		])
	}

	@Test
	mutating func mock_findsNoCapture_whenRootPromotesTwoLazyWrapperKindsOfOneLabelAndSendableFunctionReadsTheInstance() async {
		// The root promotes the `LazilyInstantiated` its panel receives before the `SendableLazilyInstantiated` its gauge
		// receives, and the worker built in a `@Sendable` function reads the instance through the second, which captures
		// nothing that is not `Sendable`. The panel instantiates an `Engine` nothing fulfills, whose name reads which path
		// reached it, so the world refuses the root's names (`MockTreeNamesFromWorld.Refusal.twin`) and the root keeps the tree
		// whose captures the check compares.
		let findings = await sendableCaptureFindingByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(panel: Panel, gauge: Gauge, workerBuilder: SendableInstantiator<Worker>) {
			        self.panel = panel
			        self.gauge = gauge
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let panel: Panel
			    @Instantiated let gauge: Gauge
			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
			"""
			public final class Engine {}
			""",
			"""
			@Instantiable
			public final class Gauge: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: SendableLazilyInstantiated<Token>
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable {
			    public init(engine: Engine, token: LazilyInstantiated<Token>) {
			        self.engine = engine
			        self.token = token
			    }

			    @Instantiated let engine: Engine
			    @Received let token: LazilyInstantiated<Token>
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable, Sendable {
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
		])
		#expect(findings == ["Screen": SendableCaptureFinding(world: false)])
	}

	@Test
	mutating func mock_passesNilToReceiveOfWrapper_whenSendableFunctionReceivesWrapperOnlyIfAvailableThatRequiredReceivePins() async throws {
		// `Leaf`'s required receive of `token` pins its declaration to the value, which `Worker`'s receive of an
		// `Instantiator` only if available cannot read: the tree passes it `nil`, and captures nothing. The world does not
		// judge pins (`DeclarationsAnsweringReads`), so it finds a capture here and keeps the tree, which the oracle counts.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(workerBuilder: SendableInstantiator<Worker>) {
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable {
			    public init(token: Instantiator<Token>?, leaf: Leaf) {
			        self.token = token
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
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
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == ["Screen+SafeDIMock.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            workerBuilder: Worker.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                workerBuilder: workerBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var workerBuilder: Worker.SafeDIMockConfiguration { __safeDI_storage.workerBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                workerBuilder: Worker.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.workerBuilder = workerBuilder
		            }

		            let token: (() -> Token)?
		            let workerBuilder: Worker.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let __safeDI_workerBuilder__overrides = safeDIOverrides.workerBuilder
		        @Sendable nonisolated func __safeDI_workerBuilder() -> Worker {
		            let leaf = if let safeDIBuilder = __safeDI_workerBuilder__overrides.leaf { safeDIBuilder(token) } else { Leaf(token: token) }
		            return if let safeDIBuilder = __safeDI_workerBuilder__overrides.safeDIBuilder { safeDIBuilder(nil, leaf) } else { Worker(token: nil, leaf: leaf) }
		        }
		        let workerBuilder = SendableInstantiator<Worker>(__safeDI_workerBuilder)
		        return Screen(workerBuilder: workerBuilder)
		    }
		}
		#endif
		"""])
	}

	@Test(.mocksByTheWalk)
	mutating func mock_findsNoCapture_whenAliasKeepingItsLabelInsideSendableFunctionAnswersChildBesideRootLazyWrapperOfAliasedType() async {
		// `Middle`'s alias keeps the label `token` and answers `Leaf`'s receive of the protocol; the wrapper of the protocol
		// the root promotes for the gauge it receives answers nothing beneath the call, since `Middle` reads the concrete
		// type from above.
		let findings = await sendableCaptureFindingByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(gauge: Gauge, middleBuilder: SendableInstantiator<Middle>) {
			        self.gauge = gauge
			        self.middleBuilder = middleBuilder
			    }

			    @Received let gauge: Gauge
			    @Instantiated let middleBuilder: SendableInstantiator<Middle>
			}
			""",
			"""
			@Instantiable
			public final class Gauge: Instantiable {
			    public init(token: LazilyInstantiated<TokenProtocol>) {
			        self.token = token
			    }

			    @Received let token: LazilyInstantiated<TokenProtocol>
			}
			""",
			"""
			@Instantiable
			public final class Middle: Instantiable, Sendable {
			    public init(token: TokenProtocol, leaf: Leaf) {
			        self.token = token
			        self.leaf = leaf
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self) let token: TokenProtocol
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(token: TokenProtocol) {
			        self.token = token
			    }

			    @Received let token: TokenProtocol
			}
			""",
			"""
			public protocol TokenProtocol: Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [TokenProtocol.self])
			public final class Token: Instantiable, TokenProtocol {
			    public init() {}
			}
			""",
		])
		#expect(findings == ["Screen": SendableCaptureFinding(world: false)])
	}

	@Test(.mocksByTheWalk)
	mutating func mock_findsNoCapture_whenWrapperOnlyPublicMockCallReceivesInsideSendableFunctionIsLeftOutOfMock() async throws {
		// Only `Cache`'s public mock receives `filter`, inside the `@Sendable` builder of `Wrapper`: promotion leaves it out of
		// what the internal mock binds, so the call passes `nil` and nothing is captured.
		let modules = [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Cache.swift": """
			import SafeDI

			@Instantiable
			public final class Filter: Instantiable {
			    public init() {}
			}

			@Instantiable
			package struct TokenCache: Instantiable {
			    package init(filter: Instantiator<Filter>?) {
			        self.filter = filter
			    }

			    @Received(onlyIfAvailable: true) let filter: Instantiator<Filter>?
			}

			@Instantiable(generateMock: .public)
			public struct Cache: Instantiable {
			    package init(tokenCache: TokenCache) {
			        self.tokenCache = tokenCache
			    }

			    @Instantiated let tokenCache: TokenCache
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["Screen.swift": """
			import Core
			import SafeDI

			@Instantiable
			public struct Wrapper: Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Instantiated let cache: Cache
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(wrapperBuilder: SendableInstantiator<Wrapper>) {
			        self.wrapperBuilder = wrapperBuilder
			    }

			    @Instantiated let wrapperBuilder: SendableInstantiator<Wrapper>
			}
			"""], dependencies: ["Core"]),
		]
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		_ = try await Self.comparingFold(handingTo: continuation) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		let findings = await Self.lastFindingByRoot(of: comparisons)
		#expect(findings == ["Screen": SendableCaptureFinding(world: false), "Cache": SendableCaptureFinding(world: false)])
	}

	@Test
	mutating func mock_findsNoCapture_whenCycleEnteredAtTwoTypesClosesOnMemberMetBetweenThem() async throws {
		// `Screen`'s mock enters the cycle of `Sheet`, `Panel` and `Screen` at two places: `sheetBuilder` and `sheet`. A path
		// that enters at `sheet` meets `sheetBuilder` for the first time inside `Panel`'s `screenBuilder`, and its `Sheet`
		// closes on `Panel`'s `@Sendable` function, which is no place a path enters the cycle at. So the `Screen` that
		// `screenBuilder` builds is never built again, and its function, which reads the `lazyToken` `Panel` declares, is
		// not `@Sendable`: nothing is captured. The fold closes the cycle there too (`CycleHeads`).
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(sheetBuilder: SendableErasedInstantiator<(), AnySheet>, sheet: Sheet, lazyToken: LazilyInstantiated<AnyToken>?) {
			        self.sheetBuilder = sheetBuilder
			        self.sheet = sheet
			        self.lazyToken = lazyToken
			    }

			    @Instantiated(fulfilledByType: "Sheet", erasedToConcreteExistential: true) let sheetBuilder: SendableErasedInstantiator<(), AnySheet>
			    @Instantiated let sheet: Sheet
			    @Received(onlyIfAvailable: true) let lazyToken: LazilyInstantiated<AnyToken>?
			}
			""",
			"""
			@Instantiable
			public final class Sheet: Instantiable, @unchecked Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }

			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}
			""",
			"""
			public final class AnySheet: Sendable {
			    public init(_ value: Sheet) {
			        self.value = value
			    }

			    public let value: Sheet
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			    public init(lazyToken: LazilyInstantiated<AnyToken>, screenBuilder: Instantiator<Screen>) {
			        self.lazyToken = lazyToken
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated(fulfilledByType: "Token", erasedToConcreteExistential: true) let lazyToken: LazilyInstantiated<AnyToken>
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable, @unchecked Sendable {
			    public init() {}
			}
			""",
			"""
			public final class AnyToken: Sendable {
			    public init(_ value: Token) {
			        self.value = value
			    }

			    public let value: Token
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == ["Screen+SafeDIMock.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            sheetBuilder: Sheet.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init(),
		            lazyToken: AnyToken? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sheetBuilder: sheetBuilder,
		                sheet: sheet
		            )
		            self.lazyToken = lazyToken
		        }

		        var sheetBuilder: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheetBuilder }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }
		        let lazyToken: AnyToken?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                sheetBuilder: Sheet.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration
		            ) {
		                self.sheetBuilder = sheetBuilder
		                self.sheet = sheet
		            }

		            let sheetBuilder: Sheet.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let lazyToken: AnyToken? = safeDIOverrides.lazyToken
		        let lazyToken_lazilyInstantiated = lazyToken.map { instance in LazilyInstantiated<AnyToken> { instance } }
		        let __safeDI_sheetBuilder__overrides = safeDIOverrides.sheetBuilder
		        @Sendable nonisolated func __safeDI_sheetBuilder() -> AnySheet {
		            @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                func __safeDI_lazyToken() -> AnyToken {
		                    AnyToken(Token())
		                }
		                let lazyToken = LazilyInstantiated<AnyToken>(__safeDI_lazyToken)
		                func __safeDI_screenBuilder() -> Screen {
		                    let sheetBuilder = SendableErasedInstantiator<(), AnySheet>(__safeDI_sheetBuilder)
		                    func __safeDI_sheet() -> Sheet {
		                        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                        return if let safeDIBuilder = __safeDI_sheetBuilder__overrides.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Sheet(panelBuilder: panelBuilder) }
		                    }
		                    let sheet: Sheet = __safeDI_sheet()
		                    return Screen(sheetBuilder: sheetBuilder, sheet: sheet, lazyToken: lazyToken)
		                }
		                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                return Panel(lazyToken: lazyToken, screenBuilder: screenBuilder)
		            }
		            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		            return if let safeDIBuilder = __safeDI_sheetBuilder__overrides.safeDIBuilder { AnySheet(safeDIBuilder(panelBuilder)) } else { AnySheet(Sheet(panelBuilder: panelBuilder)) }
		        }
		        let sheetBuilder = SendableErasedInstantiator<(), AnySheet>(__safeDI_sheetBuilder)
		        let __safeDI_sheet__overrides = safeDIOverrides.sheet
		        @Sendable nonisolated func __safeDI_sheet() -> Sheet {
		            @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                func __safeDI_lazyToken() -> AnyToken {
		                    AnyToken(Token())
		                }
		                let lazyToken = LazilyInstantiated<AnyToken>(__safeDI_lazyToken)
		                func __safeDI_screenBuilder() -> Screen {
		                    @Sendable nonisolated func __safeDI_sheetBuilder() -> AnySheet {
		                        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                        return if let safeDIBuilder = __safeDI_sheet__overrides.safeDIBuilder { AnySheet(safeDIBuilder(panelBuilder)) } else { AnySheet(Sheet(panelBuilder: panelBuilder)) }
		                    }
		                    let sheetBuilder = SendableErasedInstantiator<(), AnySheet>(__safeDI_sheetBuilder)
		                    let sheet: Sheet = __safeDI_sheet()
		                    return Screen(sheetBuilder: sheetBuilder, sheet: sheet, lazyToken: lazyToken)
		                }
		                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		                return Panel(lazyToken: lazyToken, screenBuilder: screenBuilder)
		            }
		            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		            return if let safeDIBuilder = __safeDI_sheet__overrides.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Sheet(panelBuilder: panelBuilder) }
		        }
		        let sheet: Sheet = __safeDI_sheet()
		        return Screen(sheetBuilder: sheetBuilder, sheet: sheet, lazyToken: lazyToken_lazilyInstantiated)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            sheetBuilder: Sheet.SafeDIMockConfiguration = .init(),
		            sheet: Sheet.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnySheet>, Sheet, LazilyInstantiated<AnyToken>?) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sheetBuilder: sheetBuilder,
		                sheet: sheet,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var sheetBuilder: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheetBuilder }
		        var sheet: Sheet.SafeDIMockConfiguration { __safeDI_storage.sheet }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnySheet>, Sheet, LazilyInstantiated<AnyToken>?) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                sheetBuilder: Sheet.SafeDIMockConfiguration,
		                sheet: Sheet.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnySheet>, Sheet, LazilyInstantiated<AnyToken>?) -> Screen)?
		            ) {
		                self.sheetBuilder = sheetBuilder
		                self.sheet = sheet
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let sheetBuilder: Sheet.SafeDIMockConfiguration
		            let sheet: Sheet.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnySheet>, Sheet, LazilyInstantiated<AnyToken>?) -> Screen)?
		        }
		    }
		}
		#endif
		"""])
	}

	// MARK: Private

	private struct SendableCaptureFinding: Equatable {
		let world: Bool?
	}

	private var filesToDelete: [URL]

	/// Runs `body` with every mock root's world answers handed to `continuation` (`MockRootTreeChecksObservation`).
	private static func comparingFold<Result>(handingTo continuation: AsyncStream<MockRootWorldAnswersFoldComparison>.Continuation, _ body: () async throws -> Result) async rethrows -> Result {
		try await MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { _ in }) {
			try await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body()
			}
		}
	}

	/// What each mock root's world last found of a `Sendable` capture, by mocked type: a root asked again decides by its
	/// last answer.
	private static func lastFindingByRoot(of comparisons: AsyncStream<MockRootWorldAnswersFoldComparison>) async -> [String: SendableCaptureFinding] {
		var findings = [String: SendableCaptureFinding]()
		for await comparison in comparisons {
			findings[comparison.root] = SendableCaptureFinding(world: comparison.sendableCapture.worldFinds)
		}
		return findings
	}

	/// What each mock root's world finds of a `Sendable` capture, by mocked type, of a run over `swiftFileContent`, which
	/// reports an error exactly where `expectsError`.
	private mutating func sendableCaptureFindingByRoot(of swiftFileContent: [String], expectsError: Bool = false) async -> [String: SendableCaptureFinding] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		do {
			_ = try await Self.comparingFold(handingTo: continuation) {
				try await executeSafeDIToolTest(
					swiftFileContent: swiftFileContent,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
			#expect(!expectsError)
		} catch {
			// The world reports the capture it finds as the error.
			#expect(expectsError, "\(error)")
		}
		continuation.finish()
		return await Self.lastFindingByRoot(of: comparisons)
	}

	/// A mock root named for `type` that forwards a value of it and receives a panel, which production builds above it and
	/// whose `LazilyInstantiated` of the same label the mock promotes beside the value, and a worker built in a `@Sendable`
	/// function that reads the value.
	private static func forwardedValueBesideLazyWrapper(of type: String) -> [String] {
		[
			"""
			@Instantiable(generateMock: true)
			public final class \(type)Root: Instantiable {
			    public init(value: \(type), panel: \(type)Panel, workerBuilder: SendableInstantiator<\(type)Worker>) {
			        self.value = value
			        self.panel = panel
			        self.workerBuilder = workerBuilder
			    }

			    @Forwarded let value: \(type)
			    @Received let panel: \(type)Panel
			    @Instantiated let workerBuilder: SendableInstantiator<\(type)Worker>
			}
			""",
			"""
			@Instantiable
			public final class \(type)Panel: Instantiable {
			    public init(value: LazilyInstantiated<\(type)>) {
			        self.value = value
			    }

			    @Received let value: LazilyInstantiated<\(type)>
			}
			""",
			"""
			@Instantiable
			public final class \(type)Worker: Instantiable, Sendable {
			    public init(value: \(type)) {
			        self.value = value
			    }

			    @Received let value: \(type)
			}
			""",
			"""
			@Instantiable
			public final class \(type): Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
	}
}
