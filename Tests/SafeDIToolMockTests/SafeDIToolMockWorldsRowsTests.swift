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
@Suite(.mocksFromNodeRecords)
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
		  sendableConfigurationTypeNames(): []
		2: v2 tileBuilder: SendableInstantiator<Tile>, record, calls []
		  sendableConfigurationTypeNames(): []
		3: v3 leaf: Leaf, record, calls []
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		4: v4 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d4 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1, 1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		// `store` reads what `ticker`, beneath it, receives only if available, which the mock root's override answers.
		#expect(report.rows.map(\.reads) == [["logger captured Logger?"], [], [], [], ["logger captured Logger?"]])
		#expect(report.rows.map(\.isInSendableFamily) == [false, false, true, false, false])
		#expect(report.differences == [])
	}

	/// A row's reads are in the order of the shared graph's read IDs, which intern each read where the shared graph first
	/// meets it (`TypeFactsGraph.init`, `ownReads(of:forMockGeneration:labels:formsReadOnlyIfAvailable:)`): `Feed`'s
	/// own dependency order, `network` then `imageCache`. A world built whole interns the root's children first, each
	/// reading its own label, so `BetaScreen`, which builds `imageCache` before `network`, reads the same two in the other
	/// order. The order is not a difference of meaning, so the comparison is of the reads sorted.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsNoDifferenceInReads_whenTwoRootsBuildReadLabelsInOppositeOrders() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(network: Network, imageCache: ImageCache, panel: Panel) {
					        self.network = network
					        self.imageCache = imageCache
					        self.panel = panel
					    }

					    @Instantiated let network: Network
					    @Instantiated let imageCache: ImageCache
					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(imageCache: ImageCache, network: Network, panel: Panel) {
					        self.imageCache = imageCache
					        self.network = network
					        self.panel = panel
					    }

					    @Instantiated let imageCache: ImageCache
					    @Instantiated let network: Network
					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(feed: Feed) {
					        self.feed = feed
					    }

					    @Instantiated let feed: Feed
					}
					""",
					"""
					@Instantiable
					public struct Feed: Instantiable {
					    public init(network: Network, imageCache: ImageCache) {
					        self.network = network
					        self.imageCache = imageCache
					    }

					    @Received let network: Network
					    @Received let imageCache: ImageCache
					}
					""",
					"""
					@Instantiable
					public struct Network: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct ImageCache: Instantiable {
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
		0: v0 feed: Feed, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		// The row keeps the shared graph's order, `Feed`'s, which `BetaScreen` built whole reads the other way round.
		#expect(report.rows.map(\.reads) == [["network captured Network", "imageCache captured ImageCache"]])
		#expect(report.differences == [])
	}

	/// A receive only if available in the shared subtree that no declaration inside it answers reads a child of the root
	/// built before the frontier, or else what the world's mock root binds of the label before its nodes
	/// (`MockWorldParents.rootBindings(ofLabel:)`): `AlphaScreen` builds `logger` before `panel` (a seed the facts class as
	/// captured, so its row asks nothing), and `ticker` is handed that value; `BetaScreen` declares no `logger`, so
	/// `ticker` reads the override its mock root binds (`answersAbove` finds the mock root, `rootBindings` the override).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARowPerAnswerOfOnlyIfAvailableReceive_whenOneRootBuildsLabelBeforeSharedSubtreeAndOtherDeclaresNone() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(logger: Logger, panel: Panel) {
					        self.logger = logger
					        self.panel = panel
					    }

					    @Instantiated let logger: Logger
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
				] + Self.panelBuildingTickerReceivingLoggerOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		1: v1 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	/// Two roots that build the label before the shared subtree answer its receive only if available alike.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOneRowOfOnlyIfAvailableReceive_whenBothRootsBuildLabelBeforeSharedSubtree() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(logger: Logger, panel: Panel) {
					        self.logger = logger
					        self.panel = panel
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(logger: Logger, panel: Panel) {
					        self.logger = logger
					        self.panel = panel
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let panel: Panel
					}
					""",
				] + Self.panelBuildingTickerReceivingLoggerOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// Two roots that declare nothing of the label bind the same override of it, which the receive only if available reads.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOneRowOfOnlyIfAvailableReceive_whenNeitherRootDeclaresLabel() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + Self.panelBuildingTickerReceivingLoggerOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// A root that forwards the label binds it as `mock()`'s parameter, which the facts class as the root's statement, so
	/// its row asks nothing; the other root binds an override, which its row reads from the root's bindings.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARowPerRootBindingOfLabel_whenOneRootForwardsLabelAndOtherDeclaresNone() async throws {
		// A mock root that forwards a value keeps its tree in the pre-pass, so its world takes no row there: the rows are
		// made once the roots are lowered, from each world built whole (`MockWorldBuiltWhole.outerDeclarations`).
		let report = try await Self.rowsReport(sharesMockWorlds: false, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(logger: Logger, panel: Panel) {
					        self.logger = logger
					        self.panel = panel
					    }

					    @Forwarded let logger: Logger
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
				] + Self.panelBuildingTickerReceivingLoggerOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		1: v1 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	/// A label one world requires and its shared subtree receives only if available is one a mock root may pin to `nil`
	/// (`MockReceivesPassedNil`), which the table keeps out of the shared graph (`MockWorldsTable`), so no row reads it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesNoRow_whenOneRootRequiresLabelItsSharedSubtreeReceivesOnlyIfAvailable() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(logger: Logger, panel: Panel) {
					        self.logger = logger
					        self.panel = panel
					    }

					    @Received let logger: Logger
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
				] + Self.panelBuildingTickerReceivingLoggerOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		rows per variant: []
		worlds:
		AlphaScreen: []
		BetaScreen: []
		""")
		#expect(report.differences == [])
	}

	/// A rename only if available in the shared subtree is bound from what the world binds of its fulfilling label above
	/// it, as a receive only if available reads it: `AlphaScreen`'s child built before `panel`, and `BetaScreen`'s
	/// override (`renameAnswers` finds the mock root, `rootBindings` the override). Each world reaches its own variants
	/// of `ticker` and of the rename, one row each.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARowPerAnswerOfOnlyIfAvailableRename_whenOneRootBuildsFulfillingLabelBeforeSharedSubtreeAndOtherDeclaresNone() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.rootsBuildingFulfillingLabelBeforeSharedRename,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls [1]
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d1 logger: Logger): [value logger: Logger]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		1: v2 tickerLogger: Logger?, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d1 logger: Logger): [value logger: Logger]
		2: v1 ticker: Ticker, record, calls [3]
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d1 logger: Logger): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		3: v3 tickerLogger: Logger?, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d1 logger: Logger): [mock root]
		  rootBindings(logger): [logger: Logger?]
		rows per variant: [1, 1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [2]
		""")
		#expect(report.differences == [])
	}

	/// The oracle compares the row of each rename with the world built whole's record of it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsRenamesFieldApart_whenOracleBindsRowsRenameAgain() async throws {
		let report = try await MockWorldsOracleMutation.$current.withValue(.bindsRowsRenameAgain) {
			try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: Self.rootsBuildingFulfillingLabelBeforeSharedRename,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		// Each difference names the field, then the values as the records print them.
		#expect(report.differences.map { $0.components(separatedBy: " is ").first ?? "" } == [
			"AlphaScreen: row 1 (v2): otherBindings",
			"BetaScreen: row 3 (v3): otherBindings",
		])
	}

	/// `AlphaScreen` builds `logger` before `panel`, `BetaScreen` declares none, and both share `Panel`, whose `ticker`
	/// renames `logger` only if available.
	private static let rootsBuildingFulfillingLabelBeforeSharedRename = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(logger: Logger, panel: Panel) {
		        self.logger = logger
		        self.panel = panel
		    }

		    @Instantiated let logger: Logger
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
		"""
		@Instantiable
		public struct Panel: Instantiable {
		    public init(ticker: Ticker) {
		        self.ticker = ticker
		    }

		    @Instantiated let ticker: Ticker
		}
		""",
		"""
		@Instantiable
		public struct Ticker: Instantiable {
		    public init(tickerLogger: Logger?) {
		        self.tickerLogger = tickerLogger
		    }

		    @Received(fulfilledByDependencyNamed: "logger", ofType: Logger.self, onlyIfAvailable: true) let tickerLogger: Logger?
		}
		""",
		"""
		@Instantiable
		public struct Logger: Instantiable {
		    public init() {}
		}
		""",
	]

	/// A world whose root's own `logger` builds the shared `Ticker`, which receives `logger` only if available, passes it
	/// `nil`, since `logger` is still being built: the root's child being built answers nothing, and the root binds no
	/// override of a label its tree builds (`rootBindings(logger): []`). A world that builds `Ticker` beneath `panel` hands
	/// it the override.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARowPerAnswerOfOnlyIfAvailableReceive_whenOneRootBuildsSharedSubtreeInsideLabelsOwnBuilder() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.rootsBuildingTickerInsideLoggerAndBesideIt,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [mock root]
		  rootBindings(logger): []
		  sendableConfigurationTypeNames(): []
		1: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [2]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		// The two rows of `ticker` differ in its one read: `AlphaScreen` passes `nil` (its `logger` is still being built),
		// `BetaScreen` hands the override its mock root binds.
		#expect(report.rows.map(\.reads) == [["logger captured nil"], ["logger captured Logger?"]])
		#expect(report.rows.map(\.isInSendableFamily) == [false, false])
		#expect(report.differences == [])
	}

	/// However many roots reach one shared subtree that receives a label only if available, half building the label
	/// before it and half declaring none, the subtree's receiver has two rows: one per seed the facts give it (the
	/// value captured from the root's child, and the read of the label from above), each answered alike by every world
	/// that reaches it.
	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesTwoRowsOfOnlyIfAvailableReceiverHoweverManyRootsReachIt_whenHalfTheRootsBuildLabelBeforeSharedSubtree(rootCount: Int) async throws {
		var declarations = (0..<rootCount).map { index in
			if index.isMultiple(of: 2) {
				"""
				@Instantiable(generateMock: true)
				public struct Screen\(index): Instantiable {
				    public init(logger: Logger, panel: Panel) {
				        self.logger = logger
				        self.panel = panel
				    }

				    @Instantiated let logger: Logger
				    @Instantiated let panel: Panel
				}
				"""
			} else {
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
		}
		declarations += Self.panelBuildingTickerReceivingLoggerOnlyIfAvailable
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.rows.count == 2)
		#expect(report.rowCountsOfVariantsWithRows == [1, 1])
		#expect(report.worlds.map(\.rowsCalled) == (0..<rootCount).map { $0.isMultiple(of: 2) ? [0] : [1] })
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
		// (`NodeRecords.mockSendableRefusals(of:in:filledCalls:)`), which the shared graph does not say of a record the worlds call
		// first: each world answers it from the parents it reaches the record through, and the row logs the answer.
		#expect(report.printed == """
		rows:
		0: v0 session: LazilyInstantiated<Session>, record, calls []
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
		  uncoveredParameterName(service: ServiceA): service
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredAutoclosureBinding(service: ServiceA): nil
		  sendableConfigurationTypeNames(): []
		1: v0 gauge: Gauge, record, calls []
		  uncoveredParameterName(service: ServiceA): service_ServiceA
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredAutoclosureBinding(service: ServiceA): nil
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
	/// take one row. Its every parent is that actor, so the answer is a constant of the declaration
	/// (`MockWorldsSharedParentsFold`), which the row does not log.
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
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// A node built in a `@Sendable` function is a record only where each of its children has one parent
	/// (`NodeRecords.mockSendableRefusals(of:in:filledCalls:)`). A world whose root builds a child the shared node builds too keeps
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
		  firstParentCapturesOverridesLocal(d0): true
		  sendableConfigurationTypeNames(): [Tile]
		1: v1 leafBuilder: Instantiator<Leaf>, record, calls []
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): [Tile]
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	/// A shared declaration two parents build in one world, where the path through `Panel` passes a sibling built before
	/// and the path through `Dock` reaches the mock root's level, which binds no override of a label its tree builds: both
	/// calls reach one variant of `Ticker` (rule 1 keys a read only if available alike whether it is `nil` or a value, and
	/// each call offers it as a parameter), whose function takes `logger` as a parameter that `Dock`'s call passes `nil`,
	/// so the read is available, as the world built whole merges the two calls' answers
	/// (`OnlyIfAvailableAnswers.context(merging:with:)`). The walk logs both paths' answers.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersOnlyIfAvailableReceiveAsWorldBuiltWhole_whenTwoParentsInOneWorldAnswerItApart() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanelAndDock + Self.panelBuildingLoggerBeforeTickerAndDockBuildingTicker,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 logger: Logger, record, calls []
		  sendableConfigurationTypeNames(): []
		1: v1 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d1 logger: Logger?): [mock root, value logger: Logger]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0, 1, 1]
		BetaScreen: [0, 1, 1]
		""")
		// `Panel` passes the `logger` it builds before `ticker`; `Dock`'s call passes `nil`, which the parameter takes.
		#expect(report.rows.map(\.reads) == [[], ["logger passed Logger?"]])
		#expect(report.rows.map(\.isInSendableFamily) == [false, false])
		#expect(report.differences == [])
	}

	/// A shared declaration one world reaches by three paths, which answer its read only if available apart: beneath
	/// `Panel`, `ticker` reads the `logger` built before it; beneath `Panel`'s own `logger`, which is being built, `Hub`'s
	/// `logger` is available but hidden; beneath `Hub`'s `logger` nothing is. A mock root's own reads are answered from what
	/// the root is handed, so the world's calls reach two variants of one shared declaration with one key, told apart only
	/// by the class their read is offered in, and `AlphaScreen` is built whole
	/// (`MockWorldSharingReport.BuiltWholeReason.callsSharedDeclarationInOtherClasses`): it takes no row, and none of the
	/// rows its paths would make is made. `BetaScreen`, which reaches `Ticker` beneath `Dock` alone, takes a row of its own.
	/// `Logger` is a class, since the `Ticker` it holds holds it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesNoRowOfWorld_whenOneWorldsPathsReachSharedReceiverOnlyIfAvailableInOtherClasses() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(hub: Hub) {
					        self.hub = hub
					    }

					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(dock: Dock) {
					        self.dock = dock
					    }

					    @Instantiated let dock: Dock
					}
					""",
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(logger: Logger, panel: Panel) {
					        self.logger = logger
					        self.panel = panel
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public final class Logger: Instantiable {
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(logger: Logger, ticker: Ticker) {
					        self.logger = logger
					        self.ticker = ticker
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Dock: Instantiable {
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Instantiated let ticker: Ticker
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
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v2 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d1 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: []
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// A shared declaration one world reaches by two paths that answer its read only if available in two forms of one
	/// declaration: beneath `Left`, `ticker` reads the `logger` built before it, and beneath `Right` the optional `logger`
	/// `Right` is forwarded. The walk over the paths folds the two into one answer, as the world built whole folds the
	/// calls of `Ticker`'s variant, so `AlphaScreen` takes its rows, and `Ticker`'s is shared with `BetaScreen`, which
	/// reaches it beneath `Dock`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRowOfOnlyIfAvailableReceive_whenTwoPathsOfOneWorldSeeAValueAndItsOptionalForm() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(hub: Hub) {
					        self.hub = hub
					    }

					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(dock: Dock) {
					        self.dock = dock
					    }

					    @Instantiated let dock: Dock
					}
					""",
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(left: Left, rightBuilder: Instantiator<Right>) {
					        self.left = left
					        self.rightBuilder = rightBuilder
					    }

					    @Instantiated let left: Left
					    @Instantiated let rightBuilder: Instantiator<Right>
					}
					""",
					"""
					@Instantiable
					public struct Left: Instantiable {
					    public init(logger: Logger, ticker: Ticker) {
					        self.logger = logger
					        self.ticker = ticker
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Right: Instantiable {
					    public init(logger: Logger?, ticker: Ticker) {
					        self.logger = logger
					        self.ticker = ticker
					    }

					    @Forwarded let logger: Logger?
					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Dock: Instantiable {
					    public init(logger: Logger, ticker: Ticker) {
					        self.logger = logger
					        self.ticker = ticker
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public final class Logger: Instantiable {
					    public init() {}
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
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 left: Left, record, calls [1, 2]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v2 logger: Logger, record, calls []
		  sendableConfigurationTypeNames(): []
		2: v3 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d2 logger: Logger?): [value logger: Logger, value logger: Logger?]
		  sendableConfigurationTypeNames(): []
		3: v1 rightBuilder: Instantiator<Right>, record, calls [2]
		  firstParentCapturesOverridesLocal(d3): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		4: v3 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d2 logger: Logger?): [value logger: Logger]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1, 1, 2]
		worlds:
		AlphaScreen: [0, 3]
		BetaScreen: [1, 4]
		""")
		#expect(report.differences == [])
	}

	/// A rename only if available in a shared subtree two parents of one world build, one beneath a child that builds
	/// the fulfilling label and one beneath a child that forwards its optional form: both calls reach one variant of
	/// `Hub`, and the walk, over the rename's paths, finds both forms (the forwarded one through the forwarded-property
	/// lookup of `Right`), of which the rename's record is bound as the world built whole binds it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameAsWorldBuiltWhole_whenTwoParentsInOneWorldAnswerItInTwoForms() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(left: Left, rightBuilder: Instantiator<Right>) {
					        self.left = left
					        self.rightBuilder = rightBuilder
					    }

					    @Instantiated let left: Left
					    @Instantiated let rightBuilder: Instantiator<Right>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(left: Left, rightBuilder: Instantiator<Right>) {
					        self.left = left
					        self.rightBuilder = rightBuilder
					    }

					    @Instantiated let left: Left
					    @Instantiated let rightBuilder: Instantiator<Right>
					}
					""",
					"""
					@Instantiable
					public struct Left: Instantiable {
					    public init(logger: Logger, hub: Hub) {
					        self.logger = logger
					        self.hub = hub
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public struct Right: Instantiable {
					    public init(logger: Logger?, hub: Hub) {
					        self.logger = logger
					        self.hub = hub
					    }

					    @Forwarded let logger: Logger?
					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Ticker: Instantiable {
					    public init(tickerLogger: AnyLogger?) {
					        self.tickerLogger = tickerLogger
					    }

					    @Received(fulfilledByDependencyNamed: "logger", ofType: Logger.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let tickerLogger: AnyLogger?
					}
					""",
					"""
					@Instantiable
					public struct Logger: Instantiable, Logging {
					    public init() {}
					}
					""",
					"""
					public protocol Logging {}

					public struct AnyLogger: Logging {
					    public init(_ logger: some Logging) {
					        self.logger = logger
					    }

					    public let logger: any Logging
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 logger: Logger, record, calls []
		  sendableConfigurationTypeNames(): []
		1: v1 hub: Hub, record, calls [2]
		  firstParentCapturesOverridesLocal(d1): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		2: v2 ticker: Ticker, record, calls [3]
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d3 logger: Logger): [value logger: Logger, value logger: Logger?]
		  sendableConfigurationTypeNames(): []
		3: v3 tickerLogger: AnyLogger?, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d3 logger: Logger): [value logger: Logger, value logger: Logger?]
		rows per variant: [1, 1, 1, 1]
		worlds:
		AlphaScreen: [0, 1, 1]
		BetaScreen: [0, 1, 1]
		""")
		#expect(report.differences == [])
	}

	/// A parent that builds the label after the shared child that receives it only if available (`Logger`, a class, since
	/// the child it receives holds it, receives the child, so it is built after it) gives the read nothing: the child is passed `nil`, as the world built whole passes
	/// it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesOnlyIfAvailableReceiveNilAsWorldBuiltWhole_whenParentBuildsLabelAfterSharedChild() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(ticker: Ticker, logger: Logger) {
					        self.ticker = ticker
					        self.logger = logger
					    }

					    @Instantiated let ticker: Ticker
					    @Instantiated let logger: Logger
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
					@Instantiable
					public final class Logger: Instantiable {
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Received let ticker: Ticker
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [nothing]
		  sendableConfigurationTypeNames(): []
		1: v1 logger: Logger, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0, 1]
		BetaScreen: [0, 1]
		""")
		#expect(report.differences == [])
	}

	/// A read a shared subtree requires that nothing in the shared graph declares is captured from what each world's mock
	/// root binds before its nodes: here the flat parameter `name: Name` each `mock()` takes. No declaration of the graph
	/// answers the read, so the row types it by the root's binding of the label (`MockWorldParents.rootBindings(ofLabel:)`),
	/// asked where the read is made and logged, as the world built whole binds it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_typesReadByRootsBinding_whenSharedSubtreeRequiresValueEachRootTakesAsFlatParameter() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + Self.panelBuildingSectionBuildingConsumer(receiving: "@Received let name: Name", ofType: "Name") + ["public struct Name {}"],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 section: Section, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: Name]
		  edgesConfigurationsLeaveOut(): []
		1: v1 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: Name]
		rows per variant: [1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.rows.map(\.reads) == [["name captured Name"], ["name captured Name"]])
		#expect(report.differences == [])
	}

	/// One root takes the label as a flat parameter and the other builds it at its own level: the shared graph keeps the
	/// two calls of `section` apart by what each offers the read (a binding of the root, a declaration of the top graph),
	/// so each variant has one row, typed by what its world's root binds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_typesBothVariantsReads_whenOneRootTakesLabelAsFlatParameterAndOtherBuildsItAtItsLevel() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.panelBuildingSectionBuildingConsumer(receiving: "@Received let name: any NameProviding", ofType: "any NameProviding") + [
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
					    public init(name: any NameProviding, panel: Panel) {
					        self.name = name
					        self.panel = panel
					    }

					    @Instantiated(fulfilledByType: "DefaultName") let name: any NameProviding
					    @Instantiated let panel: Panel
					}
					""",
					"""
					public protocol NameProviding {}

					@Instantiable
					public struct DefaultName: Instantiable, NameProviding {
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
		0: v0 section: Section, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: any NameProviding]
		  edgesConfigurationsLeaveOut(): []
		1: v2 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: any NameProviding]
		2: v1 section: Section, record, calls [3]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		3: v3 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [2]
		""")
		#expect(report.rows.map(\.reads) == [["name captured any NameProviding"], ["name captured any NameProviding"], ["name captured any NameProviding"], ["name captured any NameProviding"]])
		#expect(report.differences == [])
	}

	/// Two roots bind the label the subtree reads in two spellings of one type: `AlphaScreen` receives `name` itself, as
	/// `NameProviding`, which its `mock()` parameter takes, and `BetaScreen` takes the subtree's own `any NameProviding`.
	/// The read is typed by each root's binding, so the two worlds answer the logged question otherwise and take a row each.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesRowPerRootsBinding_whenRootsSpellFlatParameterApart() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.panelBuildingSectionBuildingConsumer(receiving: "@Received let name: any NameProviding", ofType: "any NameProviding") + [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(name: NameProviding, panel: Panel) {
					        self.name = name
					        self.panel = panel
					    }

					    @Received let name: NameProviding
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
					"""
					public protocol NameProviding {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 section: Section, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: NameProviding]
		  edgesConfigurationsLeaveOut(): []
		1: v1 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: NameProviding]
		2: v0 section: Section, record, calls [3]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: any NameProviding]
		  edgesConfigurationsLeaveOut(): []
		3: v1 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: any NameProviding]
		rows per variant: [2, 2]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [2]
		""")
		#expect(report.rows.map(\.reads) == [["name captured NameProviding"], ["name captured NameProviding"], ["name captured any NameProviding"], ["name captured any NameProviding"]])
		#expect(report.differences == [])
	}

	/// One root takes the label as a flat parameter and the other forwards it: the forwarded property is a declaration of
	/// `BetaScreen`'s top graph, so its call of `section` is another variant, whose rows read `name` from that declaration
	/// rather than from a root binding, and the flat parameter's variant is typed by `AlphaScreen`'s binding.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_typesReadByRootsBinding_whenOneRootTakesLabelAsFlatParameterAndOtherForwardsIt() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.panelBuildingSectionBuildingConsumer(receiving: "@Received let name: Name", ofType: "Name") + [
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
					    public init(name: Name, panel: Panel) {
					        self.name = name
					        self.panel = panel
					    }

					    @Forwarded let name: Name
					    @Instantiated let panel: Panel
					}
					""",
					"public struct Name {}",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 section: Section, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: Name]
		  edgesConfigurationsLeaveOut(): []
		1: v2 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		  rootBindings(name): [name: Name]
		2: v1 section: Section, record, calls [3]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		3: v3 consumer: Consumer, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [2]
		""")
		#expect(report.rows.map(\.reads) == [["name captured Name"], ["name captured Name"], ["name captured Name"], ["name captured Name"]])
		#expect(report.differences == [])
	}

	/// The rows of the shared subtree stay one per variant however many roots take `name` as a flat parameter.
	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOneRowPerVariant_whenEveryRootTakesLabelSharedSubtreeReadsAsFlatParameter(rootCount: Int) async throws {
		let screens = (0..<rootCount).map { index in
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
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: screens + Self.panelBuildingSectionBuildingConsumer(receiving: "@Received let name: Name", ofType: "Name") + ["public struct Name {}"],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.rowCountsOfVariantsWithRows == [1, 1])
		#expect(report.rows.map(\.reads) == [["name captured Name"], ["name captured Name"]])
		#expect(report.worlds.map(\.rowsCalled) == [[Int]](repeating: [0], count: rootCount))
		#expect(report.differences == [])
	}

	/// A rename only if available in the shared subtree whose fulfilling label is still being built where it is declared
	/// (`Section`, beneath `name`'s own tree) is bound to `nil`, so the rows of `section` and of the rename read the
	/// fulfilling label `nil`, as the world built whole passes it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsNothingOfRenamedLabel_whenSharedRenameOnlyIfAvailableIsBoundToNil() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public final class Panel: Instantiable {
					    public init(name: Name) {
					        self.name = name
					    }

					    @Instantiated let name: Name
					}
					""",
					"""
					@Instantiable
					public final class Name: Instantiable {
					    public init(section: Section) {
					        self.section = section
					    }

					    @Instantiated let section: Section
					}
					""",
					"""
					@Instantiable
					public final class Section: Instantiable {
					    public init(label: Name?) {
					        self.label = label
					    }

					    @Received(fulfilledByDependencyNamed: "name", ofType: Name.self, onlyIfAvailable: true) let label: Name?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: v0 name: Name, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v1 section: Section, record, calls [2]
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d2 name: Name): [nothing]
		  sendableConfigurationTypeNames(): []
		2: v2 label: Name?, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d2 name: Name): [nothing]
		rows per variant: [1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.rows.map(\.reads) == [[], ["name captured nil"], ["name captured nil"]])
		#expect(report.differences == [])
	}

	/// `Panel`, which builds `Section`, which builds `Consumer`, whose one dependency is `receive` of `type`.
	private static func panelBuildingSectionBuildingConsumer(receiving receive: String, ofType type: String) -> [String] {
		[
			"""
			@Instantiable
			public struct Panel: Instantiable {
			    public init(section: Section) {
			        self.section = section
			    }

			    @Instantiated let section: Section
			}
			""",
			"""
			@Instantiable
			public struct Section: Instantiable {
			    public init(consumer: Consumer) {
			        self.consumer = consumer
			    }

			    @Instantiated let consumer: Consumer
			}
			""",
			"""
			@Instantiable
			public struct Consumer: Instantiable {
			    public init(name: \(type)) {
			        self.name = name
			    }

			    \(receive)
			}
			""",
		]
	}

	/// A parent that instantiates the label with a type no declaration the module sees fulfills, which `mock()` takes as a
	/// parameter bound where the parent is built (`Scope.instantiatedDependenciesNotGenerated`), hands the shared child
	/// that value.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOnlyIfAvailableReceiveParentsUncoveredDependency_whenParentInstantiatesLabelMockCannotBuild() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(logger: Logger, ticker: Ticker) {
					        self.logger = logger
					        self.ticker = ticker
					    }

					    @Instantiated let logger: Logger
					    @Instantiated let ticker: Ticker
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
		0: v0 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d0 logger: Logger?): [value logger: Logger]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// A rename only if available whose own scope instantiates the label it renames is bound from that property, whatever
	/// is above.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameFromPropertyItsScopeCreates_whenSharedScopeInstantiatesRenamedLabel() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Ticker: Instantiable {
					    public init(logger: Logger, tickerLogger: Logger?) {
					        self.logger = logger
					        self.tickerLogger = tickerLogger
					    }

					    @Instantiated let logger: Logger
					    @Received(fulfilledByDependencyNamed: "logger", ofType: Logger.self, onlyIfAvailable: true) let tickerLogger: Logger?
					}
					""",
					"""
					@Instantiable
					public struct Logger: Instantiable {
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
		0: v0 ticker: Ticker, record, calls [1, 2]
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d2 logger: Logger): [value logger: Logger]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v1 logger: Logger, record, calls []
		  sendableConfigurationTypeNames(): []
		2: v2 tickerLogger: Logger?, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  renameAnswers(d2 logger: Logger): [value logger: Logger]
		rows per variant: [1, 1, 1]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [0]
		""")
		#expect(report.differences == [])
	}

	/// The walk above a read only if available takes one step per parent's edge above the read, once per world: its count
	/// is linear in the declarations above the read and the same however many roots reach them.
	@Test(arguments: [2, 4, 8], [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksEachDeclarationAboveOnlyIfAvailableReadOncePerWorld_whenChainOfSharedDeclarationsIsAboveIt(chainLength: Int, rootCount: Int) async throws {
		var declarations = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(hub: Hub) {
			        self.hub = hub
			    }

			    @Instantiated let hub: Hub
			}
			"""
		}
		declarations += (0..<chainLength).map { index in
			let child = index + 1 < chainLength ? "Link\(index + 1)" : "Ticker"
			let label = index + 1 < chainLength ? "link\(index + 1)" : "ticker"
			return """
			@Instantiable
			public struct Link\(index): Instantiable {
			    public init(\(label): \(child)) {
			        self.\(label) = \(label)
			    }

			    @Instantiated let \(label): \(child)
			}
			"""
		}
		declarations += [
			"""
			@Instantiable
			public struct Hub: Instantiable {
			    public init(link0: Link0) {
			        self.link0 = link0
			    }

			    @Instantiated let link0: Link0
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
		]
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// One step from `Ticker` to the last link, one from each link to the declaration above it, and one from `Hub` to
		// the mock root.
		#expect(report.worlds.map(\.onlyIfAvailableWalkSteps) == [Int](repeating: chainLength + 2, count: rootCount))
		#expect(report.rowCountsOfVariantsWithRows == [Int](repeating: 1, count: chainLength + 1))
		#expect(report.differences == [])
	}

	/// `GammaScreen` builds `gauge: Gauge` itself and through `deck`, whose shared `Panel` builds it too, so its world keeps
	/// its own `gauge` in its top graph, beside the shared one. `Ticker`, beneath each, receives `logger` only if available,
	/// and the walk above that read passes the top `gauge`, whose parents the world reaches through the shared graph as
	/// well as through its root (`MockWorldParents.parents(ofNode:)`): nothing declares `logger` on either path, so the
	/// read is answered by the mock root, as the world built whole answers it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersOnlyIfAvailableReceiveFromMockRoot_whenWalkPassesRootsOwnChildThatSharedDeclarationAlsoBuilds() async throws {
		let report = try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(deck: Deck) {
					        self.deck = deck
					    }

					    @Instantiated let deck: Deck
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct GammaScreen: Instantiable {
					    public init(gauge: Gauge, deck: Deck) {
					        self.gauge = gauge
					        self.deck = deck
					    }

					    @Instantiated let gauge: Gauge
					    @Instantiated let deck: Deck
					}
					""",
					"""
					@Instantiable
					public struct Deck: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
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
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Instantiated let ticker: Ticker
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
					@Instantiable
					public struct Logger: Instantiable {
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
		0: v0 panel: Panel, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v2 gauge: Gauge, record, calls [2]
		  firstParentCapturesOverridesLocal(d1): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		2: v1 ticker: Ticker, record, calls []
		  namesBoundAgain(): []
		  wrapperBindingNames(): []
		  labelsOfUncoveredParametersNamedApart(): []
		  answersAbove(d2 logger: Logger?): [mock root]
		  rootBindings(logger): [logger: Logger?]
		  sendableConfigurationTypeNames(): []
		rows per variant: [1, 1, 1]
		worlds:
		AlphaScreen: [0]
		GammaScreen: [2, 0]
		""")
		#expect(report.differences == [])
	}

	/// `GammaScreen` builds `gauge` itself before `deck`, which builds `gauge` too, and names `Gauge`'s uncovered `service`
	/// apart from its own `service: ServiceB`. So its world takes no row `AlphaScreen` made: `Gauge`'s row reads the name
	/// otherwise, and `Deck`'s row, whose own questions it answers alike, calls that `Gauge` row, which the world has
	/// already settled on another of. `GammaScreen` takes a row of each of its own.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesRowOfCallerAgain_whenWorldSettledItsCalleeOnAnotherRowBefore() async throws {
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
					public struct GammaScreen: Instantiable {
					    public init(hub: Hub, service: ServiceB) {
					        self.hub = hub
					        self.service = service
					    }

					    @Instantiated let hub: Hub
					    @Instantiated let service: ServiceB
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(deck: Deck) {
					        self.deck = deck
					    }

					    @Instantiated let deck: Deck
					}
					""",
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(gauge: Gauge, deck: Deck) {
					        self.gauge = gauge
					        self.deck = deck
					    }

					    @Instantiated let gauge: Gauge
					    @Instantiated let deck: Deck
					}
					""",
					"""
					@Instantiable
					public struct Deck: Instantiable {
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
		0: v0 deck: Deck, record, calls [1]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		1: v1 gauge: Gauge, record, calls []
		  uncoveredParameterName(service: ServiceA): service
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredAutoclosureBinding(service: ServiceA): nil
		  sendableConfigurationTypeNames(): []
		2: v1 gauge: Gauge, record, calls []
		  uncoveredParameterName(service: ServiceA): service_ServiceA
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredAutoclosureBinding(service: ServiceA): nil
		  sendableConfigurationTypeNames(): []
		3: v0 deck: Deck, record, calls [2]
		  firstParentCapturesOverridesLocal(d0): false
		  sendableConfigurationTypeNames(): []
		  edgesConfigurationsLeaveOut(): []
		rows per variant: [2, 2]
		worlds:
		AlphaScreen: [0]
		GammaScreen: [2, 3]
		""")
		#expect(report.differences == [])
	}

	// MARK: Oracle mutations

	/// Each difference the oracles of the rows report, seen reported where a test changes what they compare
	/// (`MockWorldsOracleMutation`): two screens share `store`, which builds `ticker`, and both read what `ticker` receives
	/// only if available.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFrontierCallsMatchingNoVariant_whenOracleUnpairsFrontierCalls() async throws {
		#expect(try await oracleDifferences(under: .unpairsFrontierCalls) == [
			"AlphaScreen: the call of v0 matches 0 variants of the world built whole",
			"BetaScreen: the call of v0 matches 0 variants of the world built whole",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsReadsApart_whenOracleDropsRowsLastRead() async throws {
		#expect(try await oracleDifferences(under: .dropsRowsLastRead) == [
			"AlphaScreen: row 0 (v0): reads [] in the row, [\"logger captured Logger?\"] built whole",
			"BetaScreen: row 0 (v0): reads [] in the row, [\"logger captured Logger?\"] built whole",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsNoRecordBuiltWhole_whenOracleDropsRecordsBuiltWhole() async throws {
		#expect(try await oracleDifferences(under: .dropsRecordsBuiltWhole) == [
			"AlphaScreen: row 0 (v0): the world built whole has no parent or no record of v2",
			"AlphaScreen: row 1 (v1): the world built whole has no parent or no record of v3",
			"BetaScreen: row 0 (v0): the world built whole has no parent or no record of v2",
			"BetaScreen: row 1 (v1): the world built whole has no parent or no record of v3",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsCalleesApart_whenOracleDropsRowsLastCallee() async throws {
		#expect(try await oracleDifferences(under: .dropsRowsLastCallee) == [
			"AlphaScreen: row 0 (v0): calls 0 rows, the world built whole’s body holds 1 places",
			"BetaScreen: row 0 (v0): calls 0 rows, the world built whole’s body holds 1 places",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFieldApart_whenOracleRetypesRowsFunction() async throws {
		let differences = try await oracleDifferences(under: .retypesRowsFunction)
		#expect(differences == [
			"AlphaScreen: row 0 (v0): functionReturnType is Never in the row, nil built whole",
			"AlphaScreen: row 1 (v1): functionReturnType is Never in the row, nil built whole",
			"BetaScreen: row 0 (v0): functionReturnType is Never in the row, nil built whole",
			"BetaScreen: row 1 (v1): functionReturnType is Never in the row, nil built whole",
		])
	}

	/// A field of a built place's record is named as the observer of node records names it, then the values as the records
	/// print them.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsCycleArgumentsApart_whenOraclePassesRowsArgumentsAgainToCycle() async throws {
		let differences = try await oracleDifferences(under: .passesRowsArgumentsAgainToCycle)
		#expect(differences.map { $0.components(separatedBy: " is ").first ?? "" } == [
			"AlphaScreen: row 0 (v0): callCycleArguments",
			"AlphaScreen: row 1 (v1): callCycleArguments",
			"BetaScreen: row 0 (v0): callCycleArguments",
			"BetaScreen: row 1 (v1): callCycleArguments",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsRecordOfAnotherKind_whenOracleMakesRowsClosers() async throws {
		#expect(try await oracleDifferences(under: .makesRowsClosers) == [
			"AlphaScreen: row 0 (v0): the row is another kind of record than built whole",
			"AlphaScreen: row 1 (v1): the row is another kind of record than built whole",
			"BetaScreen: row 0 (v0): the row is another kind of record than built whole",
			"BetaScreen: row 1 (v1): the row is another kind of record than built whole",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsRowCountsApart_whenOracleDropsLastRowAfterLowering() async throws {
		#expect(try await oracleDifferences(under: .dropsLastRowAfterLowering) == [
			"the pre-pass made 2 rows, 1 after the roots are lowered",
		])
	}

	/// The clean lowering's oracle reports to the test that observes node records.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsCleanLoweringApart_whenOracleDropsCleanLoweringsCode() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: [String].self)
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
			if !report.differences.isEmpty {
				continuation.yield(report.differences)
			}
		}) {
			try await oracleDifferences(under: .dropsCleanLoweringsCode)
		}
		continuation.finish()
		var differences = [[String]]()
		for await reported in stream {
			differences.append(reported)
		}
		#expect(differences.sorted { $0.joined() < $1.joined() } == [
			["AlphaScreen: its clean world lays out with homes but not without them"],
			["BetaScreen: its clean world lays out with homes but not without them"],
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `AlphaScreen` and `BetaScreen`, each of which builds `panel: Panel` and then `dock: Dock`: a root's own children are
	/// not shared, so `Panel` and `Dock` are each world's own and the worlds call into the shared graph beneath them.
	private static let screensInstantiatingPanelAndDock = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(panel: Panel, dock: Dock) {
		        self.panel = panel
		        self.dock = dock
		    }

		    @Instantiated let panel: Panel
		    @Instantiated let dock: Dock
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(panel: Panel, dock: Dock) {
		        self.panel = panel
		        self.dock = dock
		    }

		    @Instantiated let panel: Panel
		    @Instantiated let dock: Dock
		}
		""",
	]

	/// `Panel`, which builds `logger: Logger` before `ticker: Ticker`, and `Dock`, which builds `ticker` alone; `Ticker`
	/// receives `logger` only if available.
	private static let panelBuildingLoggerBeforeTickerAndDockBuildingTicker = [
		"""
		@Instantiable
		public struct Panel: Instantiable {
		    public init(logger: Logger, ticker: Ticker) {
		        self.logger = logger
		        self.ticker = ticker
		    }

		    @Instantiated let logger: Logger
		    @Instantiated let ticker: Ticker
		}
		""",
		"""
		@Instantiable
		public struct Dock: Instantiable {
		    public init(ticker: Ticker) {
		        self.ticker = ticker
		    }

		    @Instantiated let ticker: Ticker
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
		@Instantiable
		public struct Logger: Instantiable {
		    public init() {}
		}
		""",
	]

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

	/// `Panel`, which builds `ticker: Ticker`, which receives `logger: Logger` only if available.
	private static let panelBuildingTickerReceivingLoggerOnlyIfAvailable = [
		"""
		@Instantiable
		public struct Panel: Instantiable {
		    public init(ticker: Ticker) {
		        self.ticker = ticker
		    }

		    @Instantiated let ticker: Ticker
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
		@Instantiable
		public struct Logger: Instantiable {
		    public init() {}
		}
		""",
	]

	/// `AlphaScreen`, whose own `logger: Logger` builds `ticker: Ticker`, which receives `logger` only if available, and
	/// `BetaScreen`, whose `panel: Panel` builds `ticker`.
	private static let rootsBuildingTickerInsideLoggerAndBesideIt = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(logger: Logger) {
		        self.logger = logger
		    }

		    @Instantiated let logger: Logger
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
		public final class Logger: Instantiable {
		    public init(ticker: Ticker) {
		        self.ticker = ticker
		    }

		    @Instantiated let ticker: Ticker
		}
		""",
		"""
		@Instantiable
		public struct Panel: Instantiable {
		    public init(ticker: Ticker) {
		        self.ticker = ticker
		    }

		    @Instantiated let ticker: Ticker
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
	]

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

	/// The rows' differences from what their oracles compare, changed by `mutation`, in a module where `AlphaScreen` and
	/// `BetaScreen` share `store`, which builds `ticker`, which receives `logger` only if available.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func oracleDifferences(under mutation: MockWorldsOracleMutation) async throws -> [String] {
		try await MockWorldsOracleMutation.$current.withValue(mutation) {
			try await Self.rowsReport(filesToDelete: &filesToDelete) { filesToDelete in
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
						    public init(ticker: Ticker) {
						        self.ticker = ticker
						    }

						    @Instantiated let ticker: Ticker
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
			}.differences
		}
	}

	/// The one rows' report the module's mock generation hands the observer while `body` runs, with mock roots laid out
	/// from their records, which the rows are compared with.
	///
	/// - Parameter sharesMockWorlds: Whether the module runs the mock worlds' pre-pass, which makes the rows before any root
	///   is lowered, from the names of each root left unbuilt; otherwise the rows are made once the roots are lowered, from
	///   the names of each world built whole. The mode is pinned (`NodeRecordsChecks.pinnedSharesMockWorlds`), so the
	///   sweep's switch cannot move a fixture meant for one path to the other.
	private static func rowsReport(
		sharesMockWorlds: Bool = true,
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> some Any,
	) async throws -> MockWorldsRowsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsRowsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
			try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(sharesMockWorlds) {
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
