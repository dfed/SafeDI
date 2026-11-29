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

/// The oracle of a mock root's names read from per-type facts (`MockRootNamesFromFactsObservation`): the mock worlds'
/// pre-pass projects the names each root left unbuilt is named with today, from its whole world, and compares them with
/// the names facts give, field by field (`MockRootNamesProjection.differences(from:ofMockedType:)`).
struct SafeDIToolMockRootNamesFromFactsTests: ~Copyable {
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
	mutating func generate_projectsEachRootsNames_whenTwoMockRootsInstantiateSharedSubtree() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensSharingClock,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		AlphaScreen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [store: SessionStore]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [store]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: []
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  from facts: none
		  differences: []
		BetaScreen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [store: SessionStore]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [store]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: []
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  from facts: none
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_projectsEachRootsNames_whenOneRootBuildsLabelBeforeSharedSubtreeAndOtherDeclaresNone() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensWhoseTickerReceivesLoggerOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `AlphaScreen` builds `logger` before `panel`, whose `ticker` reads it; `BetaScreen` declares none, so its tree
		// receives `logger` only if available, which `mock()` takes as an override bound before its nodes.
		#expect(report.printed == """
		AlphaScreen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [logger: Logger, panel: Panel]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [logger, panel]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: []
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  from facts: none
		  differences: []
		BetaScreen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [panel: Panel]
		  receivedProperties: [logger: Logger?]
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: [logger: Logger]
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [panel]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: [logger: Logger?]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  from facts: none
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_projectsEveryKindOfParameterAndReceivePassedNil_whenRootForwardsDefaultsAndReceives() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Array(Self.screensWhoseTickerReceivesLoggerOnlyIfAvailable[1...2]) + [
					"""
					@Instantiable(generateMock: true)
					public struct GammaScreen: Instantiable {
					    public init(id: Int, clock: Clock, panel: Panel, meter: Meter, dial: Dial, count: Int = 3) {
					        self.id = id
					        self.clock = clock
					        self.panel = panel
					        self.meter = meter
					        self.dial = dial
					    }

					    @Forwarded let id: Int
					    @Received let clock: Clock
					    @Instantiated let panel: Panel
					    @Instantiated let meter: Meter
					    @Instantiated let dial: Dial
					}
					""",
					"""
					@Instantiable
					public struct Dial: Instantiable {
					    public init(tracer: Tracer) {
					        self.tracer = tracer
					    }

					    @Received let tracer: Tracer
					}
					""",
					"""
					@Instantiable
					public struct Meter: Instantiable {
					    public init(tracer: Instantiator<Tracer>, probe: Probe) {
					        self.tracer = tracer
					        self.probe = probe
					    }

					    @Received let tracer: Instantiator<Tracer>
					    @Instantiated let probe: Probe
					}
					""",
					"""
					@Instantiable
					public struct Probe: Instantiable {
					    public init(tracer: Tracer?) {
					        self.tracer = tracer
					    }

					    @Received(onlyIfAvailable: true) let tracer: Tracer?
					}
					""",
					"""
					@Instantiable
					public struct Tracer: Instantiable {
					    public init() {}
					}
					""",
					"""
					public struct Clock {}
					""",
					"""
					@Instantiable
					public struct Ticker: Instantiable {
					    public init(logger: Logger?, gauge: Gauge) {
					        self.logger = logger
					        self.gauge = gauge
					    }

					    @Received(onlyIfAvailable: true) let logger: Logger?
					    @Instantiated let gauge: Gauge
					}
					""",
					"""
					@Instantiable
					public struct Gauge: Instantiable {
					    public init(logger: Instantiator<Logger>) {
					        self.logger = logger
					    }

					    @Received let logger: Instantiator<Logger>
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
		// `Gauge` requires `logger` as an instantiator, which pins `Ticker`'s receive of it only if available wherever
		// `Ticker` is built; `Meter` requires `tracer` as an instantiator above `Probe`'s receive of it, which pins the label
		// from above; `Dial` requires `tracer` by value, so `GammaScreen` promotes both forms of `tracer`, named apart.
		#expect(report.printed == """
		BetaScreen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [logger: Instantiator<Logger>, panel: Panel]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: [logger: Logger? pinned wherever Ticker is built]
		  namesApart: []
		  propertyNodeBindingNames: [logger, panel]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: []
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  from facts: none
		  differences: []
		GammaScreen: left unbuilt
		  flatParameters: [forwarded id: Int named id, default count: Int = 3 named count, received clock: Clock named clock]
		  childrenInBuildOrder: [logger: Instantiator<Logger>, panel: Panel, tracer: Instantiator<Tracer>, meter: Meter, tracer: Tracer, dial: Dial]
		  receivedProperties: [clock: Clock]
		  requiredReceivedProperties: [clock: Clock]
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: [logger: Logger? pinned wherever Ticker is built, tracer pinned from above]
		  namesApart: [tracer: Instantiator<Tracer> as tracer_Instantiator__Tracer, tracer: Tracer as tracer_Tracer]
		  propertyNodeBindingNames: [dial, logger, meter, panel, tracer_Instantiator__Tracer, tracer_Tracer]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: [id: Int, count: Int, clock: Clock]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  from facts: none
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesRootAndField_whenChildrenInBuildOrderAreReversedOrFlatParametersTypeDiffers() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensWhoseTickerReceivesLoggerOnlyIfAvailable + [
					"""
					@Instantiable(generateMock: true)
					public struct GammaScreen: Instantiable {
					    public init(clock: Clock, panel: Panel) {
					        self.clock = clock
					        self.panel = panel
					    }

					    @Received let clock: Clock
					    @Instantiated let panel: Panel
					}
					""",
					"""
					public struct Clock {}
					""",
					"""
					@Instantiable(generateMock: .public)
					public struct DeltaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// A public mock keeps its tree, so the report lists it with its reason and no projection.
		#expect(report.roots.map(\.mockedType) == ["AlphaScreen", "BetaScreen", "DeltaScreen", "GammaScreen"])
		#expect(report.printed.split(separator: "\n").filter { $0.hasPrefix("DeltaScreen") } == ["DeltaScreen: keeps tree (publicMock)"])
		let alpha = try #require(report.roots.first { $0.mockedType == "AlphaScreen" }?.today)
		var reversed = alpha
		reversed.childrenInBuildOrder.reverse()
		#expect(alpha.differences(from: reversed, ofMockedType: "AlphaScreen") == [
			"AlphaScreen childrenInBuildOrder: today [logger: Logger, panel: Panel], from facts [panel: Panel, logger: Logger]",
		])
		let gamma = try #require(report.roots.first { $0.mockedType == "GammaScreen" }?.today)
		#expect(gamma.flatParameters == ["received clock: Clock named clock"])
		var retyped = gamma
		retyped.flatParameters = ["received clock: Clock? named clock"]
		#expect(gamma.differences(from: retyped, ofMockedType: "GammaScreen") == [
			"GammaScreen flatParameters: today [received clock: Clock named clock], from facts [received clock: Clock? named clock]",
		])
		#expect(alpha.differences(from: alpha, ofMockedType: "AlphaScreen") == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsRootsInMockedTypeOrder_whenSixMockRootsAreDeclaredInEitherOrder() async throws {
		let screens = ["Alpha", "Beta", "Gamma", "Delta", "Epsilon", "Zeta"].map { name in
			"""
			@Instantiable(generateMock: true)
			public struct \(name)Screen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			"""
		}
		let shared = Array(Self.screensWhoseTickerReceivesLoggerOnlyIfAvailable.dropFirst(2))
		var reports = [MockRootNamesFromFactsReport]()
		for declarations in [screens + shared, shared + screens.reversed()] {
			let source = declarations.joined(separator: "\n\n")
			let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [],
					swiftFileContentByFilePath: ["Screens.swift": source],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
			reports.append(report)
		}
		#expect(reports[0].roots.map(\.mockedType) == ["AlphaScreen", "BetaScreen", "DeltaScreen", "EpsilonScreen", "GammaScreen", "ZetaScreen"])
		#expect(reports[0] == reports[1])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let screensSharingClock = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(store: SessionStore) {
		        self.store = store
		    }

		    @Instantiated let store: SessionStore
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(store: SessionStore) {
		        self.store = store
		    }

		    @Instantiated let store: SessionStore
		}
		""",
		"""
		@Instantiable
		public struct SessionStore: Instantiable {
		    public init(clock: Clock) {
		        self.clock = clock
		    }

		    @Instantiated let clock: Clock
		}
		""",
		"""
		@Instantiable
		public struct Clock: Instantiable {
		    public init() {}
		}
		""",
	]

	private static let screensWhoseTickerReceivesLoggerOnlyIfAvailable = [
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

	/// The one report the module's mock worlds' pre-pass hands the observer while `body` runs, with mock roots laid out
	/// from their records and sharing on.
	private static func namesReport(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> TestOutput,
	) async throws -> MockRootNamesFromFactsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootNamesFromFactsReport.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockRootNamesFromFactsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await body(&filesToDelete)
				}
			}
		}
		continuation.finish()
		var reports = [MockRootNamesFromFactsReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.count <= 1, "The module’s mock generation handed the names observer \(reports.count) reports")
		return try #require(reports.first, "The mock worlds’ pre-pass never called the names observer")
	}
}

extension MockRootNamesFromFactsReport {
	/// Each root, a line naming it and whether it keeps its tree, then each field of today's projection, whether facts
	/// name it, and the differences.
	fileprivate var printed: String {
		var lines = [String]()
		for root in roots {
			guard let today = root.today else {
				lines.append("\(root.mockedType): keeps tree (\(root.keepsTreeReason ?? "no reason"))")
				continue
			}
			lines.append("\(root.mockedType): left unbuilt")
			for field in today.fields {
				lines.append("  \(field.name): [\(field.values.joined(separator: ", "))]")
			}
			lines.append("  from facts: \(root.fromFacts == nil ? "none" : "made")")
			lines.append("  differences: [\(root.differences.joined(separator: "; "))]")
		}
		return lines.joined(separator: "\n")
	}
}
