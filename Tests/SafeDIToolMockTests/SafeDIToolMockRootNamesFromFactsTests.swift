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
	mutating func generate_readsReceivedSetWithUntypedRowRead_whenSharedSubtreeRequiresValueEachRootTakesAsFlatParameter() async throws {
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
		// The row's reads owe the labels a root declares itself (its flat mock parameters, and the hole labels a seam's
		// next module fills): `consumer`'s row reads `name`, which nothing in the shared graph declares, with no type, while
		// each world takes `name: Name` as a flat parameter at its root. This line is the difference as it is today.
		#expect(report.receivedSets == [
			"AlphaScreen: today [name: Name], from facts [name: <no type>, name: Name], rows read 1, differences [AlphaScreen receivedProperties: today [name: Name], from facts [name: <no type>, name: Name]]",
			"BetaScreen: today [name: Name], from facts [name: <no type>, name: Name], rows read 1, differences [BetaScreen receivedProperties: today [name: Name], from facts [name: <no type>, name: Name]]",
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
		// The control of the gap above: a row types a read only if available, so `consumer`'s row reads `name: Name?`.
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
