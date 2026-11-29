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
		  treeRootProperties: [store: SessionStore]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [clock]
		  builderFunctionNames: [__safeDI_clock, __safeDI_store]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 1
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
		  treeRootProperties: [store: SessionStore]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [clock]
		  builderFunctionNames: [__safeDI_clock, __safeDI_store]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 1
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
		  treeRootProperties: [logger: Logger, panel: Panel]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [logger, ticker]
		  builderFunctionNames: [__safeDI_logger, __safeDI_panel, __safeDI_ticker]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 1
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
		  treeRootProperties: [panel: Panel]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [logger, ticker]
		  builderFunctionNames: [__safeDI_panel, __safeDI_ticker]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [logger: Logger?], rows read 1
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_projectsEveryKindOfParameterAndReceivePassedNil_whenRootForwardsDefaultsAndReceives() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensWithGammaTakingEveryKindOfParameter,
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
		  treeRootProperties: [logger: Instantiator<Logger>, panel: Panel]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [gauge, logger, ticker]
		  builderFunctionNames: [__safeDI_gauge, __safeDI_logger, __safeDI_panel, __safeDI_ticker]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 1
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
		  treeRootProperties: [logger: Instantiator<Logger>, panel: Panel, tracer: Instantiator<Tracer>, meter: Meter, tracer: Tracer, dial: Dial]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [gauge, logger, probe, ticker, tracer]
		  builderFunctionNames: [__safeDI_dial, __safeDI_gauge, __safeDI_logger, __safeDI_meter, __safeDI_panel, __safeDI_probe, __safeDI_ticker, __safeDI_tracer]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [clock: Clock], rows read 1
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
		#expect(reports[0].namesFromTopGraph == ["AlphaScreen", "BetaScreen", "DeltaScreen", "EpsilonScreen", "GammaScreen", "ZetaScreen"].map { "\($0): differences []" })
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsReceivedSetOfEachRootFromOneRow_whenMockRootsShareSubtree(rootCount: Int) async throws {
		var declarations = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			"""
		}
		declarations += [
			"""
			@Instantiable
			public struct Shared: Instantiable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			}
			""",
			"""
			@Instantiable
			public struct First: Instantiable {
			    public init(second: Second) {
			        self.second = second
			    }

			    @Instantiated let second: Second
			}
			""",
			"""
			@Instantiable
			public struct Second: Instantiable {
			    public init(third: Third) {
			        self.third = third
			    }

			    @Instantiated let third: Third
			}
			""",
			"""
			@Instantiable
			public struct Third: Instantiable {
			    public init() {}
			}
			""",
		]
		let source = declarations.joined(separator: "\n\n")
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": source],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// Each root's one frontier call takes the row of `first`, which holds the rows beneath it: the facts read that one
		// row's reads per root, however many roots share it.
		#expect(report.receivedSets == (0..<rootCount).map { "Screen\($0): today [], from facts [], rows read 1, differences []" })
		#expect(report.namesFromTopGraph == (0..<rootCount).map { "Screen\($0): differences []" })
		// Each root's names from facts are read from its top graph: the root, its own child `shared`, and the frontier leaf
		// `first`, never `second` or `third` beneath it, which the world built whole holds too, however many roots share them.
		#expect(report.roots.map(\.declarationsVisitedNamingFromFacts) == [Int](repeating: 3, count: rootCount))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsReceivedSetFromRowsAsToday_whenSharedSubtreeRenamesDependency() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(service: Service, consumer: Consumer) {
					        self.service = service
					        self.consumer = consumer
					    }

					    @Instantiated let service: Service
					    @Instantiated let consumer: Consumer
					}
					""",
					"""
					@Instantiable
					public struct Service: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Consumer: Instantiable {
					    public init(source: Service) {
					        self.source = source
					    }

					    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let source: Service
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `consumer` renames `service`, which `panel` declares above it, so its row reads nothing from above the root, as
		// its world built whole receives nothing: each root takes the rows of `service` and of `consumer`.
		#expect(report.receivedSets == [
			"AlphaScreen: today [], from facts [], rows read 2, differences []",
			"BetaScreen: today [], from facts [], rows read 2, differences []",
		])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsReceivedSetFromRowsAsToday_whenSharedSubtreeReceivesLazyWrapperOnlyIfAvailable() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(session: LazilyInstantiated<Session>, badge: Badge) {
					        self.session = session
					        self.badge = badge
					    }

					    @Instantiated let session: LazilyInstantiated<Session>
					    @Instantiated let badge: Badge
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
					public struct Badge: Instantiable {
					    public init(session: LazilyInstantiated<Session>?) {
					        self.session = session
					    }

					    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `badge` receives `session` only if available, which `panel` declares lazily above it, so nothing is received from
		// above the root.
		#expect(report.receivedSets == [
			"AlphaScreen: today [], from facts [], rows read 1, differences []",
			"BetaScreen: today [], from facts [], rows read 1, differences []",
		])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsReceivedSetFromRowsAsToday_whenSharedSubtreeRequiresValueEachRootTakesAsFlatParameter() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + Self.panelBuildingSectionBuildingConsumer + [
					"""
					@Instantiable
					public struct Consumer: Instantiable {
					    public init(name: Name) {
					        self.name = name
					    }

					    @Received let name: Name
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `consumer`'s row reads `name`, which nothing in the shared graph declares, typed by what each root binds of it
		// before its nodes: the flat parameter `name: Name` each `mock()` takes, as the world built whole binds it.
		#expect(report.receivedSets == [
			"AlphaScreen: today [name: Name], from facts [name: Name], rows read 1, differences []",
			"BetaScreen: today [name: Name], from facts [name: Name], rows read 1, differences []",
		])
		// The top graph's row 0 folds the frontier's rows, which the root's own flat parameter types: named from it, the root
		// receives what it receives today, so the rows' union above is redundant beside it.
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsReceivedSetFromRowsAsToday_whenSharedSubtreeReceivesValueOnlyIfAvailableThatNothingBuilds() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + Self.panelBuildingSectionBuildingConsumer + [
					"""
					@Instantiable
					public struct Consumer: Instantiable {
					    public init(name: Name?) {
					        self.name = name
					    }

					    @Received(onlyIfAvailable: true) let name: Name?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// A row types a read only if available by the form its tree receives, so `consumer`'s row reads `name: Name?`.
		#expect(report.receivedSets == [
			"AlphaScreen: today [name: Name?], from facts [name: Name?], rows read 1, differences []",
			"BetaScreen: today [name: Name?], from facts [name: Name?], rows read 1, differences []",
		])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesNoRootFromFacts_whenItsWorldIsBuiltWholeBecauseCycleRunsThroughItsRoot() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Dashboard: Instantiable {
					    public init(detailBuilder: Instantiator<Detail>) {
					        self.detailBuilder = detailBuilder
					    }

					    @Instantiated let detailBuilder: Instantiator<Detail>
					}
					""",
					"""
					@Instantiable
					public struct Detail: Instantiable {
					    public init(dashboardBuilder: Instantiator<Dashboard>) {
					        self.dashboardBuilder = dashboardBuilder
					    }

					    @Instantiated let dashboardBuilder: Instantiator<Dashboard>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Sidebar: Instantiable {
					    public init(icon: Icon) {
					        self.icon = icon
					    }

					    @Instantiated let icon: Icon
					}
					""",
					"""
					@Instantiable
					public struct Icon: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `Dashboard`'s root is on the cycle through `detailBuilder` and `dashboardBuilder`, so its world is built whole and
		// has no rows to name it from; `Sidebar`'s world is clean and takes no row, its every record its own.
		#expect(report.printed == """
		Dashboard: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [detailBuilder: Instantiator<Detail>]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [detailBuilder]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: []
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [detailBuilder: Instantiator<Detail>]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [dashboardBuilder, detailBuilder]
		  builderFunctionNames: [__safeDI_dashboardBuilder, __safeDI_detailBuilder]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: none
		  differences: []
		Sidebar: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [icon: Icon]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [icon]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: []
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [icon: Icon]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: [__safeDI_icon]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 0
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesRootBindingsField_whenRootBindingsNamedFromTopGraphAreReversed() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensWithGammaTakingEveryKindOfParameter,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		let gamma = try #require(report.roots.first { $0.mockedType == "GammaScreen" })
		let today = try #require(gamma.today)
		var fromFacts = try #require(gamma.fromFacts)
		#expect(fromFacts == today)
		#expect(gamma.differences == [])
		// The mutation the comparison of the names from the top graph fails on: their root bindings reversed.
		fromFacts.rootBindings.reverse()
		#expect(today.differences(from: fromFacts, ofMockedType: "GammaScreen") == [
			"GammaScreen rootBindings: today [id: Int, count: Int, clock: Clock], from facts [clock: Clock, count: Int, id: Int]",
		])
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesRootFromTopGraphWithMostExplicitSpelling_whenOnlyReceiverBeneathFrontierSpellsAny(panelReceivesBareSpelling: Bool) async throws {
		let panel = panelReceivesBareSpelling
			? """
			@Instantiable
			public struct Panel: Instantiable {
			    public init(service: Service, section: Section) {
			        self.service = service
			        self.section = section
			    }

			    @Received let service: Service
			    @Instantiated let section: Section
			}
			"""
			: """
			@Instantiable
			public struct Panel: Instantiable {
			    public init(section: Section) {
			        self.section = section
			    }

			    @Instantiated let section: Section
			}
			"""
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					panel,
					"""
					@Instantiable
					public struct Section: Instantiable {
					    public init(service: any Service) {
					        self.service = service
					    }

					    @Received let service: any Service
					}
					""",
					"""
					public protocol Service {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `section`, beneath each root's frontier, is the one receiver that spells `any`: the top graph's root reads its
		// frontier's rows, and `mock()` takes the parameter in that spelling, as it does named from its world built whole.
		#expect(report.roots.map { $0.today?.flatParameters } == [["received service: any Service named service"], ["received service: any Service named service"]])
		#expect(report.roots.map { $0.fromFacts?.flatParameters } == [["received service: any Service named service"], ["received service: any Service named service"]])
		#expect(report.roots.map(\.rowReadsVisited) == [1, 1])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesNoRootFromFacts_whenReceiveBeneathFrontierSharesLabelOfRootsDefaultValuedParameter() async throws {
		let screens = ["Alpha", "Beta"].map { name in
			"""
			@Instantiable(generateMock: true)
			public struct \(name)Screen: Instantiable {
			    public init(panel: Panel, logger: Int = 0) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			"""
		}
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: screens + Self.panelBuildingSectionBuildingConsumer + [
					"""
					@Instantiable
					public struct Consumer: Instantiable {
					    public init(logger: Logger) {
					        self.logger = logger
					    }

					    @Received let logger: Logger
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
		// `consumer`, beneath each root's frontier, receives `logger`, which the root promotes to its level beside its own
		// default-valued `logger`, so the level binds it apart. The row of `consumer` reads that name, which a row cannot
		// (`MockWorldsRows.NoRowReason.readsNameMockRootBindsApart`), so each world is built whole and no fact names its root.
		#expect(report.printed == """
		AlphaScreen: left unbuilt
		  flatParameters: [default logger: Int = 0 named logger]
		  childrenInBuildOrder: [logger: Logger, panel: Panel]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: [logger: Logger as logger_Logger]
		  propertyNodeBindingNames: [logger_Logger, panel]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: [logger: Int]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [logger: Logger, panel: Panel]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [consumer, logger, section]
		  builderFunctionNames: [__safeDI_consumer, __safeDI_logger, __safeDI_panel, __safeDI_section]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: none
		  differences: []
		BetaScreen: left unbuilt
		  flatParameters: [default logger: Int = 0 named logger]
		  childrenInBuildOrder: [logger: Logger, panel: Panel]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: [logger: Logger as logger_Logger]
		  propertyNodeBindingNames: [logger_Logger, panel]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: [logger: Int]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [logger: Logger, panel: Panel]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: [consumer, logger, section]
		  builderFunctionNames: [__safeDI_consumer, __safeDI_logger, __safeDI_panel, __safeDI_section]
		  unavailableDependencyProperties: []
		  rootHoleSiteProperties: []
		  from facts: none
		  differences: []
		""")
		#expect(report.namesFromTopGraph == ["AlphaScreen: not named from facts (reachesSharedVariantThatIsNoRow)", "BetaScreen: not named from facts (reachesSharedVariantThatIsNoRow)"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesRootLevelApartFromTopGraphAsToday_whenRootsOwnChildReceivesLabelOfRootsDefaultValuedParameter() async throws {
		let screens = ["Alpha", "Beta"].map { name in
			"""
			@Instantiable(generateMock: true)
			public struct \(name)Screen: Instantiable {
			    public init(badge: Badge, panel: Panel, logger: Int = 0) {
			        self.badge = badge
			        self.panel = panel
			    }

			    @Instantiated let badge: Badge
			    @Instantiated let panel: Panel
			}
			"""
		}
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: screens + Self.panelBuildingSectionBuildingConsumer + [
					"""
					@Instantiable
					public struct Badge: Instantiable {
					    public init(logger: Logger) {
					        self.logger = logger
					    }

					    @Received let logger: Logger
					}
					""",
					"""
					@Instantiable
					public struct Consumer: Instantiable {
					    public init() {}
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
		// The root's own child `badge` receives `logger`, which the root promotes beside its default-valued `logger`, so its
		// level binds it apart; nothing beneath the frontier reads it, so each world is clean, and its top graph names the
		// level as its world built whole does.
		#expect(report.roots.map { $0.fromFacts?.namesApart } == [["logger: Logger as logger_Logger"], ["logger: Logger as logger_Logger"]])
		#expect(report.roots.map { $0.fromFacts?.childrenInBuildOrder } == [["logger: Logger", "badge: Badge", "panel: Panel"], ["logger: Logger", "badge: Badge", "panel: Panel"]])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test(arguments: SharedSubtreeHoldingUncoveredDependency.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTreeFromTopGraphAsToday_whenSharedSubtreeInstantiatesTypeNothingBuildsTwoLevelsBeneathFrontier(shape: SharedSubtreeHoldingUncoveredDependency) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: shape.declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `section` is the frontier: `meter` and `dial`, two levels beneath it, instantiate `gadget`, which nothing builds, and
		// `meter` instantiates `tracker` only if available, which nothing fulfills. The top graph's walk takes both from the
		// frontier's rows, with whether a declaration of the frontier's subtree hides it.
		#expect(report.roots.map { $0.fromFacts?.uncoveredDependencies } == [[shape.expectedUncoveredDependency], [shape.expectedUncoveredDependency]])
		#expect(report.roots.map { $0.fromFacts?.unavailableDependencyProperties } == [["tracker: Tracker?"], ["tracker: Tracker?"]])
		#expect(report.roots.map { $0.today?.flatParameters } == [shape.expectedFlatParameters, shape.expectedFlatParameters])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
		#expect(report.roots.map(\.declarationsVisitedNamingFromFacts) == [shape.expectedTopGraphDeclarationCount, shape.expectedTopGraphDeclarationCount])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesUncoveredDependenciesField_whenOneIsDroppedFromTopGraphsTreeNames() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: SharedSubtreeHoldingUncoveredDependency.plain.declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		let alpha = try #require(report.roots.first { $0.mockedType == "AlphaScreen" })
		let today = try #require(alpha.today)
		var fromFacts = try #require(alpha.fromFacts)
		#expect(today.differences(from: fromFacts, ofMockedType: "AlphaScreen") == [])
		fromFacts.uncoveredDependencies.removeFirst()
		#expect(today.differences(from: fromFacts, ofMockedType: "AlphaScreen") == [
			"AlphaScreen uncoveredDependencies: today [\(SharedSubtreeHoldingUncoveredDependency.plain.expectedUncoveredDependency)], from facts []",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesUncoveredParameterApartFromNamesBeneathFrontierAsToday_whenSharedSubtreeDeclaresNameRootWouldTake() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: SharedSubtreeHoldingUncoveredDependency.declaredAboveFrontierBesideNameApart.declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` declares `gadget`, so `mock()` names the `gadget` `meter` and `dial` instantiate apart, away from every name
		// the tree's builder functions declare: `holder`, beneath the frontier `section`, declares `gadget_Gadget`, which
		// reaches the root's allocator only through the frontier's rows.
		let namesDeclared = ["dial", "gadget", "gadget_Gadget", "holder", "meter", "section", "tracker"]
		let functionNames = ["__safeDI_dial", "__safeDI_gadget", "__safeDI_gadget_Gadget", "__safeDI_holder", "__safeDI_meter", "__safeDI_panel", "__safeDI_section"]
		#expect(report.roots.map { $0.fromFacts?.namesDeclaredInBuilderFunctions } == [namesDeclared, namesDeclared])
		#expect(report.roots.map { $0.fromFacts?.builderFunctionNames } == [functionNames, functionNames])
		#expect(report.roots.map { $0.fromFacts?.flatParameters } == [SharedSubtreeHoldingUncoveredDependency.declaredAboveFrontierBesideNameApart.expectedFlatParameters, SharedSubtreeHoldingUncoveredDependency.declaredAboveFrontierBesideNameApart.expectedFlatParameters])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_computesTreeNamesBeneathEachSharedDeclarationOnce_whenMockRootsShareSubtree(rootCount: Int) async throws {
		var declarations = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			"""
		}
		declarations += [
			"""
			@Instantiable
			public struct Shared: Instantiable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			}
			""",
			"""
			@Instantiable
			public struct First: Instantiable {
			    public init(second: Second) {
			        self.second = second
			    }

			    @Instantiated let second: Second
			}
			""",
			"""
			@Instantiable
			public struct Second: Instantiable {
			    public init(third: Third) {
			        self.third = third
			    }

			    @Instantiated let third: Third
			}
			""",
			"""
			@Instantiable
			public struct Third: Instantiable {
			    public init(gadget: Gadget) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: Gadget
			}
			""",
			"""
			public struct Gadget {}
			""",
		]
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": declarations.joined(separator: "\n\n")],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.namesFromTopGraph == (0..<rootCount).map { "Screen\($0): differences []" })
		// The shared graph computes what lies beneath each of `first`, `second` and `third` once, however many roots share them.
		#expect(report.treeNamesBeneathDeclarationVisits == 3)
		// Each root's tree names visit only the root, its own child `shared` and the frontier leaf `first`, in each of their
		// walks (the reach, the walk in generation order, the fold of hidden labels and the walk of creating types), never a
		// declaration beneath the frontier, and its names are read from a top graph of those three.
		#expect(report.roots.map(\.treeNamesDeclarationVisits) == [Int](repeating: 10, count: rootCount))
		#expect(report.roots.map(\.declarationsVisitedNamingFromFacts) == [Int](repeating: 3, count: rootCount))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsCycleInTopGraph_whenSubtreeTwoRootsShareHoldsCycleHidingUncoveredDependency() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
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
					    public init(pageBuilder: Instantiator<Page>, gadget: Widget) {
					        self.pageBuilder = pageBuilder
					        self.gadget = gadget
					    }

					    @Instantiated let pageBuilder: Instantiator<Page>
					    @Instantiated let gadget: Widget
					}
					""",
					"""
					@Instantiable
					public struct Page: Instantiable {
					    public init(sectionBuilder: Instantiator<Section>, meter: Meter) {
					        self.sectionBuilder = sectionBuilder
					        self.meter = meter
					    }

					    @Instantiated let sectionBuilder: Instantiator<Section>
					    @Instantiated let meter: Meter
					}
					""",
					"""
					@Instantiable
					public struct Meter: Instantiable {
					    public init(gadget: Gadget) {
					        self.gadget = gadget
					    }

					    @Instantiated let gadget: Gadget
					}
					""",
					"""
					@Instantiable
					public struct Widget: Instantiable {
					    public init() {}
					}
					""",
					"""
					public struct Gadget {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `section` and `pageBuilder` are on a cycle, beneath which the table shares nothing, so the top graph holds the whole
		// world, all seven of its declarations: the cycle's bounds on what `section`'s `gadget` hides (`hiddenOnCycle`) and a `Sendable` wrapper on a cycle
		// (`sendableCycle`) are read where they are today, and no frontier is beneath them.
		#expect(report.roots.map(\.declarationsVisitedNamingFromFacts) == [7, 7])
		#expect(report.roots.map { $0.fromFacts?.uncoveredDependencies } == [["gadget: Gadget instantiates Gadget hidden: true sendable: false creatingTypes: [Meter]"], ["gadget: Gadget instantiates Gadget hidden: true sendable: false creatingTypes: [Meter]"]])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `BetaScreen` beside `GammaScreen`, whose `mock()` takes a forwarded, a default-valued and a received parameter, and
	/// whose tree pins `logger` wherever `Ticker` is built and `tracer` from above.
	private static let screensWithGammaTakingEveryKindOfParameter = Array(Self.screensWhoseTickerReceivesLoggerOnlyIfAvailable[1...2]) + [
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
	]

	private static let panelBuildingSectionBuildingConsumer = [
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
		public struct Name {}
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
	/// Each root named from facts, a line with its received set today and read from the rows' reads, the rows the facts
	/// read, and how the two sets differ.
	fileprivate var receivedSets: [String] {
		roots.compactMap { root in
			guard let today = root.today, let rowsReceivedProperties = root.rowsReceivedProperties else { return nil }
			var fromRows = today
			fromRows.receivedProperties = rowsReceivedProperties
			return "\(root.mockedType): today [\(today.receivedProperties.joined(separator: ", "))], from facts [\(rowsReceivedProperties.joined(separator: ", "))], rows read \(root.rowReadsVisited), differences [\(today.differences(from: fromRows, ofMockedType: root.mockedType).joined(separator: "; "))]"
		}
	}

	/// Each root, a line naming it and, where facts name it, every difference between its names from its top graph and
	/// today's, field by field.
	fileprivate var namesFromTopGraph: [String] {
		roots.map { root in
			guard root.fromFacts != nil else {
				return "\(root.mockedType): not named from facts (\(root.builtWholeReason ?? root.keepsTreeReason ?? "no reason"))"
			}
			return "\(root.mockedType): differences [\(root.differences.joined(separator: "; "))]"
		}
	}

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
			if let rowsReceivedProperties = root.rowsReceivedProperties {
				lines.append("  from facts: receivedProperties [\(rowsReceivedProperties.joined(separator: ", "))], rows read \(root.rowReadsVisited)")
			} else {
				lines.append("  from facts: none")
			}
			lines.append("  differences: [\(root.differences.joined(separator: "; "))]")
		}
		return lines.joined(separator: "\n")
	}
}

/// Two mock roots that build `panel`, whose `section`, the frontier, builds `holder`, which builds `meter` and `dial`,
/// two levels beneath the frontier, each of which instantiates `gadget`, a type nothing builds, and `meter` `tracker`
/// only if available, which nothing fulfills: as it is, with a type between the root and the frontier declaring `gadget`,
/// with a type inside the subtree declaring it, with `holder` also declaring `gadget_Gadget`, the name `mock()` names the
/// hidden `gadget` by.
enum SharedSubtreeHoldingUncoveredDependency: CaseIterable, Sendable {
	case plain
	case declaredAboveFrontier
	case declaredInsideSubtree
	case declaredAboveFrontierBesideNameApart

	var declarations: [String] {
		let panelDeclaresGadget = self == .declaredAboveFrontier || self == .declaredAboveFrontierBesideNameApart
		var holderDeclarations = [(label: String, type: String)]()
		if self == .declaredInsideSubtree {
			holderDeclarations.append(("gadget", "Widget"))
		}
		if self == .declaredAboveFrontierBesideNameApart {
			holderDeclarations.append(("gadget_Gadget", "Widget"))
		}
		holderDeclarations += [("meter", "Meter"), ("dial", "Dial")]
		var declarations = ["Alpha", "Beta"].map { name in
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
		declarations.append(panelDeclaresGadget ? """
		@Instantiable
		public struct Panel: Instantiable {
		    public init(gadget: Widget, section: Section) {
		        self.gadget = gadget
		        self.section = section
		    }

		    @Instantiated let gadget: Widget
		    @Instantiated let section: Section
		}
		""" : """
		@Instantiable
		public struct Panel: Instantiable {
		    public init(section: Section) {
		        self.section = section
		    }

		    @Instantiated let section: Section
		}
		""")
		declarations.append("""
		@Instantiable
		public struct Section: Instantiable {
		    public init(holder: Holder) {
		        self.holder = holder
		    }

		    @Instantiated let holder: Holder
		}
		""")
		declarations.append("""
		@Instantiable
		public struct Holder: Instantiable {
		    public init(\(holderDeclarations.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(holderDeclarations.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(holderDeclarations.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		""")
		declarations += [
			"""
			@Instantiable
			public struct Meter: Instantiable {
			    public init(gadget: Gadget, tracker: Tracker?) {
			        self.gadget = gadget
			        self.tracker = tracker
			    }

			    @Instantiated let gadget: Gadget
			    @Instantiated(onlyIfAvailable: true) let tracker: Tracker?
			}
			""",
			"""
			@Instantiable
			public struct Dial: Instantiable {
			    public init(gadget: Gadget) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: Gadget
			}
			""",
			"""
			@Instantiable
			public struct Widget: Instantiable {
			    public init() {}
			}
			""",
			"""
			public struct Gadget {}
			""",
			"""
			public struct Tracker {}
			""",
		]
		return declarations
	}

	/// The one uncovered dependency the roots' tree names hold, projected (`MockRootNamesProjection.uncoveredDependencies`).
	var expectedUncoveredDependency: String {
		switch self {
		case .plain:
			"gadget: Gadget instantiates Gadget hidden: false sendable: false creatingTypes: [Meter, Dial]"
		case .declaredAboveFrontier, .declaredInsideSubtree, .declaredAboveFrontierBesideNameApart:
			"gadget: Gadget instantiates Gadget hidden: true sendable: false creatingTypes: [Meter, Dial]"
		}
	}

	/// The parameters each root's `mock()` takes.
	var expectedFlatParameters: [String] {
		switch self {
		case .plain:
			["uncovered gadget: Gadget named gadget"]
		case .declaredAboveFrontier, .declaredInsideSubtree:
			["uncovered gadget: Gadget named gadget_Gadget"]
		case .declaredAboveFrontierBesideNameApart:
			["uncovered gadget: Gadget named gadget_Gadget_"]
		}
	}

	/// How many declarations each root's top graph holds: the root, `panel`, `panel`'s `gadget` where it declares one, and the
	/// frontier `section`.
	var expectedTopGraphDeclarationCount: Int {
		switch self {
		case .plain, .declaredInsideSubtree:
			3
		case .declaredAboveFrontier, .declaredAboveFrontierBesideNameApart:
			4
		}
	}
}
