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

/// The rows of the mock worlds' shared graph (`MockWorldsRowsObservation`): a record per shared variant and set of
/// answers to the names its making read of a world's mock root, made once per module, each compared with the record the
/// world built whole makes of the same variant.
struct SafeDIToolMockWorldsRowsTests: ~Copyable {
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
	mutating func generate_makesEachRowAsWorldBuiltWholeMakesItsRecord_whenTwoMockRootsShareSubtreeOfEveryKind() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(store: SessionStore) {
					        self.store = store
					    }

					    @Instantiated let store: SessionStore
					}
					""",
					"""
					@Instantiable
					public struct SessionStore: Instantiable {
					    public init(session: LazilyInstantiated<Session>, tileBuilder: SendableInstantiator<Tile>, leaf: Leaf, ticker: Ticker) {
					        self.session = session
					        self.tileBuilder = tileBuilder
					        self.leaf = leaf
					        self.ticker = ticker
					    }

					    @Instantiated let session: LazilyInstantiated<Session>
					    @Instantiated let tileBuilder: SendableInstantiator<Tile>
					    @Instantiated let leaf: Leaf
					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Session: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Tile: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable {
					    public init(level: Int = 1) {
					        self.level = level
					    }

					    let level: Int
					}
					""",
					"""
					@Instantiable
					public struct Ticker: Instantiable {
					    public init(logger: Logger?) {
					        self.logger = logger
					    }

					    @Received(onlyIfAvailable: true) let logger: Logger?
					}
					""",
					"""
					public struct Logger {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 store: SessionStore, record, calls [1, 2, 3, 4]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v1 session: LazilyInstantiated<Session>, record, calls []
		  isSentToActor(d1): false
		  firstParentCapturesOverridesLocal(d1): false
		  sendableConfigurationTypeNames(): []
		2: v2 tileBuilder: SendableInstantiator<Tile>, record, calls []
		  hasExactlyOneParent(d2): true
		  sendableConfigurationTypeNames(): []
		3: v3 leaf: Leaf, record, calls []
		  firstParentCapturesOverridesLocal(d3): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		4: v4 ticker: Ticker, no row: reads only if available, calls []
		rows per variant: [1, 1, 1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// A record the worlds first call (a seed of the shared graph) has no parent there, and is never built by a root alone:
	/// a root’s own children are not shared.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesEachRowAsWorldBuiltWholeMakesItsRecord_whenWorldsFirstCallWrappersAndDefaultValuedLeaf() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(session: LazilyInstantiated<Session>, tileBuilder: SendableInstantiator<Tile>, leaf: Leaf) {
					        self.session = session
					        self.tileBuilder = tileBuilder
					        self.leaf = leaf
					    }

					    @Instantiated let session: LazilyInstantiated<Session>
					    @Instantiated let tileBuilder: SendableInstantiator<Tile>
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public struct Session: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Tile: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable {
					    public init(level: Int = 1) {
					        self.level = level
					    }

					    let level: Int
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// A node built in a `@Sendable` function is a record only where exactly one body builds it
		// (`NodeRecords.mockSendableRefusals(of:in:)`), which the shared graph does not say of a record the worlds call
		// first: each world answers it from the parents it reaches the record through, and the row logs the answer.
		#expect(report.printed == """
		rows:
		0: v0 session: LazilyInstantiated<Session>, record, calls []
		  isSentToActor(d0): false
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		1: v1 tileBuilder: SendableInstantiator<Tile>, record, calls []
		  hasExactlyOneParent(d1): true
		  sendableConfigurationTypeNames(): []
		2: v2 leaf: Leaf, record, calls []
		  firstParentCapturesOverridesLocal(d2): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		rows per variant: [1, 1, 1]
		worlds:
		AlphaScreen: [0, 1, 2]
		BetaScreen: [0, 1, 2]
		""")
		#expect(report.differences == [])
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesSameRowsHoweverManyRootsReachThem_whenMockRootsShareSubtree(rootCount: Int) async throws {
		var declarations = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			"""
		}
		declarations += [
			"""
			@Instantiable
			public struct Panel: Instantiable {
			    public init(store: SessionStore) {
			        self.store = store
			    }

			    @Instantiated let store: SessionStore
			}
			""",
			"""
			@Instantiable
			public struct SessionStore: Instantiable {
			    public init(clock: Clock, session: LazilyInstantiated<Session>) {
			        self.clock = clock
			        self.session = session
			    }

			    @Instantiated let clock: Clock
			    @Instantiated let session: LazilyInstantiated<Session>
			}
			""",
			"""
			@Instantiable
			public struct Clock: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public struct Session: Instantiable {
			    public init() {}
			}
			""",
		]
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.rows.count == 3)
		#expect(report.rowCountsOfVariantsWithRows == [1, 1, 1])
		#expect(report.worlds.map(\.rowsCalled) == [[Int]](repeating: [0], count: rootCount))
		// Each world’s line is the one part of the report the argument decides.
		let worldLines = (0..<rootCount).map { "Screen\($0): [0]" }.joined(separator: "\n")
		#expect(report.printed == """
		rows:
		0: v0 store: SessionStore, record, calls [1, 2]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v1 clock: Clock, record, calls []
		  sendableConfigurationTypeNames(): []
		2: v2 session: LazilyInstantiated<Session>, record, calls []
		  isSentToActor(d2): false
		  firstParentCapturesOverridesLocal(d2): false
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1, 1]
		worlds:
		\(worldLines)
		""")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesTwoRowsOfOneVariant_whenTwoRootsNameSharedRecordsUncoveredParameterApartDifferently() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(panel: Panel, service: ServiceB) {
					        self.panel = panel
					        self.service = service
					    }

					    @Instantiated let panel: Panel
					    @Instantiated let service: ServiceB
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(gauge: Gauge) {
					        self.gauge = gauge
					    }

					    @Instantiated let gauge: Gauge
					}
					""",
					"""
					@Instantiable
					public struct Gauge: Instantiable {
					    public init(service: ServiceA) {
					        self.service = service
					    }

					    @Instantiated let service: ServiceA
					}
					""",
					"""
					public struct ServiceA {}
					""",
					"""
					public struct ServiceB {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 gauge: Gauge, record, calls []
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredParameterName(service: ServiceA): service
		  sendableConfigurationTypeNames(): []
		1: v0 gauge: Gauge, record, calls []
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredParameterName(service: ServiceA): service_ServiceA
		  sendableConfigurationTypeNames(): []
		rows per variant: [2]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	/// A wrapper an actor built with its initializer is sent reads its override into a local before the actor’s function
	/// (`NodeRecords.isWrapperSentToActor(_:in:)`), which asks the parents a world reaches the wrapper through: the shared
	/// graph gives the wrapper the worlds call first no parent, so each world answers the question, and two worlds that
	/// answer it apart take two rows.
	@Test(arguments: [
		"Instantiator<Leaf>",
		"ErasedInstantiator<(), AnyLeaf>",
		"LazilyInstantiated<Leaf>",
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARowPerAnswerOfWhetherAnActorIsSentTheWrapper_whenOneWorldBuildsSharedWrapperBeneathAnActor(wrapperType: String) async throws {
		let attribute = Self.instantiatedAttribute(ofLeafWrapper: wrapperType)
		// A mock root whose tree holds an erased instantiator keeps its tree in the pre-pass (`MockLowering+UnbuiltTree.swift`),
		// so its world takes no row there: the rows are made once the roots are lowered, from each world built whole.
		let report = try await Self.rowsReport(sharesMockWorlds: false, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(worker: Worker) {
					        self.worker = worker
					    }

					    @Instantiated let worker: Worker
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public actor Worker: Instantiable {
					    public init(leafBuilder: \(wrapperType)) {
					        self.leafBuilder = leafBuilder
					    }

					    \(attribute) let leafBuilder: \(wrapperType)
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(leafBuilder: \(wrapperType)) {
					        self.leafBuilder = leafBuilder
					    }

					    \(attribute) let leafBuilder: \(wrapperType)
					}
					""",
				] + Self.leafAndItsErasure,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 leafBuilder: \(wrapperType), record, calls []
		  isSentToActor(d0): true
		  sendableConfigurationTypeNames(): []
		1: v0 leafBuilder: \(wrapperType), record, calls []
		  isSentToActor(d0): false
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		rows per variant: [2]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	/// Two worlds that each build the shared wrapper beneath an actor answer whether an actor is sent it alike, so they
	/// take one row.
	@Test(arguments: [
		"Instantiator<Leaf>",
		"ErasedInstantiator<(), AnyLeaf>",
		"LazilyInstantiated<Leaf>",
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOneRowOfSharedWrapper_whenBothWorldsBuildItBeneathAnActor(wrapperType: String) async throws {
		let attribute = Self.instantiatedAttribute(ofLeafWrapper: wrapperType)
		// A mock root whose tree holds an erased instantiator keeps its tree in the pre-pass (`MockLowering+UnbuiltTree.swift`),
		// so its world takes no row there: the rows are made once the roots are lowered, from each world built whole.
		let report = try await Self.rowsReport(sharesMockWorlds: false, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(worker: Worker) {
					        self.worker = worker
					    }

					    @Instantiated let worker: Worker
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(courier: Courier) {
					        self.courier = courier
					    }

					    @Instantiated let courier: Courier
					}
					""",
					"""
					@Instantiable
					public actor Courier: Instantiable {
					    public init(leafBuilder: \(wrapperType)) {
					        self.leafBuilder = leafBuilder
					    }

					    \(attribute) let leafBuilder: \(wrapperType)
					}
					""",
					"""
					@Instantiable
					public actor Worker: Instantiable {
					    public init(leafBuilder: \(wrapperType)) {
					        self.leafBuilder = leafBuilder
					    }

					    \(attribute) let leafBuilder: \(wrapperType)
					}
					""",
				] + Self.leafAndItsErasure,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 leafBuilder: \(wrapperType), record, calls []
		  isSentToActor(d0): true
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// A node built in a `@Sendable` function is a record only where each of its children has one parent
	/// (`NodeRecords.mockSendableRefusals(of:in:)`). A world whose root builds a child the shared node builds too keeps
	/// that child in its own graph, beneath the root and the shared node both, so it answers apart from a world whose root
	/// does not, and the two take two rows.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARowPerAnswerOfWhetherChildHasOneParent_whenOneRootAlsoBuildsSharedNodesChild() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(panel: Panel, badge: Badge) {
					        self.panel = panel
					        self.badge = badge
					    }

					    @Instantiated let panel: Panel
					    @Instantiated let badge: Badge
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(tileBuilder: SendableInstantiator<Tile>) {
					        self.tileBuilder = tileBuilder
					    }

					    @Instantiated let tileBuilder: SendableInstantiator<Tile>
					}
					""",
					"""
					@Instantiable
					public struct Tile: Instantiable, Sendable {
					    public init(badge: Badge) {
					        self.badge = badge
					    }

					    @Instantiated let badge: Badge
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
		#expect(report.printed == """
		rows:
		0: v0 tileBuilder: SendableInstantiator<Tile>, no row: refused sendable, calls [1]
		  hasExactlyOneParent(d0): true
		  hasExactlyOneParent(d1): false
		1: v1 badge: Badge, record, calls []
		  sendableConfigurationTypeNames(): [Tile]
		2: v0 tileBuilder: SendableInstantiator<Tile>, record, calls [1]
		  hasExactlyOneParent(d0): true
		  hasExactlyOneParent(d1): true
		  sendableConfigurationTypeNames(): [Tile]
		  edgesConfigurationsLeaveOut(): []
		rows per variant: [2, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [2]
		""")
		#expect(report.differences == [])
	}

	/// A child of a node built in a `@Sendable` function captures the local that function reads its overrides into where
	/// the root alone builds that node (`NodeRecords.readsOverridesCapturedBySendableFunction(_:in:slots:)`), which asks
	/// the child’s first parent in the world: the shared graph gives the wrapper the worlds call first no parent, so each
	/// world answers the question, and the row logs the answer.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesRowOfSharedWrapperAsWorldBuiltWhole_whenOneRootBuildsItInsideSendableFunctionOfRootsOwnChild() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(tileBuilder: SendableInstantiator<Tile>) {
					        self.tileBuilder = tileBuilder
					    }

					    @Instantiated let tileBuilder: SendableInstantiator<Tile>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(leafBuilder: Instantiator<Leaf>) {
					        self.leafBuilder = leafBuilder
					    }

					    @Instantiated let leafBuilder: Instantiator<Leaf>
					}
					""",
					"""
					@Instantiable
					public struct Tile: Instantiable {
					    public init(leafBuilder: Instantiator<Leaf>) {
					        self.leafBuilder = leafBuilder
					    }

					    @Instantiated let leafBuilder: Instantiator<Leaf>
					}
					""",
				] + Self.leafAndItsErasure,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 leafBuilder: Instantiator<Leaf>, record, calls []
		  isSentToActor(d0): false
		  firstParentCapturesOverridesLocal(d0): true
		  sendableConfigurationTypeNames(): [Tile]
		1: v1 leafBuilder: Instantiator<Leaf>, record, calls []
		  isSentToActor(d0): false
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): [Tile]
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The leaf the wrappers build, and the type its erased instantiator erases it to.
	private static let leafAndItsErasure = [
		"""
		@Instantiable
		public struct Leaf: LeafProtocol, Instantiable, Sendable {
		    public init() {}
		}
		""",
		"""
		public protocol LeafProtocol: Sendable {}

		public struct AnyLeaf: LeafProtocol {
		    public init(_ leaf: some LeafProtocol) {
		        self.leaf = leaf
		    }

		    public let leaf: any LeafProtocol
		}
		""",
	]

	/// The attribute a fixture declares a wrapper of `Leaf` of `wrapperType` with: an erased instantiator names the type
	/// it builds.
	private static func instantiatedAttribute(ofLeafWrapper wrapperType: String) -> String {
		wrapperType.hasPrefix("Erased") ? #"@Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true)"# : "@Instantiated"
	}

	private static let screensInstantiatingPanel = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}
		""",
	]

	/// The one rows' report the module's mock generation hands the observer while `body` runs, with mock roots laid out
	/// from their records, which the rows are compared with.
	///
	/// - Parameter sharesMockWorlds: Whether the module runs the mock worlds' pre-pass, which makes the rows before any root
	///   is lowered, from the names of each root left unbuilt; otherwise the rows are made once the roots are lowered, from
	///   the names of each world built whole.
	private static func rowsReport(
		sharesMockWorlds: Bool = true,
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> some Any,
	) async throws -> MockWorldsRowsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsRowsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
				try await MockWorldsRowsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await body(&filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [MockWorldsRowsReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.count <= 1, "The module’s mock generation handed the rows’ observer \(reports.count) reports")
		return try #require(reports.first, "The module’s mock generation never called the rows’ observer")
	}
}
