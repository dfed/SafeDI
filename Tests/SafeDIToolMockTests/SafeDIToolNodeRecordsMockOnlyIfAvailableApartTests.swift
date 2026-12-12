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

/// An internal mock root one of whose variants is called where the calls answer a receive only if available apart: a
/// required receive, the mocked type’s own or one on a cycle, pins the label at some calls (`OnlyIfAvailableAnswers`),
/// and the variant reads the mock root’s override, named apart in its own form or its optional
/// (`NodeRecords+MockNamesApart.swift`), at the others; or a rename only if available reads a label its calls answer
/// apart. Each shape is laid out from its world’s node records, and its
/// values equal those the mock’s walk builds, which writes what 2.4.5 writes.
struct SafeDIToolNodeRecordsMockOnlyIfAvailableApartTests: ~Copyable {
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

	/// `Card` receives `pane` only if available and builds its own `cardBuilder` and a `feedBuilder` whose `Feed` builds
	/// `Panel`, which builds `Pane`, which builds a `cardBuilder` of its own while `Pane` is still being built. `Card`’s one
	/// function, laid out from the per-type plan of the cycle, takes `pane` from its calls: the mock root’s call and
	/// `Card`’s own pass the `pane` they see, the mock’s override and `Card`’s own, and `Pane`’s passes `nil`, as 2.4.5
	/// builds it, where the layout before passed `nil` at every call.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideOfReceiveOnlyIfAvailable_whenMockRootsBuilderBuildsTypeOnCycleBuiltTwoWays() async throws {
		let files = ["Fixture.swift": Self.overrideReadByBuilderOnCycleBuiltTwoWays]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Card {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feedBuilder: Feed.SafeDIMockConfiguration = .init(),
		            cardBuilder: Card.SafeDIMockConfiguration = .init(),
		            pane: Pane? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feedBuilder: feedBuilder,
		                cardBuilder: cardBuilder
		            )
		            self.pane = pane
		        }

		        var feedBuilder: Feed.SafeDIMockConfiguration { __safeDI_storage.feedBuilder }
		        var cardBuilder: Card.SafeDIMockConfiguration { __safeDI_storage.cardBuilder }
		        let pane: Pane?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feedBuilder: Feed.SafeDIMockConfiguration,
		                cardBuilder: Card.SafeDIMockConfiguration
		            ) {
		                self.feedBuilder = feedBuilder
		                self.cardBuilder = cardBuilder
		            }

		            let feedBuilder: Feed.SafeDIMockConfiguration
		            let cardBuilder: Card.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Card {
		        let pane: Pane? = safeDIOverrides.pane
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.panel))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panel) } else { Feed(panel: panel) }
		        }
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.pane))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pane) } else { Panel(pane: pane) }
		        }
		        func __safeDI_pane(__safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(pane: nil, __safeDI_entered: __safeDI_entered.entering(3, Card.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cardBuilder) } else { Pane(cardBuilder: cardBuilder) }
		        }
		        func __safeDI_cardBuilder(pane: Pane?, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.feedBuilder)) }
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(pane: pane, __safeDI_entered: __safeDI_entered.entering(3, Card.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, cardBuilder, pane) } else { Card(feedBuilder: feedBuilder, cardBuilder: cardBuilder, pane: pane) }
		        }
		        let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.feedBuilder)) }
		        let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(pane: pane, __safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.cardBuilder)) }
		        return Card(feedBuilder: feedBuilder, cardBuilder: cardBuilder, pane: pane)
		    }
		}
		#endif

		#if DEBUG
		extension Card {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            feedBuilder: Feed.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Feed>, Instantiator<Card>, Pane?) -> Card)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feedBuilder: feedBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var feedBuilder: Feed.SafeDIMockConfiguration { __safeDI_storage.feedBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Feed>, Instantiator<Card>, Pane?) -> Card)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feedBuilder: Feed.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Feed>, Instantiator<Card>, Pane?) -> Card)?
		            ) {
		                self.feedBuilder = feedBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let feedBuilder: Feed.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Feed>, Instantiator<Card>, Pane?) -> Card)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		            }

		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.pane))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pane) } else { Panel(pane: pane) }
		        }
		        func __safeDI_pane(__safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(__safeDI_entered: __safeDI_entered.entering(2, Card.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cardBuilder) } else { Pane(cardBuilder: cardBuilder) }
		        }
		        func __safeDI_cardBuilder(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.feedBuilder)) }
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(__safeDI_entered: __safeDI_entered.entering(2, Card.SafeDIMockConfiguration())) }
		            return Card(feedBuilder: feedBuilder, cardBuilder: cardBuilder, pane: nil)
		        }
		        func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.panel))
		            return Feed(panel: panel)
		        }
		        let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.panel))
		        return Feed(panel: panel)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Feed)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Feed)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Feed)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Feed)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Pane {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cardBuilder: Card.SafeDIMockConfiguration = .init(),
		            pane: Pane? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cardBuilder: cardBuilder
		            )
		            self.pane = pane
		        }

		        var cardBuilder: Card.SafeDIMockConfiguration { __safeDI_storage.cardBuilder }
		        let pane: Pane?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cardBuilder: Card.SafeDIMockConfiguration
		            ) {
		                self.cardBuilder = cardBuilder
		            }

		            let cardBuilder: Card.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Pane {
		        let pane: Pane? = safeDIOverrides.pane
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_cardBuilder(pane: Pane?, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.feedBuilder)) }
		            let cardBuilder = Instantiator<Card> {
		                __safeDI_cardBuilder(pane: pane, __safeDI_entered: __safeDI_entered.entering(0, Card.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, cardBuilder, pane) } else { Card(feedBuilder: feedBuilder, cardBuilder: cardBuilder, pane: pane) }
		        }
		        func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.panel))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panel) } else { Feed(panel: panel) }
		        }
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.pane))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pane) } else { Panel(pane: pane) }
		        }
		        func __safeDI_pane(__safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let cardBuilder = Instantiator<Card> {
		                __safeDI_cardBuilder(pane: nil, __safeDI_entered: __safeDI_entered.entering(0, Card.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cardBuilder) } else { Pane(cardBuilder: cardBuilder) }
		        }
		        let cardBuilder = Instantiator<Card> {
		            __safeDI_cardBuilder(pane: pane, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.cardBuilder))
		        }
		        return Pane(cardBuilder: cardBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Pane {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<Card>) -> Pane)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Card>) -> Pane)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<Card>) -> Pane)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<Card>) -> Pane)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pane: Pane.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pane: pane
		            )
		        }

		        var pane: Pane.SafeDIMockConfiguration { __safeDI_storage.pane }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pane: Pane.SafeDIMockConfiguration
		            ) {
		                self.pane = pane
		            }

		            let pane: Pane.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_pane(__safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(__safeDI_entered: __safeDI_entered.entering(1, Card.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cardBuilder) } else { Pane(cardBuilder: cardBuilder) }
		        }
		        func __safeDI_cardBuilder(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let feedBuilder = Instantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.feedBuilder)) }
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(__safeDI_entered: __safeDI_entered.entering(1, Card.SafeDIMockConfiguration())) }
		            return Card(feedBuilder: feedBuilder, cardBuilder: cardBuilder, pane: nil)
		        }
		        func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>) -> Feed {
		            let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.panel))
		            return Feed(panel: panel)
		        }
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.pane))
		            return Panel(pane: pane)
		        }
		        let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.pane))
		        return Panel(pane: pane)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            pane: Pane.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Pane) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pane: pane,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var pane: Pane.SafeDIMockConfiguration { __safeDI_storage.pane }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Pane) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pane: Pane.SafeDIMockConfiguration,
		                safeDIBuilder: ((Pane) -> Panel)?
		            ) {
		                self.pane = pane
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let pane: Pane.SafeDIMockConfiguration
		            let safeDIBuilder: ((Pane) -> Panel)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("{ let pane = Pane.mock(); return Card.mock(safeDIOverrides: .init(pane: pane)).cardBuilder.instantiate().pane === pane }()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe { let pane = Pane.mock(); return Card.mock(safeDIOverrides: .init(pane: pane)).cardBuilder.instantiate().pane === pane }()
		Bool true

		""")
	}

	/// `Hub`’s mock takes `token` as an override, which its builder `Reader` receives only if available as a
	/// `LazilyInstantiated<Token>?`, so `mock()` binds the override’s wrapper apart as `token_lazilyInstantiated`; `Reader`
	/// is also built beneath `Loop`, a member of a cycle that declares its own lazy `token`, whose call is `Reader`’s first.
	/// The mock root’s later call passes the wrapper it binds apart, as 2.4.5 does, where the layout before passed `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesWrapperMockRootBindsApart_whenRootsCallOfSharedFunctionIsNotItsFirst() async throws {
		let files = ["Fixture.swift": Self.rootsLaterCallReadsWrapperBoundApart]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Hub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            loopBuilder: Loop.SafeDIMockConfiguration = .init(),
		            readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)? = nil,
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                loopBuilder: loopBuilder,
		                readerBuilder: readerBuilder
		            )
		            self.token = token
		        }

		        var loopBuilder: Loop.SafeDIMockConfiguration { __safeDI_storage.loopBuilder }
		        var readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)? { __safeDI_storage.readerBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                loopBuilder: Loop.SafeDIMockConfiguration,
		                readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?
		            ) {
		                self.loopBuilder = loopBuilder
		                self.readerBuilder = readerBuilder
		            }

		            let loopBuilder: Loop.SafeDIMockConfiguration
		            let readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hub {
		        let token: Token? = safeDIOverrides.token
		        let token_lazilyInstantiated = token.map { instance in LazilyInstantiated<Token> { instance } }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<Loop.SafeDIMockConfiguration>) -> Loop {
		            let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(0, Loop.SafeDIMockConfiguration())) }
		            let token = LazilyInstantiated<Token> {
		                __safeDI_token(safeDIOverrides: __safeDI_entered.configuration.token)
		            }
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: token, loopBuilder: loopBuilder, safeDIOverrides: __safeDI_entered.configuration.readerBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(loopBuilder, readerBuilder, token) } else { Loop(loopBuilder: loopBuilder, readerBuilder: readerBuilder, token: token) }
		        }
		        func __safeDI_token(safeDIOverrides: (() -> Token)?) -> Token {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Token() }
		        }
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>?, loopBuilder: Instantiator<Loop>, safeDIOverrides: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token, loopBuilder) } else { Reader(token: token, loopBuilder: loopBuilder) }
		        }
		        let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.loopBuilder)) }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(token: token_lazilyInstantiated, loopBuilder: loopBuilder, safeDIOverrides: safeDIOverrides.readerBuilder)
		        }
		        return Hub(readerBuilder: readerBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Loop {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            loopBuilder: Loop.SafeDIMockConfiguration = .init(),
		            token: (() -> Token)? = nil,
		            readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                loopBuilder: loopBuilder,
		                token: token,
		                readerBuilder: readerBuilder
		            )
		        }

		        var loopBuilder: Loop.SafeDIMockConfiguration { __safeDI_storage.loopBuilder }
		        var token: (() -> Token)? { __safeDI_storage.token }
		        var readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)? { __safeDI_storage.readerBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                loopBuilder: Loop.SafeDIMockConfiguration,
		                token: (() -> Token)?,
		                readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?
		            ) {
		                self.loopBuilder = loopBuilder
		                self.token = token
		                self.readerBuilder = readerBuilder
		            }

		            let loopBuilder: Loop.SafeDIMockConfiguration
		            let token: (() -> Token)?
		            let readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Loop {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<Loop.SafeDIMockConfiguration>) -> Loop {
		            let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(0, Loop.SafeDIMockConfiguration())) }
		            let token = LazilyInstantiated<Token> {
		                __safeDI_token(safeDIOverrides: __safeDI_entered.configuration.token)
		            }
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: token, loopBuilder: loopBuilder, safeDIOverrides: __safeDI_entered.configuration.readerBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(loopBuilder, readerBuilder, token) } else { Loop(loopBuilder: loopBuilder, readerBuilder: readerBuilder, token: token) }
		        }
		        func __safeDI_token(safeDIOverrides: (() -> Token)?) -> Token {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Token() }
		        }
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>, loopBuilder: Instantiator<Loop>, safeDIOverrides: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token, loopBuilder) } else { Reader(token: token, loopBuilder: loopBuilder) }
		        }
		        let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.loopBuilder)) }
		        let token = LazilyInstantiated<Token> {
		            __safeDI_token(safeDIOverrides: safeDIOverrides.token)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(token: token, loopBuilder: loopBuilder, safeDIOverrides: safeDIOverrides.readerBuilder)
		        }
		        return Loop(loopBuilder: loopBuilder, readerBuilder: readerBuilder, token: token)
		    }
		}
		#endif

		#if DEBUG
		extension Loop {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)? = nil,
		            _ safeDIBuilder: ((Instantiator<Loop>, Instantiator<Reader>, LazilyInstantiated<Token>) -> Loop)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                readerBuilder: readerBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)? { __safeDI_storage.readerBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Loop>, Instantiator<Reader>, LazilyInstantiated<Token>) -> Loop)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?,
		                safeDIBuilder: ((Instantiator<Loop>, Instantiator<Reader>, LazilyInstantiated<Token>) -> Loop)?
		            ) {
		                self.token = token
		                self.readerBuilder = readerBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let readerBuilder: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?
		            let safeDIBuilder: ((Instantiator<Loop>, Instantiator<Reader>, LazilyInstantiated<Token>) -> Loop)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Reader {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            loopBuilder: Loop.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                loopBuilder: loopBuilder
		            )
		            self.token = token
		        }

		        var loopBuilder: Loop.SafeDIMockConfiguration { __safeDI_storage.loopBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                loopBuilder: Loop.SafeDIMockConfiguration
		            ) {
		                self.loopBuilder = loopBuilder
		            }

		            let loopBuilder: Loop.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Reader {
		        let token: Token? = safeDIOverrides.token
		        let token_lazilyInstantiated = token.map { instance in LazilyInstantiated<Token> { instance } }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<Loop.SafeDIMockConfiguration>) -> Loop {
		            let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(0, Loop.SafeDIMockConfiguration())) }
		            let token = LazilyInstantiated<Token> {
		                __safeDI_token(safeDIOverrides: __safeDI_entered.configuration.token)
		            }
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: token, loopBuilder: loopBuilder, safeDIOverrides: __safeDI_entered.configuration.readerBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(loopBuilder, readerBuilder, token) } else { Loop(loopBuilder: loopBuilder, readerBuilder: readerBuilder, token: token) }
		        }
		        func __safeDI_token(safeDIOverrides: (() -> Token)?) -> Token {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Token() }
		        }
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>, loopBuilder: Instantiator<Loop>, safeDIOverrides: ((LazilyInstantiated<Token>?, Instantiator<Loop>) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token, loopBuilder) } else { Reader(token: token, loopBuilder: loopBuilder) }
		        }
		        let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.loopBuilder)) }
		        return Reader(token: token_lazilyInstantiated, loopBuilder: loopBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("Hub.mock(safeDIOverrides: .init(token: Token())).readerBuilder.instantiate().token?.instance")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Hub.mock(safeDIOverrides: .init(token: Token())).readerBuilder.instantiate().token?.instance
		<1> Token

		""")
	}

	/// `Root` renames `v1: T6`, received only if available, to `xv1`, beside the `v1: X` its promoted `v2` receives, so
	/// `mock()` takes the override of `v1: T6` under the name apart `v1_T6`. The rename reads that override, as 2.4.5 does,
	/// where the layout before bound it to `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameToOverrideNamedApart_whenAnotherTypeHoldsRenamedLabelOnMockRootsLevel() async throws {
		let files = ["Fixture.swift": Self.renameOfOverrideNamedApartBesideValueOfLabel]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v1: (() -> X)? = nil,
		            v2: ((X) -> T6)? = nil,
		            v1_T6: T6? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v1: v1,
		                v2: v2
		            )
		            self.v1_T6 = v1_T6
		        }

		        var v1: (() -> X)? { __safeDI_storage.v1 }
		        var v2: ((X) -> T6)? { __safeDI_storage.v2 }
		        let v1_T6: T6?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v1: (() -> X)?,
		                v2: ((X) -> T6)?
		            ) {
		                self.v1 = v1
		                self.v2 = v2
		            }

		            let v1: (() -> X)?
		            let v2: ((X) -> T6)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v1_T6: T6? = safeDIOverrides.v1_T6
		        let xv1: T6? = v1_T6 // Declared as Root.xv1
		        let v1 = if let safeDIBuilder = safeDIOverrides.v1 { safeDIBuilder() } else { X() }
		        let v2 = if let safeDIBuilder = safeDIOverrides.v2 { safeDIBuilder(v1) } else { T6(v1: v1) }
		        return Root(v2: v2, xv1: xv1)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("{ let t6 = T6(v1: X()); return Root.mock(safeDIOverrides: .init(v1_T6: t6)).xv1 === t6 }()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe { let t6 = T6(v1: X()); return Root.mock(safeDIOverrides: .init(v1_T6: t6)).xv1 === t6 }()
		Bool true

		""")
	}

	/// `T4` and `T7` each instantiate `v2: (any Signal)?` only if available, which nothing fulfills, so `mock()` takes one
	/// override of it. `T7` is built beneath `T5`, which instantiates `v2: Instantiator<T6>`, hiding `mock()`'s binding of the
	/// label there, so `mock()` binds the override under a name apart, which each type binds its `v2` from, as 2.4.5 binds
	/// the override where each type declares it, where the layout before passed `T7` `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsOverrideUnderNameApart_whenTypeBetweenDeclaresLabelOfUnavailableDependencyAsAnotherType() async throws {
		let files = ["Fixture.swift": Self.unavailableDependencyBeneathAnotherDeclarationOfItsLabel]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            a: T4.SafeDIMockConfiguration = .init(),
		            v2: (any Signal)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                a: a
		            )
		            self.v2 = v2
		        }

		        var a: T4.SafeDIMockConfiguration { __safeDI_storage.a }
		        let v2: (any Signal)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                a: T4.SafeDIMockConfiguration
		            ) {
		                self.a = a
		            }

		            let a: T4.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v2_Signal: (any Signal)? = safeDIOverrides.v2
		        func __safeDI_b(safeDIOverrides: T5.SafeDIMockConfiguration) -> T5 {
		            let v2 = Instantiator<T6> {
		                __safeDI_v2(safeDIOverrides: safeDIOverrides.v2)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v2) } else { T5(v2: v2) }
		        }
		        func __safeDI_v2(safeDIOverrides: T6.SafeDIMockConfiguration) -> T6 {
		            let c: T7 = __safeDI_c(safeDIOverrides: safeDIOverrides.c)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(c) } else { T6(c: c) }
		        }
		        func __safeDI_c(safeDIOverrides: (((any Signal)?) -> T7)?) -> T7 {
		            let v2: (any Signal)? = v2_Signal
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(v2) } else { T7(v2: v2) }
		        }
		        func __safeDI_a(safeDIOverrides: T4.SafeDIMockConfiguration) -> T4 {
		            let b: T5 = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		            let v2: (any Signal)? = v2_Signal
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b, v2) } else { T4(b: b, v2: v2) }
		        }
		        let a: T4 = __safeDI_a(safeDIOverrides: safeDIOverrides.a)
		        return Root(a: a)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("{ let signal = Ping(); let root = Root.mock(safeDIOverrides: .init(v2: signal)); return (root.a.v2 === signal, root.a.b.v2.instantiate().c.v2 === signal) }()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe { let signal = Ping(); let root = Root.mock(safeDIOverrides: .init(v2: signal)); return (root.a.v2 === signal, root.a.b.v2.instantiate().c.v2 === signal) }()
		(Bool, Bool)
		  .0: Bool true
		  .1: Bool true

		""")
	}

	/// `T2`, on a cycle with `T4`, renames the instance of the lazy `v2` the mock root `T0` builds to `y2`, received only
	/// if available. `T2`'s function takes `v2` as an optional cycle parameter, `nil` at the mock root's call through its
	/// own `v2`, and the root's wrapper at the call beneath `T4`. The rename reads the instance through that optional, as
	/// 2.4.5 binds `nil` at the first call and the root's instance at the other, where the layout before read the optional's
	/// instance directly, which does not compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsInstanceThroughOptionalCycleParameter_whenRenameOfLazyWrapperIsOnCycle() async throws {
		let files = ["Fixture.swift": Self.renameOfLazyWrapperReadThroughOptionalCycleParameter]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension T0 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v2: T2.SafeDIMockConfiguration = .init(),
		            v4: T4.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v2: v2,
		                v4: v4
		            )
		        }

		        var v2: T2.SafeDIMockConfiguration { __safeDI_storage.v2 }
		        var v4: T4.SafeDIMockConfiguration { __safeDI_storage.v4 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v2: T2.SafeDIMockConfiguration,
		                v4: T4.SafeDIMockConfiguration
		            ) {
		                self.v2 = v2
		                self.v4 = v4
		            }

		            let v2: T2.SafeDIMockConfiguration
		            let v4: T4.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T0 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_v2(v2: LazilyInstantiated<T2>?, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
		            let y2: T2? = v2?.instance ?? nil // Declared as T2.y2
		            let v4Builder = Instantiator<T4> { __safeDI_v4Builder(v2: v2, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.v4Builder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(y2, v4Builder) } else { T2(y2: y2, v4Builder: v4Builder) }
		        }
		        func __safeDI_v4Builder(v2: LazilyInstantiated<T2>?, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let v2Builder = Instantiator<T2> {
		                __safeDI_v2(v2: v2, __safeDI_entered: __safeDI_entered.entering(1, T2.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(v2Builder) } else { T4(v2Builder: v2Builder) }
		        }
		        let v2 = LazilyInstantiated<T2> {
		            __safeDI_v2(v2: nil, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.v2))
		        }
		        let v4: T4 = __safeDI_v4Builder(v2: v2, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.v4))
		        return T0(v2: v2, v4: v4)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("T0.mock().v2.instance.y2 == nil"),
				DifferentialValueProbe("{ let t0 = T0.mock(); return t0.v4.v2Builder.instantiate().y2 === t0.v2.instance }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe T0.mock().v2.instance.y2 == nil
		Bool true
		probe { let t0 = T0.mock(); return t0.v4.v2Builder.instantiate().y2 === t0.v2.instance }()
		Bool true

		""")
	}

	/// `G` builds `a: A` before its lazy `x` and `a2: A` after it, and `A` renames `x`'s instance to `y`, received only if
	/// available. The one function of `A` takes `x` as an optional parameter, `nil` at `a`'s call and `x` at `a2`'s, with no
	/// cycle. The rename reads the instance through that optional, as 2.4.5 binds `nil` in `a` and `x`'s instance in `a2`,
	/// where the layout before read the optional's instance directly, which does not compile.
	@Test
	mutating func mock_readsInstanceThroughOptionalParameter_whenOnlyOneCallOfRenamesFunctionSeesLazyWrapper() async throws {
		let files = ["Fixture.swift": Self.renameOfLazyWrapperSeenByOneOfTwoSiblings]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension A {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            x: X2? = nil
		        ) {
		            self.x = x
		        }

		        let x: X2?
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> A {
		        let x: X2? = safeDIOverrides.x
		        let y: X2? = x // Declared as A.y
		        return A(y: y)
		    }
		}
		#endif

		#if DEBUG
		extension G {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            a: ((X2?) -> A)? = nil,
		            x: ((A) -> X2)? = nil,
		            a2: ((X2?) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                a: a,
		                x: x,
		                a2: a2
		            )
		        }

		        var a: ((X2?) -> A)? { __safeDI_storage.a }
		        var x: ((A) -> X2)? { __safeDI_storage.x }
		        var a2: ((X2?) -> A)? { __safeDI_storage.a2 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                a: ((X2?) -> A)?,
		                x: ((A) -> X2)?,
		                a2: ((X2?) -> A)?
		            ) {
		                self.a = a
		                self.x = x
		                self.a2 = a2
		            }

		            let a: ((X2?) -> A)?
		            let x: ((A) -> X2)?
		            let a2: ((X2?) -> A)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> G {
		        func __safeDI_a() -> A {
		            let y: X2? = nil // Declared as A.y
		            return if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(y) } else { A(y: y) }
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_x() -> X2 {
		            if let safeDIBuilder = safeDIOverrides.x { safeDIBuilder(a) } else { X2(a: a) }
		        }
		        let x = LazilyInstantiated<X2>(__safeDI_x)
		        func __safeDI_a2() -> A {
		            let y: X2? = x.instance // Declared as A.y
		            return if let safeDIBuilder = safeDIOverrides.a2 { safeDIBuilder(y) } else { A(y: y) }
		        }
		        let a2: A = __safeDI_a2()
		        return G(a: a, x: x, a2: a2)
		    }
		}
		#endif

		#if DEBUG
		extension G {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            a: ((X2?) -> A)? = nil,
		            x: ((A) -> X2)? = nil,
		            a2: ((X2?) -> A)? = nil,
		            _ safeDIBuilder: ((A, LazilyInstantiated<X2>, A) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                a: a,
		                x: x,
		                a2: a2,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var a: ((X2?) -> A)? { __safeDI_storage.a }
		        var x: ((A) -> X2)? { __safeDI_storage.x }
		        var a2: ((X2?) -> A)? { __safeDI_storage.a2 }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((A, LazilyInstantiated<X2>, A) -> G)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                a: ((X2?) -> A)?,
		                x: ((A) -> X2)?,
		                a2: ((X2?) -> A)?,
		                safeDIBuilder: ((A, LazilyInstantiated<X2>, A) -> G)?
		            ) {
		                self.a = a
		                self.x = x
		                self.a2 = a2
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let a: ((X2?) -> A)?
		            let x: ((A) -> X2)?
		            let a2: ((X2?) -> A)?
		            let safeDIBuilder: ((A, LazilyInstantiated<X2>, A) -> G)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension M {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            g: G.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                g: g
		            )
		        }

		        var g: G.SafeDIMockConfiguration { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                g: G.SafeDIMockConfiguration
		            ) {
		                self.g = g
		            }

		            let g: G.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> M {
		        func __safeDI_a(x: LazilyInstantiated<X2>?, safeDIOverrides: ((X2?) -> A)?) -> A {
		            let y: X2? = x?.instance ?? nil // Declared as A.y
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(y) } else { A(y: y) }
		        }
		        func __safeDI_x(a: A, safeDIOverrides: ((A) -> X2)?) -> X2 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(a) } else { X2(a: a) }
		        }
		        func __safeDI_g(safeDIOverrides: G.SafeDIMockConfiguration) -> G {
		            let a: A = __safeDI_a(x: nil, safeDIOverrides: safeDIOverrides.a)
		            let x = LazilyInstantiated<X2> {
		                __safeDI_x(a: a, safeDIOverrides: safeDIOverrides.x)
		            }
		            let a2: A = __safeDI_a(x: x, safeDIOverrides: safeDIOverrides.a2)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(a, x, a2) } else { G(a: a, x: x, a2: a2) }
		        }
		        let g: G = __safeDI_g(safeDIOverrides: safeDIOverrides.g)
		        return M(g: g)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("{ let g = M.mock().g; return (g.a.y == nil, g.a2.y === g.x.instance) }()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe { let g = M.mock().g; return (g.a.y == nil, g.a2.y === g.x.instance) }()
		(Bool, Bool)
		  .0: Bool true
		  .1: Bool true

		""")
	}

	@Test(arguments: [
		Self.promotedDependencyBesidePin,
		Self.pinnedPlaceWithFunctionBesidePromotedDependency,
		Self.pinnedPlaceBeneathChildBesidePromotedDependency,
		Self.pinnedPlaceBeneathChildBuiltAfterPromotedDependency,
		Self.requiredReceiveOnSecondLap,
		Self.requiredReceiveAbovePins,
		Self.renameOfRenameBuiltBesideAndBeneathItsFulfillingRename,
		Self.renameOfRenameBuiltBeforeItsFulfillingRename,
		Self.instantiatedBuilderBesideAliasReadingOverride,
		Self.rootCallAfterRootBindsLabelFirstCallPassedNil,
		Self.builderCalledWhereNoDeclarationSitsAbove,
		Self.uncoveredValueOnCycleBackToMockedType,
		Self.uncoveredLazyValueOnCycleBackToMockedType,
		Self.uncoveredLazyValueOfChildOnCycleBackToMockedType,
		Self.uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType,
		Self.renameBeneathMockedTypesReceiveOfLabelInAnotherForm,
		Self.nearestFunctionAboveRendererTakesRootsName,
		Self.nearestFunctionAboveRenameReaderTakesRootsName,
		Self.nearestFunctionAboveRendererTakesRootsNameInWorldWithCycleFacts,
		Self.lazyVariantTakesNameItsCallsSeeApartInWorldWithCycleFacts,
		Self.renameBeneathPromotedReceiveOfLabelInAnotherFormRootBindsUnderLabel,
		Self.cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm,
		Self.placePinnedBeneathChildSharesFunctionWithCycleVariant,
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCallsOfOneVariantAnswerReceiveOnlyIfAvailableApart(shape: OnlyIfAvailableApartShape) async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter { $0.isMockRoot && $0.root == shape.mockRoot }.map(\.isLaidOutFromNodeRecords) == [true], "\(shape.name)")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: ([shape.mockCall ?? "\(shape.mockRoot).mock()"] + shape.laterProbes).map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(shape.name): \(comparison.report)")
	}

	/// `Pane`’s one function serves its place beneath `Plain`, which sees the mock root’s `token`, and its places beneath
	/// `Opener` and `Drawer`, each of which builds its own: the lazy `Reader` each builds reads the `token` its caller
	/// passes, as 2.4.5 builds it, where the mock’s walk reads the mock root’s for all three (corpus seed 938).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsTokenItsCallerBuilds_whenOneFunctionServesPlacesThatSeeTheMockRootsNameApart() async throws {
		let shape = Self.mergedFunctionReadsItsOwnParameterBesideRootsName
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter { $0.isMockRoot && $0.root == shape.mockRoot }.map(\.isLaidOutFromNodeRecords) == [true])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(output.generatedFiles)),
			probes: shape.laterProbes.map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Screen.mock().opener.paneBuilder.instantiate().reader.instance.token?.instance
		<1> Token
		probe Screen.mock().drawer.pane.instance.reader.instance.token?.instance
		<1> Token

		""")
	}

	/// `Cache` receives `session` only if available, by value, and is built before `Feed`, whose lazy `session` the mock
	/// root names apart from `Entry`’s `session` of another type. The walk passes `Cache` `nil`, since no `session` is
	/// declared where it is built, so its builder function binds no wrapper under the label: the records lay the root out
	/// and pass `nil`, as 2.4.5 does (public corpus seed 591).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenLazyWrapperRootNamesApartIsDeclaredAfterIt() async throws {
		let files = [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(cache: Cache, feed: Feed) {
			        self.cache = cache
			        self.feed = feed
			    }
			    @Instantiated let cache: Cache
			    @Instantiated let feed: Feed
			}

			@Instantiable
			public final class Cache: Instantiable {
			    public init(session: Session?, entry: Entry) {
			        self.session = session
			        self.entry = entry
			    }
			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let entry: Entry
			}

			@Instantiable
			public final class Entry: Instantiable {
			    public init(session: Mark) {
			        self.session = session
			    }
			    @Received let session: Mark
			}

			@Instantiable
			public final class Mark: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Feed: Instantiable {
			    public init(session: LazilyInstantiated<Session>) {
			        self.session = session
			    }
			    @Received let session: LazilyInstantiated<Session>
			}

			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("Screen.mock().cache.session"), DifferentialValueProbe("Screen.mock().feed.session.instance")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Screen.mock().cache.session
		nil
		probe Screen.mock().feed.session.instance
		<1> Session

		""")
	}

	/// `T4` receives `yv3` only if available, fulfilled by `v3`, which `T2` holds in a `LazilyInstantiated` wrapper, whose
	/// instance `T4` beneath `T2` reads, while `T4` beneath `T3`, still being built, sees none. `T4`’s one function takes `v3`
	/// as `LazilyInstantiated<T3>?`, `nil` from `T3`’s call, and reads the wrapper’s instance through that optional, as
	/// 2.4.5 reads each place’s value, where the records read `v3.instance`, which does not compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesWalksValueToRenameReceivedOnlyIfAvailable_whenItsFulfillingLabelIsHeldInLazyWrapperElsewhere() async throws {
		let files = [
			"Fixture.swift": """
			public protocol U1 {}
			public protocol U2 {}
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(w5: T5, v2Builder: Instantiator<T2>) {
			        self.w5 = w5
			        self.v2Builder = v2Builder
			    }

			    @Instantiated let w5: T5
			    @Instantiated let v2Builder: Instantiator<T2>
			}

			@Instantiable
			public final class T1: Instantiable, @unchecked Sendable {
			    public init(u2: U2?, v3: T3) {
			        self.u2 = u2
			        self.v3 = v3
			    }

			    @Instantiated(onlyIfAvailable: true) let u2: U2?
			    @Received let v3: T3
			}

			@Instantiable
			public final class T2: Instantiable, @unchecked Sendable {
			    public init(v6: T4, v3: LazilyInstantiated<T3>) {
			        self.v6 = v6
			        self.v3 = v3
			    }

			    @Instantiated let v6: T4
			    @Instantiated let v3: LazilyInstantiated<T3>

			    public static func mock(v6: T4, v3: LazilyInstantiated<T3>) -> T2 {
			        T2(v6: v6, v3: v3)
			    }
			}

			@Instantiable(generateMock: true)
			public final class T3: Instantiable, @unchecked Sendable {
			    public init(u2: U2?, v6: T4) {
			        self.u2 = u2
			        self.v6 = v6
			    }

			    @Received let u2: U2?
			    @Instantiated let v6: T4
			}

			public protocol Q4: AnyObject {}
			@Instantiable(fulfillingAdditionalTypes: [Q4.self], generateMock: true)
			public final class T4: Instantiable, Q4, @unchecked Sendable {
			    public init(v2Builder: Instantiator<T2>, yv3: T3?) {
			        self.v2Builder = v2Builder
			        self.yv3 = yv3
			    }

			    @Instantiated let v2Builder: Instantiator<T2>
			    @Received(fulfilledByDependencyNamed: "v3", ofType: T3.self, onlyIfAvailable: true) let yv3: T3?
			}

			@Instantiable
			public final class T5: Instantiable, @unchecked Sendable {
			    public init(v6: T6, v3: T3) {
			        self.v6 = v6
			        self.v3 = v3
			    }

			    @Instantiated let v6: T6
			    @Received let v3: T3
			}

			@Instantiable
			public final class T6: Instantiable, @unchecked Sendable {
			    public init(flag: Bool = false) {
			    }

			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true", "T3 true", "T4 true"])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("Root.mock(u2: nil).v2Builder.instantiate().v6.yv3"), DifferentialValueProbe("Root.mock(u2: nil).v2Builder.instantiate().v3.instance.v6.yv3"), DifferentialValueProbe("T3.mock(u2: nil).v6.yv3")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Root.mock(u2: nil).v2Builder.instantiate().v6.yv3
		<1> T3
		  u2: nil
		  v6: <2> T4
		    v2Builder: <3> Instantiator<T2>
		      instantiate(): <4> T2
		        v6: <5> T4
		          v2Builder: <6> Instantiator<T2>
		            instantiate(): <7> T2
		              v6: <8> T4
		                v2Builder: <9> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                yv3: <10> T3
		                  u2: nil
		                  v6: <11> T4
		                    v2Builder: <12> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                    yv3: nil
		              v3: <13> LazilyInstantiated<T3> (already instantiated, instance read last)
		            instantiate() again: <14> T2
		              v6: <15> T4
		                v2Builder: <16> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                yv3: <17> T3
		                  u2: nil
		                  v6: <18> T4
		                    v2Builder: <19> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                    yv3: nil
		              v3: <20> LazilyInstantiated<T3> (already instantiated, instance read last)
		          yv3: <21> T3
		            u2: nil
		            v6: <22> T4
		              v2Builder: <23> Instantiator<T2>
		                instantiate(): <24> T2
		                  v6: <25> T4
		                    v2Builder: <26> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                    yv3: <27> T3
		                      u2: nil
		                      v6: <28> T4
		                        v2Builder: <29> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                        yv3: nil
		                  v3: <30> LazilyInstantiated<T3> (already instantiated, instance read last)
		                instantiate() again: <31> T2
		                  v6: <32> T4
		                    v2Builder: <33> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                    yv3: <34> T3
		                      u2: nil
		                      v6: <35> T4
		                        v2Builder: <36> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                        yv3: nil
		                  v3: <37> LazilyInstantiated<T3> (already instantiated, instance read last)
		              yv3: nil
		        v3: <38> LazilyInstantiated<T3> (already instantiated, instance read last)
		      instantiate() again: <39> T2
		        v6: <40> T4
		          v2Builder: <41> Instantiator<T2>
		            instantiate(): <42> T2
		              v6: <43> T4
		                v2Builder: <44> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                yv3: <45> T3
		                  u2: nil
		                  v6: <46> T4
		                    v2Builder: <47> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                    yv3: nil
		              v3: <48> LazilyInstantiated<T3> (already instantiated, instance read last)
		          yv3: <49> T3
		            u2: nil
		            v6: <50> T4
		              v2Builder: <51> Instantiator<T2>
		                instantiate(): <52> T2
		                  v6: <53> T4
		                    v2Builder: <54> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                    yv3: <55> T3
		                      u2: nil
		                      v6: <56> T4
		                        v2Builder: <57> Instantiator<T2> (not called: T4.v2Builder is being called twice on this path)
		                        yv3: nil
		                  v3: <58> LazilyInstantiated<T3> (already instantiated, instance read last)
		              yv3: nil
		        v3: <59> LazilyInstantiated<T3> (already instantiated, instance read last)
		    yv3: nil
		<13>.instance: <10> T3 (seen)
		<20>.instance: <17> T3 (seen)
		<30>.instance: <27> T3 (seen)
		<37>.instance: <34> T3 (seen)
		<38>.instance: <21> T3 (seen)
		<48>.instance: <45> T3 (seen)
		<58>.instance: <55> T3 (seen)
		<59>.instance: <49> T3 (seen)
		probe Root.mock(u2: nil).v2Builder.instantiate().v3.instance.v6.yv3
		nil
		probe T3.mock(u2: nil).v6.yv3
		nil

		""")
	}

	/// `Session`’s one function serves the `sessionBuilder` `Screen`’s mock builds, beneath which `Reader` sees the `session`
	/// `mock()` takes, and the `session` `Panel` builds, beneath which `Reader` sees nothing, since that `session` is still
	/// being built: the function takes `session`, which `Panel`’s call passes `nil`, as production code and 2.4.5 build it,
	/// where the records before handed every `Reader` the `session` `mock()` takes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReaderBeneathSessionStillBeingBuilt_whenOneFunctionServesItAndBuilderReadingMockRootsSession() async throws {
		let files = ["Fixture.swift": Self.sessionBuiltBesideBuilderReadingMockRootsSession]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            sessionBuilder: Session.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            menuBuilder: Menu.SafeDIMockConfiguration = .init(),
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sessionBuilder: sessionBuilder,
		                panelBuilder: panelBuilder,
		                menuBuilder: menuBuilder
		            )
		            self.session = session
		        }

		        var sessionBuilder: Session.SafeDIMockConfiguration { __safeDI_storage.sessionBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                sessionBuilder: Session.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                menuBuilder: Menu.SafeDIMockConfiguration
		            ) {
		                self.sessionBuilder = sessionBuilder
		                self.panelBuilder = panelBuilder
		                self.menuBuilder = menuBuilder
		            }

		            let sessionBuilder: Session.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let menuBuilder: Menu.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session: Session? = safeDIOverrides.session
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_sessionBuilder(session: Session?, safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(session: session, safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(readerBuilder) } else { Session(readerBuilder: readerBuilder) }
		        }
		        func __safeDI_readerBuilder(session: Session?, safeDIOverrides: ((Session?) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(session) } else { Reader(session: session) }
		        }
		        let sessionBuilder = Instantiator<Session> {
		            __safeDI_sessionBuilder(session: session, safeDIOverrides: safeDIOverrides.sessionBuilder)
		        }
		        func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let session: Session = __safeDI_sessionBuilder(session: nil, safeDIOverrides: safeDIOverrides.session)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, sessionBuilder) } else { Panel(session: session, sessionBuilder: sessionBuilder) }
		        }
		        let panelBuilder = Instantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: safeDIOverrides.panelBuilder)
		        }
		        func __safeDI_menuBuilder(__safeDI_entered: __safeDI_Entered<Menu.SafeDIMockConfiguration>) -> Menu {
		            let menuBuilder = Instantiator<Menu> { __safeDI_menuBuilder(__safeDI_entered: __safeDI_entered.entering(0, Menu.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(menuBuilder, panelBuilder) } else { Menu(menuBuilder: menuBuilder, panelBuilder: panelBuilder) }
		        }
		        let menuBuilder = Instantiator<Menu> { __safeDI_menuBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.menuBuilder)) }
		        return Screen(menuBuilder: menuBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let session = "Session(readerBuilder: Instantiator { Reader(session: nil) })"
		let screen = "Screen.mock(safeDIOverrides: .init(session: \(session)))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "beneath sessionBuilder", expression: "\(screen).menuBuilder.instantiate().panelBuilder.instantiate().sessionBuilder.instantiate().readerBuilder.instantiate().session"),
				DifferentialValueProbe(name: "beneath panel's session", expression: "\(screen).menuBuilder.instantiate().panelBuilder.instantiate().session.readerBuilder.instantiate().session"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// The `session` passed to `mock()` is the one whose `Reader`s read `nil`.
		#expect(description == """
		probe beneath sessionBuilder
		<1> Session
		  readerBuilder: <2> Instantiator<Reader>
		    instantiate(): <3> Reader
		      session: nil
		    instantiate() again: <4> Reader
		      session: nil
		probe beneath panel's session
		nil

		""")
	}

	/// The rename `currentSession` of `session` only if available beneath `Session`’s one function reads what its caller’s
	/// function takes, as a constant built in its caller’s body does: `Session`’s function takes `session`, which the call
	/// of `Panel`’s `session` passes `nil`, as 2.4.5 builds it, where the records before refused the mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToRenameBeneathSessionStillBeingBuilt_whenOneFunctionServesItAndBuilderReadingMockRootsSession() async throws {
		let files = ["Fixture.swift": Self.sessionBuiltBesideBuilderReadingMockRootsSessionThroughRename]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            sessionBuilder: Session.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            menuBuilder: Menu.SafeDIMockConfiguration = .init(),
		            session: Session? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sessionBuilder: sessionBuilder,
		                panelBuilder: panelBuilder,
		                menuBuilder: menuBuilder
		            )
		            self.session = session
		        }

		        var sessionBuilder: Session.SafeDIMockConfiguration { __safeDI_storage.sessionBuilder }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }
		        let session: Session?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                sessionBuilder: Session.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                menuBuilder: Menu.SafeDIMockConfiguration
		            ) {
		                self.sessionBuilder = sessionBuilder
		                self.panelBuilder = panelBuilder
		                self.menuBuilder = menuBuilder
		            }

		            let sessionBuilder: Session.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let menuBuilder: Menu.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let session: Session? = safeDIOverrides.session
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_sessionBuilder(session: Session?, safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(session: session, safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(readerBuilder) } else { Session(readerBuilder: readerBuilder) }
		        }
		        func __safeDI_readerBuilder(session: Session?, safeDIOverrides: ((Session?) -> Reader)?) -> Reader {
		            let currentSession: Session? = session // Declared as Reader.currentSession
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(currentSession) } else { Reader(currentSession: currentSession) }
		        }
		        let sessionBuilder = Instantiator<Session> {
		            __safeDI_sessionBuilder(session: session, safeDIOverrides: safeDIOverrides.sessionBuilder)
		        }
		        func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let session: Session = __safeDI_sessionBuilder(session: nil, safeDIOverrides: safeDIOverrides.session)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, sessionBuilder) } else { Panel(session: session, sessionBuilder: sessionBuilder) }
		        }
		        let panelBuilder = Instantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: safeDIOverrides.panelBuilder)
		        }
		        func __safeDI_menuBuilder(__safeDI_entered: __safeDI_Entered<Menu.SafeDIMockConfiguration>) -> Menu {
		            let menuBuilder = Instantiator<Menu> { __safeDI_menuBuilder(__safeDI_entered: __safeDI_entered.entering(0, Menu.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(menuBuilder, panelBuilder) } else { Menu(menuBuilder: menuBuilder, panelBuilder: panelBuilder) }
		        }
		        let menuBuilder = Instantiator<Menu> { __safeDI_menuBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.menuBuilder)) }
		        return Screen(menuBuilder: menuBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
	}

	/// `Holder`’s mock function builds `Screen` beneath `Owner`, which builds its own `value`, and beneath `Plain`, which sees
	/// the mock root’s: the `Screen` beneath `Owner` reads `Owner`’s `value`, in either declaration order, as 2.4.5
	/// builds it, where the records’ layout before it read the mock root’s there (corpus seed 938, in reverse declaration order).
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsValueItsCallerBuilds_whenOneFunctionBuildsTypeBeneathCallerThatBuildsValueAndBeneathMockRoot(declaresInReverse: Bool) async throws {
		let files = ["Fixture.swift": declaresInReverse ? Self.callerBuildsValueBesideMockRootsInReverse : Self.callerBuildsValueBesideMockRoots]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Holder {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.value = value
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        flag: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Holder {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        func __safeDI_reader(safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value_sendableLazilyInstantiated, safeDIOverrides.flag) } else { Reader(value: value_sendableLazilyInstantiated, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let reader: Reader = __safeDI_reader(safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, value_sendableLazilyInstantiated, safeDIOverrides.flag) } else { Screen(reader: reader, value: value_sendableLazilyInstantiated, flag: safeDIOverrides.flag) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return Holder(screen: screen, flag: flag)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            flag: Int = 0,
		            _ safeDIBuilder: ((Screen, Int) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                flag: flag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        var flag: Int { __safeDI_storage.flag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Int) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                flag: Int,
		                safeDIBuilder: ((Screen, Int) -> Holder)?
		            ) {
		                self.screen = screen
		                self.flag = flag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let flag: Int
		            let safeDIBuilder: ((Screen, Int) -> Holder)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            plain: Plain.SafeDIMockConfiguration = .init(),
		            owner: Owner.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                plain: plain,
		                owner: owner
		            )
		            self.value = value
		        }

		        var plain: Plain.SafeDIMockConfiguration { __safeDI_storage.plain }
		        var owner: Owner.SafeDIMockConfiguration { __safeDI_storage.owner }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                plain: Plain.SafeDIMockConfiguration,
		                owner: Owner.SafeDIMockConfiguration
		            ) {
		                self.plain = plain
		                self.owner = owner
		            }

		            let plain: Plain.SafeDIMockConfiguration
		            let owner: Owner.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        flag: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        func __safeDI_holder(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let screen: Screen = __safeDI_screen(value: value, safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, safeDIOverrides.flag) } else { Holder(screen: screen, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_screen(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let reader: Reader = __safeDI_reader(value: value, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, value, safeDIOverrides.flag) } else { Screen(reader: reader, value: value, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_reader(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value, safeDIOverrides.flag) } else { Reader(value: value, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_lazyHolder(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: LazyHolder.SafeDIMockConfiguration) -> LazyHolder {
		            let screen = LazilyInstantiated<Screen> {
		                __safeDI_screen_(value: value, safeDIOverrides: safeDIOverrides.screen)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, safeDIOverrides.flag) } else { LazyHolder(screen: screen, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_screen_(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let reader: Reader = __safeDI_reader(value: value, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, value_sendableLazilyInstantiated, safeDIOverrides.flag) } else { Screen(reader: reader, value: value_sendableLazilyInstantiated, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_plain(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Plain.SafeDIMockConfiguration) -> Plain {
		            let holder: Holder = __safeDI_holder(value: value, safeDIOverrides: safeDIOverrides.holder)
		            let lazyHolder: LazyHolder = __safeDI_lazyHolder(value: value, safeDIOverrides: safeDIOverrides.lazyHolder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, lazyHolder, safeDIOverrides.flag) } else { Plain(holder: holder, lazyHolder: lazyHolder, flag: safeDIOverrides.flag) }
		        }
		        let plain: Plain = __safeDI_plain(value: value_sendableLazilyInstantiated, safeDIOverrides: safeDIOverrides.plain)
		        @Sendable nonisolated func __safeDI_value(safeDIOverrides: Value.SafeDIMockConfiguration) -> Value {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.flag()) } else { Value(flag: safeDIOverrides.flag()) }
		        }
		        func __safeDI_owner(safeDIOverrides: Owner.SafeDIMockConfiguration) -> Owner {
		            let __safeDI_value__overrides = safeDIOverrides.value
		            let value = SendableLazilyInstantiated<Value> {
		                __safeDI_value(safeDIOverrides: __safeDI_value__overrides)
		            }
		            let holder: Holder = __safeDI_holder(value: value, safeDIOverrides: safeDIOverrides.holder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, value, safeDIOverrides.flag) } else { Owner(holder: holder, value: value, flag: safeDIOverrides.flag) }
		        }
		        let owner: Owner = __safeDI_owner(safeDIOverrides: safeDIOverrides.owner)
		        return Root(plain: plain, owner: owner, flag: flag)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            reader: Reader.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader
		            )
		            self.value = value
		        }

		        var reader: Reader.SafeDIMockConfiguration { __safeDI_storage.reader }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: Reader.SafeDIMockConfiguration
		            ) {
		                self.reader = reader
		            }

		            let reader: Reader.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        flag: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        func __safeDI_reader() -> Reader {
		            return if let safeDIBuilder = safeDIOverrides.reader.safeDIBuilder { safeDIBuilder(value_sendableLazilyInstantiated, safeDIOverrides.reader.flag) } else { Reader(value: value_sendableLazilyInstantiated, flag: safeDIOverrides.reader.flag) }
		        }
		        let reader: Reader = __safeDI_reader()
		        return Screen(reader: reader, value: value_sendableLazilyInstantiated, flag: flag)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            reader: Reader.SafeDIMockConfiguration = .init(),
		            flag: Int = 0,
		            _ safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader,
		                flag: flag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var reader: Reader.SafeDIMockConfiguration { __safeDI_storage.reader }
		        var flag: Int { __safeDI_storage.flag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: Reader.SafeDIMockConfiguration,
		                flag: Int,
		                safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)?
		            ) {
		                self.reader = reader
		                self.flag = flag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let reader: Reader.SafeDIMockConfiguration
		            let flag: Int
		            let safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("Root.mock().owner")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Root.mock().owner
		<1> Owner
		  holder: <2> Holder
		    screen: <3> Screen
		      reader: <4> Reader
		        value: <5> SendableLazilyInstantiated<Value> (instance read last)
		      value: <6> SendableLazilyInstantiated<Value> (instance read last)
		  value: <7> SendableLazilyInstantiated<Value> (instance read last)
		<5>.instance: <8> Value
		<6>.instance: <8> Value (seen)
		<7>.instance: <8> Value (seen)

		""")
	}

	/// `Root` builds `Pinner`, whose required `token: Badge` pins the `token: Token?` that `Reader` receives only if
	/// available beneath it, and `Holder`, which builds `Token`, which builds `Reader` while `Token` is still being built
	/// around the call; `Spinner`’s builder makes the world hold a cycle. Each call hands `Reader`’s read `nil`, so the calls
	/// do not answer it apart wherever `Reader`’s one function is written (`answersNilAtEveryCall`): the root is laid out and
	/// passes `nil` at both calls, as 2.4.5 does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilAtBothCalls_whenScopeBeingBuiltHidesLabelPinnedAtOtherCallInWorldWithCycle() async throws {
		let files = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(pinner: Pinner, holder: Holder) {
			        self.pinner = pinner
			        self.holder = holder
			    }
			    @Instantiated let pinner: Pinner
			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }
			    @Instantiated let token: Token
			}

			@Instantiable
			public final class Pinner: Instantiable {
			    public init(token: Badge, readerBuilder: Instantiator<Reader>) {
			        self.token = token
			        self.readerBuilder = readerBuilder
			    }
			    @Received let token: Badge
			    @Instantiated let readerBuilder: Instantiator<Reader>
			}

			@Instantiable
			public final class Token: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>, spinner: Spinner) {
			        self.readerBuilder = readerBuilder
			        self.spinner = spinner
			    }
			    @Instantiated let readerBuilder: Instantiator<Reader>
			    @Instantiated let spinner: Spinner
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }
			    @Received(onlyIfAvailable: true) let token: Token?
			}

			@Instantiable
			public final class Spinner: Instantiable {
			    public init(spinnerBuilder: Instantiator<Spinner>) {
			        self.spinnerBuilder = spinnerBuilder
			    }
			    @Instantiated let spinnerBuilder: Instantiator<Spinner>
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Badge)? = nil,
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                pinner: pinner,
		                holder: holder
		            )
		        }

		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Badge)?,
		                pinner: Pinner.SafeDIMockConfiguration,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.pinner = pinner
		                self.holder = holder
		            }

		            let token: (() -> Badge)?
		            let pinner: Pinner.SafeDIMockConfiguration
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_readerBuilder(safeDIOverrides: ((Token?) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(nil) } else { Reader(token: nil) }
		        }
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, readerBuilder) } else { Pinner(token: token, readerBuilder: readerBuilder) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_token(safeDIOverrides: Token.SafeDIMockConfiguration) -> Token {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            let spinner: Spinner = __safeDI_spinner(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.spinner))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(readerBuilder, spinner) } else { Token(readerBuilder: readerBuilder, spinner: spinner) }
		        }
		        func __safeDI_spinner(__safeDI_entered: __safeDI_Entered<Spinner.SafeDIMockConfiguration>) -> Spinner {
		            let spinnerBuilder = Instantiator<Spinner> { __safeDI_spinner(__safeDI_entered: __safeDI_entered.entering(0, Spinner.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(spinnerBuilder) } else { Spinner(spinnerBuilder: spinnerBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let token: Token = __safeDI_token(safeDIOverrides: safeDIOverrides.token)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token) } else { Holder(token: token) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(pinner: pinner, holder: holder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock().pinner.readerBuilder.instantiate().token"),
				DifferentialValueProbe("Root.mock().holder.token.readerBuilder.instantiate().token"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Root.mock().pinner.readerBuilder.instantiate().token
		nil
		probe Root.mock().holder.token.readerBuilder.instantiate().token
		nil

		""")
	}

	/// `Hub`’s mock builds `Feed` in a `@Sendable` builder, which builds `Hub` again and `Tray`, whose `Panel` receives
	/// `hubBuilder` and `feedBuilder` only if available; `Hub`’s own builder of itself makes the world hold a cycle. A
	/// scope still being built around one call of `Panel`’s builder hides a label `Panel` reads from it, and the calls
	/// answer `Panel`’s reads of it in more than one way, so each call passes `Panel`’s one function its own answer, and
	/// the values are the walk’s (graph fuzzer seed 8034638).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallsOwnAnswer_whenScopeBeingBuiltHidesLabelFromOneCallOfBuilderInSendableCycle() async throws {
		let files = [
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable, Sendable {
			    public init(hubBuilder: SendableInstantiator<Hub>, trayBuilder: SendableInstantiator<Tray>) {
			        self.hubBuilder = hubBuilder
			        self.trayBuilder = trayBuilder
			    }

			    @Instantiated let hubBuilder: SendableInstantiator<Hub>
			    @Instantiated let trayBuilder: SendableInstantiator<Tray>
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(feedBuilder: SendableInstantiator<Feed>?, hubBuilder: SendableInstantiator<Hub>?) {
			        self.feedBuilder = feedBuilder
			        self.hubBuilder = hubBuilder
			    }

			    @Received(onlyIfAvailable: true) let feedBuilder: SendableInstantiator<Feed>?
			    @Received(onlyIfAvailable: true) let hubBuilder: SendableInstantiator<Hub>?
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
			    public init(feedBuilder: SendableInstantiator<Feed>, nextHubBuilder: SendableInstantiator<Hub>) {
			        self.feedBuilder = feedBuilder
			        self.nextHubBuilder = nextHubBuilder
			    }

			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			    @Instantiated let nextHubBuilder: SendableInstantiator<Hub>
			}
			""",
			"Tray.swift": """
			@Instantiable
			public final class Tray: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }

			    @Received let panelBuilder: SendableInstantiator<Panel>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Hub+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Hub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feedBuilder: Feed.SafeDIMockConfiguration = .init(),
		            panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)? = nil,
		            nextHubBuilder: Hub.SafeDIMockConfiguration = .init(),
		            hubBuilder: SendableInstantiator<Hub>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feedBuilder: feedBuilder,
		                panelBuilder: panelBuilder,
		                nextHubBuilder: nextHubBuilder
		            )
		            self.hubBuilder = hubBuilder
		        }

		        var feedBuilder: Feed.SafeDIMockConfiguration { __safeDI_storage.feedBuilder }
		        var panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)? { __safeDI_storage.panelBuilder }
		        var nextHubBuilder: Hub.SafeDIMockConfiguration { __safeDI_storage.nextHubBuilder }
		        let hubBuilder: SendableInstantiator<Hub>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                feedBuilder: Feed.SafeDIMockConfiguration,
		                panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)?,
		                nextHubBuilder: Hub.SafeDIMockConfiguration
		            ) {
		                self.feedBuilder = feedBuilder
		                self.panelBuilder = panelBuilder
		                self.nextHubBuilder = nextHubBuilder
		            }

		            let feedBuilder: Feed.SafeDIMockConfiguration
		            let panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)?
		            let nextHubBuilder: Hub.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hub {
		        let hubBuilder: SendableInstantiator<Hub>? = safeDIOverrides.hubBuilder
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
		        nonisolated struct __safeDI_Hub_LoopOverrides: Sendable {
		            let feedBuilder: Feed.SafeDIMockConfiguration
		        }
		        let __safeDI_feedBuilder__overrides = safeDIOverrides.feedBuilder
		        let __safeDI_panelBuilder__safeDIBuilder = safeDIOverrides.panelBuilder
		        let __safeDI_Hub_loopConfiguration = __safeDI_Hub_LoopOverrides(feedBuilder: __safeDI_feedBuilder__overrides)
		        @Sendable nonisolated func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Feed {
		            let panelBuilder = SendableInstantiator<Panel> {
		                __safeDI_panelBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.hubBuilder, nearestOfType: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let __safeDI_trayBuilder__safeDIBuilder = __safeDI_entered.configuration.trayBuilder
		            let trayBuilder = SendableInstantiator<Tray> {
		                __safeDI_trayBuilder(panelBuilder: panelBuilder, safeDIOverrides: __safeDI_trayBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, trayBuilder) } else { Feed(hubBuilder: hubBuilder, trayBuilder: trayBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Hub {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, Feed.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.entering(2, Hub.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, nextHubBuilder) } else { Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Panel {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Hub_loopConfiguration.feedBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_panelBuilder__safeDIBuilder { safeDIBuilder(feedBuilder, hubBuilder) } else { Panel(feedBuilder: feedBuilder, hubBuilder: hubBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_trayBuilder(panelBuilder: SendableInstantiator<Panel>, safeDIOverrides: (@Sendable (SendableInstantiator<Panel>) -> Tray)?) -> Tray {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(panelBuilder) } else { Tray(panelBuilder: panelBuilder) }
		        }
		        let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_feedBuilder__overrides), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        let __safeDI_nextHubBuilder__overrides = safeDIOverrides.nextHubBuilder
		        @Sendable nonisolated func __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Hub {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Feed.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_entered.entering(2, Hub.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, nextHubBuilder) } else { Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder_(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Feed {
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.hubBuilder, nearestOfType: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let __safeDI_trayBuilder__safeDIBuilder = __safeDI_entered.configuration.trayBuilder
		            let trayBuilder = SendableInstantiator<Tray> {
		                __safeDI_trayBuilder(panelBuilder: panelBuilder, safeDIOverrides: __safeDI_trayBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, trayBuilder) } else { Feed(hubBuilder: hubBuilder, trayBuilder: trayBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder_(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Hub {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Feed.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_entered.entering(2, Hub.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, nextHubBuilder) } else { Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder) }
		        }
		        let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_nextHubBuilder__overrides, nearestOfType: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		        return Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Hub {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Hub+SafeDIMock.swift"] ?? "")")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Hub.mock().feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().hubBuilder == nil"),
				DifferentialValueProbe("Hub.mock().feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().feedBuilder == nil"),
				DifferentialValueProbe("Hub.mock().nextHubBuilder.instantiate().feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().hubBuilder == nil"),
				DifferentialValueProbe("Hub.mock(safeDIOverrides: .init(hubBuilder: SendableInstantiator<Hub> { Hub.mock() })).feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().hubBuilder == nil"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `Pane`’s builder on a cycle serves the place beneath `pane`, where `Screen`’s lazy `entry` pins the label, and the
	/// alias’s `paneBuilder`, which reads the mock root’s `entry: Instantiator<Entry>?`, bound under the label itself: the
	/// one function takes `entry` as a parameter, which `pane`’s body binds to `nil` and the root’s call passes the
	/// binding, as 2.4.5 passes each call (release acceptance seed 2005).
	@Test
	mutating func mock_takesLabelRootBindsAsParameterOfCycleFunction_whenReceivePinnedBeneathChildIsBoundUnderItsLabel() async throws {
		let shape = Self.cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pane: Pane.SafeDIMockConfiguration = .init(),
		            paneBuilder: Pane.SafeDIMockConfiguration = .init(),
		            entry: Instantiator<Entry>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pane: pane,
		                paneBuilder: paneBuilder
		            )
		            self.entry = entry
		        }

		        var pane: Pane.SafeDIMockConfiguration { __safeDI_storage.pane }
		        var paneBuilder: Pane.SafeDIMockConfiguration { __safeDI_storage.paneBuilder }
		        let entry: Instantiator<Entry>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pane: Pane.SafeDIMockConfiguration,
		                paneBuilder: Pane.SafeDIMockConfiguration
		            ) {
		                self.pane = pane
		                self.paneBuilder = paneBuilder
		            }

		            let pane: Pane.SafeDIMockConfiguration
		            let paneBuilder: Pane.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        entry_Entry: Entry,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let entry: Instantiator<Entry>? = safeDIOverrides.entry
		        let entry_lazilyInstantiated = LazilyInstantiated<Entry> { entry_Entry }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_paneBuilder(entry: Instantiator<Entry>?, __safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let paneBuilder = Instantiator<Pane> { __safeDI_paneBuilder(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, Pane.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(paneBuilder, entry) } else { Pane(paneBuilder: paneBuilder, entry: entry) }
		        }
		        func __safeDI_pane(__safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let entry: Instantiator<Entry>? = nil
		            let paneBuilder = Instantiator<Pane> { __safeDI_paneBuilder(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, Pane.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(paneBuilder, nil) } else { Pane(paneBuilder: paneBuilder, entry: nil) }
		        }
		        let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.pane))
		        let paneBuilder = Instantiator<Pane> { __safeDI_paneBuilder(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.paneBuilder, nearestOfType: true)) }
		        let paneBuilderAlias: Instantiator<Pane> = paneBuilder // Declared as Screen.paneBuilderAlias
		        return Screen(pane: pane, paneBuilderAlias: paneBuilderAlias, entry: entry_lazilyInstantiated)
		    }
		}
		#endif
		""")
	}

	/// `Screen`’s required `entry: LazilyInstantiated<Entry>` pins the `entry` `Pane` receives only if available beneath
	/// `Mid`, and not where `paneBuilderAlias` builds it: `Mid`’s body binds `entry` to `nil`, and `Pane`’s one function
	/// takes `entry`, which `Mid`’s call passes that binding and the root’s call the mock root’s, as 2.4.5 passes each
	/// place (release acceptance seed 2005, with a child between the mock root and the pinned place).
	@Test
	mutating func mock_sharesOneFunctionBetweenPinnedPlaceAndCycle_whenChildBindsPinnedLabelToNil() async throws {
		let shape = Self.placePinnedBeneathChildSharesFunctionWithCycleVariant
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init(),
		            paneBuilder: Pane.SafeDIMockConfiguration = .init(),
		            entry: Instantiator<Entry>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                paneBuilder: paneBuilder
		            )
		            self.entry = entry
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }
		        var paneBuilder: Pane.SafeDIMockConfiguration { __safeDI_storage.paneBuilder }
		        let entry: Instantiator<Entry>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration,
		                paneBuilder: Pane.SafeDIMockConfiguration
		            ) {
		                self.mid = mid
		                self.paneBuilder = paneBuilder
		            }

		            let mid: Mid.SafeDIMockConfiguration
		            let paneBuilder: Pane.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        entry_Entry: Entry,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let entry: Instantiator<Entry>? = safeDIOverrides.entry
		        let entry_lazilyInstantiated = LazilyInstantiated<Entry> { entry_Entry }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_pane(entry: Instantiator<Entry>?, __safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let paneBuilder = Instantiator<Pane> { __safeDI_pane(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, Pane.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(paneBuilder, entry) } else { Pane(paneBuilder: paneBuilder, entry: entry) }
		        }
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let entry: Instantiator<Entry>? = nil
		            let pane: Pane = __safeDI_pane(entry: entry, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.pane))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pane) } else { Mid(pane: pane) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        let paneBuilder = Instantiator<Pane> { __safeDI_pane(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.paneBuilder, nearestOfType: true)) }
		        let paneBuilderAlias: Instantiator<Pane> = paneBuilder // Declared as Screen.paneBuilderAlias
		        return Screen(mid: mid, paneBuilderAlias: paneBuilderAlias, entry: entry_lazilyInstantiated)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Screen`’s mock builds `Menu`, which builds itself again and receives `panelBuilder`; `Panel` builds its own
	/// `session` and receives `sessionBuilder`, and `Reader` beneath each `Session` receives `session` only if available.
	private static let sessionBuiltBesideBuilderReadingMockRootsSession = """
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
		public init(menuBuilder: Instantiator<Menu>) {
			self.menuBuilder = menuBuilder
		}
		@Instantiated let menuBuilder: Instantiator<Menu>
	}

	@Instantiable
	public final class Menu: Instantiable {
		public init(menuBuilder: Instantiator<Menu>, panelBuilder: Instantiator<Panel>) {
			self.menuBuilder = menuBuilder
			self.panelBuilder = panelBuilder
		}
		@Instantiated let menuBuilder: Instantiator<Menu>
		@Received let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(session: Session, sessionBuilder: Instantiator<Session>) {
			self.session = session
			self.sessionBuilder = sessionBuilder
		}
		@Instantiated let session: Session
		@Received let sessionBuilder: Instantiator<Session>
	}

	@Instantiable
	public final class Session: Instantiable {
		public init(readerBuilder: Instantiator<Reader>) {
			self.readerBuilder = readerBuilder
		}
		@Instantiated let readerBuilder: Instantiator<Reader>
	}

	@Instantiable
	public final class Reader: Instantiable {
		public init(session: Session?) {
			self.session = session
		}
		@Received(onlyIfAvailable: true) let session: Session?
	}
	"""

	/// `sessionBuiltBesideBuilderReadingMockRootsSession`, whose `Reader` reads `session` through the rename
	/// `currentSession`.
	private static let sessionBuiltBesideBuilderReadingMockRootsSessionThroughRename = """
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
		public init(menuBuilder: Instantiator<Menu>) {
			self.menuBuilder = menuBuilder
		}
		@Instantiated let menuBuilder: Instantiator<Menu>
	}

	@Instantiable
	public final class Menu: Instantiable {
		public init(menuBuilder: Instantiator<Menu>, panelBuilder: Instantiator<Panel>) {
			self.menuBuilder = menuBuilder
			self.panelBuilder = panelBuilder
		}
		@Instantiated let menuBuilder: Instantiator<Menu>
		@Received let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(session: Session, sessionBuilder: Instantiator<Session>) {
			self.session = session
			self.sessionBuilder = sessionBuilder
		}
		@Instantiated let session: Session
		@Received let sessionBuilder: Instantiator<Session>
	}

	@Instantiable
	public final class Session: Instantiable {
		public init(readerBuilder: Instantiator<Reader>) {
			self.readerBuilder = readerBuilder
		}
		@Instantiated let readerBuilder: Instantiator<Reader>
	}

	@Instantiable
	public final class Reader: Instantiable {
		public init(currentSession: Session?) {
			self.currentSession = currentSession
		}
		@Received(fulfilledByDependencyNamed: "session", ofType: Session?.self, onlyIfAvailable: true) let currentSession: Session?
	}
	"""

	/// The types of `mock_readsValueItsCallerBuilds_…`, `Value` declared first.
	private static let callerBuildsValueBesideMockRoots = """
	import SafeDI

	@Instantiable
	public final class Value: Instantiable, Sendable {
		public init(flag: Int = 0) {}
	}

	@Instantiable
	public final class Reader: Instantiable, Sendable {
		public init(value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.value = value }
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
		public init(reader: Reader, value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.reader = reader; self.value = value }
		@Instantiated let reader: Reader
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable(generateMock: true)
	public final class Holder: Instantiable, Sendable {
		public init(screen: Screen, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: Screen
	}

	@Instantiable
	public final class LazyHolder: Instantiable {
		public init(screen: LazilyInstantiated<Screen>, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: LazilyInstantiated<Screen>
	}

	@Instantiable
	public final class Owner: Instantiable, Sendable {
		public init(holder: Holder, value: SendableLazilyInstantiated<Value>, flag: Int = 0) { self.holder = holder; self.value = value }
		@Instantiated let holder: Holder
		@Instantiated let value: SendableLazilyInstantiated<Value>
	}

	@Instantiable
	public final class Plain: Instantiable {
		public init(holder: Holder, lazyHolder: LazyHolder, flag: Int = 0) { self.holder = holder; self.lazyHolder = lazyHolder }
		@Instantiated let holder: Holder
		@Instantiated let lazyHolder: LazyHolder
	}

	@Instantiable(isRoot: true, generateMock: true)
	public final class Root: Instantiable {
		public init(plain: Plain, owner: Owner, flag: Int = 0) { self.plain = plain; self.owner = owner }
		@Instantiated let plain: Plain
		@Instantiated let owner: Owner
	}
	"""

	/// The types of `callerBuildsValueBesideMockRoots`, declared in reverse order, as the corpus seed declares them.
	private static let callerBuildsValueBesideMockRootsInReverse = """
	import SafeDI

	@Instantiable(isRoot: true, generateMock: true)
	public final class Root: Instantiable {
		public init(plain: Plain, owner: Owner, flag: Int = 0) { self.plain = plain; self.owner = owner }
		@Instantiated let plain: Plain
		@Instantiated let owner: Owner
	}

	@Instantiable
	public final class Plain: Instantiable {
		public init(holder: Holder, lazyHolder: LazyHolder, flag: Int = 0) { self.holder = holder; self.lazyHolder = lazyHolder }
		@Instantiated let holder: Holder
		@Instantiated let lazyHolder: LazyHolder
	}

	@Instantiable
	public final class Owner: Instantiable, Sendable {
		public init(holder: Holder, value: SendableLazilyInstantiated<Value>, flag: Int = 0) { self.holder = holder; self.value = value }
		@Instantiated let holder: Holder
		@Instantiated let value: SendableLazilyInstantiated<Value>
	}

	@Instantiable
	public final class LazyHolder: Instantiable {
		public init(screen: LazilyInstantiated<Screen>, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: LazilyInstantiated<Screen>
	}

	@Instantiable(generateMock: true)
	public final class Holder: Instantiable, Sendable {
		public init(screen: Screen, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: Screen
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
		public init(reader: Reader, value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.reader = reader; self.value = value }
		@Instantiated let reader: Reader
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable
	public final class Reader: Instantiable, Sendable {
		public init(value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.value = value }
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable
	public final class Value: Instantiable, Sendable {
		public init(flag: Int = 0) {}
	}
	"""

	/// The mocked type’s required receive pins its own `Leaf`, and the `Leaf` beneath the promoted `Source` reads the
	/// token `Reader` requires.
	private static let promotedDependencyBesidePin: OnlyIfAvailableApartShape = .init(
		name: "promotedDependencyBesidePin",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf, source: Source) {
			        self.token = token
			        self.leaf = leaf
			        self.source = source
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			    @Received let source: Source
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type’s required receive pins its own `Leaf`, which builds a child, so that its one function takes the
	/// token, and the `Leaf` beneath the promoted `Source` reads the token `Reader` requires.
	private static let pinnedPlaceWithFunctionBesidePromotedDependency: OnlyIfAvailableApartShape = .init(
		name: "pinnedPlaceWithFunctionBesidePromotedDependency",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf, source: Source) {
			        self.token = token
			        self.leaf = leaf
			        self.source = source
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			    @Received let source: Source
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, detail: Detail) {
			        self.token = token
			        self.detail = detail
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let detail: Detail
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type’s required receive pins the `Leaf`, which builds a child, beneath its own `Holder`, and the `Leaf`
	/// beneath the promoted `Source` reads the token `Reader` requires.
	private static let pinnedPlaceBeneathChildBesidePromotedDependency: OnlyIfAvailableApartShape = .init(
		name: "pinnedPlaceBeneathChildBesidePromotedDependency",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, holder: Holder, source: Source) {
			        self.token = token
			        self.holder = holder
			        self.source = source
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let holder: Holder
			    @Received let source: Source
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, detail: Detail) {
			        self.token = token
			        self.detail = detail
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let detail: Detail
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type’s required receive pins the `Leaf`, which builds a child, beneath its own `Holder`, declared after
	/// the promoted `Source`, and the `Leaf` beneath the promoted `Source` reads the token `Reader` requires.
	private static let pinnedPlaceBeneathChildBuiltAfterPromotedDependency: OnlyIfAvailableApartShape = .init(
		name: "pinnedPlaceBeneathChildBuiltAfterPromotedDependency",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, source: Source, holder: Holder) {
			        self.token = token
			        self.source = source
			        self.holder = holder
			    }

			    @Received let token: Instantiator<Token>
			    @Received let source: Source
			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, detail: Detail) {
			        self.token = token
			        self.detail = detail
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let detail: Detail
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// A required receive on a lazy cycle is above the receive only on the second lap, which calls the member’s one
	/// function again, so that it reads the override as the first lap does.
	private static let requiredReceiveOnSecondLap: OnlyIfAvailableApartShape = .init(
		name: "requiredReceiveOnSecondLap",
		mockRoot: "Root",
		laterProbes: ["Root.mock(safeDIOverrides: .init(token_Token: Token())).aBuilder.instantiate().b.aBuilder.instantiate()"],
		files: [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(leaf: Leaf, b: B) {
			        self.leaf = leaf
			        self.b = b
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let b: B
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(token: Instantiator<Token>, aBuilder: Instantiator<A>) {
			        self.token = token
			        self.aBuilder = aBuilder
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// A required receive above pins the receive at every lap while the mocked type’s own `Other` reads the override.
	private static let requiredReceiveAbovePins: OnlyIfAvailableApartShape = .init(
		name: "requiredReceiveAbovePins",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(value_Draft: Draft())).nextBuilder.instantiate().screenBuilder.instantiate()"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true) public final class Screen: Instantiable {
			    @Instantiated let other: Other
			    @Instantiated let nextBuilder: Instantiator<Next>
			    public init(other: Other, nextBuilder: Instantiator<Next>) { self.other = other; self.nextBuilder = nextBuilder }
			}

			@Instantiable public final class Value: Instantiable { public init() {} }

			public final class Draft {}

			@Instantiable public final class Next: Instantiable {
			    @Received let value: Value
			    @Instantiated let detail: Detail
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    public init(value: Value, detail: Detail, screenBuilder: Instantiator<Screen>) { self.value = value; self.detail = detail; self.screenBuilder = screenBuilder }
			}

			@Instantiable public final class Detail: Instantiable {
			    @Received(onlyIfAvailable: true) let value: Draft?
			    public init(value: Draft?) { self.value = value }
			}

			@Instantiable public final class Other: Instantiable {
			    @Received(onlyIfAvailable: true) let value: Draft?
			    public init(value: Draft?) { self.value = value }
			}
			""",
		],
	)

	/// `Relay` renames the rename `Holder` declares: beneath `Holder` it reads the rename, and beside it the mock root’s
	/// override of the rename’s label.
	private static let renameOfRenameBuiltBesideAndBeneathItsFulfillingRename: OnlyIfAvailableApartShape = .init(
		name: "renameOfRenameBuiltBesideAndBeneathItsFulfillingRename",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(renamedService: Service()))"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(service: Service, holder: Holder, relay: Relay) {
			        self.service = service
			        self.holder = holder
			        self.relay = relay
			    }

			    @Instantiated let service: Service
			    @Instantiated let holder: Holder
			    @Instantiated let relay: Relay
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(renamedService: Service?, relay: Relay) {
			        self.renamedService = renamedService
			        self.relay = relay
			    }

			    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) let renamedService: Service?
			    @Instantiated let relay: Relay
			}
			""",
			"Relay.swift": """
			@Instantiable
			public final class Relay: Instantiable {
			    public init(renamedAgain: Service?) {
			        self.renamedAgain = renamedAgain
			    }

			    @Received(fulfilledByDependencyNamed: "renamedService", ofType: Service?.self, onlyIfAvailable: true) let renamedAgain: Service?
			}
			""",
			"Service.swift": """
			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// `Relay`, built before `Holder`, renames the rename `Holder` declares: beside `Holder` it reads the mock root’s
	/// override of the rename’s label, and beneath it the rename, so that its one function takes the label as a parameter.
	private static let renameOfRenameBuiltBeforeItsFulfillingRename: OnlyIfAvailableApartShape = .init(
		name: "renameOfRenameBuiltBeforeItsFulfillingRename",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(renamedService: Service()))"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(relay: Relay, service: Service, holder: Holder) {
			        self.relay = relay
			        self.service = service
			        self.holder = holder
			    }

			    @Instantiated let relay: Relay
			    @Instantiated let service: Service
			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(renamedService: Service?, relay: Relay) {
			        self.renamedService = renamedService
			        self.relay = relay
			    }

			    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) let renamedService: Service?
			    @Instantiated let relay: Relay
			}
			""",
			"Relay.swift": """
			@Instantiable
			public final class Relay: Instantiable {
			    public init(renamedAgain: Service?) {
			        self.renamedAgain = renamedAgain
			    }

			    @Received(fulfilledByDependencyNamed: "renamedService", ofType: Service?.self, onlyIfAvailable: true) let renamedAgain: Service?
			}
			""",
			"Service.swift": """
			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type receives a label in one form and instantiates a builder whose tree receives it only if available in
	/// another, which the mock root binds from its override; a received alias of that builder reads the override. The
	/// instantiated builder’s call passes `nil`, since the type’s own receive hides the override, and the alias’s call
	/// passes the override, though one function serves both.
	private static let instantiatedBuilderBesideAliasReadingOverride: OnlyIfAvailableApartShape = .init(
		name: "instantiatedBuilderBesideAliasReadingOverride",
		mockRoot: "Panel",
		mockCall: "Panel.mock(items_Value: Value(), safeDIOverrides: .init(items: Instantiator { Value() }))",
		laterProbes: ["Panel.mock(items_Value: Value(), safeDIOverrides: .init(items: Instantiator { Value() })).pageBuilder.instantiate()", "Panel.mock(items_Value: Value(), safeDIOverrides: .init(items: Instantiator { Value() })).pageBuilderAlias?.instantiate()"],
		files: [
			"Value.swift": """
			public final class Value: Instantiable {}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, pageBuilderAlias: Instantiator<Page>?, items: LazilyInstantiated<Value>) {
			        self.pageBuilder = pageBuilder
			        self.pageBuilderAlias = pageBuilderAlias
			        self.items = items
			    }

			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Received let pageBuilderAlias: Instantiator<Page>?
			    @Received let items: LazilyInstantiated<Value>
			}
			""",
			"Page.swift": """
			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>, items: Instantiator<Value>?) {
			        self.leafBuilder = leafBuilder
			        self.items = items
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			    @Received(onlyIfAvailable: true) let items: Instantiator<Value>?
			}
			""",
		],
	)

	/// A place built beneath an instantiated child receives itself only if available beneath its own builder, and a later
	/// sibling instantiates a builder of the same type: no declaration sits above the first place’s call, which passes
	/// `nil` already, and the builder’s call passes the mock root’s override.
	/// `Screen` receives `token` only if available as a `Badge`, and the `Reader` it builds renames `token` only if
	/// available as a `Token`, a form the receive above does not provide: the mock names the two overrides of `token`
	/// apart, and the rename reads the `Token` one, as the walk binds it.
	private static let renameBeneathMockedTypesReceiveOfLabelInAnotherForm: OnlyIfAvailableApartShape = .init(
		name: "renameBeneathMockedTypesReceiveOfLabelInAnotherForm",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(token_Token: Token())).reader.tokenAlias"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Badge?, reader: Reader) {
			        self.token = token
			        self.reader = reader
			    }

			    @Received(onlyIfAvailable: true) let token: Badge?
			    @Instantiated let reader: Reader
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(tokenAlias: Token?) {
			        self.tokenAlias = tokenAlias
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// A constant beneath the mock root’s call of a function, `Reader` built by `Feed`, receives `session` only if available,
	/// and a sibling, `Profile`, builds its own `session` lazily beside another `Reader`: the two calls of `Reader` see the
	/// label under the names apart the mock binds (the override’s wrapper) and `Profile`’s own. `Feed`’s function takes
	/// `session`, which the mock root’s body passes its wrapper of the override, as the walk’s nested function reads it.
	private static let nearestFunctionAboveRendererTakesRootsName: OnlyIfAvailableApartShape = .init(
		name: "nearestFunctionAboveRendererTakesRootsName",
		mockRoot: "Hub",
		laterProbes: ["Hub.mock(safeDIOverrides: .init(session: Session())).feed.reader.session?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(session: LazilyInstantiated<Session>?) {
			        self.session = session
			    }
			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"Profile.swift": """
			@Instantiable
			public final class Profile: Instantiable {
			    public init(reader: Reader, session: LazilyInstantiated<Session>) {
			        self.reader = reader
			        self.session = session
			    }
			    @Instantiated let reader: Reader
			    @Instantiated let session: LazilyInstantiated<Session>
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(feed: Feed, profile: Profile) {
			        self.feed = feed
			        self.profile = profile
			    }
			    @Instantiated let feed: Feed
			    @Instantiated let profile: Profile
			}
			""",
		],
	)

	/// As above, where `Reader` builds a `Gauge` first and reads `session` through a rename only if available: `Feed`’s
	/// function takes the label in the optional form the rename receives.
	private static let nearestFunctionAboveRenameReaderTakesRootsName: OnlyIfAvailableApartShape = .init(
		name: "nearestFunctionAboveRenameReaderTakesRootsName",
		mockRoot: "Hub",
		laterProbes: ["Hub.mock(safeDIOverrides: .init(session: Session())).feed.reader.renamedSession?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
			"Gauge.swift": """
			@Instantiable
			public final class Gauge: Instantiable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(gauge: Gauge, renamedSession: LazilyInstantiated<Session>?) {
			        self.gauge = gauge
			        self.renamedSession = renamedSession
			    }
			    @Instantiated let gauge: Gauge
			    @Received(fulfilledByDependencyNamed: "session", ofType: LazilyInstantiated<Session>.self, onlyIfAvailable: true) let renamedSession: LazilyInstantiated<Session>?
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"Profile.swift": """
			@Instantiable
			public final class Profile: Instantiable {
			    public init(reader: Reader, session: LazilyInstantiated<Session>) {
			        self.reader = reader
			        self.session = session
			    }
			    @Instantiated let reader: Reader
			    @Instantiated let session: LazilyInstantiated<Session>
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(feed: Feed, profile: Profile) {
			        self.feed = feed
			        self.profile = profile
			    }
			    @Instantiated let feed: Feed
			    @Instantiated let profile: Profile
			}
			""",
		],
	)

	/// As above, where the world holds builders whose facts the records fold (`Inbox` holds an `Instantiator<Store>`): the
	/// function the root’s body calls above `Store`, `Feed`’s, takes the label too.
	/// A type that holds a wrapper that is not `Sendable` is `@unchecked Sendable` here only so that the fixture compiles:
	/// SafeDI reads no conformance.
	private static let nearestFunctionAboveRendererTakesRootsNameInWorldWithCycleFacts: OnlyIfAvailableApartShape = .init(
		name: "nearestFunctionAboveRendererTakesRootsNameInWorldWithCycleFacts",
		mockRoot: "Hub",
		laterProbes: ["Hub.mock(safeDIOverrides: .init(session: Session())).feed.store.reader.session?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable, Sendable {
			    public init(session: SendableLazilyInstantiated<Session>?) {
			        self.session = session
			    }
			    @Received(onlyIfAvailable: true) let session: SendableLazilyInstantiated<Session>?
			}
			""",
			"Avatar.swift": """
			@Instantiable
			public final class Avatar: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Store.swift": """
			@Instantiable
			public final class Store: Instantiable, Sendable {
			    public init(avatar: SendableLazilyInstantiated<Avatar>, badge: Badge, reader: Reader) {
			        self.avatar = avatar
			        self.badge = badge
			        self.reader = reader
			    }
			    @Instantiated let avatar: SendableLazilyInstantiated<Avatar>
			    @Instantiated let badge: Badge
			    @Instantiated let reader: Reader
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable, Sendable {
			    public init(store: Store) {
			        self.store = store
			    }
			    @Instantiated let store: Store
			}
			""",
			"Inbox.swift": """
			@Instantiable
			public final class Inbox: Instantiable, @unchecked Sendable {
			    public init(session: SendableLazilyInstantiated<Session>, storeBuilder: Instantiator<Store>) {
			        self.session = session
			        self.storeBuilder = storeBuilder
			    }
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			    @Instantiated let storeBuilder: Instantiator<Store>
			}
			""",
			"Profile.swift": """
			@Instantiable
			public final class Profile: Instantiable, @unchecked Sendable {
			    public init(store: LazilyInstantiated<Store>, session: SendableLazilyInstantiated<Session>) {
			        self.store = store
			        self.session = session
			    }
			    @Instantiated let store: LazilyInstantiated<Store>
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
			    public init(feed: Feed, inbox: Inbox, profile: Profile) {
			        self.feed = feed
			        self.inbox = inbox
			        self.profile = profile
			    }
			    @Instantiated let feed: Feed
			    @Instantiated let inbox: Inbox
			    @Instantiated let profile: Profile
			}
			""",
		],
	)

	/// A `LazilyInstantiated<Reader>`, whose own function builds `Reader`, is built beneath `Shelf`, where `Reader` reads the
	/// mock root’s `session` override, and beneath `Store`, which instantiates `session` itself: the function takes `session`,
	/// which each call passes the name its body sees.
	private static let lazyVariantTakesNameItsCallsSeeApartInWorldWithCycleFacts: OnlyIfAvailableApartShape = .init(
		name: "lazyVariantTakesNameItsCallsSeeApartInWorldWithCycleFacts",
		mockRoot: "Profile",
		laterProbes: ["Profile.mock(safeDIOverrides: .init(session: Session())).shelf.reader.instance.session?.instance", "Profile.mock().store.reader.instance.session?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable, Sendable {
			    public init(session: SendableLazilyInstantiated<Session>?) {
			        self.session = session
			    }
			    @Received(onlyIfAvailable: true) let session: SendableLazilyInstantiated<Session>?
			}
			""",
			"Store.swift": """
			@Instantiable
			public final class Store: Instantiable, @unchecked Sendable {
			    public init(session: SendableLazilyInstantiated<Session>, badge: Badge, reader: LazilyInstantiated<Reader>) {
			        self.session = session
			        self.badge = badge
			        self.reader = reader
			    }
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			    @Instantiated let badge: Badge
			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"Shelf.swift": """
			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(reader: LazilyInstantiated<Reader>) {
			        self.reader = reader
			    }
			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"Desk.swift": """
			@Instantiable
			public final class Desk: Instantiable, @unchecked Sendable {
			    public init(badgeBuilder: Instantiator<Badge>, reader: Reader, shelfBuilder: SendableInstantiator<Shelf>) {
			        self.badgeBuilder = badgeBuilder
			        self.reader = reader
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let badgeBuilder: Instantiator<Badge>
			    @Instantiated let reader: Reader
			    @Instantiated let shelfBuilder: SendableInstantiator<Shelf>
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable, @unchecked Sendable {
			    public init(storeBuilder: Instantiator<Store>, shelf: Shelf, session: SendableLazilyInstantiated<Session>) {
			        self.storeBuilder = storeBuilder
			        self.shelf = shelf
			        self.session = session
			    }
			    @Instantiated let storeBuilder: Instantiator<Store>
			    @Instantiated let shelf: Shelf
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			}
			""",
			"Inbox.swift": """
			@Instantiable
			public final class Inbox: Instantiable, Sendable {
			    public init(deskBuilder: SendableInstantiator<Desk>, session: SendableLazilyInstantiated<Session>) {
			        self.deskBuilder = deskBuilder
			        self.session = session
			    }
			    @Instantiated let deskBuilder: SendableInstantiator<Desk>
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			}
			""",
			"Profile.swift": """
			@Instantiable(generateMock: true)
			public final class Profile: Instantiable, @unchecked Sendable {
			    public init(desk: LazilyInstantiated<Desk>, store: Store, shelf: Shelf) {
			        self.desk = desk
			        self.store = store
			        self.shelf = shelf
			    }
			    @Instantiated let desk: LazilyInstantiated<Desk>
			    @Instantiated let store: Store
			    @Instantiated let shelf: Shelf
			}
			""",
			"Outbox.swift": """
			@Instantiable
			public final class Outbox: Instantiable, @unchecked Sendable {
			    public init(session: SendableLazilyInstantiated<Session>, shelfBuilder: Instantiator<Shelf>) {
			        self.session = session
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}
			""",
			"Hub.swift": """
			@Instantiable
			public final class Hub: Instantiable, @unchecked Sendable {
			    public init(feedBuilder: Instantiator<Feed>, inbox: Inbox, profile: Profile, outbox: Outbox) {
			        self.feedBuilder = feedBuilder
			        self.inbox = inbox
			        self.profile = profile
			        self.outbox = outbox
			    }
			    @Instantiated let feedBuilder: Instantiator<Feed>
			    @Instantiated let inbox: Inbox
			    @Instantiated let profile: Profile
			    @Instantiated let outbox: Outbox
			}
			""",
		],
	)

	/// `Pane`’s one function serves its place beneath `Plain`, which sees the mock root’s `token`, and its places beneath
	/// `Opener` and `Drawer`, which build their own: it takes `token` as a parameter, and its lazy `Reader` reads that
	/// parameter, not the mock root’s name apart (corpus seed 938).
	private static let mergedFunctionReadsItsOwnParameterBesideRootsName: OnlyIfAvailableApartShape = .init(
		name: "mergedFunctionReadsItsOwnParameterBesideRootsName",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock().opener.paneBuilder.instantiate().reader.instance.token?.instance", "Screen.mock().drawer.pane.instance.reader.instance.token?.instance"],
		files: [
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init() {}
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: SendableLazilyInstantiated<Token>?
			}
			""",
			"Reader.swift": """
			@Instantiable(generateMock: true)
			public final class Reader: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>?, helper: Instantiator<Helper>?, leaf: Leaf) {
			        self.token = token
			        self.helper = helper
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) let token: SendableLazilyInstantiated<Token>?
			    @Received(onlyIfAvailable: true) let helper: Instantiator<Helper>?
			    @Instantiated let leaf: Leaf
			}
			""",
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }

			    @Instantiated let reader: Reader
			}
			""",
			"Pane.swift": """
			@Instantiable
			public final class Pane: Instantiable {
			    public init(reader: LazilyInstantiated<Reader>) {
			        self.reader = reader
			    }

			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>, panel: Panel, helper: Instantiator<Helper>) {
			        self.token = token
			        self.panel = panel
			        self.helper = helper
			    }

			    @Instantiated let token: SendableLazilyInstantiated<Token>
			    @Instantiated let panel: Panel
			    @Instantiated let helper: Instantiator<Helper>
			}
			""",
			"Plain.swift": """
			@Instantiable
			public final class Plain: Instantiable {
			    public init(helper: Instantiator<Helper>, pane: Pane, panel: Panel) {
			        self.helper = helper
			        self.pane = pane
			        self.panel = panel
			    }

			    @Instantiated let helper: Instantiator<Helper>
			    @Instantiated let pane: Pane
			    @Instantiated let panel: Panel
			}
			""",
			"Opener.swift": """
			@Instantiable(generateMock: true)
			public final class Opener: Instantiable {
			    public init(paneBuilder: Instantiator<Pane>, token: SendableLazilyInstantiated<Token>, helper: Instantiator<Helper>) {
			        self.paneBuilder = paneBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let paneBuilder: Instantiator<Pane>
			    @Instantiated let token: SendableLazilyInstantiated<Token>
			    @Instantiated let helper: Instantiator<Helper>
			}
			""",
			"Drawer.swift": """
			@Instantiable(generateMock: true)
			public final class Drawer: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>, helper: Instantiator<Helper>, pane: LazilyInstantiated<Pane>) {
			        self.token = token
			        self.helper = helper
			        self.pane = pane
			    }

			    @Instantiated let token: SendableLazilyInstantiated<Token>
			    @Instantiated let helper: Instantiator<Helper>
			    @Instantiated let pane: LazilyInstantiated<Pane>
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(holder: Holder, plain: Plain, opener: Opener, helper: Instantiator<Helper>, drawer: Drawer) {
			        self.holder = holder
			        self.plain = plain
			        self.opener = opener
			        self.helper = helper
			        self.drawer = drawer
			    }

			    @Instantiated let holder: Holder
			    @Instantiated let plain: Plain
			    @Instantiated let opener: Opener
			    @Instantiated let helper: Instantiator<Helper>
			    @Instantiated let drawer: Drawer
			}
			""",
		],
	)

	/// `Screen` receives `token` as a `Token` and the `Holder` it promotes receives `token` only if available as a
	/// `Badge`, which the mock names apart; the `Reader` `Holder` builds renames `token` only if available as a `Token`, a
	/// form the receive above does not provide, and reads the mock root’s `token`, bound under its label, as the walk
	/// binds it.
	private static let renameBeneathPromotedReceiveOfLabelInAnotherFormRootBindsUnderLabel: OnlyIfAvailableApartShape = .init(
		name: "renameBeneathPromotedReceiveOfLabelInAnotherFormRootBindsUnderLabel",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock().holder.reader.tokenAlias"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Token, holder: Holder) {
			        self.token = token
			        self.holder = holder
			    }

			    @Received let token: Token
			    @Received let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: Badge?, reader: Reader) {
			        self.token = token
			        self.reader = reader
			    }

			    @Received(onlyIfAvailable: true) let token: Badge?
			    @Instantiated let reader: Reader
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(tokenAlias: Token?) {
			        self.tokenAlias = tokenAlias
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// `Screen` receives `entry` as a lazy wrapper of a type no `@Instantiable` declares, which the mock takes as a value
	/// and binds apart, and binds the `entry: Instantiator<Entry>?` that `Pane` receives only if available under the label
	/// itself. `Pane`’s builder, on a cycle, is one function for its place beneath `pane`, where `Screen`’s wrapper pins
	/// the label and `Pane` is passed `nil`, and for `paneBuilder`, which `Screen`’s alias reads and whose `Pane` is passed
	/// the mock root’s binding: the function takes the label as a parameter, as 2.4.5 passes each call (release
	/// acceptance seed 2005).
	private static let cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm: OnlyIfAvailableApartShape = .init(
		name: "cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm",
		mockRoot: "Screen",
		mockCall: "Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() }))",
		laterProbes: [
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).pane.entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).pane.paneBuilder.instantiate().entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().entry?.instantiate()",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().paneBuilder.instantiate().entry?.instantiate()",
		],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(pane: Pane, paneBuilderAlias: Instantiator<Pane>, entry: LazilyInstantiated<Entry>) {
			        self.pane = pane
			        self.paneBuilderAlias = paneBuilderAlias
			        self.entry = entry
			    }

			    @Instantiated let pane: Pane
			    @Received(fulfilledByDependencyNamed: "paneBuilder", ofType: Instantiator<Pane>.self) let paneBuilderAlias: Instantiator<Pane>
			    @Received let entry: LazilyInstantiated<Entry>
			}
			""",
			"Pane.swift": """
			@Instantiable
			public final class Pane: Instantiable {
			    public init(paneBuilder: Instantiator<Pane>, entry: Instantiator<Entry>?) {
			        self.paneBuilder = paneBuilder
			        self.entry = entry
			    }

			    @Instantiated let paneBuilder: Instantiator<Pane>
			    @Received(onlyIfAvailable: true) let entry: Instantiator<Entry>?
			}
			""",
			"Entry.swift": """
			public final class Entry: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// `Screen` requires `entry: LazilyInstantiated<Entry>`, which pins the `entry: Instantiator<Entry>?` that `Pane`
	/// receives only if available wherever `Mid`, its child, builds it, while the `Pane`s that `paneBuilderAlias` builds read the
	/// mock root’s binding of `entry`: `Mid`’s body binds `entry` to `nil`, and `Pane`’s one function, which serves its place
	/// beneath `Mid` and its cycle’s, takes `entry` as a parameter, as 2.4.5 passes each place (release acceptance seed 2005,
	/// a child between the mock root and the pinned place).
	private static let placePinnedBeneathChildSharesFunctionWithCycleVariant: OnlyIfAvailableApartShape = .init(
		name: "placePinnedBeneathChildSharesFunctionWithCycleVariant",
		mockRoot: "Screen",
		mockCall: "Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() }))",
		laterProbes: [
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).mid.pane.entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).mid.pane.paneBuilder.instantiate().entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().entry?.instantiate()",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().paneBuilder.instantiate().entry?.instantiate()",
		],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(mid: Mid, paneBuilderAlias: Instantiator<Pane>, entry: LazilyInstantiated<Entry>) {
			        self.mid = mid
			        self.paneBuilderAlias = paneBuilderAlias
			        self.entry = entry
			    }

			    @Instantiated let mid: Mid
			    @Received(fulfilledByDependencyNamed: "paneBuilder", ofType: Instantiator<Pane>.self) let paneBuilderAlias: Instantiator<Pane>
			    @Received let entry: LazilyInstantiated<Entry>
			}
			""",
			"Mid.swift": """
			@Instantiable
			public final class Mid: Instantiable {
			    public init(pane: Pane) {
			        self.pane = pane
			    }

			    @Instantiated let pane: Pane
			}
			""",
			"Pane.swift": """
			@Instantiable
			public final class Pane: Instantiable {
			    public init(paneBuilder: Instantiator<Pane>, entry: Instantiator<Entry>?) {
			        self.paneBuilder = paneBuilder
			        self.entry = entry
			    }

			    @Instantiated let paneBuilder: Instantiator<Pane>
			    @Received(onlyIfAvailable: true) let entry: Instantiator<Entry>?
			}
			""",
			"Entry.swift": """
			public final class Entry: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	private static let builderCalledWhereNoDeclarationSitsAbove: OnlyIfAvailableApartShape = .init(
		name: "builderCalledWhereNoDeclarationSitsAbove",
		mockRoot: "Panel",
		laterProbes: ["Panel.mock().second.holder.badgeBuilder.instantiate()", "Panel.mock().first.holderBuilder.instantiate().badgeBuilder.instantiate()"],
		files: [
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(second: Second, first: First) {
			        self.second = second
			        self.first = first
			    }

			    @Instantiated let second: Second
			    @Instantiated let first: First
			}
			""",
			"Second.swift": """
			@Instantiable
			public final class Second: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"First.swift": """
			@Instantiable
			public final class First: Instantiable {
			    public init(holderBuilder: Instantiator<Holder>) {
			        self.holderBuilder = holderBuilder
			    }

			    @Instantiated let holderBuilder: Instantiator<Holder>
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(badgeBuilder: Instantiator<Badge>) {
			        self.badgeBuilder = badgeBuilder
			    }

			    @Instantiated let badgeBuilder: Instantiator<Badge>
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init(holder: Holder?) {
			        self.holder = holder
			    }

			    @Received(onlyIfAvailable: true) let holder: Holder?
			}
			""",
		],
	)

	/// The mock root’s own call of a member of a builder loop comes after the root binds the label the member receives only
	/// if available, while the variant’s first call, beneath a lazy instance the root binds before that label, passes `nil`:
	/// the root’s call passes the root’s binding, as the walk does.
	private static let rootCallAfterRootBindsLabelFirstCallPassedNil: OnlyIfAvailableApartShape = .init(
		name: "rootCallAfterRootBindsLabelFirstCallPassedNil",
		mockRoot: "Panel",
		laterProbes: ["Panel.mock().pageBuilder.instantiate()", "Panel.mock().pageBuilder.instantiate().shelf.pageBuilder.instantiate()"],
		files: [
			"Root.swift": """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(lazyShelf: LazilyInstantiated<Shelf>, hub: Hub, pageBuilder: Instantiator<Page>, host: Host) {
			        self.lazyShelf = lazyShelf
			        self.hub = hub
			        self.pageBuilder = pageBuilder
			        self.host = host
			    }

			    @Instantiated let lazyShelf: LazilyInstantiated<Shelf>
			    @Instantiated let hub: Hub
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let host: Host
			}
			""",
			"Hub.swift": """
			@Instantiable
			public final class Hub: Instantiable {
			    public init(cardBuilder: Instantiator<Card>, lazyShelf: LazilyInstantiated<Shelf>?) {
			        self.cardBuilder = cardBuilder
			        self.lazyShelf = lazyShelf
			    }

			    @Instantiated let cardBuilder: Instantiator<Card>
			    @Received(onlyIfAvailable: true) let lazyShelf: LazilyInstantiated<Shelf>?
			}
			""",
			"Host.swift": """
			@Instantiable
			public final class Host: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, hub: Hub) {
			        self.pageBuilder = pageBuilder
			        self.hub = hub
			    }

			    @Received let pageBuilder: Instantiator<Page>
			    @Received let hub: Hub
			}
			""",
			"Page.swift": """
			@Instantiable
			public final class Page: Instantiable {
			    public init(shelf: Shelf, hub: Hub?) {
			        self.shelf = shelf
			        self.hub = hub
			    }

			    @Instantiated let shelf: Shelf
			    @Received(onlyIfAvailable: true) let hub: Hub?
			}
			""",
			"Shelf.swift": """
			@Instantiable
			public final class Shelf: Instantiable {
			    public init(pageBuilder: Instantiator<Page>) {
			        self.pageBuilder = pageBuilder
			    }

			    @Instantiated let pageBuilder: Instantiator<Page>
			}
			""",
			"Card.swift": """
			@Instantiable
			public final class Card: Instantiable {
			    public init(hub: Hub?, pageBuilder: Instantiator<Page>, lazyShelf: LazilyInstantiated<Shelf>) {
			        self.hub = hub
			        self.pageBuilder = pageBuilder
			        self.lazyShelf = lazyShelf
			    }

			    @Forwarded let hub: Hub?
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Received let lazyShelf: LazilyInstantiated<Shelf>
			}
			""",
		],
	)

	/// The mocked type receives `token` only if available, under its override, beside the parameter
	/// `mock()` takes, named apart, for `Detail`, which builds it and opens a cycle back to the mocked type: the mocked type built on
	/// the root reads the override, and built on the cycle reads `Detail`’s value, so its one function takes the name.
	private static let uncoveredValueOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredValueOnCycleBackToMockedType",
		mockRoot: "Screen",
		mockCall: "Screen.mock(token_Token: Token())",
		laterProbes: [
			"Screen.mock(token_Token: Token()).detailBuilder.instantiate()",
			"Screen.mock(token_Token: Token()).detailBuilder.instantiate().listBuilder.instantiate().screenBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token {
			    public init() {}
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detailBuilder: Instantiator<Detail>, token: Token?) {
			        self.detailBuilder = detailBuilder
			        self.token = token
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(listBuilder: Instantiator<List>, token: Token) {
			        self.listBuilder = listBuilder
			        self.token = token
			    }

			    @Instantiated let listBuilder: Instantiator<List>
			    @Instantiated let token: Token
			}
			""",
			"List.swift": """
			@Instantiable
			public final class List: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		],
	)

	/// The mocked type builds `token` lazily, which `mock()` takes, and opens a cycle back to itself through `Detail`,
	/// which receives it only if available, while a promoted `Helper` receives it through the other wrapper kind: `Detail`
	/// built from the root reads the root’s wrapper, and built on the cycle the wrapper the mocked type built again binds.
	private static let uncoveredLazyValueOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredLazyValueOnCycleBackToMockedType",
		mockRoot: "Screen",
		mockCall: "Screen.mock(token: Token(), token_LazilyInstantiated__Token: LazilyInstantiated { Token() })",
		laterProbes: [
			"Screen.mock(token: Token(), token_LazilyInstantiated__Token: LazilyInstantiated { Token() }).detailBuilder.instantiate()",
			"Screen.mock(token: Token(), token_LazilyInstantiated__Token: LazilyInstantiated { Token() }).detailBuilder.instantiate().listBuilder.instantiate().screenBuilder.instantiate().detailBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token: Sendable {
			    public init() {}
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detailBuilder: Instantiator<Detail>, token: LazilyInstantiated<Token>, helper: Helper) {
			        self.detailBuilder = detailBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let token: LazilyInstantiated<Token>
			    @Received let helper: Helper
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: SendableLazilyInstantiated<Token>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(listBuilder: Instantiator<List>, token: Token?) {
			        self.listBuilder = listBuilder
			        self.token = token
			    }

			    @Instantiated let listBuilder: Instantiator<List>
			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"List.swift": """
			@Instantiable
			public final class List: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		],
	)

	/// The mocked type declares `token`, which the mock cannot build, so `mock()` takes it, and makes a lazy wrapper of it
	/// apart for the promoted `Helper`, which receives the wrapper; the mocked type opens a cycle back to itself, and
	/// `Detail`, built from the root and on the cycle, receives `token` by value. The mocked type built again on the cycle
	/// declares `token` by value, which hides the wrapper from what it builds, but nothing beneath reads the wrapper, so
	/// both calls of `Detail` read `token` alike and its one function serves them.
	private static let uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType",
		mockRoot: "Screen",
		mockCall: "Screen.mock(token: Token())",
		laterProbes: [
			"Screen.mock(token: Token()).detailBuilder.instantiate()",
			"Screen.mock(token: Token()).screenBuilder.instantiate().detailBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token: Sendable {
			    public init() {}
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, detailBuilder: Instantiator<Detail>, token: Token, helper: Helper) {
			        self.screenBuilder = screenBuilder
			        self.detailBuilder = detailBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let token: Token
			    @Received let helper: Helper
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init(token: LazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: LazilyInstantiated<Token>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
		],
	)

	/// `Screen`, beneath the mocked type, builds `token` lazily, which `mock()` takes under its label beside the instance
	/// it takes for the promoted `Helper`’s other wrapper kind, named apart, and opens a cycle back to the mocked type
	/// through `Detail`, which receives `token` only if available: every `Detail` reads the instance of its own `Screen`’s
	/// wrapper, never the name apart.
	private static let uncoveredLazyValueOfChildOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredLazyValueOfChildOnCycleBackToMockedType",
		mockRoot: "Host",
		mockCall: "Host.mock(token_Token: Token(), token: LazilyInstantiated { Token() })",
		laterProbes: [
			"Host.mock(token_Token: Token(), token: LazilyInstantiated { Token() }).screenBuilder.instantiate().detailBuilder.instantiate()",
			"Host.mock(token_Token: Token(), token: LazilyInstantiated { Token() }).screenBuilder.instantiate().detailBuilder.instantiate().listBuilder.instantiate().hostBuilder.instantiate().screenBuilder.instantiate().detailBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token: Sendable {
			    public init() {}
			}
			""",
			"Host.swift": """
			@Instantiable(generateMock: true)
			public final class Host: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			"Screen.swift": """
			@Instantiable
			public final class Screen: Instantiable {
			    public init(detailBuilder: Instantiator<Detail>, token: LazilyInstantiated<Token>, helper: Helper) {
			        self.detailBuilder = detailBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let token: LazilyInstantiated<Token>
			    @Received let helper: Helper
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: SendableLazilyInstantiated<Token>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(listBuilder: Instantiator<List>, token: Token?) {
			        self.listBuilder = listBuilder
			        self.token = token
			    }

			    @Instantiated let listBuilder: Instantiator<List>
			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"List.swift": """
			@Instantiable
			public final class List: Instantiable {
			    public init(hostBuilder: Instantiator<Host>) {
			        self.hostBuilder = hostBuilder
			    }

			    @Instantiated let hostBuilder: Instantiator<Host>
			}
			""",
		],
	)

	/// `X` receives `logger` only if available and is built by the mock root `Top`, which receives `logger` as a `String`,
	/// and by `B`, which builds its own `Logger` before it. `Top`'s receive pins the label at the mock root's call of `X`
	/// only, not at `B`'s, so `X`'s one function takes `logger` from its calls: the mock root's call passes `nil` and `B`'s
	/// call passes `B`'s logger, as 2.4.5 builds them, where every call was passed `nil` before.
	@Test
	mutating func mock_passesReceiveItsCallerDeclares_whenMockRootPinsLabelAsAnotherTypeAtOnlyItsOwnCall() async throws {
		let fixture = """
		@Instantiable
		public final class Logger: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class X: Instantiable {
		    public init(logger: Logger?) {
		        self.logger = logger
		    }
		    @Received(onlyIfAvailable: true) public let logger: Logger?
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(logger: Logger, x: X) {
		        self.logger = logger
		        self.x = x
		    }
		    @Instantiated public let logger: Logger
		    @Instantiated public let x: X
		}

		@Instantiable(generateMock: true)
		public final class Top: Instantiable {
		    public init(x: X, logger: String, b: B) {
		        self.x = x
		        self.logger = logger
		        self.b = b
		    }
		    @Instantiated public let x: X
		    @Received public let logger: String
		    @Instantiated public let b: B
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Top true"])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture], generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "the mock root's X has no logger", expression: "Top.mock(logger: \"top\").x.logger == nil"),
				DifferentialValueProbe(name: "B's X reads B's logger", expression: "{ let b = Top.mock(logger: \"top\").b; return b.x.logger === b.logger }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe the mock root's X has no logger
		Bool true
		probe B's X reads B's logger
		Bool true

		""")
	}

	/// `Reader` receives `journal` only if available and is built by `Keeper`, which builds its own `Journal` before it,
	/// and by `Plain`, which declares no `journal`. The mock root `Screen` receives `journal` as a `String`, which pins the
	/// label at `Plain`'s call only, and binds no name apart of `Journal`: `Reader`'s one function takes `journal` from its
	/// calls, which `Plain` passes `nil` and `Keeper` its own journal, as 2.4.5 builds them, where the mock was refused.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenMockRootsReceiveOfLabelAsAnotherTypePinsOnlySomeCallsThroughAParent() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Leaf: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, leaf: Leaf) {
		        self.journal = journal
		        self.leaf = leaf
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let leaf: Leaf
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Plain: Instantiable {
		    public init(reader: Reader) {
		        self.reader = reader
		    }
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, keeper: Keeper, plain: Plain) {
		        self.journal = journal
		        self.keeper = keeper
		        self.plain = plain
		    }
		    @Received public let journal: String
		    @Instantiated public let keeper: Keeper
		    @Instantiated public let plain: Plain
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            keeper: Keeper.SafeDIMockConfiguration = .init(),
		            plain: Plain.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                keeper: keeper,
		                plain: plain
		            )
		        }

		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }
		        var plain: Plain.SafeDIMockConfiguration { __safeDI_storage.plain }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                keeper: Keeper.SafeDIMockConfiguration,
		                plain: Plain.SafeDIMockConfiguration
		            ) {
		                self.keeper = keeper
		                self.plain = plain
		            }

		            let keeper: Keeper.SafeDIMockConfiguration
		            let plain: Plain.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_reader(journal: Journal?, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, leaf) } else { Reader(journal: journal, leaf: leaf) }
		        }
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        func __safeDI_plain(safeDIOverrides: Plain.SafeDIMockConfiguration) -> Plain {
		            let reader: Reader = __safeDI_reader(journal: nil, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader) } else { Plain(reader: reader) }
		        }
		        let plain: Plain = __safeDI_plain(safeDIOverrides: safeDIOverrides.plain)
		        return Screen(journal: journal, keeper: keeper, plain: plain)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and is built by `Titled`, whose required receive of `journal` as a
	/// `String` pins the label for what it builds, and by `Keeper`, which builds its own `Journal` before it. The mock root
	/// binds no name apart of `Journal`: `Reader`'s one function takes `journal` from its calls, which `Titled` passes `nil`
	/// and `Keeper` its own journal, as 2.4.5 builds them, where the mock was refused.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenParentsRequiredReceiveOfLabelAsAnotherTypePinsOnlyItsCall() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Leaf: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, leaf: Leaf) {
		        self.journal = journal
		        self.leaf = leaf
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let leaf: Leaf
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_reader(journal: Journal?, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, leaf) } else { Reader(journal: journal, leaf: leaf) }
		        }
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader: Reader = __safeDI_reader(journal: nil, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and builds itself again through `readerBuilder`; `Titled`, whose
	/// required receive of `journal` as a `String` pins the label, builds it, and so does `Keeper`, which builds its own
	/// `Journal` first. `Reader`’s one function takes `journal`, which `Titled`’s call passes `nil`, `Keeper`’s its journal,
	/// and the cycle’s closing call what its own call was passed, as 2.4.5 builds each path.
	@Test
	mutating func mock_passesEachCallItsOwnAnswerAroundCycle_whenParentsRequiredReceiveOfLabelAsAnotherTypePinsOnlyItsCallOfCycleMember() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, readerBuilder: Instantiator<Reader>) {
		        self.journal = journal
		        self.readerBuilder = readerBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let readerBuilder: Instantiator<Reader>
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_reader(journal: Journal?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = Instantiator<Reader> { __safeDI_reader(journal: journal, __safeDI_entered: __safeDI_entered.entering(0, Reader.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(journal, readerBuilder) } else { Reader(journal: journal, readerBuilder: readerBuilder) }
		        }
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader: Reader = __safeDI_reader(journal: nil, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// The shape above with `Sendable` types and a `SendableInstantiator<Reader>`: the cycle’s `@Sendable` function takes
	/// `journal` as the other does, and each call passes its own answer, as 2.4.5 builds each path.
	@Test
	mutating func mock_passesEachCallItsOwnAnswerAroundSendableCycle_whenParentsRequiredReceiveOfLabelAsAnotherTypePinsOnlyItsCallOfCycleMember() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable, Sendable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable, Sendable {
		    public init(journal: Journal?, readerBuilder: SendableInstantiator<Reader>) {
		        self.journal = journal
		        self.readerBuilder = readerBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let readerBuilder: SendableInstantiator<Reader>
		}

		@Instantiable
		public final class Titled: Instantiable, Sendable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable, Sendable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable, Sendable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		        func __safeDI_reader(journal: Journal?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = SendableInstantiator<Reader> { __safeDI_readerBuilder(journal: journal, __safeDI_entered: __safeDI_entered.entering(0, Reader.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(journal, readerBuilder) } else { Reader(journal: journal, readerBuilder: readerBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_readerBuilder(journal: Journal?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = SendableInstantiator<Reader> { __safeDI_readerBuilder(journal: journal, __safeDI_entered: __safeDI_entered.entering(0, Reader.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(journal, readerBuilder) } else { Reader(journal: journal, readerBuilder: readerBuilder) }
		        }
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader: Reader = __safeDI_reader(journal: nil, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and is built by `Mid`, which declares it before its own `Journal` and
	/// so builds the journal first, by `Titled`, whose required receive of `journal` as a `String` pins the label, and by the
	/// mock root `Screen`, which receives `journal` as a `String`. `Mid`’s call passes its journal and the two pinned calls
	/// `nil`, as 2.4.5 does, where binding the label to `nil` for the whole function would pass `nil` at `Mid`’s call too.
	@Test
	mutating func mock_passesSiblingsDeclarationAtItsCall_whenSiblingDeclaredAfterCallIsBuiltBeforeItAndOtherCallsArePinned() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?) {
		        self.journal = journal
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Mid: Instantiable {
		    public init(reader: Reader, journal: Journal) {
		        self.reader = reader
		        self.journal = journal
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let journal: Journal
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, mid: Mid, titled: Titled, reader: Reader) {
		        self.journal = journal
		        self.mid = mid
		        self.titled = titled
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let mid: Mid
		    @Instantiated public let titled: Titled
		    @Instantiated public let reader: Reader
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init(),
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            reader: ((Journal?) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                titled: titled,
		                reader: reader
		            )
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }
		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var reader: ((Journal?) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration,
		                titled: Titled.SafeDIMockConfiguration,
		                reader: ((Journal?) -> Reader)?
		            ) {
		                self.mid = mid
		                self.titled = titled
		                self.reader = reader
		            }

		            let mid: Mid.SafeDIMockConfiguration
		            let titled: Titled.SafeDIMockConfiguration
		            let reader: ((Journal?) -> Reader)?
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(journal) } else { Reader(journal: journal) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, journal) } else { Mid(reader: reader, journal: journal) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(journal: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(journal: nil) }
		        return Screen(journal: journal, mid: mid, titled: titled, reader: reader)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `M` receives `token` only if available on the cycle `M` → `C` → `M`, and `Token` builds an `M` while it is being built,
	/// so that call passes `nil`; `Pinner`, whose required receive of `token` as a `Badge` pins the label, builds a `Reader`
	/// beside them, and so does `Keeper`. No pin reaches `M`, so its cycle is laid out with each call’s own answer, as 2.4.5
	/// builds it, and `Keeper`’s `Reader` reads `Keeper`’s token.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenCycleMemberReadsPinnedLabelNilWhereNoPinIsAboveIt() async throws {
		let fixture = """
		@Instantiable
		public final class Badge: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Token: Instantiable {
		    public init(m: M) {
		        self.m = m
		    }
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class M: Instantiable {
		    public init(token: Token?, cBuilder: Instantiator<C>) {
		        self.token = token
		        self.cBuilder = cBuilder
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		    @Instantiated public let cBuilder: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(token: Token, m: M) {
		        self.token = token
		        self.m = m
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(token: Token?) {
		        self.token = token
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		}

		@Instantiable
		public final class Pinner: Instantiable {
		    public init(token: Badge, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Received public let token: Badge
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(token: Token, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(c: C, pinner: Pinner, keeper: Keeper) {
		        self.c = c
		        self.pinner = pinner
		        self.keeper = keeper
		    }
		    @Instantiated public let c: C
		    @Instantiated public let pinner: Pinner
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Badge+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            c: C.SafeDIMockConfiguration = .init(),
		            token: (() -> Badge)? = nil,
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                c: c,
		                token: token,
		                pinner: pinner,
		                keeper: keeper
		            )
		        }

		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                c: C.SafeDIMockConfiguration,
		                token: (() -> Badge)?,
		                pinner: Pinner.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.c = c
		                self.token = token
		                self.pinner = pinner
		                self.keeper = keeper
		            }

		            let c: C.SafeDIMockConfiguration
		            let token: (() -> Badge)?
		            let pinner: Pinner.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_c(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.token))
		            let m: M = __safeDI_m(token: token, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, m) } else { C(token: token, m: m) }
		        }
		        func __safeDI_token(__safeDI_entered: __safeDI_Entered<Token.SafeDIMockConfiguration>) -> Token {
		            let m: M = __safeDI_m(token: nil, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(m) } else { Token(m: m) }
		        }
		        func __safeDI_m(token: Token?, __safeDI_entered: __safeDI_Entered<M.SafeDIMockConfiguration>) -> M {
		            let cBuilder = Instantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, C.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, cBuilder) } else { M(token: token, cBuilder: cBuilder) }
		        }
		        let c: C = __safeDI_c(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.c))
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(token: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Pinner(token: token, reader: reader) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.token))
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Keeper(token: token, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Root(c: c, pinner: pinner, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Badge+SafeDIMock.swift"] ?? "")")
	}

	/// `Mid` builds a `Reader` that receives `token` only if available before the `Token` it declares, which 2.4.5 hands it;
	/// `Pinner`’s required receive of `token` as a `String` pins the label for its `Reader`, beside the cycle `M` → `C` → `M`,
	/// whose `M` `Token` builds while it is being built. Each call passes its own answer, as 2.4.5 builds each.
	@Test
	mutating func mock_passesSiblingsDeclarationAtItsCall_whenWorldHoldsCycleWhoseMemberReadsLabelNilAroundItsCall() async throws {
		let fixture = """
		@Instantiable
		public final class Token: Instantiable {
		    public init(m: M) {
		        self.m = m
		    }
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class M: Instantiable {
		    public init(token: Token?, cBuilder: Instantiator<C>) {
		        self.token = token
		        self.cBuilder = cBuilder
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		    @Instantiated public let cBuilder: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(token: Token, m: M) {
		        self.token = token
		        self.m = m
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(token: Token?) {
		        self.token = token
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		}

		@Instantiable
		public final class Badge: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Pinner: Instantiable {
		    public init(token: String, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Received public let token: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Mid: Instantiable {
		    public init(reader: Reader, token: Token) {
		        self.reader = reader
		        self.token = token
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let token: Token
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(c: C, pinner: Pinner, mid: Mid) {
		        self.c = c
		        self.pinner = pinner
		        self.mid = mid
		    }
		    @Instantiated public let c: C
		    @Instantiated public let pinner: Pinner
		    @Instantiated public let mid: Mid
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Token+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            c: C.SafeDIMockConfiguration = .init(),
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            mid: Mid.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                c: c,
		                pinner: pinner,
		                mid: mid
		            )
		        }

		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                c: C.SafeDIMockConfiguration,
		                pinner: Pinner.SafeDIMockConfiguration,
		                mid: Mid.SafeDIMockConfiguration
		            ) {
		                self.c = c
		                self.pinner = pinner
		                self.mid = mid
		            }

		            let c: C.SafeDIMockConfiguration
		            let pinner: Pinner.SafeDIMockConfiguration
		            let mid: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_c(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.token))
		            let m: M = __safeDI_m(token: token, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, m) } else { C(token: token, m: m) }
		        }
		        func __safeDI_token(__safeDI_entered: __safeDI_Entered<Token.SafeDIMockConfiguration>) -> Token {
		            let m: M = __safeDI_m(token: nil, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(m) } else { Token(m: m) }
		        }
		        func __safeDI_m(token: Token?, __safeDI_entered: __safeDI_Entered<M.SafeDIMockConfiguration>) -> M {
		            let cBuilder = Instantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, C.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, cBuilder) } else { M(token: token, cBuilder: cBuilder) }
		        }
		        let c: C = __safeDI_c(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.c))
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(token: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Pinner(token: token, reader: reader) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.token))
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, token) } else { Mid(reader: reader, token: token) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        return Root(c: c, pinner: pinner, mid: mid)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Token+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader`, another module’s public mock, receives `journal` only if available; `Titled`, whose required receive of
	/// `journal` as a `String` pins the label, calls its mock, and so does `Keeper` beneath its own `Journal`. A public mock’s
	/// call is built in each caller’s body, so no call of it is pinned apart: `Titled`’s call passes `nil` and `Keeper`’s its
	/// journal, as 2.4.5 builds each.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallItsOwnAnswer_whenPublicMockOfAnotherModuleIsCalledBeneathPinAndBeneathDeclaration() async throws {
		let dependentModuleOutput = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Journal: Instantiable {
				    public init() {
				    }
				}

				@Instantiable(generateMock: .public)
				public final class Reader: Instantiable {
				    public init(journal: Journal?) {
				        self.journal = journal
				    }
				    @Received(onlyIfAvailable: true) public let journal: Journal?
				}
				""",
			],
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "DependentModule", "--package-name", "Example"],
		)
		let fixture = """
			import DependentModule

			@Instantiable
			public final class Titled: Instantiable {
			    public init(journal: String, reader: Reader) {
			        self.journal = journal
			        self.reader = reader
			    }
			    @Received public let journal: String
			    @Instantiated public let reader: Reader
			}

			@Instantiable
			public final class Keeper: Instantiable {
			    public init(journal: Journal, reader: Reader) {
			        self.journal = journal
			        self.reader = reader
			    }
			    @Instantiated public let journal: Journal
			    @Instantiated public let reader: Reader
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(journal: String, titled: Titled, keeper: Keeper) {
			        self.journal = journal
			        self.titled = titled
			        self.keeper = keeper
			    }
			    @Received public let journal: String
			    @Instantiated public let titled: Titled
			    @Instantiated public let keeper: Keeper
			}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [fixture],
				dependentModuleInfoPaths: [dependentModuleOutput.writtenModuleInfoOutputPath],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The verifier compiles one module, and `Reader` is declared in another.
				skipCompileVerification: true,
			)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Titled+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(DependentModule)
		import DependentModule
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(journal: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(journal) } else { Reader(journal: journal) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Titled+SafeDIMock.swift"] ?? "")")
	}

	/// `M` builds a `Reader`, which receives `token` only if available, on the cycle `M` → `C` → `M`, where `C` builds its
	/// own `Token`; `Pinner`, whose required receive of `token` as a `Badge` pins the label, builds a `Reader`, and so does
	/// `Keeper` beside a `Token` it declares after it. No path enters the cycle beneath the pin, so `M` takes `token` from
	/// each call, as 2.4.5 builds each.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenNoPathEntersCycleMemberHandingPinnedReadOnBeneathThePin() async throws {
		let fixture = """
		@Instantiable
		public final class Badge: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Token: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(token: Token?) {
		        self.token = token
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		}

		@Instantiable
		public final class M: Instantiable {
		    public init(reader: Reader, cBuilder: Instantiator<C>) {
		        self.reader = reader
		        self.cBuilder = cBuilder
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let cBuilder: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(token: Token, m: M) {
		        self.token = token
		        self.m = m
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class Pinner: Instantiable {
		    public init(token: Badge, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Received public let token: Badge
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(reader: Reader, token: Token) {
		        self.reader = reader
		        self.token = token
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let token: Token
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(cBuilder: Instantiator<C>, pinner: Pinner, keeper: Keeper) {
		        self.cBuilder = cBuilder
		        self.pinner = pinner
		        self.keeper = keeper
		    }
		    @Instantiated public let cBuilder: Instantiator<C>
		    @Instantiated public let pinner: Pinner
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Badge+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cBuilder: C.SafeDIMockConfiguration = .init(),
		            token: (() -> Badge)? = nil,
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cBuilder: cBuilder,
		                token: token,
		                pinner: pinner,
		                keeper: keeper
		            )
		        }

		        var cBuilder: C.SafeDIMockConfiguration { __safeDI_storage.cBuilder }
		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cBuilder: C.SafeDIMockConfiguration,
		                token: (() -> Badge)?,
		                pinner: Pinner.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.cBuilder = cBuilder
		                self.token = token
		                self.pinner = pinner
		                self.keeper = keeper
		            }

		            let cBuilder: C.SafeDIMockConfiguration
		            let token: (() -> Badge)?
		            let pinner: Pinner.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let token = if let safeDIBuilder = __safeDI_entered.configuration.token { safeDIBuilder() } else { Token() }
		            let m: M = __safeDI_m(token: token, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, m) } else { C(token: token, m: m) }
		        }
		        func __safeDI_m(token: Token?, __safeDI_entered: __safeDI_Entered<M.SafeDIMockConfiguration>) -> M {
		            let reader = if let safeDIBuilder = __safeDI_entered.configuration.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, C.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader, cBuilder) } else { M(reader: reader, cBuilder: cBuilder) }
		        }
		        let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.cBuilder)) }
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(token: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Pinner(token: token, reader: reader) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, token) } else { Keeper(reader: reader, token: token) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Root(cBuilder: cBuilder, pinner: pinner, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Badge+SafeDIMock.swift"] ?? "")")
	}

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// root of the run.
	private static let unavailableDependencyBeneathAnotherDeclarationOfItsLabel = """
	public protocol Signal: AnyObject {}

	public final class Ping: Signal {
		public init() {}
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
		public init(a: T4) {
			self.a = a
		}

		@Instantiated let a: T4
	}

	@Instantiable
	public final class T4: Instantiable {
		public init(b: T5, v2: (any Signal)?) {
			self.b = b
			self.v2 = v2
		}

		@Instantiated let b: T5
		@Instantiated(onlyIfAvailable: true) let v2: (any Signal)?
	}

	@Instantiable
	public final class T5: Instantiable {
		public init(v2: Instantiator<T6>) {
			self.v2 = v2
		}

		@Instantiated let v2: Instantiator<T6>
	}

	@Instantiable
	public final class T6: Instantiable {
		public init(c: T7) {
			self.c = c
		}

		@Instantiated let c: T7
	}

	@Instantiable
	public final class T7: Instantiable {
		public init(v2: (any Signal)?) {
			self.v2 = v2
		}

		@Instantiated(onlyIfAvailable: true) let v2: (any Signal)?
	}
	"""

	private static let renameOfOverrideNamedApartBesideValueOfLabel = """
	@Instantiable
	public final class X: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class T6: Instantiable {
		public init(v1: X) {
			self.v1 = v1
		}

		@Received let v1: X
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
		public init(v2: T6, xv1: T6?) {
			self.v2 = v2
			self.xv1 = xv1
		}

		@Received let v2: T6
		@Received(fulfilledByDependencyNamed: "v1", ofType: T6.self, onlyIfAvailable: true) let xv1: T6?
	}
	"""

	private static let renameOfLazyWrapperSeenByOneOfTwoSiblings = """
	@Instantiable(generateMock: true)
	public final class M: Instantiable {
		public init(g: G) {
			self.g = g
		}

		@Instantiated let g: G
	}

	@Instantiable(generateMock: true)
	public final class G: Instantiable {
		public init(a: A, x: LazilyInstantiated<X2>, a2: A) {
			self.a = a
			self.x = x
			self.a2 = a2
		}

		@Instantiated let a: A
		@Instantiated let x: LazilyInstantiated<X2>
		@Instantiated let a2: A
	}

	@Instantiable(generateMock: true)
	public final class A: Instantiable {
		public init(y: X2?) {
			self.y = y
		}

		@Received(fulfilledByDependencyNamed: "x", ofType: X2.self, onlyIfAvailable: true) let y: X2?
	}

	@Instantiable
	public final class X2: Instantiable {
		public init(a: A) {
			self.a = a
		}

		@Received let a: A
	}
	"""

	private static let renameOfLazyWrapperReadThroughOptionalCycleParameter = """
	@Instantiable(generateMock: true)
	public final class T0: Instantiable {
		public init(v2: LazilyInstantiated<T2>, v4: T4) {
			self.v2 = v2
			self.v4 = v4
		}

		@Instantiated let v2: LazilyInstantiated<T2>
		@Instantiated let v4: T4
	}

	@Instantiable
	public final class T2: Instantiable {
		public init(y2: T2?, v4Builder: Instantiator<T4>) {
			self.y2 = y2
			self.v4Builder = v4Builder
		}

		@Received(fulfilledByDependencyNamed: "v2", ofType: T2.self, onlyIfAvailable: true) let y2: T2?
		@Instantiated let v4Builder: Instantiator<T4>
	}

	@Instantiable
	public final class T4: Instantiable {
		public init(v2Builder: Instantiator<T2>) {
			self.v2Builder = v2Builder
		}

		@Instantiated let v2Builder: Instantiator<T2>
	}
	"""

	private static let overrideReadByBuilderOnCycleBuiltTwoWays = """
	@Instantiable(generateMock: true)
	public final class Feed: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(pane: Pane) { self.pane = pane }
	    @Instantiated let pane: Pane
	}

	@Instantiable(generateMock: true)
	public final class Pane: Instantiable {
	    public init(cardBuilder: Instantiator<Card>) { self.cardBuilder = cardBuilder }
	    @Instantiated let cardBuilder: Instantiator<Card>
	}

	@Instantiable(generateMock: true)
	public final class Card: Instantiable {
	    public init(feedBuilder: Instantiator<Feed>, cardBuilder: Instantiator<Card>, pane: Pane?) {
	        self.feedBuilder = feedBuilder
	        self.cardBuilder = cardBuilder
	        self.pane = pane
	    }
	    @Instantiated let feedBuilder: Instantiator<Feed>
	    @Instantiated let cardBuilder: Instantiator<Card>
	    @Received(onlyIfAvailable: true) let pane: Pane?
	}
	"""

	private static let rootsLaterCallReadsWrapperBoundApart = """
	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateMock: true)
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>) { self.readerBuilder = readerBuilder }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	}

	@Instantiable(generateMock: true)
	public final class Loop: Instantiable {
	    public init(loopBuilder: Instantiator<Loop>, readerBuilder: Instantiator<Reader>, token: LazilyInstantiated<Token>) {
	        self.loopBuilder = loopBuilder
	        self.readerBuilder = readerBuilder
	        self.token = token
	    }
	    @Instantiated let loopBuilder: Instantiator<Loop>
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let token: LazilyInstantiated<Token>
	}

	@Instantiable(generateMock: true)
	public final class Reader: Instantiable {
	    public init(token: LazilyInstantiated<Token>?, loopBuilder: Instantiator<Loop>) {
	        self.token = token
	        self.loopBuilder = loopBuilder
	    }
	    @Received(onlyIfAvailable: true) let token: LazilyInstantiated<Token>?
	    @Received let loopBuilder: Instantiator<Loop>
	}
	"""

	/// `T7` receives `v7` only if available, and `M` builds it; `T5` builds an `M` with no `v7` above it, and builds a `T6`
	/// through an `Instantiator`, which forwards `v7` and builds another `M`. `M`’s one function takes `v7`, which `T5`’s call
	/// passes `nil` and `T6`’s the forwarded value, as 2.4.5 builds each.
	@Test
	mutating func mock_passesForwardedValueToSharedFunction_whenOnlyIfAvailableReceiveIsBeneathForwardOfItsLabelAndBeneathNoDeclaration() async throws {
		let fixture = """
		public protocol U1 {}
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(v2: T2) {
				self.v2 = v2
			}
			@Instantiated let v2: T2
		}
		@Instantiable
		public final class T2: Instantiable, @unchecked Sendable {
			public init(zv7: T5) {
				self.zv7 = zv7
			}
			@Received(fulfilledByDependencyNamed: "v7", ofType: T5.self) let zv7: T5
		}
		public protocol Q7: AnyObject {}
		@Instantiable(fulfillingAdditionalTypes: [Q7.self])
		public final class T7: Instantiable, Q7, @unchecked Sendable {
			public init(v7: T5?) {
				self.v7 = v7
			}
			@Received(onlyIfAvailable: true) let v7: T5?
		}
		@Instantiable
		public final class T5: Instantiable, @unchecked Sendable {
			public init(v6Builder: Instantiator<T6>, m: M, v7: T7) {
				self.v6Builder = v6Builder
				self.m = m
				self.v7 = v7
			}
			@Instantiated let v6Builder: Instantiator<T6>
			@Instantiated let m: M
			@Received let v7: T7
		}
		@Instantiable
		public final class T6: Instantiable, @unchecked Sendable {
			public init(v7: T5, m: M) {
				self.v7 = v7
				self.m = m
			}
			@Forwarded let v7: T5
			@Instantiated let m: M
		}
		@Instantiable
		public final class M: Instantiable, @unchecked Sendable {
			public init(w7: T7) {
				self.w7 = w7
			}
			@Instantiated let w7: T7
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v7_T7: ((T5?) -> T7)? = nil,
		            v7_T5: T5.SafeDIMockConfiguration = .init(),
		            v2: ((T5) -> T2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v7_T7: v7_T7,
		                v7_T5: v7_T5,
		                v2: v2
		            )
		        }

		        var v7_T7: ((T5?) -> T7)? { __safeDI_storage.v7_T7 }
		        var v7_T5: T5.SafeDIMockConfiguration { __safeDI_storage.v7_T5 }
		        var v2: ((T5) -> T2)? { __safeDI_storage.v2 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v7_T7: ((T5?) -> T7)?,
		                v7_T5: T5.SafeDIMockConfiguration,
		                v2: ((T5) -> T2)?
		            ) {
		                self.v7_T7 = v7_T7
		                self.v7_T5 = v7_T5
		                self.v2 = v2
		            }

		            let v7_T7: ((T5?) -> T7)?
		            let v7_T5: T5.SafeDIMockConfiguration
		            let v2: ((T5) -> T2)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v7_T7 = if let safeDIBuilder = safeDIOverrides.v7_T7 { safeDIBuilder(nil) } else { T7(v7: nil) }
		        func __safeDI_v6Builder(v7: T5, safeDIOverrides: T6.SafeDIMockConfiguration) -> T6 {
		            let v7_T5: T5 = v7
		            let m: M = __safeDI_m(v7_T5: v7_T5, safeDIOverrides: safeDIOverrides.m)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v7, m) } else { T6(v7: v7, m: m) }
		        }
		        func __safeDI_m(v7_T5: T5?, safeDIOverrides: M.SafeDIMockConfiguration) -> M {
		            let w7 = if let safeDIBuilder = safeDIOverrides.w7 { safeDIBuilder(v7_T5) } else { T7(v7: v7_T5) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(w7) } else { M(w7: w7) }
		        }
		        func __safeDI_v7_T5(safeDIOverrides: T5.SafeDIMockConfiguration) -> T5 {
		            let v7_T5: T5? = nil
		            let v7: T7 = v7_T7
		            let v6Builder = Instantiator<T6> {
		                __safeDI_v6Builder(v7: $0, safeDIOverrides: safeDIOverrides.v6Builder)
		            }
		            let m: M = __safeDI_m(v7_T5: v7_T5, safeDIOverrides: safeDIOverrides.m)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v6Builder, m, v7) } else { T5(v6Builder: v6Builder, m: m, v7: v7) }
		        }
		        let v7_T5: T5 = __safeDI_v7_T5(safeDIOverrides: safeDIOverrides.v7_T5)
		        func __safeDI_v2() -> T2 {
		            let zv7: T5 = v7_T5 // Declared as T2.zv7
		            return if let safeDIBuilder = safeDIOverrides.v2 { safeDIBuilder(zv7) } else { T2(zv7: zv7) }
		        }
		        let v2: T2 = __safeDI_v2()
		        return Root(v2: v2)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	/// `T5` renames `y`, an `X`, only if available; `T2` builds it beneath its required receive of `y` as a `Y`, which the mock
	/// root `T1` takes, and `T3`, which `T1` builds through an `Instantiator`, beneath its forward of `y` as an `X`. One statement
	/// of `T5` would read the forwarded `y` at `T2`’s call too, where it is a `Y`, so the records refuse the world.
	@Test
	mutating func mock_refusesWorld_whenRenameOnlyIfAvailableIsBeneathForwardOfItsLabelAndBeneathMockRootsBindingOfAnotherType() async {
		let fixture = """
		@Instantiable(fulfillingAdditionalTypes: [P.self], generateMock: true)
		public final class X: Instantiable, P, @unchecked Sendable {
			public init() {}
		}
		@Instantiable(generateMock: true)
		public final class Y: Instantiable, @unchecked Sendable {
			public init() {}
		}
		public protocol P {}
		public protocol Q {}
		@Instantiable(generateMock: true)
		public final class T1: Instantiable, @unchecked Sendable {
			public init(c2: T2, c3Builder: Instantiator<T3>) {
				self.c2 = c2
				self.c3Builder = c3Builder
			}
			@Instantiated let c2: T2
			@Instantiated let c3Builder: Instantiator<T3>
		}
		@Instantiable(generateMock: true)
		public final class T2: Instantiable, @unchecked Sendable {
			public init(c5: T5, y: Y) {
				self.c5 = c5
				self.y = y
			}
			@Instantiated let c5: T5
			@Received let y: Y
		}
		@Instantiable(generateMock: true)
		public final class T3: Instantiable, @unchecked Sendable {
			public init(y: X, c5: T5) {
				self.y = y
				self.c5 = c5
			}
			@Forwarded let y: X
			@Instantiated let c5: T5
		}
		@Instantiable(generateMock: true)
		public final class T5: Instantiable, @unchecked Sendable {
			public init(y2: X?) {
				self.y2 = y2
			}
			@Received(fulfilledByDependencyNamed: "y", ofType: X.self, onlyIfAvailable: true) let y2: X?
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["X.swift"]):11:1: error: SafeDI cannot yet generate code for `T1`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}

/// A fixture whose mock root’s calls answer a receive only if available apart.
struct OnlyIfAvailableApartShape: Sendable, CustomTestStringConvertible {
	let name: String
	let mockRoot: String
	/// The call of the mock root’s `mock()`, where it takes a parameter.
	var mockCall: String?
	/// Values the mock builds only when a builder it returns is called, such as a cycle’s second lap.
	var laterProbes: [String] = []
	let files: [String: String]

	var testDescription: String {
		name
	}
}
