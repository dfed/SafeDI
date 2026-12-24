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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Where the generated mocks of a module declare the functions of types built beneath a thread-safe builder and of types
/// on a loop: every mock nests them. Each test generates one module, compiles the output, and compares every generated
/// file in full; the module with a thread-safe builder also runs, and its values are those SafeDI 2.4.6 gives.
struct SafeDIToolMockPlacementThreadSafeAndLoopTests: ~Copyable {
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

	/// The module of
	/// `mock_nestsFunctionsBeneathThreadSafeBuilder_whenMainActorMockAndNoActorMockBuildThem`, entered from
	/// `Deck.mock` and `Feed.mock` with defaults, with overrides three levels down and with custom builders: every value
	/// equals what SafeDI 2.4.6 built from the same module.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenMainActorMockAndNoActorMockBuildTypesBeneathThreadSafeBuilder() async throws {
		let fixtureFiles = ["Types.swift": Self.threadSafeTwoMocksFixture]
		let output = try await generate(Self.threadSafeTwoMocksFixture)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: Self.threadSafeTwoMocksProgram,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == Self.threadSafeTwoMocksReleasedPrint + "\n")
	}

	/// `Deck` (main-actor) and `Feed` (no actor) each build `SendableInstantiator<Panel>`; beneath it `Panel` builds
	/// `Detail`, `Gauge` (not `Sendable`) and the main-actor `Badge`, whose construction is `nonisolated`. Each mock nests the
	/// functions, `@Sendable` and `nonisolated`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionsBeneathThreadSafeBuilder_whenMainActorMockAndNoActorMockBuildThem() async throws {
		let output = try await generate(Self.threadSafeTwoMocksFixture)
		#expect(output.generatedFiles == Self.threadSafeTwoMocksExpected)
	}

	/// `Meter`, with its own mock, is built at a plain place beneath `Hall` and beneath the thread-safe builder of `Panel` in
	/// each of two mocks: the plain place calls the function in `Meter`'s own extension, and each mock nests the `@Sendable`
	/// one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesOnlyPlainPlacesFunction_whenTypeIsBuiltAtPlainPlaceAndBeneathThreadSafeBuilder() async throws {
		let output = try await generate(Self.plainAndThreadSafePlaceFixture)
		#expect(output.generatedFiles == Self.plainAndThreadSafePlaceExpected)
	}

	/// The same types beneath a thread-safe builder, with `Deck` an actor.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionsBeneathThreadSafeBuilder_whenMockRootIsActor() async throws {
		let output = try await generate(Self.actorMockRootFixture)
		#expect(output.generatedFiles == Self.actorMockRootExpected)
	}

	/// The same types beneath a thread-safe builder, with `Gauge` built by a hand-written mock method.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionsBeneathThreadSafeBuilder_whenTypeBeneathIsBuiltByHandWrittenMockMethod() async throws {
		let output = try await generate(Self.handWrittenMockBeneathBuilderFixture)
		#expect(output.generatedFiles == Self.handWrittenMockBeneathBuilderExpected)
	}

	/// Two main-actor mocks, in a module compiled with the main actor as default isolation, each build
	/// `SendableInstantiator<Panel>`; `Panel` builds `Gauge`, which builds `Detail`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionsBeneathThreadSafeBuilder_whenModuleDefaultsToMainActor() async throws {
		let output = try await generate(Self.defaultMainActorFixture, verificationCompilerSettings: VerificationCompilerSettings(defaultIsolation: "MainActor"))
		#expect(output.generatedFiles == Self.defaultMainActorExpected)
	}

	/// A loop `Presenter` → `Store` → `Instantiator<Presenter>` entered from `Inbox.mock` and `Store.mock`. `Store` has a mock
	/// of its own, `Presenter` has none, and `Gauge` stands beside the loop: each mock nests all of them, with one place in the
	/// loop for each dependency.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsEveryFunction_whenLoopHoldsMemberWithMockAndMemberWithoutMock(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.loopMemberWithMockFixture : Self.loopMemberWithMockReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.loopMemberWithMockExpected : Self.loopMemberWithMockReversedExpected))
	}

	/// `Panel`, beneath the thread-safe builder of a main-actor mock and a mock on no actor, builds `Gauge` of module
	/// `Feature`. Both modules compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionsBeneathThreadSafeBuilder_whenTypeBeneathIsAnotherModules() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [Self.otherModulesTypeBeneathBuilderFeatureFixture]),
				ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [Self.otherModulesTypeBeneathBuilderMidFixture], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(try #require(output.modules["Mid"]).generatedFiles == Self.otherModulesTypeBeneathBuilderExpected)
	}

	// MARK: Private

	enum PropertyOrder: CaseIterable, CustomTestStringConvertible {
		case declared
		case reversed

		var testDescription: String {
			switch self {
			case .declared: "declared"
			case .reversed: "reversed"
			}
		}
	}

	private var filesToDelete: [URL]

	private mutating func generate(_ fixture: String, verificationCompilerSettings: VerificationCompilerSettings = VerificationCompilerSettings()) async throws -> TestOutput {
		try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["Types.swift": fixture],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: verificationCompilerSettings,
		)
	}

	private static let threadSafeTwoMocksProgram = #"""
	@MainActor func describe(_ panel: Panel) -> String {
	    let detail = panel.detailBuilder.instantiate()
	    return "panel id=\(panel.id) title=\(panel.title) gauge=\(panel.gauge.limit) badge=\(panel.badge.text) detail.gauge=\(detail.gauge.limit) detail.badge=\(detail.badge.text)"
	}
	let overrides = Panel.SafeDIMockConfiguration(
	    detailBuilder: .init(gauge: .init(limit: 41), badge: .init(text: "detail badge")),
	    gauge: .init(limit: 7),
	    badge: .init(text: "panel badge"),
	    title: "custom title"
	)
	let customBuilt = Panel.SafeDIMockConfiguration(
	    detailBuilder: .init(gauge: .init(limit: 5, { Gauge(limit: $0 * 100) })),
	    badge: .init({ clock, text in Badge(clock: clock, text: "built " + text) })
	)
	print("Deck.mock default: " + describe(Deck.mock().panelBuilder.instantiate(1)))
	print("Deck.mock overrides: " + describe(Deck.mock(safeDIOverrides: .init(panelBuilder: overrides)).panelBuilder.instantiate(2)))
	print("Deck.mock custom builders: " + describe(Deck.mock(safeDIOverrides: .init(panelBuilder: customBuilt)).panelBuilder.instantiate(3)))
	print("Feed.mock default: " + describe(Feed.mock().panelBuilder.instantiate(4)))
	print("Feed.mock overrides: " + describe(Feed.mock(safeDIOverrides: .init(panelBuilder: overrides)).panelBuilder.instantiate(5)))
	print("Feed.mock custom builders: " + describe(Feed.mock(safeDIOverrides: .init(panelBuilder: customBuilt)).panelBuilder.instantiate(6)))
	let deck = Deck.mock()
	let feed = Feed.mock()
	let fromDeck = deck.panelBuilder.instantiate(7)
	let fromFeed = feed.panelBuilder.instantiate(8)
	print("clock shared within Deck: \(fromDeck.clock === deck.clock) within Feed: \(fromFeed.clock === feed.clock) badge clock: \(fromDeck.badge.clock === deck.clock)")
	"""#

	private static let threadSafeTwoMocksReleasedPrint = #"""
	Deck.mock default: panel id=1 title=panel gauge=4 badge=badge detail.gauge=4 detail.badge=badge
	Deck.mock overrides: panel id=2 title=custom title gauge=7 badge=panel badge detail.gauge=41 detail.badge=detail badge
	Deck.mock custom builders: panel id=3 title=panel gauge=4 badge=built badge detail.gauge=500 detail.badge=badge
	Feed.mock default: panel id=4 title=panel gauge=4 badge=badge detail.gauge=4 detail.badge=badge
	Feed.mock overrides: panel id=5 title=custom title gauge=7 badge=panel badge detail.gauge=41 detail.badge=detail badge
	Feed.mock custom builders: panel id=6 title=panel gauge=4 badge=built badge detail.gauge=500 detail.badge=badge
	clock shared within Deck: true within Feed: true badge clock: true
	"""#

	private static let threadSafeTwoMocksFixture = #"""
	// On no actor, with its own mock, built by a thread-safe builder with a forwarded value.
	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(id: Int, detailBuilder: Instantiator<Detail>, gauge: Gauge, badge: Badge, clock: Clock, title: String = "panel") {
	        self.id = id
	        self.detailBuilder = detailBuilder
	        self.gauge = gauge
	        self.badge = badge
	        self.clock = clock
	        self.title = title
	    }
	    @Forwarded let id: Int
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let gauge: Gauge
	    @Instantiated let badge: Badge
	    @Received let clock: Clock
	    let title: String
	}

	// No mock of its own, built by a plain builder inside the thread-safe one.
	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: Gauge, badge: Badge, clock: Clock) {
	        self.gauge = gauge
	        self.badge = badge
	        self.clock = clock
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let badge: Badge
	    @Received let clock: Clock
	}

	// A main-actor type beneath the thread-safe builder, with its own mock. Its construction is spelled `nonisolated`,
	// the only form 2.4.6 compiles there.
	@MainActor
	@Instantiable(generateMock: true)
	public final class Badge: Instantiable {
	    nonisolated public init(clock: Clock, text: String = "badge") {
	        self.clock = clock
	        self.text = text
	    }
	    @Received let clock: Clock
	    let text: String
	}

	// On no actor, no mock of its own, not Sendable.
	@Instantiable
	public final class Gauge: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}

	@Instantiable
	public final class Clock: Instantiable, Sendable {
	    public init() {}
	}

	// A mock on the main actor.
	@MainActor
	@Instantiable(generateMock: true)
	public final class Deck: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
	        self.panelBuilder = panelBuilder
	        self.clock = clock
	    }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let clock: Clock
	}

	// A mock on no actor.
	@Instantiable(generateMock: true)
	public final class Feed: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
	        self.panelBuilder = panelBuilder
	        self.clock = clock
	    }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let clock: Clock
	}

	"""#

	private static let threadSafeTwoMocksExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            limit: @autoclosure @escaping @Sendable () -> Int = 4,
		            _ safeDIBuilder: (@Sendable (Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                limit: limit,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var limit: @Sendable () -> Int { __safeDI_storage.limit }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                limit: @escaping @Sendable () -> Int,
		                safeDIBuilder: (@Sendable (Int) -> Gauge)?
		            ) {
		                self.limit = limit
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let limit: @Sendable () -> Int
		            let safeDIBuilder: (@Sendable (Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                badge: badge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.badge = badge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Badge {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?
		            ) {
		                self.clock = clock
		            }

		            let clock: (() -> Clock)?
		        }
		    }

		    static func mock(
		        text: String = "badge",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Badge {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        return Badge(clock: clock, text: text)
		    }
		}
		#endif

		#if DEBUG
		extension Badge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            text: @autoclosure @escaping @Sendable () -> String = "badge",
		            _ safeDIBuilder: (@Sendable (Clock, String) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: @Sendable () -> String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Clock, String) -> Badge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                text: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Clock, String) -> Badge)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Clock, String) -> Badge)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                panelBuilder: panelBuilder
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.panelBuilder = panelBuilder
		            }

		            let clock: (() -> Clock)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        @Sendable nonisolated func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(id: Int, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, detailBuilder, gauge, badge, clock, safeDIOverrides.title()) } else { Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(id: $0, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Deck(panelBuilder: panelBuilder, clock: clock)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                panelBuilder: panelBuilder
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.panelBuilder = panelBuilder
		            }

		            let clock: (() -> Clock)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        @Sendable nonisolated func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(id: Int, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, detailBuilder, gauge, badge, clock, safeDIOverrides.title()) } else { Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(id: $0, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feed(panelBuilder: panelBuilder, clock: clock)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                detailBuilder: detailBuilder,
		                gauge: gauge,
		                badge: badge
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.detailBuilder = detailBuilder
		                self.gauge = gauge
		                self.badge = badge
		            }

		            let clock: (() -> Clock)?
		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        id: Int,
		        title: String = "panel",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		        }
		        let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		        let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		        return Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init(),
		            title: @autoclosure @escaping @Sendable () -> String = "panel",
		            _ safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder,
		                gauge: gauge,
		                badge: badge,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }
		        var title: @Sendable () -> String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration,
		                title: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)?
		            ) {
		                self.detailBuilder = detailBuilder
		                self.gauge = gauge
		                self.badge = badge
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		            let title: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let plainAndThreadSafePlaceFixture = #"""
	@Instantiable(generateMock: true)
	public final class Deck: Instantiable {
	    public init(hall: Hall, panelBuilder: SendableInstantiator<Panel>) {
	        self.hall = hall
	        self.panelBuilder = panelBuilder
	    }
	    @Instantiated let hall: Hall
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable(generateMock: true)
	public final class Feed: Instantiable {
	    public init(hall: Hall, panelBuilder: SendableInstantiator<Panel>) {
	        self.hall = hall
	        self.panelBuilder = panelBuilder
	    }
	    @Instantiated let hall: Hall
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(meter: Meter) { self.meter = meter }
	    @Instantiated let meter: Meter
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(meter: Meter, title: String = "panel") {
	        self.meter = meter
	        self.title = title
	    }
	    @Instantiated let meter: Meter
	    let title: String
	}

	// Built at a plain place (beneath `Hall`) and beneath the thread-safe builder (beneath `Panel`) in each mock.
	@Instantiable(generateMock: true)
	public final class Meter: Instantiable {
	    public init(limit: Int = 4) { self.limit = limit }
	    let limit: Int
	}

	"""#

	private static let plainAndThreadSafePlaceExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            meter: Meter.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Meter) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                meter: meter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var meter: Meter.SafeDIMockConfiguration { __safeDI_storage.meter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Meter) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                meter: Meter.SafeDIMockConfiguration,
		                safeDIBuilder: ((Meter) -> Hall)?
		            ) {
		                self.meter = meter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let meter: Meter.SafeDIMockConfiguration
		            let safeDIBuilder: ((Meter) -> Hall)?
		        }
		    }
		}

		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            meter: Meter.SafeDIMockConfiguration = .init(),
		            title: @autoclosure @escaping @Sendable () -> String = "panel",
		            _ safeDIBuilder: (@Sendable (Meter, String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                meter: meter,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var meter: Meter.SafeDIMockConfiguration { __safeDI_storage.meter }
		        var title: @Sendable () -> String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Meter, String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                meter: Meter.SafeDIMockConfiguration,
		                title: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Meter, String) -> Panel)?
		            ) {
		                self.meter = meter
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let meter: Meter.SafeDIMockConfiguration
		            let title: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Meter, String) -> Panel)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                panelBuilder: panelBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.hall = hall
		                self.panelBuilder = panelBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let meter: Meter = Meter.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.meter)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter) } else { Hall(meter: meter) }
		        }
		        let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		        @Sendable nonisolated func __safeDI_meter(safeDIOverrides: Meter.SafeDIMockConfiguration) -> Meter {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Meter(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let meter: Meter = __safeDI_meter(safeDIOverrides: safeDIOverrides.meter)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter, safeDIOverrides.title()) } else { Panel(meter: meter, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Deck(hall: hall, panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                panelBuilder: panelBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.hall = hall
		                self.panelBuilder = panelBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let meter: Meter = Meter.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.meter)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter) } else { Hall(meter: meter) }
		        }
		        let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		        @Sendable nonisolated func __safeDI_meter(safeDIOverrides: Meter.SafeDIMockConfiguration) -> Meter {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Meter(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let meter: Meter = __safeDI_meter(safeDIOverrides: safeDIOverrides.meter)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter, safeDIOverrides.title()) } else { Panel(meter: meter, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feed(hall: hall, panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Meter {
		    static func mock(
		        limit: Int = 4
		    ) -> Meter {
		        return Meter(limit: limit)
		    }
		}
		#endif

		#if DEBUG
		extension Meter {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            limit: @autoclosure @escaping @Sendable () -> Int = 4,
		            _ safeDIBuilder: (@Sendable (Int) -> Meter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                limit: limit,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var limit: @Sendable () -> Int { __safeDI_storage.limit }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int) -> Meter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                limit: @escaping @Sendable () -> Int,
		                safeDIBuilder: (@Sendable (Int) -> Meter)?
		            ) {
		                self.limit = limit
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let limit: @Sendable () -> Int
		            let safeDIBuilder: (@Sendable (Int) -> Meter)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Meter {
		    static func __safeDI_mockBuilder(safeDIOverrides: Meter.SafeDIMockConfiguration) -> Meter {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Meter(limit: safeDIOverrides.limit()) }
		    }
		}
		#endif
		"""#,
	]

	private static let actorMockRootFixture = #"""
	// On no actor, with its own mock, built by a thread-safe builder with a forwarded value.
	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(id: Int, detailBuilder: Instantiator<Detail>, gauge: Gauge, badge: Badge, clock: Clock, title: String = "panel") {
	        self.id = id
	        self.detailBuilder = detailBuilder
	        self.gauge = gauge
	        self.badge = badge
	        self.clock = clock
	        self.title = title
	    }
	    @Forwarded let id: Int
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let gauge: Gauge
	    @Instantiated let badge: Badge
	    @Received let clock: Clock
	    let title: String
	}

	// No mock of its own, built by a plain builder inside the thread-safe one.
	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: Gauge, badge: Badge, clock: Clock) {
	        self.gauge = gauge
	        self.badge = badge
	        self.clock = clock
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let badge: Badge
	    @Received let clock: Clock
	}

	// A main-actor type beneath the thread-safe builder, with its own mock. Its construction is spelled `nonisolated`,
	// the only form 2.4.6 compiles there.
	@MainActor
	@Instantiable(generateMock: true)
	public final class Badge: Instantiable {
	    nonisolated public init(clock: Clock, text: String = "badge") {
	        self.clock = clock
	        self.text = text
	    }
	    @Received let clock: Clock
	    let text: String
	}

	// On no actor, no mock of its own, not Sendable.
	@Instantiable
	public final class Gauge: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int
	}

	@Instantiable
	public final class Clock: Instantiable, Sendable {
	    public init() {}
	}

	// A mock root that is an actor.
	@Instantiable(generateMock: true)
	public actor Deck: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
	        self.panelBuilder = panelBuilder
	        self.clock = clock
	    }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let clock: Clock
	}

	// A mock on no actor.
	@Instantiable(generateMock: true)
	public final class Feed: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
	        self.panelBuilder = panelBuilder
	        self.clock = clock
	    }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let clock: Clock
	}

	"""#

	private static let actorMockRootExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            limit: @autoclosure @escaping @Sendable () -> Int = 4,
		            _ safeDIBuilder: (@Sendable (Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                limit: limit,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var limit: @Sendable () -> Int { __safeDI_storage.limit }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                limit: @escaping @Sendable () -> Int,
		                safeDIBuilder: (@Sendable (Int) -> Gauge)?
		            ) {
		                self.limit = limit
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let limit: @Sendable () -> Int
		            let safeDIBuilder: (@Sendable (Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                badge: badge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.badge = badge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Badge {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?
		            ) {
		                self.clock = clock
		            }

		            let clock: (() -> Clock)?
		        }
		    }

		    static func mock(
		        text: String = "badge",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Badge {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        return Badge(clock: clock, text: text)
		    }
		}
		#endif

		#if DEBUG
		extension Badge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            text: @autoclosure @escaping @Sendable () -> String = "badge",
		            _ safeDIBuilder: (@Sendable (Clock, String) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: @Sendable () -> String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Clock, String) -> Badge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                text: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Clock, String) -> Badge)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Clock, String) -> Badge)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (@Sendable () -> Clock)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                panelBuilder: panelBuilder
		            )
		        }

		        var clock: (@Sendable () -> Clock)? { __safeDI_storage.clock }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                clock: (@Sendable () -> Clock)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.panelBuilder = panelBuilder
		            }

		            let clock: (@Sendable () -> Clock)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        @Sendable nonisolated func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(id: Int, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, detailBuilder, gauge, badge, clock, safeDIOverrides.title()) } else { Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(id: $0, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Deck(panelBuilder: panelBuilder, clock: clock)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                panelBuilder: panelBuilder
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.panelBuilder = panelBuilder
		            }

		            let clock: (() -> Clock)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        @Sendable nonisolated func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(id: Int, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, detailBuilder, gauge, badge, clock, safeDIOverrides.title()) } else { Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(id: $0, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feed(panelBuilder: panelBuilder, clock: clock)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                detailBuilder: detailBuilder,
		                gauge: gauge,
		                badge: badge
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.detailBuilder = detailBuilder
		                self.gauge = gauge
		                self.badge = badge
		            }

		            let clock: (() -> Clock)?
		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        id: Int,
		        title: String = "panel",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		        }
		        let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		        let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		        return Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init(),
		            title: @autoclosure @escaping @Sendable () -> String = "panel",
		            _ safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder,
		                gauge: gauge,
		                badge: badge,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }
		        var title: @Sendable () -> String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration,
		                title: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)?
		            ) {
		                self.detailBuilder = detailBuilder
		                self.gauge = gauge
		                self.badge = badge
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		            let title: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let handWrittenMockBeneathBuilderFixture = #"""
	// On no actor, with its own mock, built by a thread-safe builder with a forwarded value.
	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(id: Int, detailBuilder: Instantiator<Detail>, gauge: Gauge, badge: Badge, clock: Clock, title: String = "panel") {
	        self.id = id
	        self.detailBuilder = detailBuilder
	        self.gauge = gauge
	        self.badge = badge
	        self.clock = clock
	        self.title = title
	    }
	    @Forwarded let id: Int
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let gauge: Gauge
	    @Instantiated let badge: Badge
	    @Received let clock: Clock
	    let title: String
	}

	// No mock of its own, built by a plain builder inside the thread-safe one.
	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: Gauge, badge: Badge, clock: Clock) {
	        self.gauge = gauge
	        self.badge = badge
	        self.clock = clock
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let badge: Badge
	    @Received let clock: Clock
	}

	// A main-actor type beneath the thread-safe builder, with its own mock. Its construction is spelled `nonisolated`,
	// the only form 2.4.6 compiles there.
	@MainActor
	@Instantiable(generateMock: true)
	public final class Badge: Instantiable {
	    nonisolated public init(clock: Clock, text: String = "badge") {
	        self.clock = clock
	        self.text = text
	    }
	    @Received let clock: Clock
	    let text: String
	}

	// On no actor, built through its hand-written mock method in mocks.
	@Instantiable
	public final class Gauge: Instantiable {
	    public init(limit: Int = 4) {
	        self.limit = limit
	    }
	    let limit: Int

	    #if DEBUG
	    static func mock(limit: Int = 40) -> Gauge {
	        Gauge(limit: limit)
	    }
	    #endif
	}

	@Instantiable
	public final class Clock: Instantiable, Sendable {
	    public init() {}
	}

	// A mock on the main actor.
	@MainActor
	@Instantiable(generateMock: true)
	public final class Deck: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
	        self.panelBuilder = panelBuilder
	        self.clock = clock
	    }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let clock: Clock
	}

	// A mock on no actor.
	@Instantiable(generateMock: true)
	public final class Feed: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
	        self.panelBuilder = panelBuilder
	        self.clock = clock
	    }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let clock: Clock
	}

	"""#

	private static let handWrittenMockBeneathBuilderExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            limit: @autoclosure @escaping @Sendable () -> Int = 40,
		            _ safeDIBuilder: (@Sendable (Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                limit: limit,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var limit: @Sendable () -> Int { __safeDI_storage.limit }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                limit: @escaping @Sendable () -> Int,
		                safeDIBuilder: (@Sendable (Int) -> Gauge)?
		            ) {
		                self.limit = limit
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let limit: @Sendable () -> Int
		            let safeDIBuilder: (@Sendable (Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                badge: badge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.badge = badge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (Gauge, Badge, Clock) -> Detail)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Badge {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?
		            ) {
		                self.clock = clock
		            }

		            let clock: (() -> Clock)?
		        }
		    }

		    static func mock(
		        text: String = "badge",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Badge {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        return Badge(clock: clock, text: text)
		    }
		}
		#endif

		#if DEBUG
		extension Badge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            text: @autoclosure @escaping @Sendable () -> String = "badge",
		            _ safeDIBuilder: (@Sendable (Clock, String) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: @Sendable () -> String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Clock, String) -> Badge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                text: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Clock, String) -> Badge)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Clock, String) -> Badge)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                panelBuilder: panelBuilder
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.panelBuilder = panelBuilder
		            }

		            let clock: (() -> Clock)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        @Sendable nonisolated func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge.mock(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(id: Int, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, detailBuilder, gauge, badge, clock, safeDIOverrides.title()) } else { Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(id: $0, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Deck(panelBuilder: panelBuilder, clock: clock)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                panelBuilder: panelBuilder
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.panelBuilder = panelBuilder
		            }

		            let clock: (() -> Clock)?
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        @Sendable nonisolated func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge.mock(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(id: Int, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, detailBuilder, gauge, badge, clock, safeDIOverrides.title()) } else { Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(id: $0, safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feed(panelBuilder: panelBuilder, clock: clock)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            clock: (() -> Clock)? = nil,
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                clock: clock,
		                detailBuilder: detailBuilder,
		                gauge: gauge,
		                badge: badge
		            )
		        }

		        var clock: (() -> Clock)? { __safeDI_storage.clock }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                clock: (() -> Clock)?,
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration
		            ) {
		                self.clock = clock
		                self.detailBuilder = detailBuilder
		                self.gauge = gauge
		                self.badge = badge
		            }

		            let clock: (() -> Clock)?
		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        id: Int,
		        title: String = "panel",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        let clock = if let safeDIBuilder = safeDIOverrides.clock { safeDIBuilder() } else { Clock() }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge.mock(limit: safeDIOverrides.limit()) }
		        }
		        func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(clock, safeDIOverrides.text()) } else { Badge(clock: clock, text: safeDIOverrides.text()) }
		        }
		        func __safeDI_detailBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, badge, clock) } else { Detail(gauge: gauge, badge: badge, clock: clock) }
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		        }
		        let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		        let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
		        return Panel(id: id, detailBuilder: detailBuilder, gauge: gauge, badge: badge, clock: clock, title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            badge: Badge.SafeDIMockConfiguration = .init(),
		            title: @autoclosure @escaping @Sendable () -> String = "panel",
		            _ safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder,
		                gauge: gauge,
		                badge: badge,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }
		        var title: @Sendable () -> String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                badge: Badge.SafeDIMockConfiguration,
		                title: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)?
		            ) {
		                self.detailBuilder = detailBuilder
		                self.gauge = gauge
		                self.badge = badge
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let badge: Badge.SafeDIMockConfiguration
		            let title: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Int, Instantiator<Detail>, Gauge, Badge, Clock, String) -> Panel)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let defaultMainActorFixture = #"""
	@Instantiable
	public final class Panel: Instantiable {
	    public init(gauge: Gauge) { self.gauge = gauge }
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init() {}
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Deck: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Feed: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	"""#

	private static let defaultMainActorExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            detail: (@Sendable () -> Detail)? = nil,
		            _ safeDIBuilder: (@Sendable (Detail) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: (@Sendable () -> Detail)? { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Detail) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                detail: (@Sendable () -> Detail)?,
		                safeDIBuilder: (@Sendable (Detail) -> Gauge)?
		            ) {
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: (@Sendable () -> Detail)?
		            let safeDIBuilder: (@Sendable (Detail) -> Gauge)?
		        }
		    }
		}

		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (Gauge) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Gauge) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (Gauge) -> Panel)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (Gauge) -> Panel)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            let detail = if let safeDIBuilder = safeDIOverrides.detail { safeDIBuilder() } else { Detail() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Gauge(detail: detail) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Panel(gauge: gauge) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Deck(panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            let detail = if let safeDIBuilder = safeDIOverrides.detail { safeDIBuilder() } else { Detail() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Gauge(detail: detail) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Panel(gauge: gauge) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feed(panelBuilder: panelBuilder)
		    }
		}
		#endif
		"""#,
	]

	private static let loopMemberWithMockFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(presenter: Presenter) { self.presenter = presenter }
	    @Instantiated let presenter: Presenter
	}

	// On the loop, without a mock of its own.
	@Instantiable
	public final class Presenter: Instantiable {
	    public init(store: Store, gauge: Gauge, title: String = "presenter") {
	        self.store = store
	        self.gauge = gauge
	        self.title = title
	    }
	    @Instantiated let store: Store
	    @Instantiated let gauge: Gauge
	    let title: String
	}

	// On the loop, with a mock of its own.
	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(presenterBuilder: Instantiator<Presenter>, name: String = "store") {
	        self.presenterBuilder = presenterBuilder
	        self.name = name
	    }
	    @Instantiated let presenterBuilder: Instantiator<Presenter>
	    let name: String
	}

	// Beside the loop, without a mock of its own.
	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let loopMemberWithMockExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Presenter {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            store: Store.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            title: String = "presenter",
		            _ safeDIBuilder: ((Store, Gauge, String) -> Presenter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                gauge: gauge,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Store, Gauge, String) -> Presenter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: Store.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Store, Gauge, String) -> Presenter)?
		            ) {
		                self.store = store
		                self.gauge = gauge
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let store: Store.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Store, Gauge, String) -> Presenter)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            presenter: Presenter.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Presenter) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                presenter: presenter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var presenter: Presenter.SafeDIMockConfiguration { __safeDI_storage.presenter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Presenter) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                presenter: Presenter.SafeDIMockConfiguration,
		                safeDIBuilder: ((Presenter) -> Hall)?
		            ) {
		                self.presenter = presenter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let presenter: Presenter.SafeDIMockConfiguration
		            let safeDIBuilder: ((Presenter) -> Hall)?
		        }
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
		nonisolated struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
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
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration
		            ) {
		                self.hall = hall
		            }

		            let hall: Hall.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_presenter(__safeDI_entered: __safeDI_Entered<Presenter.SafeDIMockConfiguration>) -> Presenter {
		            let store: Store = __safeDI_store(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.store))
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            return if __safeDI_entered.isLeftOut { Presenter(store: store, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(store, gauge, __safeDI_entered.configuration.title) } else { Presenter(store: store, gauge: gauge, title: __safeDI_entered.configuration.title) }
		        }
		        func __safeDI_store(__safeDI_entered: __safeDI_Entered<Store.SafeDIMockConfiguration>) -> Store {
		            let presenterBuilder = Instantiator<Presenter> {
		                __safeDI_presenter(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Presenter.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if __safeDI_entered.isLeftOut { Store(presenterBuilder: presenterBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(presenterBuilder, __safeDI_entered.configuration.name) } else { Store(presenterBuilder: presenterBuilder, name: __safeDI_entered.configuration.name) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let presenter: Presenter = __safeDI_presenter(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.presenter))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(presenter) } else { Hall(presenter: presenter) }
		        }
		        let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		        return Inbox(hall: hall)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            presenterBuilder: Presenter.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                presenterBuilder: presenterBuilder
		            )
		        }

		        var presenterBuilder: Presenter.SafeDIMockConfiguration { __safeDI_storage.presenterBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                presenterBuilder: Presenter.SafeDIMockConfiguration
		            ) {
		                self.presenterBuilder = presenterBuilder
		            }

		            let presenterBuilder: Presenter.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        name: String = "store",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_presenterBuilder(__safeDI_entered: __safeDI_Entered<Presenter.SafeDIMockConfiguration>) -> Presenter {
		            let store: Store = __safeDI_store(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.store))
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            return if __safeDI_entered.isLeftOut { Presenter(store: store, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(store, gauge, __safeDI_entered.configuration.title) } else { Presenter(store: store, gauge: gauge, title: __safeDI_entered.configuration.title) }
		        }
		        func __safeDI_store(__safeDI_entered: __safeDI_Entered<Store.SafeDIMockConfiguration>) -> Store {
		            let presenterBuilder = Instantiator<Presenter> {
		                __safeDI_presenterBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Presenter.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if __safeDI_entered.isLeftOut { Store(presenterBuilder: presenterBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(presenterBuilder, __safeDI_entered.configuration.name) } else { Store(presenterBuilder: presenterBuilder, name: __safeDI_entered.configuration.name) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        let presenterBuilder = Instantiator<Presenter> {
		            __safeDI_presenterBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.presenterBuilder, nearestOfType: true))
		        }
		        return Store(presenterBuilder: presenterBuilder, name: name)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            name: String = "store",
		            _ safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                name: name,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var name: String { __safeDI_storage.name }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                name: String,
		                safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)?
		            ) {
		                self.name = name
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let name: String
		            let safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let loopMemberWithMockReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(presenter: Presenter) { self.presenter = presenter }
	    @Instantiated let presenter: Presenter
	}

	// On the loop, without a mock of its own.
	@Instantiable
	public final class Presenter: Instantiable {
	    public init(store: Store, gauge: Gauge, title: String = "presenter") {
	        self.store = store
	        self.gauge = gauge
	        self.title = title
	    }
	    let title: String
	    @Instantiated let gauge: Gauge
	    @Instantiated let store: Store
	}

	// On the loop, with a mock of its own.
	@Instantiable(generateMock: true)
	public final class Store: Instantiable {
	    public init(presenterBuilder: Instantiator<Presenter>, name: String = "store") {
	        self.presenterBuilder = presenterBuilder
	        self.name = name
	    }
	    let name: String
	    @Instantiated let presenterBuilder: Instantiator<Presenter>
	}

	// Beside the loop, without a mock of its own.
	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let loopMemberWithMockReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Presenter {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            store: Store.SafeDIMockConfiguration = .init(),
		            title: String = "presenter",
		            _ safeDIBuilder: ((Store, Gauge, String) -> Presenter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                store: store,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Store, Gauge, String) -> Presenter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                store: Store.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Store, Gauge, String) -> Presenter)?
		            ) {
		                self.gauge = gauge
		                self.store = store
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let store: Store.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Store, Gauge, String) -> Presenter)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            presenter: Presenter.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Presenter) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                presenter: presenter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var presenter: Presenter.SafeDIMockConfiguration { __safeDI_storage.presenter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Presenter) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                presenter: Presenter.SafeDIMockConfiguration,
		                safeDIBuilder: ((Presenter) -> Hall)?
		            ) {
		                self.presenter = presenter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let presenter: Presenter.SafeDIMockConfiguration
		            let safeDIBuilder: ((Presenter) -> Hall)?
		        }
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
		nonisolated struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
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
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration
		            ) {
		                self.hall = hall
		            }

		            let hall: Hall.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_presenter(__safeDI_entered: __safeDI_Entered<Presenter.SafeDIMockConfiguration>) -> Presenter {
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            let store: Store = __safeDI_store(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.store))
		            return if __safeDI_entered.isLeftOut { Presenter(store: store, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(store, gauge, __safeDI_entered.configuration.title) } else { Presenter(store: store, gauge: gauge, title: __safeDI_entered.configuration.title) }
		        }
		        func __safeDI_store(__safeDI_entered: __safeDI_Entered<Store.SafeDIMockConfiguration>) -> Store {
		            let presenterBuilder = Instantiator<Presenter> {
		                __safeDI_presenter(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Presenter.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if __safeDI_entered.isLeftOut { Store(presenterBuilder: presenterBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(presenterBuilder, __safeDI_entered.configuration.name) } else { Store(presenterBuilder: presenterBuilder, name: __safeDI_entered.configuration.name) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let presenter: Presenter = __safeDI_presenter(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.presenter))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(presenter) } else { Hall(presenter: presenter) }
		        }
		        let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		        return Inbox(hall: hall)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            presenterBuilder: Presenter.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                presenterBuilder: presenterBuilder
		            )
		        }

		        var presenterBuilder: Presenter.SafeDIMockConfiguration { __safeDI_storage.presenterBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                presenterBuilder: Presenter.SafeDIMockConfiguration
		            ) {
		                self.presenterBuilder = presenterBuilder
		            }

		            let presenterBuilder: Presenter.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        name: String = "store",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_presenterBuilder(__safeDI_entered: __safeDI_Entered<Presenter.SafeDIMockConfiguration>) -> Presenter {
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            let store: Store = __safeDI_store(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.store))
		            return if __safeDI_entered.isLeftOut { Presenter(store: store, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(store, gauge, __safeDI_entered.configuration.title) } else { Presenter(store: store, gauge: gauge, title: __safeDI_entered.configuration.title) }
		        }
		        func __safeDI_store(__safeDI_entered: __safeDI_Entered<Store.SafeDIMockConfiguration>) -> Store {
		            let presenterBuilder = Instantiator<Presenter> {
		                __safeDI_presenterBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Presenter.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if __safeDI_entered.isLeftOut { Store(presenterBuilder: presenterBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(presenterBuilder, __safeDI_entered.configuration.name) } else { Store(presenterBuilder: presenterBuilder, name: __safeDI_entered.configuration.name) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        let presenterBuilder = Instantiator<Presenter> {
		            __safeDI_presenterBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.presenterBuilder, nearestOfType: true))
		        }
		        return Store(presenterBuilder: presenterBuilder, name: name)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            name: String = "store",
		            _ safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                name: name,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var name: String { __safeDI_storage.name }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                name: String,
		                safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)?
		            ) {
		                self.name = name
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let name: String
		            let safeDIBuilder: ((Instantiator<Presenter>, String) -> Store)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let otherModulesTypeBeneathBuilderFeatureFixture = #"""
	@Instantiable
	public final class Gauge: Instantiable {
	    public init(limit: Int = 4) { self.limit = limit }
	    let limit: Int
	}
	"""#

	private static let otherModulesTypeBeneathBuilderMidFixture = #"""
	import Feature

	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(gauge: Gauge, title: String = "panel") {
	        self.gauge = gauge
	        self.title = title
	    }
	    @Instantiated let gauge: Gauge
	    let title: String
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Deck: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable(generateMock: true)
	public final class Feed: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}
	"""#

	private static let otherModulesTypeBeneathBuilderExpected: [String: String] = [
		"Mid.swift": generatedFileHeader + #"""
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Deck {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Deck {
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, safeDIOverrides.title()) } else { Panel(gauge: gauge, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Deck(panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Feed {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder
		            )
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feed {
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, safeDIOverrides.title()) } else { Panel(gauge: gauge, title: safeDIOverrides.title()) }
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
		        }
		        return Feed(panelBuilder: panelBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration
		            ) {
		                self.gauge = gauge
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        title: String = "panel",
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.limit()) } else { Gauge(limit: safeDIOverrides.limit()) }
		        }
		        let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		        return Panel(gauge: gauge, title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            title: @autoclosure @escaping @Sendable () -> String = "panel",
		            _ safeDIBuilder: (@Sendable (Gauge, String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var title: @Sendable () -> String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Gauge, String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                title: @escaping @Sendable () -> String,
		                safeDIBuilder: (@Sendable (Gauge, String) -> Panel)?
		            ) {
		                self.gauge = gauge
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let title: @Sendable () -> String
		            let safeDIBuilder: (@Sendable (Gauge, String) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            limit: @autoclosure @escaping @Sendable () -> Int = 4,
		            _ safeDIBuilder: (@Sendable (Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                limit: limit,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var limit: @Sendable () -> Int { __safeDI_storage.limit }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                limit: @escaping @Sendable () -> Int,
		                safeDIBuilder: (@Sendable (Int) -> Gauge)?
		            ) {
		                self.limit = limit
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let limit: @Sendable () -> Int
		            let safeDIBuilder: (@Sendable (Int) -> Gauge)?
		        }
		    }
		}
		#endif

		"""#,
	]
}
