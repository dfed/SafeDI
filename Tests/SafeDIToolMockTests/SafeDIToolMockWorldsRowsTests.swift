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
		  edgesConfigurationsLeaveOut(): []
		1: v1 session: LazilyInstantiated<Session>, record, calls []
		2: v2 tileBuilder: SendableInstantiator<Tile>, record, calls []
		3: v3 leaf: Leaf, record, calls []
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
		// first: it has no row until that count is a member of the row's key.
		#expect(report.printed == """
		rows:
		0: v0 session: LazilyInstantiated<Session>, record, calls []
		1: v1 tileBuilder: SendableInstantiator<Tile>, no row: refused sendable, calls []
		2: v2 leaf: Leaf, record, calls []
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
		  edgesConfigurationsLeaveOut(): []
		1: v1 clock: Clock, record, calls []
		2: v2 session: LazilyInstantiated<Session>, record, calls []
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
		1: v0 gauge: Gauge, record, calls []
		  placeBuilderBinding(service: ServiceA): nil
		  uncoveredParameterName(service: ServiceA): service_ServiceA
		rows per variant: [2]
		worlds:
		AlphaScreen: [0]
		BetaScreen: [1]
		""")
		#expect(report.differences == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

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
	private static func rowsReport(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> some Any,
	) async throws -> MockWorldsRowsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldsRowsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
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
