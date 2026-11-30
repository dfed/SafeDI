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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		// A public mock is in no pre-pass (it is named from its world built whole), so the pre-pass's report lists it with the
		// roots it does not name, with no reason and no projection.
		#expect(report.roots.map(\.mockedType) == ["AlphaScreen", "BetaScreen", "DeltaScreen", "GammaScreen"])
		#expect(report.printed.split(separator: "\n").filter { $0.hasPrefix("DeltaScreen") } == ["DeltaScreen: keeps tree (no reason)"])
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
		// The imports beneath a frontier are folded once per declaration of the shared graph, `first`, `second` and `third`,
		// however many roots share them.
		#expect(report.sharedDeclarationsImportsAreFoldedFor == 3)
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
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
		// reaches the root's allocator only through the frontier's run of the labels a root can ask about, the only label of
		// the tree with an underscore. Neither root asks about a builder function's name.
		#expect(report.roots.map { $0.fromFacts?.namesDeclaredInBuilderFunctions } == [["gadget_Gadget"], ["gadget_Gadget"]])
		#expect(report.roots.map { $0.fromFacts?.builderFunctionNames } == [[], []])
		#expect(report.roots.map(\.sharedDeclarationsVisited) == [0, 0])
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

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachSharedDeclarationsOwnNamesOnce_whenSharedChainAndRootsGrowTogether(depth: Int) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.chainFixture(rootCount: depth, depth: depth, uncoveredDependencies: nil)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.namesFromTopGraph == (0..<depth).map { "Screen\($0): differences []" })
		// The shared declarations are `link1` through the last link. Each holds its own names alone: the builder function it
		// is built in, and the label of the next link it declares, which the last link has none of. So the names held grow
		// with the shared chain, never with the chain times its depth, nor with the roots.
		#expect(report.treeNameListsHeld == 2 * depth - 1)
		// No root reads a shared declaration beneath its frontier `link1`: no link's label can be asked about, so the run
		// beneath each link is empty.
		#expect(report.roots.map(\.sharedDeclarationsVisited) == [Int](repeating: 0, count: depth))
		#expect(report.roots.map { $0.fromFacts?.namesDeclaredInBuilderFunctions } == [[String]](repeating: [], count: depth))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEverySharedDeclarationBeneathFrontier_whenRootGeneratesItsDependencyTree() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.chainFixture(rootCount: 2, depth: 4, uncoveredDependencies: nil).replacingOccurrences(of: "@Instantiable(generateMock: true)", with: "@Instantiable(generateDependencyTree: true, generateMock: true)")],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.namesFromTopGraph == ["Screen0: differences []", "Screen1: differences []"])
		// A seam's internal mock asks whether the labels of its builders, which hold no underscore, are declared in its builder
		// functions, and about their names, so each root reads every shared declaration beneath `link1` once (`link2` through
		// `link4`), and `link1`, declared in the root’s own builder function, is among the names.
		#expect(report.roots.map(\.sharedDeclarationsVisited) == [3, 3])
		let functionNames = ["__safeDI_link1", "__safeDI_link2", "__safeDI_link3", "__safeDI_link4", "__safeDI_shared"]
		#expect(report.roots.map { $0.fromFacts?.builderFunctionNames } == [functionNames, functionNames])
		#expect(report.roots.map { $0.fromFacts?.namesDeclaredInBuilderFunctions } == [["link1", "link2", "link3", "link4"], ["link1", "link2", "link3", "link4"]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesBuilderFunctionNamesField_whenOwnNameOfDeepestSharedDeclarationIsDropped() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.chainFixture(rootCount: 2, depth: 4, uncoveredDependencies: nil).replacingOccurrences(of: "@Instantiable(generateMock: true)", with: "@Instantiable(generateDependencyTree: true, generateMock: true)")],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		let screen = try #require(report.roots.first)
		let today = try #require(screen.today)
		var fromFacts = try #require(screen.fromFacts)
		#expect(today.differences(from: fromFacts, ofMockedType: "Screen0") == [])
		// `link4` is three declarations beneath the frontier `link1`: its builder function's name reaches the root, a seam's
		// internal mock, which asks about such names, only through the union read beneath the frontier.
		fromFacts.builderFunctionNames.removeAll { $0 == "__safeDI_link4" }
		#expect(today.differences(from: fromFacts, ofMockedType: "Screen0") == [
			"Screen0 builderFunctionNames: today [__safeDI_link1, __safeDI_link2, __safeDI_link3, __safeDI_link4, __safeDI_shared], from facts [__safeDI_link1, __safeDI_link2, __safeDI_link3, __safeDI_shared]",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesDeclaredLabelsField_whenLabelDeclaredOnlyBeneathFrontierIsDropped() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: SharedSubtreeHoldingUncoveredDependency.declaredAboveFrontierBesideNameApart.declarations,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		let screen = try #require(report.roots.first)
		let today = try #require(screen.today)
		var fromFacts = try #require(screen.fromFacts)
		#expect(today.differences(from: fromFacts, ofMockedType: "AlphaScreen") == [])
		// `gadget_Gadget`, which `holder` declares beneath the frontier `section`, reaches the root only through the
		// frontier's run of the labels a root can ask about.
		fromFacts.namesDeclaredInBuilderFunctions.removeAll { $0 == "gadget_Gadget" }
		#expect(today.differences(from: fromFacts, ofMockedType: "AlphaScreen") == [
			"AlphaScreen namesDeclaredInBuilderFunctions: today [gadget_Gadget], from facts []",
		])
	}

	@Test(arguments: [2, 4, 8], [ChainUncoveredDependencies.twoInDeepestLink, .oneInEachLink])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachUncoveredDependencyOnceAndReadsEachRunOncePerRoot_whenDeepChainLeavesThemUncovered(depth: Int, uncoveredDependencies: ChainUncoveredDependencies) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.chainFixture(rootCount: 2, depth: depth, uncoveredDependencies: uncoveredDependencies)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.namesFromTopGraph == ["Screen0: differences []", "Screen1: differences []"])
		// Each uncovered dependency is held once, by the link that leaves it uncovered, and each link above holds a pointer
		// in each of two orders, so what the module holds grows with the depth, where a copy of each link's subtree grew with
		// its square. Each root reads each run once per kind of read, and the links above the deepest add no run of their own
		// where they hold no entry.
		switch uncoveredDependencies {
		case .twoInDeepestLink:
			#expect(report.uncoveredDependencyEntriesHeld == 2 + 2 * (depth - 1))
			#expect(report.roots.map(\.uncoveredRunsVisited) == [6, 6])
		case .oneInEachLink:
			#expect(report.uncoveredDependencyEntriesHeld == depth + 2 * (depth - 1))
			#expect(report.roots.map(\.uncoveredRunsVisited) == [2 * depth + 2, 2 * depth + 2])
		case .oneOnlyIfAvailableInEachLink:
			#expect(report.uncoveredDependencyEntriesHeld == 0)
		}
		#expect(report.unavailablePropertyEntriesHeld == 0)
	}

	@Test(arguments: [2, 4, 8, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachPropertyBoundToNilOnceAndReadsEachLinkOncePerRoot_whenEveryLinkOfSharedChainInstantiatesOneOnlyIfAvailable(depth: Int) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.chainFixture(rootCount: 2, depth: depth, uncoveredDependencies: .oneOnlyIfAvailableInEachLink)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.namesFromTopGraph == ["Screen0: differences []", "Screen1: differences []"])
		// Each link's property bound to `nil` is held once, beside the one link each link goes on to, so what the module holds
		// grows with the depth, where a copy of each link's subtree grew with its square.
		#expect(report.unavailablePropertyEntriesHeld == 2 * depth - 1)
		// Each root reads each link once from its frontier `link1`.
		#expect(report.roots.map(\.unavailableDeclarationsVisited) == [depth, depth])
		#expect(report.roots.map { $0.fromFacts?.unavailableDependencyProperties } == [(1...depth).map { "gadget\($0): Gadget\($0)?" }, (1...depth).map { "gadget\($0): Gadget\($0)?" }])
	}

	@Test(arguments: [2, 4, 8, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachUncoveredDependencyOnceAndReadsEachRunOncePerRoot_whenEveryLinkOfSharedChainBuildsLeafLeavingOneUncovered(depth: Int) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.caterpillarFixture(depth: depth)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.namesFromTopGraph == ["Screen0: differences []", "Screen1: differences []"])
		// Each leaf's dependency is held once, and each link above the last holds a pointer to the next link and one to its
		// leaf, in each of two orders; the last link holds one to its leaf. Each root reads each link above the last and each
		// leaf once for the order of first meeting and once for the creating types, and one run each for the other flags.
		#expect(report.uncoveredDependencyEntriesHeld == depth + 4 * (depth - 1) + 2)
		#expect(report.roots.map(\.uncoveredRunsVisited) == [4 * depth, 4 * depth])
		#expect(report.roots.map { $0.fromFacts?.uncoveredDependencies } == [Self.caterpillarUncoveredDependencies(depth: depth), Self.caterpillarUncoveredDependencies(depth: depth)])
	}

	@Test(arguments: [2, 3, 4], LadderBranches.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesUncoveredDependenciesAsTreeDoes_whenSharedLadderReachesThemThroughBranches(depth: Int, branches: LadderBranches) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.ladderFixture(depth: depth, branches: branches)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// Each rung below the first is reached through both sides of a diamond, one of which may declare its label: the flag
		// is an OR over the paths, which a union of runs holds exactly, and each dependency is met once.
		#expect(report.namesFromTopGraph == ["Screen0: differences []", "Screen1: differences []"])
		#expect(report.roots.map { $0.fromFacts?.uncoveredDependencies } == [branches.uncoveredDependencies(depth: depth), branches.uncoveredDependencies(depth: depth)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesNoRootFromFacts_whenTwinsAreBeneathWhatWouldBeTheirFrontier() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensWhoseSectionHoldsClockTwins,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// Each world built whole refuses its root's names on the twins `x` and lazy `x`, so each root keeps its tree, and the
		// table shares neither twin nor what reaches them, so no top graph could name the root otherwise.
		#expect(report.namesFromTopGraph == ["AlphaScreen: not named from facts (treeNames)", "BetaScreen: not named from facts (treeNames)"])
		#expect(report.roots.map(\.differences) == [[], []])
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_projectsUnavailableDependencyOverrideNames_whenChildInstantiatesOnlyIfAvailablePropertyNothingFulfills() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screenInstantiatingRoot + Self.rootWhoseChildInstantiatesMissingOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `missing`, which nothing fulfills, is an override each `mock()` binds before its nodes under its label: `Root`'s,
		// whose own child builds it, and `Screen`'s, beneath whose frontier `child` is built. Each root's top graph names it
		// as its world built whole does.
		#expect(report.printed == """
		Root: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [child: Child]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [child]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: [missing: Missing?]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [child: Child]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
		  unavailableDependencyProperties: [missing: Missing?]
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 1
		  differences: []
		Screen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [root: Root]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: []
		  propertyNodeBindingNames: [root]
		  aliasBindingNamesApart: []
		  renames: []
		  rootBindings: [missing: Missing?]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [root: Root]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
		  unavailableDependencyProperties: [missing: Missing?]
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 1
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_projectsUnavailableDependencyOverrideNamesApart_whenTwoChildrenInstantiateOnlyIfAvailablePropertiesOfOneLabelThatNothingFulfills() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screenInstantiatingRoot + Self.rootWhoseChildrenInstantiateMissingOfTwoTypesOnlyIfAvailable,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// The two overrides of `missing`, which nothing fulfills, are named apart by type at each root's level, and each child
		// reads its own under the label through the renames, in `Root`'s mock and in `Screen`'s, beneath whose frontier both
		// children are built. Each root's top graph names them as its world built whole does.
		#expect(report.printed == """
		Root: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [child: Child, other: OtherChild]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: [missing: Absent? as missing_Absent, missing: Missing? as missing_Missing]
		  propertyNodeBindingNames: [child, other]
		  aliasBindingNamesApart: []
		  renames: [missing: Absent? as missing_Absent, missing: Missing? as missing_Missing]
		  rootBindings: [missing_Absent: Absent?, missing_Missing: Missing?, missing: Absent?, missing: Missing?]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [child: Child, other: OtherChild]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
		  unavailableDependencyProperties: [missing: Missing?, missing: Absent?]
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 2
		  differences: []
		Screen: left unbuilt
		  flatParameters: []
		  childrenInBuildOrder: [root: Root]
		  receivedProperties: []
		  requiredReceivedProperties: []
		  onlyIfAvailableUnwrappedReceivedProperties: []
		  receivesPassedNil: []
		  namesApart: [missing: Absent? as missing_Absent, missing: Missing? as missing_Missing]
		  propertyNodeBindingNames: [root]
		  aliasBindingNamesApart: []
		  renames: [missing: Absent? as missing_Absent, missing: Missing? as missing_Missing]
		  rootBindings: [missing_Absent: Absent?, missing_Missing: Missing?, missing: Absent?, missing: Missing?]
		  typesDeclaredEscaping: []
		  loopMembersBoundNowhere: []
		  treeRootProperties: [root: Root]
		  mockedTypeUncoveredDependencies: []
		  uncoveredDependencies: []
		  namesDeclaredInBuilderFunctions: []
		  builderFunctionNames: []
		  unavailableDependencyProperties: [missing: Missing?, missing: Absent?]
		  rootHoleSiteProperties: []
		  from facts: receivedProperties [], rows read 2
		  differences: []
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsMismatchBeforeAnyRootIsNamed_whenErasedInstantiatorBeneathSharedSubtreeForwardsOtherProperties() async {
		let fixture = [
			"AlphaScreen.swift": """
			@Instantiable(generateMock: true)
			public struct AlphaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"BetaScreen.swift": """
			@Instantiable(generateMock: true)
			public struct BetaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"Panel.swift": """
			@Instantiable
			public struct Panel: Instantiable {
			    public init(section: Section) {
			        self.section = section
			    }

			    @Instantiated let section: Section
			}
			""",
			"Section.swift": """
			@Instantiable
			public struct Section: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public struct Holder: Instantiable {
			    public init(workerBuilder: ErasedInstantiator<Int, Worker>) {
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let workerBuilder: ErasedInstantiator<Int, Worker>
			}
			""",
			"Worker.swift": """
			@Instantiable
			public struct Worker: Instantiable {
			    public init(name: String) {
			        self.name = name
			    }

			    @Forwarded let name: String
			}
			""",
		]
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootNamesFromFactsReport.self)
		// `section`, built by `panel`, which each root builds itself, would be each world's frontier, since the table excludes
		// no erased instantiator from sharing, and `holder`'s erased instantiator sits two declarations beneath it. Each root
		// keeps its tree, whose build reports the mismatch, and the error ends the module's mock generation before its mock
		// worlds' pre-pass, so no root is named, from its world or from facts, in a module that holds the shape.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Holder.swift"]):7:5: error: The first generic argument of `workerBuilder: ErasedInstantiator<Int, Worker>` on `Holder` must be the @Forwarded properties of `Worker`, which it builds. Declare it as `ErasedInstantiator<String, Worker>`.
				"""
			},
		) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockRootNamesFromFactsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
					}
				}
			}
		}
		continuation.finish()
		var reports = [MockRootNamesFromFactsReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsImportsFromFrontiersRowsAsToday_whenOnlyTypeThatNeedsImportIsTwoDeclarationsBeneathFrontier() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: Self.screensWhoseHolderBuildsWorkerOfAnotherModule, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		// `section`, which `panel` builds, is each world's frontier, and `holder` beneath it builds `worker` as `any Working`,
		// so the mock needs `Core` imported for `CoreWorker`: each root reads it from its frontier's imports beneath.
		#expect(report.roots.map { "\($0.mockedType): today \($0.importsToday), from facts \($0.importsFromFacts ?? [])" } == [
			#"AlphaScreen: today ["Core for CoreWorker"], from facts ["Core for CoreWorker"]"#,
			#"BetaScreen: today ["Core for CoreWorker"], from facts ["Core for CoreWorker"]"#,
		])
		// The top graph holds each root, `panel` and the frontier leaf `section`, never `holder` or `worker` beneath it.
		#expect(report.roots.map(\.declarationsVisitedNamingFromFacts) == [3, 3])
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesRootsImports_whenImportsFromFactsLeaveOutTheImportBeneathFrontier() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: Self.screensWhoseHolderBuildsWorkerOfAnotherModule, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let alpha = try #require(report.roots.first)
		let importsFromFacts = try #require(alpha.importsFromFacts)
		#expect(MockRootNamesFromFactsReport.importsDifference(today: alpha.importsToday, fromFacts: importsFromFacts, ofMockedType: alpha.mockedType) == nil)
		#expect(MockRootNamesFromFactsReport.importsDifference(today: alpha.importsToday, fromFacts: importsFromFacts.filter { !$0.hasPrefix("Core ") }, ofMockedType: alpha.mockedType) == "AlphaScreen imports: today [Core for CoreWorker], from facts []")
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsEachSharedDeclarationsOwnImportsOnce_whenEveryLevelOfSharedChainNeedsImport(depth: Int) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: Self.screensWhoseChainBuildsWorkersOfAnotherModule(depth: depth), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		// Each level builds a worker of `Core` as `any Working<level>`, so every root needs `Core` for every worker, and the
		// shared graph holds each worker's one fulfiller once: as many as there are levels, never their union beneath each.
		let imports = (1...depth).map { "Core for CoreWorker\($0)" }.sorted()
		#expect(report.roots.map { "\($0.mockedType): today \($0.importsToday), from facts \($0.importsFromFacts ?? [])" } == [
			"Screen0: today \(imports), from facts \(imports)",
			"Screen1: today \(imports), from facts \(imports)",
		])
		#expect(report.sharedImportsHeld == depth)
		#expect(report.namesFromTopGraph == ["Screen0: differences []", "Screen1: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsSendableConfigurationsBeneathFrontierAsWorldsFoldedWhole_whenTypesBeneathFrontierAreBuiltInsideSendableInstantiatorAboveIt() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingPanelInsideSendableInstantiator],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// Each root builds `panelBuilder` itself, so `panel`'s `section` is each world's frontier, built inside the
		// `SendableInstantiator` above it: `section`, `holder` and `gauge`, which takes a default-valued parameter two
		// declarations beneath the frontier, take the `Sendable` form only for the context the frontier is built in.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Gauge", "Holder", "Panel", "Section"])
		#expect(report.sendableConfigurationTypeNamesFoldedWhole == ["Gauge", "Holder", "Panel", "Section"])
		#expect(report.sendableConfigurationsDifference == nil)
		// The module folds `panelBuilder` outside a `Sendable` scope and `section`, `holder` and `gauge` inside one, each once,
		// however many worlds build them.
		#expect(report.declarationsFoldedForSendableConfigurations == 4)
		#expect(report.namesFromTopGraph == ["AlphaScreen: differences []", "BetaScreen: differences []"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsSharedDeclarationsOncePerContext_whenOneRootIsActorAndOtherIsNot() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.actorAndStructScreensSharingSection],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `AlphaScreen` is an actor, so what its initializer is handed, `panel` and down through constants `section`, takes
		// the `Sendable` form; `BetaScreen` builds the same `section`, the frontier, outside any `Sendable` scope.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Panel", "Section"])
		#expect(report.sendableConfigurationTypeNamesFoldedWhole == ["Panel", "Section"])
		#expect(report.sendableConfigurationsDifference == nil)
		// `panel`, `section` and `holder`, each once in an actor's argument and once outside it.
		#expect(report.declarationsFoldedForSendableConfigurations == 6)
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsEachSharedDeclarationOnceForSendableConfigurations_whenMockRootsShareChain(rootCount: Int) async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.chainFixture(rootCount: rootCount, depth: 3, uncoveredDependencies: nil)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// The roots build `shared`, which builds `link1`, `link2` and `link3`, each in one context: four folds, however many
		// roots.
		#expect(report.declarationsFoldedForSendableConfigurations == 4)
		#expect(report.sendableConfigurationsDifference == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsRingAsOneComponentInsideSendableScope_whenRootsBuildRingInsideSendableInstantiator() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRing(rootProperty: "ringBuilder: SendableInstantiator<Ring0>", ringWrappers: ["Instantiator", "Instantiator", "Instantiator"])],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `ringBuilder` is built in a `@Sendable` function, so every place of the ring beneath it is inside a `Sendable` scope.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Ring0", "Ring1", "Ring2"])
		// `ringBuilder`, on no cycle of keys, once; the ring of `ring1Builder`, `ring2Builder` and `ring0Builder`, one
		// component, once.
		#expect(report.declarationsFoldedForSendableConfigurations == 1)
		#expect(report.componentsFoldedForSendableConfigurations == 1)
		#expect(report.componentsLaidOutPerPathForSendableConfigurations == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsRingAsOneComponentInsideSendableScope_whenRingHoldsActor() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRing(rootProperty: "ringBuilder: SendableInstantiator<Ring0>", ringWrappers: ["Instantiator", "Instantiator", "Instantiator"], actorAt: 1)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The mocks of this ring do not compile today, with or without this fold, as
				// `generate_laysRingOutPerPath_whenRingOutsideSendableScopeHoldsActorAndNoSendableWrapper` says.
				skipCompileVerification: true,
			)
		}
		// Entered inside a `Sendable` scope, every place of the ring is inside one, whatever the actor `Ring1` is handed, so
		// the ring is folded as one component, not laid out per path.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Ring0", "Ring1", "Ring2"])
		#expect(report.componentsFoldedForSendableConfigurations == 1)
		#expect(report.componentsLaidOutPerPathForSendableConfigurations == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsRingAsOneComponentOutsideSendableScope_whenRingBuildsNoSendableWrapper() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRing(rootProperty: "ring0Builder: Instantiator<Ring0>", ringWrappers: ["Instantiator", "Instantiator", "Instantiator"])],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.sendableConfigurationTypeNamesFromFacts == [])
		#expect(report.componentsFoldedForSendableConfigurations == 1)
		#expect(report.componentsLaidOutPerPathForSendableConfigurations == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysRingOutPerPath_whenRingOutsideSendableScopeHoldsActorAndNoSendableWrapper() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRing(rootProperty: "ring0Builder: Instantiator<Ring0>", ringWrappers: ["Instantiator", "Instantiator", "Instantiator"], actorAt: 1)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The mocks of this ring do not compile today, with or without this fold, whose names equal the worlds' folded
				// whole: `__safeDI_Storage`, `Sendable`, stores `Ring0.SafeDIMockConfiguration`, which is not `Sendable`
				// (Swift 6.2: "stored property 'ring0Builder' of 'Sendable'-conforming class '__safeDI_Storage' has
				// non-Sendable type"). What this test checks is the names, compared with the worlds' folds whole.
				skipCompileVerification: true,
			)
		}
		// The actor `Ring1` makes only what it is handed inside: `Ring2`, and the closer of `ring0Builder` beneath it, but
		// not `Ring1` itself, which the paths decide, so the ring is laid out per path as each world's fold lays it out.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Ring0", "Ring2"])
		#expect(report.componentsFoldedForSendableConfigurations == 0)
		#expect(report.componentsLaidOutPerPathForSendableConfigurations == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsDeclarationLeavingRing_whenRingLaidOutPerPathHoldsActorBuildingIt() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRing(rootProperty: "ring0Builder: Instantiator<Ring0>", ringWrappers: ["Instantiator", "Instantiator", "Instantiator"], actorAt: 1, leafAt: 1)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The mocks of this ring do not compile today, with or without this fold, as
				// `generate_laysRingOutPerPath_whenRingOutsideSendableScopeHoldsActorAndNoSendableWrapper` says.
				skipCompileVerification: true,
			)
		}
		// The ring is laid out per path, and `leaf`, which the actor `Ring1` builds, leaves it: the module's fold folds it
		// once, from the path's exit, as each world's fold whole does. `Leaf` is configured by nothing, so it adds no name.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Ring0", "Ring2"])
		#expect(report.componentsLaidOutPerPathForSendableConfigurations == 1)
		#expect(report.declarationsFoldedForSendableConfigurations == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsRingAsOneComponent_whenTwoDeclarationsOfOneKeyBuildAlike() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				import SafeDI

				public protocol Ring {}

				@Instantiable(generateMock: true)
				public struct AlphaScreen: Instantiable {
				    public init(ringBuilder: ErasedInstantiator<Void, any Ring>) {
				        self.ringBuilder = ringBuilder
				    }

				    @Instantiated(fulfilledByType: "Ring0") let ringBuilder: ErasedInstantiator<Void, any Ring>
				}

				@Instantiable(generateMock: true)
				public struct BetaScreen: Instantiable {
				    public init(ringBuilder: ErasedInstantiator<Void, any Ring>) {
				        self.ringBuilder = ringBuilder
				    }

				    @Instantiated(fulfilledByType: "Ring0") let ringBuilder: ErasedInstantiator<Void, any Ring>
				}

				@Instantiable
				public final class Ring0: Ring, Instantiable {
				    public init(ring1Builder: Instantiator<Ring1>) {
				        self.ring1Builder = ring1Builder
				    }

				    @Instantiated let ring1Builder: Instantiator<Ring1>
				}

				@Instantiable
				public final class Ring1: Instantiable {
				    public init(ringBuilder: ErasedInstantiator<Void, Ring>) {
				        self.ringBuilder = ringBuilder
				    }

				    @Instantiated(fulfilledByType: "Ring0") let ringBuilder: ErasedInstantiator<Void, Ring>
				}

				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// The screens build `ringBuilder: ErasedInstantiator<Void, any Ring>` and `Ring1` builds
		// `ringBuilder: ErasedInstantiator<Void, Ring>`: two spellings of one property, so two declarations of one key, which
		// build the same children, and the ring is still folded as one component.
		#expect(report.sendableConfigurationTypeNamesFromFacts == [])
		#expect(report.componentsFoldedForSendableConfigurations == 1)
		#expect(report.componentsLaidOutPerPathForSendableConfigurations == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsRingWithChordsAsOneComponent_whenRingGrows() async throws {
		// Each world's fold whole lays a ring of `length` screens, each building the next two, out per path, which grows
		// with the paths around the ring; the module's fold folds it as one component however long it is. The mocks
		// written grow with the paths too (the tree builds a ring per path), so the ring stays short enough to generate.
		var folds = [Int]()
		for length in [4, 6, 8] {
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await executeSafeDIToolTest(
							swiftFileContent: [],
							swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRingWithChords(length: length)],
							buildSwiftOutputDirectory: true,
							filesToDelete: &filesToDelete,
							skipCompileVerification: true,
						)
					}
				}
			}
			continuation.finish()
			var count = 0
			for await work in stream where work.step == .foldingMockWorldsSendableNames {
				count += work.elementCount
			}
			folds.append(count)
		}
		// `ringBuilder`, on no cycle of keys, and the ring, one component.
		#expect(folds == [2, 2, 2])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableFieldBeneathActor_whenActorAndSendableFieldAreSiblings() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingStoreAndGauge(gaugeBeneathStore: false)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// The world holds the actor `Store` and, beside it, `gauge`, built in a `@Sendable` function with a default-valued
		// parameter: the scan asks for both in the world, not one beneath the other.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Gauge"])
		#expect(report.rootsReadingSendableFieldBeneathActor == ["AlphaScreen", "BetaScreen"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableFieldBeneathActor_whenSendableFieldIsBeneathActor() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingStoreAndGauge(gaugeBeneathStore: true)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Gauge"])
		#expect(report.rootsReadingSendableFieldBeneathActor == ["AlphaScreen", "BetaScreen"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesSendableConfigurations_whenNamesFromFactsLeaveOutTypeBeneathFrontier() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingPanelInsideSendableInstantiator],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(MockRootNamesFromFactsReport.sendableConfigurationsDifference(foldedWhole: report.sendableConfigurationTypeNamesFoldedWhole, fromFacts: report.sendableConfigurationTypeNamesFromFacts.filter { $0 != "Gauge" }) == "Sendable configurations: folded whole [Gauge, Holder, Panel, Section], from facts [Holder, Panel, Section]")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableFieldBeneathActorFromDeclarationBits_whenActorRootSharesDeclarationWithDefaultValuedParameterBeneathFrontier() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.actorAndStructScreensSharingGaugeBeneathFrontier],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `AlphaScreen`, an actor, is its own world's actor; `gauge`, beneath the frontier `section`, takes a default-valued
		// parameter and the `Sendable` form, which the bits of `AlphaScreen`'s declaration fold up from `gauge`.
		#expect(report.sendableConfigurationTypeNamesFromFacts == ["Gauge", "Panel", "Section"])
		#expect(report.rootsReadingSendableFieldBeneathActor == ["AlphaScreen"])
		#expect(report.actorScanDifferences == [])
		// The two roots, `panel`, `section` and `gauge`, once each, however many worlds reach them.
		#expect(report.actorScanDeclarationsVisited == 5)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsActorBeneathFrontierFromDeclarationBits_whenStructRootsShareActorBuildingDeclarationWithDefaultValuedParameter() async throws {
		let report = try await Self.namesReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": Self.structScreensSharingActorBeneathFrontier],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// The actor `Store` and the `gauge` it is handed are both beneath the frontier `store`, so each root's declaration
		// holds both bits, folded up from `store`.
		#expect(report.rootsReadingSendableFieldBeneathActor == ["AlphaScreen", "BetaScreen"])
		#expect(report.actorScanDifferences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_namesActorScan_whenActorScanFromFactsDiffersFromWorldBuiltWhole() {
		#expect(MockRootNamesFromFactsReport.actorScanDifference(wholeWorld: true, fromFacts: false, ofMockedType: "AlphaScreen") == "AlphaScreen reads a Sendable field beneath an actor: world built whole true, from facts false")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorOfFirstRootsTree_whenErasedInstantiatorWithIncorrectFirstGenericIsTwoDeclarationsBeneathFrontier(sharesMockWorlds: Bool) async {
		// `holder`'s `childBuilder` is two declarations beneath `section`, each world's frontier, so the shared graph holds it:
		// sharing on or off, `AlphaScreen`'s tree reports it first, and alone.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Holder.swift"]):7:5: error: The first generic argument of `childBuilder: ErasedInstantiator<Int, AnyChild>` on `Holder` must be the @Forwarded properties of `Child`, which it builds. Declare it as `ErasedInstantiator<String, AnyChild>`.
				"""
			},
		) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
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
							    public init(panel: Panel) {
							        self.panel = panel
							    }

							    @Instantiated let panel: Panel
							}
							""",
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
							    public init(holder: Holder) {
							        self.holder = holder
							    }

							    @Instantiated let holder: Holder
							}
							""",
							"""
							@Instantiable
							public final class Holder: Instantiable {
							    public init(childBuilder: ErasedInstantiator<Int, AnyChild>) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let childBuilder: ErasedInstantiator<Int, AnyChild>
							}
							""",
							"""
							public final class AnyChild {
							    public init(_ child: Child) {}
							}

							@Instantiable
							public final class Child: Instantiable {
							    public init(name: String) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Forwarded let name: String
							}
							""",
						],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
					)
				}
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `AlphaScreen`, an actor, and `BetaScreen`, a struct, each building `panel: Panel`, whose `section`, the frontier,
	/// builds `gauge`, whose initializer takes a default-valued parameter.
	private static let actorAndStructScreensSharingGaugeBeneathFrontier = """
	import SafeDI

	@Instantiable(generateMock: true)
	public actor AlphaScreen: Instantiable {
	    public init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: true)
	public struct BetaScreen: Instantiable {
	    public init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}

	@Instantiable
	public struct Panel: Instantiable {
	    public init(section: Section) {
	        self.section = section
	    }

	    @Instantiated let section: Section
	}

	@Instantiable
	public struct Section: Instantiable {
	    public init(gauge: Gauge) {
	        self.gauge = gauge
	    }

	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public struct Gauge: Instantiable {
	    public init(scale: Int = 1) {
	        self.scale = scale
	    }

	    let scale: Int
	}
	"""

	/// `AlphaScreen` and `BetaScreen`, each building `rootProperty`, the first of a ring of `Ring0`, `Ring1` and `Ring2`,
	/// each building the next with the wrapper `ringWrappers` names at its position, the last `Ring0`; `Ring<actorAt>` is an
	/// actor, and `Ring<leafAt>` also builds `leaf: Leaf`, on no cycle.
	private static func screensBuildingRing(rootProperty: String, ringWrappers: [String], actorAt: Int? = nil, leafAt: Int? = nil) -> String {
		let label = String(rootProperty.prefix { $0 != ":" })
		var source = """
		import SafeDI

		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(\(rootProperty)) {
		        self.\(label) = \(label)
		    }

		    @Instantiated let \(rootProperty)
		}

		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(\(rootProperty)) {
		        self.\(label) = \(label)
		    }

		    @Instantiated let \(rootProperty)
		}
		"""
		for (index, wrapper) in ringWrappers.enumerated() {
			let next = (index + 1) % ringWrappers.count
			let buildsLeaf = index == leafAt
			let type = "\(wrapper)<Ring\(next)>"
			source += """


			@Instantiable
			public \(index == actorAt ? "actor" : "final class") Ring\(index): Instantiable {
			    public init(ring\(next)Builder: \(type)\(buildsLeaf ? ", leaf: Leaf" : "")) {
			        self.ring\(next)Builder = ring\(next)Builder\(buildsLeaf ? "\n        self.leaf = leaf" : "")
			    }

			    @Instantiated let ring\(next)Builder: \(type)\(buildsLeaf ? "\n    @Instantiated let leaf: Leaf" : "")
			}
			"""
		}
		if leafAt != nil {
			source += """


			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			"""
		}
		return source + "\n"
	}

	/// `AlphaScreen` and `BetaScreen`, each building `ringBuilder: SendableInstantiator<Ring0>`, the first of a ring of
	/// `length` screens, each building the next two through `Instantiator`s, around the ring.
	private static func screensBuildingRingWithChords(length: Int) -> String {
		var source = """
		import SafeDI

		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(ringBuilder: SendableInstantiator<Ring0>) {
		        self.ringBuilder = ringBuilder
		    }

		    @Instantiated let ringBuilder: SendableInstantiator<Ring0>
		}

		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(ringBuilder: SendableInstantiator<Ring0>) {
		        self.ringBuilder = ringBuilder
		    }

		    @Instantiated let ringBuilder: SendableInstantiator<Ring0>
		}
		"""
		for index in 0..<length {
			let next = (index + 1) % length
			let afterNext = (index + 2) % length
			source += """


			@Instantiable
			public final class Ring\(index): Instantiable {
			    public init(ring\(next)Builder: Instantiator<Ring\(next)>, ring\(afterNext)Builder: Instantiator<Ring\(afterNext)>) {
			        self.ring\(next)Builder = ring\(next)Builder
			        self.ring\(afterNext)Builder = ring\(afterNext)Builder
			    }

			    @Instantiated let ring\(next)Builder: Instantiator<Ring\(next)>
			    @Instantiated let ring\(afterNext)Builder: Instantiator<Ring\(afterNext)>
			}
			"""
		}
		return source + "\n"
	}

	/// `AlphaScreen` and `BetaScreen`, each building the actor `store: Store` and `gaugeBuilder: SendableInstantiator<Gauge>`,
	/// whose initializer takes a default-valued parameter: beside `store`, or beneath it where `gaugeBeneathStore`.
	private static func screensBuildingStoreAndGauge(gaugeBeneathStore: Bool) -> String {
		let screenProperties = gaugeBeneathStore ? [(label: "store", type: "Store")] : [(label: "store", type: "Store"), (label: "gaugeBuilder", type: "SendableInstantiator<Gauge>")]
		let storeProperties = gaugeBeneathStore ? [(label: "gaugeBuilder", type: "SendableInstantiator<Gauge>")] : []
		func declaration(_ keyword: String, _ name: String, attribute: String, _ properties: [(label: String, type: String)]) -> String {
			"""
			\(attribute)
			public \(keyword) \(name): Instantiable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {\(properties.map { "\n        self.\($0.label) = \($0.label)" }.joined())
			    }
			\(properties.map { "\n    @Instantiated let \($0.label): \($0.type)" }.joined())
			}
			"""
		}
		return """
		import SafeDI

		\(declaration("struct", "AlphaScreen", attribute: "@Instantiable(generateMock: true)", screenProperties))

		\(declaration("struct", "BetaScreen", attribute: "@Instantiable(generateMock: true)", screenProperties))

		\(declaration("actor", "Store", attribute: "@Instantiable", storeProperties))

		@Instantiable
		public struct Gauge: Instantiable {
		    public init(scale: Int = 1) {
		        self.scale = scale
		    }

		    let scale: Int
		}

		"""
	}

	/// `AlphaScreen` and `BetaScreen`, structs, each building `panel: Panel`, whose `store`, the frontier, is an actor
	/// handed `gauge`, whose initializer takes a default-valued parameter.
	private static let structScreensSharingActorBeneathFrontier = """
	import SafeDI

	@Instantiable(generateMock: true)
	public struct AlphaScreen: Instantiable {
	    public init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: true)
	public struct BetaScreen: Instantiable {
	    public init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}

	@Instantiable
	public struct Panel: Instantiable {
	    public init(store: Store) {
	        self.store = store
	    }

	    @Instantiated let store: Store
	}

	@Instantiable
	public actor Store: Instantiable {
	    public init(gauge: Gauge) {
	        self.gauge = gauge
	    }

	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public struct Gauge: Instantiable {
	    public init(scale: Int = 1) {
	        self.scale = scale
	    }

	    let scale: Int
	}
	"""

	/// `AlphaScreen` and `BetaScreen`, each building `panelBuilder: SendableInstantiator<Panel>`, whose `section`, the
	/// frontier, builds `holder`, which builds `gauge`, whose initializer takes a default-valued parameter.
	private static let screensBuildingPanelInsideSendableInstantiator = """
	import SafeDI

	@Instantiable(generateMock: true)
	public struct AlphaScreen: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) {
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable(generateMock: true)
	public struct BetaScreen: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) {
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable
	public struct Panel: Instantiable {
	    public init(section: Section) {
	        self.section = section
	    }

	    @Instantiated let section: Section
	}

	@Instantiable
	public struct Section: Instantiable {
	    public init(holder: Holder) {
	        self.holder = holder
	    }

	    @Instantiated let holder: Holder
	}

	@Instantiable
	public struct Holder: Instantiable {
	    public init(gauge: Gauge) {
	        self.gauge = gauge
	    }

	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public struct Gauge: Instantiable {
	    public init(scale: Int = 1) {
	        self.scale = scale
	    }

	    let scale: Int
	}
	"""

	/// `AlphaScreen`, an actor, and `BetaScreen`, a struct, each building `panel`, whose `section`, the frontier, builds
	/// `holder`.
	private static let actorAndStructScreensSharingSection = """
	import SafeDI

	@Instantiable(generateMock: true)
	public actor AlphaScreen: Instantiable {
	    public init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: true)
	public struct BetaScreen: Instantiable {
	    public init(panel: Panel) {
	        self.panel = panel
	    }

	    @Instantiated let panel: Panel
	}

	@Instantiable
	public struct Panel: Instantiable {
	    public init(section: Section) {
	        self.section = section
	    }

	    @Instantiated let section: Section
	}

	@Instantiable
	public struct Section: Instantiable {
	    public init(holder: Holder) {
	        self.holder = holder
	    }

	    @Instantiated let holder: Holder
	}

	@Instantiable
	public struct Holder: Instantiable {
	    public init() {}
	}
	"""

	/// The branches each rung of `ladderFixture(depth:branches:)` above the last builds the next rung through.
	enum LadderBranches: CaseIterable, CustomTestStringConvertible {
		/// Two instantiators, so each rung below the first is the join of a diamond.
		case diamonds
		/// Two instantiators, the first of a type that forwards the next rung's label, so a rung below the first is hidden
		/// on one path of its diamond and not on the other.
		case hidingOnOneSide

		var testDescription: String {
			switch self {
			case .diamonds: "diamonds"
			case .hidingOnOneSide: "diamonds with one side that declares the label"
			}
		}

		/// What a root leaves uncovered, in the tree's order.
		func uncoveredDependencies(depth: Int) -> [String] {
			(1...depth).map { "gadget\($0): Gadget\($0) instantiates Gadget\($0) hidden: \(self == .hidingOnOneSide && $0 > 1) sendable: false creatingTypes: [Rung\($0)]" }
		}
	}

	/// Which links of `chainFixture(rootCount:depth:uncoveredDependencies:)` instantiate types nothing builds.
	enum ChainUncoveredDependencies: CustomTestStringConvertible {
		case twoInDeepestLink
		case oneInEachLink
		/// Each link instantiates, only if available, a type nothing builds, which the mock binds to `nil` there.
		case oneOnlyIfAvailableInEachLink

		var testDescription: String {
			switch self {
			case .twoInDeepestLink: "two in the deepest link"
			case .oneInEachLink: "one in each link"
			case .oneOnlyIfAvailableInEachLink: "one only if available in each link"
			}
		}
	}

	/// `rootCount` mock roots `Screen0`, `Screen1`, …, each building `shared: Shared`, which builds a chain of `depth`
	/// links, `link1: Link1` to `Link<depth>`, each building the next; the frontier of every root is `link1`. The links
	/// instantiate types nothing builds as `uncoveredDependencies` says, none where it is `nil`.
	private static func chainFixture(rootCount: Int, depth: Int, uncoveredDependencies: ChainUncoveredDependencies?) -> String {
		var declarations = ["import SafeDI"]
		for index in 0..<rootCount {
			declarations.append("""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			""")
		}
		declarations.append("""
		@Instantiable
		public struct Shared: Instantiable {
		    public init(link1: Link1) {
		        self.link1 = link1
		    }

		    @Instantiated let link1: Link1
		}
		""")
		var gadgetNames = [String]()
		for link in 1...depth {
			var properties = [(label: String, type: String)]()
			if link < depth {
				properties.append((label: "link\(link + 1)", type: "Link\(link + 1)"))
			}
			switch uncoveredDependencies {
			case nil:
				break
			case .twoInDeepestLink:
				if link == depth {
					properties.append((label: "gadgetA", type: "GadgetA"))
					properties.append((label: "gadgetB", type: "GadgetB"))
					gadgetNames += ["GadgetA", "GadgetB"]
				}
			case .oneInEachLink:
				properties.append((label: "gadget\(link)", type: "Gadget\(link)"))
				gadgetNames.append("Gadget\(link)")
			case .oneOnlyIfAvailableInEachLink:
				properties.append((label: "gadget\(link)", type: "Gadget\(link)?"))
				gadgetNames.append("Gadget\(link)")
			}
			var lines = ["@Instantiable", "public struct Link\(link): Instantiable {"]
			lines.append("    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {")
			for property in properties {
				lines.append("        self.\(property.label) = \(property.label)")
			}
			lines.append("    }")
			for property in properties {
				lines.append("")
				lines.append(property.type.hasSuffix("?") ? "    @Instantiated(onlyIfAvailable: true) let \(property.label): \(property.type)" : "    @Instantiated let \(property.label): \(property.type)")
			}
			lines.append("}")
			declarations.append(lines.joined(separator: "\n"))
		}
		for gadget in gadgetNames {
			declarations.append("public struct \(gadget) {}")
		}
		return declarations.joined(separator: "\n\n")
	}

	/// Two mock roots `Screen0` and `Screen1`, each building `shared: Shared`, which builds a chain of `depth` links,
	/// `link1: Link1` to `Link<depth>`, each building the next and a leaf `leafN: LeafN`, which instantiates
	/// `gadgetN: GadgetN`, a type nothing builds; the frontier of both roots is `link1`.
	private static func caterpillarFixture(depth: Int) -> String {
		var declarations = ["import SafeDI"]
		for index in 0..<2 {
			declarations.append("""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			""")
		}
		declarations.append("""
		@Instantiable
		public struct Shared: Instantiable {
		    public init(link1: Link1) {
		        self.link1 = link1
		    }

		    @Instantiated let link1: Link1
		}
		""")
		for link in 1...depth {
			var properties = [(label: "leaf\(link)", type: "Leaf\(link)")]
			if link < depth {
				properties.append((label: "link\(link + 1)", type: "Link\(link + 1)"))
			}
			declarations.append(Self.declaration(of: "Link\(link)", instantiating: properties))
			declarations.append(Self.declaration(of: "Leaf\(link)", instantiating: [(label: "gadget\(link)", type: "Gadget\(link)")]))
			declarations.append("public struct Gadget\(link) {}")
		}
		return declarations.joined(separator: "\n\n")
	}

	/// What a root of `caterpillarFixture(depth:)` leaves uncovered, in the tree's order.
	private static func caterpillarUncoveredDependencies(depth: Int) -> [String] {
		(1...depth).map { "gadget\($0): Gadget\($0) instantiates Gadget\($0) hidden: false sendable: false creatingTypes: [Leaf\($0)]" }
	}

	/// Two mock roots `Screen0` and `Screen1`, each building `shared: Shared`, which builds `rung1: Rung1`; each of `depth`
	/// rungs instantiates `gadgetN: GadgetN`, which nothing builds, and, above the last, builds the next rung through the
	/// branches `leftN: Instantiator<LeftN>`, whose type forwards the next rung's label in `.hidingOnOneSide`, and
	/// `rightN: Instantiator<RightN>`.
	private static func ladderFixture(depth: Int, branches: LadderBranches) -> String {
		var declarations = ["import SafeDI"]
		for index in 0..<2 {
			declarations.append("""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			""")
		}
		declarations.append("""
		@Instantiable
		public struct Shared: Instantiable {
		    public init(rung1: Rung1) {
		        self.rung1 = rung1
		    }

		    @Instantiated let rung1: Rung1
		}
		""")
		for rung in 1...depth {
			var properties = [(label: "gadget\(rung)", type: "Gadget\(rung)")]
			if rung < depth {
				properties.append((label: "left\(rung)", type: "Instantiator<Left\(rung)>"))
				properties.append((label: "right\(rung)", type: "Instantiator<Right\(rung)>"))
				declarations.append("""
				@Instantiable
				public struct Left\(rung): Instantiable {
				    public init(\(branches == .hidingOnOneSide ? "gadget\(rung + 1): String, " : "")rung\(rung + 1): Rung\(rung + 1)) {
				        \(branches == .hidingOnOneSide ? "self.gadget\(rung + 1) = gadget\(rung + 1)\n        " : "")self.rung\(rung + 1) = rung\(rung + 1)
				    }
				\(branches == .hidingOnOneSide ? "\n    @Forwarded let gadget\(rung + 1): String" : "")
				    @Instantiated let rung\(rung + 1): Rung\(rung + 1)
				}
				""")
				declarations.append(Self.declaration(of: "Right\(rung)", instantiating: [(label: "rung\(rung + 1)", type: "Rung\(rung + 1)")]))
			}
			declarations.append(Self.declaration(of: "Rung\(rung)", instantiating: properties))
			declarations.append("public struct Gadget\(rung): Sendable {}")
		}
		return declarations.joined(separator: "\n\n")
	}

	/// An `@Instantiable` struct `name` that instantiates each of `properties`.
	private static func declaration(of name: String, instantiating properties: [(label: String, type: String)]) -> String {
		var lines = ["@Instantiable", "public struct \(name): Instantiable {"]
		lines.append("    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {")
		for property in properties {
			lines.append("        self.\(property.label) = \(property.label)")
		}
		lines.append("    }")
		for property in properties {
			lines.append("")
			lines.append("    @Instantiated let \(property.label): \(property.type)")
		}
		lines.append("}")
		return lines.joined(separator: "\n")
	}

	/// `AlphaScreen` and `BetaScreen`, each building `panel`, whose `section` builds `x: Clock` and `holder`, which builds
	/// `x` again as a `LazilyInstantiated<Clock>`: twins beneath what would be each world's frontier, `section`.
	private static let screensWhoseSectionHoldsClockTwins = [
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
		    public init(x: Clock, holder: Holder) {
		        self.x = x
		        self.holder = holder
		    }

		    @Instantiated let x: Clock
		    @Instantiated let holder: Holder
		}
		""",
		"""
		@Instantiable
		public struct Holder: Instantiable {
		    public init(x: LazilyInstantiated<Clock>) {
		        self.x = x
		    }

		    @Instantiated let x: LazilyInstantiated<Clock>
		}
		""",
		"""
		@Instantiable
		public struct Clock: Instantiable {
		    public init() {}
		}
		""",
	]

	/// `AlphaScreen` and `BetaScreen` of `Feature`, each building `panel`, whose `section` builds `holder`, which builds
	/// `worker` as `any Working`, fulfilled by `CoreWorker` of `Core`.
	static let screensWhoseHolderBuildsWorkerOfAnotherModule = [
		ModuleFixture(name: "Core", packageName: "Core", swiftFileContentByFilePath: [
			"CoreWorker.swift": """
			import SafeDI

			public protocol Working {}

			@Instantiable(fulfillingAdditionalTypes: [Working.self])
			public struct CoreWorker: Working, Instantiable {
			    public init() {}
			}
			""",
		]),
		ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContentByFilePath: [
			"AlphaScreen.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct AlphaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"BetaScreen.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct BetaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"Panel.swift": """
			import SafeDI

			@Instantiable
			public struct Panel: Instantiable {
			    public init(section: Section) {
			        self.section = section
			    }

			    @Instantiated let section: Section
			}
			""",
			"Section.swift": """
			import SafeDI

			@Instantiable
			public struct Section: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			import Core
			import SafeDI

			@Instantiable
			public struct Holder: Instantiable {
			    public init(worker: any Working) {
			        self.worker = worker
			    }

			    @Instantiated(fulfilledByType: "CoreWorker") let worker: any Working
			}
			""",
		], dependencies: ["Core"]),
	]

	/// `rootCount` screens of `Feature`, `Screen0` and on, each building `level1`, the first of `depth` levels, each of which
	/// builds the next and `worker`, a worker of `Core` built as `any Working<level>`, fulfilled by `CoreWorker<level>`.
	static func screensWhoseChainBuildsWorkersOfAnotherModule(depth: Int, rootCount: Int = 2) -> [ModuleFixture] {
		var core = [String: String]()
		var feature = [String: String]()
		for level in 1...depth {
			core["CoreWorker\(level).swift"] = """
			import SafeDI

			public protocol Working\(level) {}

			@Instantiable(fulfillingAdditionalTypes: [Working\(level).self])
			public struct CoreWorker\(level): Working\(level), Instantiable {
			    public init() {}
			}
			"""
			let next = level < depth ? [(label: "next", type: "Level\(level + 1)")] : []
			let parameters = ([(label: "worker", type: "any Working\(level)")] + next).map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = (["worker"] + next.map(\.label)).map { "        self.\($0) = \($0)" }.joined(separator: "\n")
			let nextDeclaration = next.map { "\n    @Instantiated let \($0.label): \($0.type)" }.joined()
			feature["Level\(level).swift"] = """
			import Core
			import SafeDI

			@Instantiable
			public struct Level\(level): Instantiable {
			    public init(\(parameters)) {
			\(assignments)
			    }

			    @Instantiated(fulfilledByType: "CoreWorker\(level)") let worker: any Working\(level)\(nextDeclaration)
			}
			"""
		}
		for screen in (0..<rootCount).map({ "Screen\($0)" }) {
			feature["\(screen).swift"] = """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct \(screen): Instantiable {
			    public init(level1: Level1) {
			        self.level1 = level1
			    }

			    @Instantiated let level1: Level1
			}
			"""
		}
		return [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContentByFilePath: core),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContentByFilePath: feature, dependencies: ["Core"]),
		]
	}

	/// `Screen`, a second mock root, which builds `Root`, so that the module's mock worlds' pre-pass runs and `Root`'s
	/// children are built beneath `Screen`'s frontier.
	private static let screenInstantiatingRoot = [
		"""
		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(root: Root) {
		        self.root = root
		    }

		    @Instantiated let root: Root
		}
		""",
	]

	/// `Root`, whose `child` instantiates `missing` only if available, which nothing fulfills.
	private static let rootWhoseChildInstantiatesMissingOnlyIfAvailable = [
		"""
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(child: Child) {
		        self.child = child
		    }

		    @Instantiated let child: Child
		}
		""",
		"""
		public protocol Missing {}

		@Instantiable
		public struct Child: Instantiable {
		    public init(missing: Missing?) {
		        self.missing = missing
		    }

		    @Instantiated(onlyIfAvailable: true) let missing: Missing?
		}
		""",
	]

	/// `Root`, whose `child` and `other` each instantiate `missing` only if available, of two types nothing fulfills.
	private static let rootWhoseChildrenInstantiateMissingOfTwoTypesOnlyIfAvailable = [
		"""
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(child: Child, other: OtherChild) {
		        self.child = child
		        self.other = other
		    }

		    @Instantiated let child: Child
		    @Instantiated let other: OtherChild
		}
		""",
		rootWhoseChildInstantiatesMissingOnlyIfAvailable[1],
		"""
		public protocol Absent {}

		@Instantiable
		public struct OtherChild: Instantiable {
		    public init(missing: Absent?) {
		        self.missing = missing
		    }

		    @Instantiated(onlyIfAvailable: true) let missing: Absent?
		}
		""",
	]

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
		_ body: (inout [URL]) async throws -> some Sendable,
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
		let report = try #require(reports.first, "The mock worlds’ pre-pass never called the names observer")
		// Every fixture's `Sendable` configuration names from facts are those of the worlds folded whole, and every root's
		// actor scan from facts is its world's built whole.
		#expect(report.sendableConfigurationsDifference == nil)
		#expect(report.actorScanDifferences == [])
		return report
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
