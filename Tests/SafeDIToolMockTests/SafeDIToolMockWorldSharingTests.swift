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

/// Sharing between a module's mock worlds (`MockWorldSharingObservation`): the records of the declarations several mock
/// roots reach are made once, as rows of one module-wide shared graph, and every world that reaches a row takes its one
/// record. Each test reads the report the mock worlds' pre-pass hands the observer, and every test requires that sharing
/// changes no record: each world's records with sharing equal the records of the same world built whole
/// (`MockWorldSharingReport.differences`).
///
/// These tests are the specification of the pre-pass: until it exists, each fails only because no report arrives.
struct SafeDIToolMockWorldSharingTests: ~Copyable {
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
	mutating func generate_countsCleanWorldLayoutsAndTheirComparisons_whenTwoMockRootsAreLaidOutFromCleanWorlds() async throws {
		// Both roots are laid out from their clean worlds. The oracle's events count each on the clean world's path, compared
		// with the walk and with its world built whole, so a count of layouts taken from the events includes them.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsOracleTally.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsChecks.$oracleTallyObserver.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await executeSafeDIToolTest(
						swiftFileContent: [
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
						],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesMade,
					)
				}
			}
		}
		continuation.finish()
		var tallies = [NodeRecordsOracleTally]()
		for await tally in stream {
			tallies.append(tally)
		}
		#expect(tallies.map(\.pinLine) == ["taken mockWalk=0 mockUnbuilt=0 mockCleanWorld=2 productionNodeRecords=0 perTypePlan=0; compared walk=2 tree=0 worldBuiltWhole=2; exempt callsHomes=0 pastTreeLimit=0 statedDifferenceFromTree=0"])
		#expect(tallies.map(\.rootsTakenAndNeverCompared) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSharedSubtreeOnce_whenTwoMockRootsInstantiateIt() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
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
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `store` and `clock` are the same two declarations in both worlds, but `store` is each root's own child, which the
		// table keeps in the world's graph: `clock` is the one row. Each world makes `store`'s record and takes `clock`'s
		// row, where built whole it makes both.
		#expect(report.printed == """
		rows:
		0: clock: Clock, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
		// Both roots are laid out from their clean worlds, and neither builds its world whole.
		#expect(report.cleanWorldsLoweredCount == 2)
		#expect(report.cleanWorldFallbackCount == 0)
		#expect(report.worldsBuiltWholeForCleanRootsCount == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsOuterDeclarationsOfCleanWorldFromItsTopGraph_whenRootTakesParameterOverrideAndInstanceItWraps() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(id: Int, theme: Theme?, session: LazilyInstantiated<Session>, store: SessionStore) {
					        self.id = id
					        self.theme = theme
					        self.session = session
					        self.store = store
					    }

					    @Forwarded let id: Int
					    @Received(onlyIfAvailable: true) let theme: Theme?
					    @Received let session: LazilyInstantiated<Session>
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
					"""
					@Instantiable
					public struct Session: Instantiable {
					    public init(token: String) {
					        self.token = token
					    }

					    @Forwarded let token: String
					}

					public struct Theme {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `AlphaScreen`'s body is declared inside `mock()`'s parameters `id` and the instance `session`, the override of
		// `theme`, and the wrapper it makes of `session`, which its top graph's level answers as its world built whole does.
		#expect(report.printed == """
		rows:
		0: clock: Clock, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
		// Both roots are laid out from their clean worlds, declared inside what their top graphs give.
		#expect(report.cleanWorldsLoweredCount == 2)
		#expect(report.cleanWorldFallbackCount == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsPinOfEachWorldThroughPinColumns_whenRequiredReceiveTwoLevelsIntoSharedChainPinsReceiveAbove() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.pinFixture(rootCount: 2, chainLength: 4), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// `Chain1`, two levels into the chain the worlds share, requires an `Instantiator<Log>`, which pins `Shared`'s `log`
		// wherever `Shared` is built. Each world's top graph holds `Chain0` as a leaf, so it finds the pin only through
		// `Chain0`'s pin column, as the world built whole finds it; without the columns, both worlds' pins differ.
		#expect(report.differences == [])
	}

	@Test(arguments: [1, 16, 150])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSharedGraphOncePerModule_whenMockRootsShareSubtree(rootCount: Int) async throws {
		var fixture = (0..<rootCount).map { root in
			seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let shared: Shared"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		}
		fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let leaf: Leaf"]))
		fixture.append(seamFixtureType(named: "Leaf", declarations: []))
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
				}
			}
		}
		continuation.finish()
		var sharedGraphsBuilt = 0
		var roundsAdded = 0
		for await counted in stream {
			if counted.step == .buildingMockWorldsSharedGraph {
				sharedGraphsBuilt += counted.elementCount
			} else if counted.step == .addingRoundToSharedGraph {
				roundsAdded += 1
			}
		}
		// A module shares its mock worlds only where it has two mock roots or more. Where it does, generation builds one
		// shared graph for the module, which naming, rows and lowering all read, and adds every world to it in one round,
		// however many roots there are.
		#expect(sharedGraphsBuilt == (rootCount >= 2 ? 1 : 0))
		#expect(roundsAdded == (rootCount >= 2 ? 1 : 0))
	}

	@Test(arguments: [4, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsPinsInWorkThatDoesNotGrowWithSharedChain_whenMockRootIsAdded(chainLength: Int) async throws {
		let workOfTwoRoots = try await pinWork(rootCount: 2, chainLength: chainLength)
		let workOfThreeRoots = try await pinWork(rootCount: 3, chainLength: chainLength)
		// The columns are folded once per module over the shared chain, which an added root does not change.
		#expect(workOfThreeRoots.foldingColumns - workOfTwoRoots.foldingColumns == 0)
		// The added world's walk for `log`: from its root and the `Instantiator<Log>` it promotes through its top
		// declarations, the root, `Shared` and the frontier `Chain0`, and beneath `Shared`, the receiver, to `Chain0`, whose
		// column stands for the chain: the same visits at every chain length. Without the columns it grows with the chain.
		#expect(workOfThreeRoots.findingPins - workOfTwoRoots.findingPins == 6)
	}

	/// No world's pins are found where no test observes the sharing: only the sharing's report reads them
	/// (`MockWorldsSharing.pinsByWorld()`), at 2, 4 and 8 roots and on shared chains of 4, 8 and 16 links.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsNoPins_whenNoTestObservesTheSharing() async throws {
		var counts = [Int]()
		for rootCount in [2, 4, 8] {
			try await counts.append(pinWork(rootCount: rootCount, chainLength: 4, observesSharing: false).findingPins)
		}
		for chainLength in [4, 8, 16] {
			try await counts.append(pinWork(rootCount: 2, chainLength: chainLength, observesSharing: false).findingPins)
		}
		#expect(counts == [0, 0, 0, 0, 0, 0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsFactsGraphsGrowingWithTheRoots_whenEachOfKRootsSharesChainOfKLinks() async throws {
		var work = [Int: ChainNamingWork]()
		for k in [4, 8, 16] {
			work[k] = try await chainNamingWork(k: k)
		}
		for k in [4, 8, 16] {
			let work = try #require(work[k])
			// Every world is decided clean before it is named, so its root is named from its top graph: no world is built
			// whole, and the facts graphs built are each world's top graph (its root, `shared`, which is the root's own child,
			// and the frontier `link1`) and the shared graph over the links, built once (the worlds' calls seed a copy of it,
			// which builds no graph again): linear in the roots.
			#expect(work.worldsBuiltWholeForNames == 0)
			#expect(work.graphDeclarationsBuilt == 3 * k + k)
			// Each root's tree names visit its own top graph's declarations, a constant per root.
			#expect(work.topGraphDeclarationsVisitedForNames == 7 * k)
			// Known debt, quadratic: each root's names read every shared declaration strictly beneath its frontier again
			// (`MockWorldsTreeNameListReader`), so they grow with the roots times the shared subtree. Each root's imports
			// visit the rows its file spells (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsVisited:)`),
			// which with no homes are every row beneath its frontier, as its text is; with homes they are its level alone
			// (`generate_collectsImportsOfEachRootFromItsOwnLevel_whenEachOfKRootsCallsHomeOfSharedChainOfKLinks`).
			#expect(work.sharedDeclarationsReadForNames == k * (k - 1))
			#expect(work.sharedDeclarationsVisitedForImports == k * k)
			// Generation adds every world in one round, so the shared graph's outcomes are folded once for each of its
			// variants, one per link.
			#expect(work.roundsAdded == 1)
			#expect(work.sharedOutcomeVariants == k)
			// Added one world per round, as the rounds' oracle adds them, in the table's order and again in reverse, each round
			// folds only the variants no round before reached: the first world reaches every link, so each order's k rounds
			// fold k variants in all, as one round does, never the rounds times the variants (k * k before the fold kept its
			// cells between rounds).
			#expect(work.roundsAddedOnePerWorld == 2 * k)
			#expect(work.sharedOutcomeVariantsOnePerWorld == 2 * k)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersSharedParentsInWorkGrowingWithTheFrontierCalls_whenEachOfKRootsSharesChainOfKLinks() async throws {
		var workByK = [Int: [GenerationWork.Step: Int]]()
		for k in [4, 8, 16] {
			workByK[k] = try await work(of: [.foldingSharedDeclarationParents, .answeringWorldParents], swiftFileContent: Self.chainOfSharedLinks(k: k))
		}
		for k in [4, 8, 16] {
			let work = try #require(workByK[k])
			// The parents of the shared declarations are folded once per module over the rows graph's edges and every world's
			// frontier: the chain's k - 1 edges between links and each world's edge from `shared`, its top declaration, to its
			// frontier `link1`.
			#expect(work[.foldingSharedDeclarationParents] == (k - 1) + k)
			// Each link beneath `link1` has one parent, the link above, which is top of no world, and no world enters it at its
			// frontier, so its answers are constant and asked of no world. Only `link1`, a frontier of every world, is
			// answered per world, from that world's top declaration `shared`: as the shared graph answers the world's top
			// graph, `link1` and its one parent (2) and each of the top graph's other two declarations (1 each), and as the
			// rows ask of it, `link1` and its parent again (2), six visits per world at every chain length, where the walk this
			// replaced visited the whole chain for each world, k * k.
			#expect(work[.answeringWorldParents] == 6 * k)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersSendableRowQuestionsInWorkGrowingWithTheRowsMatched_whenEachOfKRootsBuildsChainOfKLinksInSendableFunction() async throws {
		var workByK = [Int: [GenerationWork.Step: Int]]()
		for k in [4, 8, 16] {
			workByK[k] = try await work(of: [.foldingSharedDeclarationParents, .answeringWorldParents, .walkingMockWorldsRows, .matchingMockWorldsRows, .askingMockWorldsRowQuestions], swiftFileContent: Self.chainOfSharedLinksBuiltInSendableFunction(k: k))
		}
		for k in [4, 8, 16] {
			let work = try #require(workByK[k])
			// The fold reads what `generate_answersSharedParentsInWorkGrowingWithTheFrontierCalls_whenEachOfKRootsSharesChainOfKLinks`'s
			// does, (k - 1) + k, then, once per module, the edge out of `sharedBuilder`, the one declaration of the table built in a
			// `@Sendable` function of its own, to its child `link1`, and the k - 1 edges of the chain beneath that child: level-sized.
			#expect(work[.foldingSharedDeclarationParents] == 3 * k - 1)
			// Every world shares the rows: the first makes the k links' rows, and each later world takes them from its frontier.
			#expect(work[.walkingMockWorldsRows] == 2 * k)
			#expect(work[.matchingMockWorldsRows] == k * (k - 1))
			// Each link's row asks, of every world that checks it, whether it is beneath a child of a `@Sendable` function and
			// reads its override of the local that function captures through its parent, and, but for `link\(k)`, what it
			// hands its children; `link1`, the function's child, asks whether its parent is built in that function too.
			#expect(work[.askingMockWorldsRowQuestions] == (5 * k - 2) * (k - 1))
			// Every world answers its frontier's top parents (seven visits), and each later world answers those questions for
			// each of the k rows it checks, about seven visits each: the row's shared parents, the walk up that finds the world
			// reaches them, the test of its parents beneath a `@Sendable` function's child, and two walks up to the parent's
			// answer the world keeps (what it reads, what it hands), the walks' ends at the frontier visiting less:
			// 7k(k - 1) + 4k - 6. So this step grows as `matchingMockWorldsRows` does, with the rows the worlds check: a link's
			// answer follows from the answers of the one row above it, which the world matched already, so a row that carried
			// that rule rather than its answers would make it level-sized. Before these rows laid out from the world's answers,
			// the step was 6k (24, 48, 96), as for the plain chain, and asking 2k(k - 1); `matchingMockWorldsRows` was the same.
			#expect(work[.answeringWorldParents] == 7 * k * (k - 1) + 4 * k - 6)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksRowsOnlyToFrontierCallsAndRowsMade_whenEachOfKRootsSharesChainOfKLinks() async throws {
		var workByK = [Int: [GenerationWork.Step: Int]]()
		for k in [4, 8, 16] {
			workByK[k] = try await work(of: [.walkingMockWorldsRows, .matchingMockWorldsRows, .askingMockWorldsRowQuestions], swiftFileContent: Self.chainOfSharedLinks(k: k))
		}
		for k in [4, 8, 16] {
			let work = try #require(workByK[k])
			// The first world calls its frontier `link1` and makes a row of each of the k links; every later world calls
			// `link1`, whose one row matches it, and walks nothing beneath: k + 1 for the first, 1 for each other, 2k in all,
			// level-sized.
			#expect(work[.walkingMockWorldsRows] == 2 * k)
			// Each later world checks the row it takes and every row that row calls once, the k links beneath its frontier:
			// k * (k - 1), reach-sized. A row carrying a digest of its whole subtree’s answers, which a world could look up,
			// would make it level-sized.
			#expect(work[.matchingMockWorldsRows] == k * (k - 1))
			// Each link’s row logs two questions of the world’s names, each asked once per world that checks the row.
			#expect(work[.askingMockWorldsRowQuestions] == 2 * k * (k - 1))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_checksEachRowOncePerWorld_whenTwoRootsTakeTwoRowsOfEachVariantAboveUnavailableDependency() async throws {
		let work = try await work(of: [.walkingMockWorldsRows, .matchingMockWorldsRows, .askingMockWorldsRowQuestions], swiftFileContent: Self.twoRootsNamingUnavailableDependencyOtherwise)
		// Each world walks its one frontier call and makes the three rows beneath it its own: the worlds name the override
		// otherwise, so no row of the first matches the second.
		#expect(work[.walkingMockWorldsRows] == 8)
		// The second world checks each of the first world’s three rows once, down to the row that logs the override’s name,
		// whose failure fails the rows above it: making its own rows beneath, it asks no candidate again, so the checks never
		// grow with the candidates of a variant times the depth beneath it.
		#expect(work[.matchingMockWorldsRows] == 3)
		#expect(work[.askingMockWorldsRowQuestions] == 5)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesRowColumnsGrowingWithTheWorldsNotTheRows_whenEachOfKRootsSharesChainOfKLinks() async throws {
		var slotsByK = [Int: Int]()
		for k in [4, 8, 16] {
			slotsByK[k] = try await rowColumnSlotsWritten(swiftFileContent: Self.chainOfSharedLinks(k: k))
		}
		// The shared graph holds the chain's `k` links, a variant each, and each of the `k` worlds reaches every one. The names
		// read apart are made once for every row, three columns of the shared graph's variants: 3k. Each world writes its
		// row of each variant it reaches as its walk makes it and again as the rows are renumbered, 2k per world, so 2k * k:
		// what the worlds reach, which on this chain is every variant (`…WhatEachWorldReaches_whenEachPairOfKRootsSharesChainOfItsOwn`
		// tells the two apart). Making the names read apart per row, as before, would write the rows times the variants, 3k * k.
		#expect(slotsByK == [4: 3 * 4 + 2 * 4 * 4, 8: 3 * 8 + 2 * 8 * 8, 16: 3 * 16 + 2 * 16 * 16])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesRowColumnsGrowingWithWhatEachWorldReaches_whenEachPairOfKRootsSharesChainOfItsOwn() async throws {
		var slotsByK = [Int: Int]()
		for k in [4, 8, 16] {
			slotsByK[k] = try await rowColumnSlotsWritten(swiftFileContent: Self.pairsSharingChains(k: k))
		}
		// The shared graph holds each pair's `Link` and `Tail`, k variants in all, and each world reaches its pair's two. The
		// names read apart are made once for every row: 3k. Each world writes its row of the two variants it reaches, as its
		// walk makes it and again as the rows are renumbered, 4 per world, so 4k: linear in the roots. A column of every
		// variant per world would write 2k per world instead, 2k * k, the worlds times the variants.
		#expect(slotsByK == [4: 3 * 4 + 4 * 4, 8: 3 * 8 + 4 * 8, 16: 3 * 16 + 4 * 16])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_expandsEachRowOnceForThePrelay_whenEachOfKRootsSharesChainOfKLinks() async throws {
		var expandedByK = [Int: Int]()
		for k in [4, 8, 16] {
			expandedByK[k] = try await work(by: .expandingPrelayRows, swiftFileContent: Self.chainOfSharedLinks(k: k))
		}
		// Every world reaches the chain's `k` rows. The module expands each once, with the first world's names: k. Each world
		// expanding every row it reaches, as each did, would expand k * k.
		#expect(expandedByK == [4: 4, 8: 8, 16: 16])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_expandsEachRowOnceForThePrelay_whenEachPairOfKRootsSharesChainOfItsOwn() async throws {
		var expandedByK = [Int: Int]()
		for k in [4, 8, 16] {
			expandedByK[k] = try await work(by: .expandingPrelayRows, swiftFileContent: Self.pairsSharingChains(k: k))
		}
		// Each pair's two worlds reach the pair's two rows, `Link` and `Tail`, k rows in all, each expanded once: k. Each
		// world expanding the rows it reaches would expand 2k.
		#expect(expandedByK == [4: 4, 8: 8, 16: 16])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_expandsEachRowOnceForThePrelay_whenEachOfKRootsBuildsTheNext() async throws {
		var expandedByK = [Int: Int]()
		for k in [4, 8, 16] {
			expandedByK[k] = try await work(by: .expandingPrelayRows, swiftFileContent: Self.nestedMockRoots(k: k))
		}
		// The root of world `i` builds `Screen<i+1>` and a leaf, so the first world reaches `Screen1` to `Screen<k-1>` and
		// their leaves but its own, 2k - 3 rows, which every later world reaches a part of, each expanded once: 2k - 3. Each
		// world expanding the rows it reaches would expand (k - 1) * (k - 1), and each world's input row would hold a copy of
		// the rows beneath it that the worlds before it expanded too.
		#expect(expandedByK == [4: 5, 8: 13, 16: 29])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_expandsNoRowForCleanWorlds_whenNoRowsExpansionReadsWorldsNames() async throws {
		var expandedByFixture = [String: Int]()
		for k in [4, 8, 16] {
			expandedByFixture["chain \(k)"] = try await work(by: .expandingCleanWorldRows, swiftFileContent: Self.chainOfSharedLinks(k: k))
			expandedByFixture["pairs \(k)"] = try await work(by: .expandingCleanWorldRows, swiftFileContent: Self.pairsSharingChains(k: k))
			expandedByFixture["nested \(k)"] = try await work(by: .expandingCleanWorldRows, swiftFileContent: Self.nestedMockRoots(k: k))
		}
		// No row of the three calls a rename or reads a world's names, so each clean world's walk takes every row it reaches
		// from the module's expanded rows and expands none again. Each world expanding the rows it reaches, as each did,
		// would expand k * k on the chain, 2k on the pairs and (k - 1) * (k - 1) on the nested roots.
		#expect(expandedByFixture == ["chain 4": 0, "pairs 4": 0, "nested 4": 0, "chain 8": 0, "pairs 8": 0, "nested 8": 0, "chain 16": 0, "pairs 16": 0, "nested 16": 0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_expandsRowsAboveRenameForEachCleanWorld_whenRowCallsUnavailableDependencyEachRootNamesOtherwise() async throws {
		let expanded = try await work(by: .expandingCleanWorldRows, swiftFileContent: Self.unavailableDependencyTwoLevelsUnderFrontier)
		// `card` calls a rename, `ticket`'s place, which each mock binds before its nodes or not as its names say, so each
		// world expands `card` again with its own names, and `panel`, whose callee `card` does: two rows for each of the two
		// worlds. `ticket`'s own row reads its names in its making, not in its expansion, and is the module's.
		// `generate_keepsRowsAboveUnavailableDependencyApart_…` shows the same fixture's mocks in full.
		#expect(expanded == 4)
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSharedRecordsOnceAndOnlyTopRecordsPerWorld_whenMockRootsShareSubtree(rootCount: Int) async throws {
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
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": source],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// The work counted: `shared` is each root's own child, which the table keeps in the world's graph, so each world
		// makes its record and takes the row of `first`, which holds the rows beneath it. The subtree's three rows are made
		// once for the run however many worlds share it, while built whole each world makes all four records, so the
		// records made without sharing grow with the roots and the rows made with it do not.
		#expect(report.rows.map(\.printed) == [
			"0: first: First, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []",
			"1: second: Second, reading sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []",
			"2: third: Third, reading sendableConfigurationTypeNames(): []",
		])
		// The configuration entries are made per row and pair reached, so they do not grow with the roots either.
		#expect(report.configurationEntryCount == 3)
		#expect(report.configurationEntryCount <= 4 * report.rows.count)
		// The module's lowering makes those entries once and expands each into its roots' configuration records once, so the
		// records it expands do not grow with the roots either.
		#expect(report.moduleConfigurationEntryCount == 3)
		#expect(report.configurationEntriesExpandedCount == 3)
		// Every clean world reads its rows from the module's one pass of them, none laid out again whole.
		#expect(report.worldsLaidOutAgainWholeCount == 0)
		#expect(report.worlds.map(\.printed) == (0..<rootCount).map { "Screen\($0): clean, own 1, shared 1, built whole 4" })
		#expect(report.rows.count == 3)
		#expect(report.worlds.map(\.ownRecordCount).reduce(0, +) == rootCount)
		#expect(report.worlds.map(\.recordCountBuiltWhole).reduce(0, +) == 4 * rootCount)
		#expect(report.differences == [])
		// Each root's world is decided clean before it is named, so it is named from its top graph, and no world is built
		// whole for any root's names.
		#expect(report.worldsBuiltWholeForNames == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfLazyWrapper_whenSharedSubtreeInstantiatesLazily() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(session: LazilyInstantiated<Session>) {
					        self.session = session
					    }

					    @Instantiated let session: LazilyInstantiated<Session>
					}
					""",
					"""
					@Instantiable
					public struct Session: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is each root's own child, which the table keeps in the world's graph; `session` is the row.
		#expect(report.printed == """
		rows:
		0: session: LazilyInstantiated<Session>, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfSendableInstantiator_whenSharedSubtreeInstantiatesSendableBuilder() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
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
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is each root's own child, which the table keeps in the world's graph. `tileBuilder`, the declaration the
		// worlds call first, is built in a `@Sendable` function of its own, a record only where exactly one body builds it
		// (`NodeRecords.mockSendableRefusals(of:in:)`): the shared graph gives it no parent, so each world answers from the
		// parents it reaches it through, and the row logs the answer.
		#expect(report.printed == """
		rows:
		0: tileBuilder: SendableInstantiator<Tile>, reading hasExactlyOneParent(d0): true, sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsOverridesLocalBeforeSendableFunctionInRow_whenOneRootBuildsSharedSubtreeALevelDeeper() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable
					public final class Worker: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable {
					    public init(workerBuilder: SendableInstantiator<Worker>) {
					        self.workerBuilder = workerBuilder
					    }

					    @Instantiated let workerBuilder: SendableInstantiator<Worker>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Home: Instantiable {
					    public init(screen: Screen) {
					        self.screen = screen
					    }

					    @Instantiated let screen: Screen
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is a row of both worlds: Screen builds it in its root's body, Home one level deeper, in `screen`'s
		// function. In Home's world `panel`'s function binds `workerBuilder`'s override to a local before the `@Sendable`
		// function that reads it, as the walk places it, so the row's record holds that binding too, and the world built
		// from the rows hands `workerBuilder` its override.
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfDefaultValuedParameter_whenSharedSubtreeBuildsTypeWithDefaultValuedParameter() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(leaf: Leaf) {
					        self.leaf = leaf
					    }

					    @Instantiated let leaf: Leaf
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
		// The default-valued parameter is a field of `leaf`'s configuration, the same in both worlds, so `leaf`'s record
		// reads no name of a root's but the cycle edges configurations leave out, which every root answers alike.
		// `panel` is each root's own child, which the table keeps in the world's graph; `leaf` is the row.
		#expect(report.printed == """
		rows:
		0: leaf: Leaf, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfOnlyIfAvailableReceiver_whenSharedSubtreeReceivesOnlyIfAvailable() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(footer: Footer, badge: Badge) {
					        self.footer = footer
					        self.badge = badge
					    }

					    @Instantiated let footer: Footer
					    @Instantiated let badge: Badge
					}
					""",
					"""
					@Instantiable
					public struct Footer: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Badge: Instantiable {
					    public init(footer: Footer?) {
					        self.footer = footer
					    }

					    @Received(onlyIfAvailable: true) let footer: Footer?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is each root's own child, which the table keeps in the world's graph. `badge` receives `footer` only if
		// available, which each world answers from `badge`'s parents (`answersAbove`): `panel` builds `footer` before it, so
		// both worlds hand it the value and share `badge`'s row.
		#expect(report.printed == """
		rows:
		0: footer: Footer, reading sendableConfigurationTypeNames(): []
		1: badge: Badge, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], answersAbove(d1 footer: Footer?): [value footer: Footer], sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 2, built whole 3
		BetaScreen: clean, own 1, shared 2, built whole 3
		differences:
		""")
	}

	/// `AlphaScreen` builds `logger` before the shared `panel`, whose `ticker` reads it; `BetaScreen` declares none, so
	/// `ticker` reads the override its mock root binds: two rows of `ticker`, each world clean.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRowsOfOnlyIfAvailableReceiver_whenOneRootBuildsLabelBeforeSharedSubtreeAndOtherDeclaresNone() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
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
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: ticker: Ticker, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], sendableConfigurationTypeNames(): []
		0: ticker: Ticker, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], answersAbove(d0 logger: Logger?): [mock root], rootBindings(logger): [logger: Logger?], sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 2, shared 1, built whole 3
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	/// `AlphaScreen`'s own `logger` builds the shared `ticker`, which receives `logger` only if available and is passed
	/// `nil`, since `logger` is still being built; `BetaScreen`'s `panel` builds `ticker`, which reads the override. Each
	/// world answers the read from the top graph above its call, and the two take two rows.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRowsOfOnlyIfAvailableReceiver_whenOneRootBuildsSharedSubtreeInsideLabelsOwnBuilder() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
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
					public final class Logger: Instantiable, Sendable {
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
					public struct Ticker: Instantiable, Sendable {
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
		0: ticker: Ticker, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], answersAbove(d0 logger: Logger?): [mock root], rootBindings(logger): [], sendableConfigurationTypeNames(): []
		0: ticker: Ticker, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], answersAbove(d0 logger: Logger?): [mock root], rootBindings(logger): [logger: Logger?], sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfOnlyIfAvailableLazyReceiver_whenSharedSubtreeReceivesLazyWrapperOnlyIfAvailable() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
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
		// `panel` is each root's own child, which the table keeps in the world's graph. `badge` receives `session` only if
		// available, a label the worlds declare lazily, which the table shares nothing of (`MockWorldsTable`): each world
		// makes `panel`'s and `badge`'s records and takes `session`'s row: a `LazilyInstantiated` received only if available
		// is never shared.
		#expect(report.printed == """
		rows:
		0: session: LazilyInstantiated<Session>, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 2, shared 1, built whole 3
		BetaScreen: clean, own 2, shared 1, built whole 3
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_changesNoRecord_whenRequiredReceiveDeepInSharedSubtreePinsTopReceive() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(log: Log?, store: Store) {
					        self.log = log
					        self.store = store
					    }

					    @Received(onlyIfAvailable: true) let log: Log?
					    @Instantiated let store: Store
					}
					""",
					"""
					@Instantiable
					public struct Store: Instantiable {
					    public init(clock: Clock) {
					        self.clock = clock
					    }

					    @Instantiated let clock: Clock
					}
					""",
					"""
					@Instantiable
					public struct Clock: Instantiable {
					    public init(log: Instantiator<Log>) {
					        self.log = log
					    }

					    @Received let log: Instantiator<Log>
					}
					""",
					"""
					@Instantiable
					public struct Log: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` receives `log` only if available, and `clock`, two levels beneath it in the shared subtree, requires
		// `log` as an `Instantiator<Log>`, which pins the one declaration both read: `panel` is passed `nil` wherever it is
		// built (`MockReceivesPassedNil.pinnedWhereverBuilt`). The table keeps `panel` in each world's graph, which reaches
		// `store` as a frontier, a leaf whose subtree is the shared graph's, so each world's pins see `clock`'s required
		// receive only through the shared graph's column of the pin sets beneath `store`. Each world's top graph applies
		// that pin at its root's level too: without the column it lists `log: Log?` among the root's receives, which the
		// report compares with the world built whole's.
		#expect(report.printed == """
		rows:
		0: store: Store, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: clock: Clock, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 2, shared 1, built whole 4
		BetaScreen: clean, own 2, shared 1, built whole 4
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfErasedProperty_whenSharedSubtreeInstantiatesErasedToConcreteExistential() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(leaf: AnyLeaf) {
					        self.leaf = leaf
					    }

					    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) let leaf: AnyLeaf
					}
					""",
					"""
					@Instantiable
					public struct Leaf: Instantiable {
					    public init() {}
					}
					""",
					"""
					public struct AnyLeaf {
					    public init(_ leaf: Leaf) {
					        self.leaf = leaf
					    }

					    let leaf: Leaf
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is each root's own child, which the table keeps in the world's graph; `leaf` is the row.
		#expect(report.printed == """
		rows:
		0: leaf: AnyLeaf, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfHandWrittenMock_whenSharedSubtreeBuildsTypeWithItsMock() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(sign: Sign) {
					        self.sign = sign
					    }

					    @Instantiated let sign: Sign
					}
					""",
					"""
					@Instantiable
					public struct Sign: Instantiable {
					    public init() {
					        depth = 0
					    }

					    init(depth: Int) {
					        self.depth = depth
					    }

					    public static func mock(depth: Int = 3) -> Sign {
					        Sign(depth: depth)
					    }

					    let depth: Int
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is each root's own child, which the table keeps in the world's graph; `sign` is the row.
		#expect(report.printed == """
		rows:
		0: sign: Sign, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfRenamingReceiver_whenSharedSubtreeRenamesDependency() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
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
		// `panel` is each root's own child, which the table keeps in the world's graph, so the worlds call `service` and
		// `consumer`, each a row. `consumer`'s scope declares the rename `source`, a record of its own, whose making asks
		// the root's names whether it binds `source` or `service` apart, which neither root does.
		#expect(report.printed == """
		rows:
		0: service: Service, reading sendableConfigurationTypeNames(): []
		1: consumer: Consumer, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): []
		2: source: Service, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): []
		worlds:
		AlphaScreen: clean, own 1, shared 2, built whole 4
		BetaScreen: clean, own 1, shared 2, built whole 4
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRecordOfActor_whenSharedSubtreeInstantiatesActor() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingPanel + [
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(worker: Worker) {
					        self.worker = worker
					    }

					    @Instantiated let worker: Worker
					}
					""",
					"""
					@Instantiable
					public actor Worker: Instantiable {
					    public init(clock: Clock) {
					        self.clock = clock
					    }

					    @Instantiated let clock: Clock
					}
					""",
					"""
					@Instantiable
					public struct Clock: Instantiable, Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `panel` is each root's own child, which the table keeps in the world's graph; `worker`'s row holds `clock`'s.
		#expect(report.printed == """
		rows:
		0: worker: Worker, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: clock: Clock, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 3
		BetaScreen: clean, own 1, shared 1, built whole 3
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOneConfigurationEntryPerRow_whenOneRootReachesSharedSubtreeInSendableFunction() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(panelBuilder: SendableInstantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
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
					public struct Panel: Instantiable, Sendable {
					    public init(gauge: Gauge, label: Label) {
					        self.gauge = gauge
					        self.label = label
					    }

					    @Instantiated let gauge: Gauge
					    @Instantiated let label: Label
					}
					""",
					"""
					@Instantiable
					public struct Gauge: Instantiable, Sendable {
					    public init(dial: Dial) {
					        self.dial = dial
					    }

					    @Instantiated let dial: Dial
					}
					""",
					"""
					@Instantiable
					public struct Dial: Instantiable, Sendable {
					    public init(size: Int = 1) {
					        self.size = size
					    }

					    let size: Int
					}
					""",
					"""
					@Instantiable
					public struct Label: Instantiable, Sendable {
					    public init(text: String = "") {
					        self.text = text
					    }

					    let text: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `AlphaScreen` builds `panel` in a `@Sendable` function, whose places are variants of the `@Sendable` family
		// (`generate_keysVariantPerFamily_whenMockBuildsTypeInPlainFunctionAndInSendableFunction`), so the subtree is
		// rows of its own there and no row is reached both requiring `Sendable` and not: each row reached has one entry.
		// Both worlds are clean. In `AlphaScreen`'s, `gauge`, a child of the `@Sendable` function, reads its override of
		// the local the function captures and hands `dial` its field of it, a path from that local the row asks of the world
		// (`overridesHandedToChildren`), and `dial`, beneath the child, reads its override so and judges itself
		// (`isBeneathChildOfSendableNode`). The fold of the shared graph's parents finds that some world can build each row
		// beneath a `@Sendable` function, so `BetaScreen`'s rows ask too, and answer otherwise.
		#expect(report.printed == """
		rows:
		0: gauge: Gauge, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): true, firstParentCapturesOverridesLocal(d0): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d0): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.gauge
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): true, readsOverridesOfChildCapturingLocal(d1): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		2: label: Label, reading hasParentBuiltInSendableFunction(d2): true, hasExactlyOneParent(d2): true, firstParentCapturesOverridesLocal(d2): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		0: gauge: Gauge, reading hasParentBuiltInSendableFunction(d0): false, firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): false, readsOverridesOfChildCapturingLocal(d1): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		2: label: Label, reading hasParentBuiltInSendableFunction(d2): false, firstParentCapturesOverridesLocal(d2): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 1, shared 2, built whole 4
		BetaScreen: clean, own 1, shared 2, built whole 4
		differences:
		""")
		#expect(report.rows.map(\.configurationEntryCount) == [1, 1, 1, 1, 1, 1])
		#expect(report.configurationEntryCount == 6)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldAsWorldBuiltWhole_whenRowTwoLevelsBeneathChildOfSendableFunctionBuildsChild() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(panelBuilder: SendableInstantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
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
					public struct Panel: Instantiable, Sendable {
					    public init(gauge: Gauge, label: Label) {
					        self.gauge = gauge
					        self.label = label
					    }

					    @Instantiated let gauge: Gauge
					    @Instantiated let label: Label
					}
					""",
					"""
					@Instantiable
					public struct Gauge: Instantiable, Sendable {
					    public init(dial: Dial) {
					        self.dial = dial
					    }

					    @Instantiated let dial: Dial
					}
					""",
					"""
					@Instantiable
					public struct Dial: Instantiable, Sendable {
					    public init(needle: Needle) {
					        self.needle = needle
					    }

					    @Instantiated let needle: Needle
					}
					""",
					"""
					@Instantiable
					public struct Needle: Instantiable, Sendable {
					    public init(size: Int = 1) {
					        self.size = size
					    }

					    let size: Int
					}
					""",
					"""
					@Instantiable
					public struct Label: Instantiable, Sendable {
					    public init(text: String = "") {
					        self.text = text
					    }

					    let text: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `Needle`, two levels beneath `gauge`, the child of `AlphaScreen`'s `@Sendable` function, reads its override through
		// `dial`'s field, which `dial`'s row asks of the world (`overridesHandedToChildren`), and judges itself beneath that
		// child: each row of the chain asks only of the row above it, and `BetaScreen`'s rows answer otherwise.
		#expect(report.printed == """
		rows:
		0: gauge: Gauge, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): true, firstParentCapturesOverridesLocal(d0): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d0): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.gauge
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): true, readsOverridesOfChildCapturingLocal(d1): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d1): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.gauge.dial
		2: needle: Needle, reading isBeneathChildOfSendableNode(d2): true, readsOverridesOfChildCapturingLocal(d2): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): []
		3: label: Label, reading hasParentBuiltInSendableFunction(d3): true, hasExactlyOneParent(d3): true, firstParentCapturesOverridesLocal(d3): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): []
		0: gauge: Gauge, reading hasParentBuiltInSendableFunction(d0): false, firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): []
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): false, readsOverridesOfChildCapturingLocal(d1): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): []
		2: needle: Needle, reading isBeneathChildOfSendableNode(d2): false, readsOverridesOfChildCapturingLocal(d2): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): []
		3: label: Label, reading hasParentBuiltInSendableFunction(d3): false, firstParentCapturesOverridesLocal(d3): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Needle, Panel], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 1, shared 2, built whole 5
		BetaScreen: clean, own 1, shared 2, built whole 5
		differences:
		""")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldWhole_whenSharedDeclarationBeneathChildOfSendableFunctionHasTwoParents() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(panelBuilder: SendableInstantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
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
					public struct Panel: Instantiable, Sendable {
					    public init(gauge: Gauge, label: Label) {
					        self.gauge = gauge
					        self.label = label
					    }

					    @Instantiated let gauge: Gauge
					    @Instantiated let label: Label
					}
					""",
					"""
					@Instantiable
					public struct Gauge: Instantiable, Sendable {
					    public init(dial: Dial) {
					        self.dial = dial
					    }

					    @Instantiated let dial: Dial
					}
					""",
					"""
					@Instantiable
					public struct Dial: Instantiable, Sendable {
					    public init(size: Int = 1) {
					        self.size = size
					    }

					    let size: Int
					}
					""",
					"""
					@Instantiable
					public struct Label: Instantiable, Sendable {
					    public init(dial: Dial) {
					        self.dial = dial
					    }

					    @Instantiated let dial: Dial
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `dial`, beneath `AlphaScreen`'s `@Sendable` function's children `gauge` and `label`, has two parents there, which
		// the world built whole refuses (`mockSendableRefusals`); its row refuses so too, as a declaration beneath such a
		// child judges itself (`mockSendableRefusalsBeneathChildOfSendableNode`), so `AlphaScreen` is built whole and makes no
		// row of it, while `BetaScreen`, which builds `panel` in plain code, shares hers.
		#expect(report.printed == """
		rows:
		0: gauge: Gauge, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): true, firstParentCapturesOverridesLocal(d0): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d0): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.gauge
		2: label: Label, reading hasParentBuiltInSendableFunction(d2): true, hasExactlyOneParent(d2): true, firstParentCapturesOverridesLocal(d2): true, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d2): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.label
		0: gauge: Gauge, reading hasParentBuiltInSendableFunction(d0): false, firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): false, firstParentCapturesOverridesLocal(d1): false, readsOverridesOfChildCapturingLocal(d1): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		2: label: Label, reading hasParentBuiltInSendableFunction(d2): false, firstParentCapturesOverridesLocal(d2): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: built whole (recordsRefused), own 4, shared 0, built whole 4
		BetaScreen: clean, own 1, shared 2, built whole 4
		differences:
		""")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldsAsWorldsBuiltWhole_whenWorldsBuildSharedSubtreeAtTwoDepthsBeneathSendableFunction() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "AlphaScreen", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "BetaScreen", declarations: ["@Instantiated let holderBuilder: SendableInstantiator<Holder>"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "GammaScreen", declarations: ["@Instantiated let holder: Holder"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "Holder", declarations: ["@Instantiated let panel: Panel"], conformances: ", Sendable"),
					seamFixtureType(named: "Panel", declarations: ["@Instantiated let gauge: Gauge"], conformances: ", Sendable"),
					seamFixtureType(named: "Gauge", declarations: ["@Instantiated let dial: Dial"], conformances: ", Sendable"),
					seamFixtureType(named: "Dial", declarations: ["@Instantiated let needle: Needle"], conformances: ", Sendable"),
					seamFixtureType(named: "Needle", declarations: [], conformances: ", Sendable"),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `gauge` is the child of `AlphaScreen`'s `@Sendable` function, and beneath `BetaScreen`'s, whose child is `panel`:
		// the rows of `gauge` and `dial` ask each world where it reaches them and what path to their overrides it hands, so
		// `BetaScreen` makes rows of its own, while `needle`, which judges itself alike in both, is one row of the two. Where
		// the rows do not log `overridesHandedToChildren`, `BetaScreen` takes `AlphaScreen`'s row of `dial`, and its clean
		// world hands `needle` no overrides, which the differences show.
		#expect(report.printed == """
		rows:
		0: gauge: Gauge, reading isBeneathChildOfSendableNode(d0): false, hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): true, firstParentCapturesOverridesLocal(d0): true, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d0): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.gauge
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): true, readsOverridesOfChildCapturingLocal(d1): true, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d1): __safeDI_panelBuilder__overrides: Panel.SafeDIMockConfiguration.gauge.dial
		2: needle: Needle, reading isBeneathChildOfSendableNode(d2): true, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel]
		3: panel: Panel, reading hasParentBuiltInSendableFunction(d3): true, hasExactlyOneParent(d3): true, firstParentCapturesOverridesLocal(d3): true, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d3): __safeDI_holderBuilder__overrides: Holder.SafeDIMockConfiguration.panel
		0: gauge: Gauge, reading isBeneathChildOfSendableNode(d0): true, hasExactlyOneParent(d0): true, hasParentBuiltInSendableFunction(d0): false, firstParentCapturesOverridesLocal(d0): false, readsOverridesOfChildCapturingLocal(d0): true, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d0): __safeDI_holderBuilder__overrides: Holder.SafeDIMockConfiguration.panel.gauge
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): true, readsOverridesOfChildCapturingLocal(d1): true, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d1): __safeDI_holderBuilder__overrides: Holder.SafeDIMockConfiguration.panel.gauge.dial
		3: panel: Panel, reading hasParentBuiltInSendableFunction(d3): false, firstParentCapturesOverridesLocal(d3): false, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): []
		0: gauge: Gauge, reading isBeneathChildOfSendableNode(d0): false, hasParentBuiltInSendableFunction(d0): false, firstParentCapturesOverridesLocal(d0): false, readsOverridesOfChildCapturingLocal(d0): false, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): []
		1: dial: Dial, reading isBeneathChildOfSendableNode(d1): false, readsOverridesOfChildCapturingLocal(d1): false, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel], edgesConfigurationsLeaveOut(): []
		2: needle: Needle, reading isBeneathChildOfSendableNode(d2): false, sendableConfigurationTypeNames(): [Dial, Gauge, Holder, Panel]
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 4
		BetaScreen: clean, own 1, shared 1, built whole 5
		GammaScreen: clean, own 1, shared 1, built whole 5
		differences:
		""")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldsAsWorldsBuiltWhole_whenOneWorldBuildsSendableNodeOfSharedChainAloneAndAnotherBeneathItsOwnChild() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "AlphaScreen", declarations: ["@Instantiated let sourceBuilder: SendableInstantiator<Source>"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "BetaScreen", declarations: ["@Instantiated let frame: Frame"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "Frame", declarations: ["@Instantiated let sourceBuilder: SendableInstantiator<Source>"], conformances: ", Sendable"),
					seamFixtureType(named: "Source", declarations: ["@Instantiated let channel: Channel"], conformances: ", Sendable"),
					seamFixtureType(named: "Channel", declarations: ["@Instantiated let signal: Signal"], conformances: ", Sendable"),
					"""
					@Instantiable
					public struct Signal: Instantiable, Sendable {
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
		// `channel` is the child of the `@Sendable` function of `sourceBuilder` in both worlds, but only `AlphaScreen` builds
		// `sourceBuilder` itself, whose own row hands `channel` its overrides; `BetaScreen` builds it beneath `frame`. So the
		// rows of `signal` differ only in `readsOverridesOfChildCapturingLocal`: where the rows do not log it, `BetaScreen`
		// takes `AlphaScreen`'s row of `signal`, and its clean world builds `signal` without the overrides its world built
		// whole passes it, which the differences show.
		#expect(report.printed == """
		rows:
		0: channel: Channel, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): true, firstParentCapturesOverridesLocal(d0): true, sendableConfigurationTypeNames(): [Channel, Signal, Source], edgesConfigurationsLeaveOut(): [], overridesHandedToChildren(d0): __safeDI_sourceBuilder__overrides: Source.SafeDIMockConfiguration.channel
		1: signal: Signal, reading isBeneathChildOfSendableNode(d1): true, readsOverridesOfChildCapturingLocal(d1): true, sendableConfigurationTypeNames(): [Channel, Signal, Source], edgesConfigurationsLeaveOut(): []
		2: sourceBuilder: SendableInstantiator<Source>, reading hasExactlyOneParent(d2): true, sendableConfigurationTypeNames(): [Channel, Signal, Source], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d2): false
		0: channel: Channel, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): true, firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [Channel, Signal, Source], edgesConfigurationsLeaveOut(): []
		1: signal: Signal, reading isBeneathChildOfSendableNode(d1): true, readsOverridesOfChildCapturingLocal(d1): false, sendableConfigurationTypeNames(): [Channel, Signal, Source], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 3
		BetaScreen: clean, own 1, shared 1, built whole 4
		differences:
		""")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldsAsWorldsBuiltWhole_whenDeclarationWithTwoParentsIsChildOfSendableNodeInOneWorldOnly() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "AlphaScreen", declarations: ["@Instantiated let sourceBuilder: SendableInstantiator<Source>", "@Instantiated let relay: Relay"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "BetaScreen", declarations: ["@Instantiated let frame: Frame", "@Instantiated let relay: Relay"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "Frame", declarations: ["@Instantiated let signal: Signal"], conformances: ", Sendable"),
					seamFixtureType(named: "Source", declarations: ["@Instantiated let signal: Signal"], conformances: ", Sendable"),
					seamFixtureType(named: "Relay", declarations: ["@Instantiated let signal: Signal"], conformances: ", Sendable"),
					"""
					@Instantiable
					public struct Signal: Instantiable, Sendable {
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
		// `signal` has two parents in each world, and is the child of a `@Sendable` function's node (`Source`) only in
		// `AlphaScreen`; `BetaScreen` builds `Frame` and `Relay` by value. The rows of `signal` differ only in
		// `hasParentBuiltInSendableFunction`: where the rows do not log it, `BetaScreen` takes `AlphaScreen`'s row, and its
		// clean world lays `signal` out as built in a `@Sendable` function, which the differences show.
		#expect(report.printed == """
		rows:
		0: signal: Signal, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): false, sendableConfigurationTypeNames(): [Signal, Source], edgesConfigurationsLeaveOut(): []
		0: signal: Signal, reading hasParentBuiltInSendableFunction(d0): true, hasExactlyOneParent(d0): false, sendableConfigurationTypeNames(): [Signal, Source], edgesConfigurationsLeaveOut(): []
		0: signal: Signal, reading hasParentBuiltInSendableFunction(d0): false, firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [Signal, Source], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 2, shared 2, built whole 4
		BetaScreen: clean, own 2, shared 1, built whole 3
		differences:
		""")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldWhole_whenDeclarationWithTwoParentsIsBeneathChildOfSendableNodeInOneWorldOnly() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "AlphaScreen", declarations: ["@Instantiated let kit: Kit", "@Instantiated let relay: Relay"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "BetaScreen", declarations: ["@Instantiated let kit: Kit", "@Instantiated let frame: Frame"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "GammaScreen", declarations: ["@Instantiated let frame: Frame"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
					seamFixtureType(named: "Kit", declarations: ["@Instantiated let sourceBuilder: SendableInstantiator<Source>"], conformances: ", Sendable"),
					seamFixtureType(named: "Frame", declarations: ["@Instantiated let hubBuilder: SendableInstantiator<Hub>"], conformances: ", Sendable"),
					seamFixtureType(named: "Hub", declarations: ["@Instantiated let relay: Relay"], conformances: ", Sendable"),
					seamFixtureType(named: "Source", declarations: ["@Instantiated let signal: Signal"], conformances: ", Sendable"),
					seamFixtureType(named: "Relay", declarations: ["@Instantiated let signal: Signal"], conformances: ", Sendable"),
					"""
					@Instantiable
					public struct Signal: Instantiable, Sendable {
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
		// `signal` has two parents in each world, and is beneath a child of a `@Sendable` function's node (`relay`, the child
		// of `hubBuilder`'s function) only where `frame` is built. `BetaScreen` builds both, so it is refused and built whole,
		// as the world built whole refuses the same shape, and no reference stands beside it: where the rows do not log
		// `isBeneathChildOfSendableNode`, `GammaScreen` takes `AlphaScreen`'s row of `signal` and is refused too, which
		// `cleanWorldFallbackCount` shows as a second fallback.
		#expect(report.printed == """
		rows:
		0: sourceBuilder: SendableInstantiator<Source>, reading hasExactlyOneParent(d0): true, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d0): false
		1: signal: Signal, reading isBeneathChildOfSendableNode(d1): false, hasParentBuiltInSendableFunction(d1): true, hasExactlyOneParent(d1): false, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): []
		1: signal: Signal, reading isBeneathChildOfSendableNode(d1): false, hasParentBuiltInSendableFunction(d1): true, hasExactlyOneParent(d1): false, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): []
		0: sourceBuilder: SendableInstantiator<Source>, reading hasExactlyOneParent(d0): true, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d0): false
		2: hubBuilder: SendableInstantiator<Hub>, reading hasExactlyOneParent(d2): true, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d2): false
		3: relay: Relay, reading hasParentBuiltInSendableFunction(d3): true, hasExactlyOneParent(d3): true, firstParentCapturesOverridesLocal(d3): false, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): []
		2: hubBuilder: SendableInstantiator<Hub>, reading hasExactlyOneParent(d2): true, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d2): false
		3: relay: Relay, reading hasParentBuiltInSendableFunction(d3): true, hasExactlyOneParent(d3): true, firstParentCapturesOverridesLocal(d3): false, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): []
		1: signal: Signal, reading isBeneathChildOfSendableNode(d1): true, hasExactlyOneParent(d1): true, hasParentBuiltInSendableFunction(d1): false, firstParentCapturesOverridesLocal(d1): false, readsOverridesOfChildCapturingLocal(d1): false, sendableConfigurationTypeNames(): [Hub, Relay, Signal, Source], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: clean, own 2, shared 2, built whole 5
		BetaScreen: built whole (recordsRefused), own 6, shared 0, built whole 6
		GammaScreen: clean, own 1, shared 1, built whole 4
		differences:
		""")
		#expect(report.cleanWorldFallbackCount == 1)
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesConfigurationEntryPerPairRowReads_whenOneRootIsActor() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public actor AlphaScreen: Instantiable {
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
					public struct Panel: Instantiable, Sendable {
					    public init(gauge: Gauge, label: Label) {
					        self.gauge = gauge
					        self.label = label
					    }

					    @Instantiated let gauge: Gauge
					    @Instantiated let label: Label
					}
					""",
					"""
					@Instantiable
					public struct Gauge: Instantiable, Sendable {
					    public init(dial: Dial) {
					        self.dial = dial
					    }

					    @Instantiated let dial: Dial
					}
					""",
					"""
					@Instantiable
					public struct Dial: Instantiable, Sendable {
					    public init(size: Int = 1) {
					        self.size = size
					    }

					    let size: Int
					}
					""",
					"""
					@Instantiable
					public struct Label: Instantiable, Sendable {
					    public init(text: String = "") {
					        self.text = text
					    }

					    let text: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `AlphaScreen` is an actor, whose children are built for an argument of its initializer, so `gauge` is reached
		// beneath it building its children for that argument and beneath `BetaScreen` not; `dial` and `label` read neither.
		#expect(report.rows.map(\.printed) == [
			"0: gauge: Gauge, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []",
			"1: dial: Dial, reading sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []",
			"2: label: Label, reading firstParentCapturesOverridesLocal(d2): false, sendableConfigurationTypeNames(): [Dial, Gauge, Label, Panel], edgesConfigurationsLeaveOut(): []",
		])
		#expect(report.rows.map(\.configurationEntryCount) == [2, 1, 1])
		#expect(report.configurationEntryCount == 4)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsRowsOfDeepNodeApart_whenTwoRootsNameItsParameterApart() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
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
					    public init(panel: Panel, badge: Badge) {
					        self.panel = panel
					        self.badge = badge
					    }

					    @Instantiated let panel: Panel
					    @Instantiated let badge: Badge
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

					    @Received let service: ServiceA
					}
					""",
					"""
					@Instantiable
					public struct Badge: Instantiable {
					    public init(service: ServiceB) {
					        self.service = service
					    }

					    @Received let service: ServiceB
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
		// Nothing in either tree builds `service`, so each mock takes it as a parameter: `AlphaScreen.mock(service:)`, and,
		// since `BetaScreen`'s tree receives `service` in two types, `BetaScreen.mock(service_ServiceA:service_ServiceB:)`.
		// `gauge`'s record reads the name its root gives its parameter, so the two worlds cannot take one record of it:
		// either `gauge` is two rows that read different names, or `BetaScreen`'s world is built whole. Which one, and the
		// full report, is the implementation's to show; sharing must change no record either way.
		#expect(report.differences == [])
		let gaugeRows = report.rows.filter { $0.label == "gauge" }
		let betaScreen = try #require(report.worlds.first { $0.mockedType == "BetaScreen" })
		let rowsReadNamesApart = gaugeRows.count == 2 && !gaugeRows[0].namesRead.isEmpty && gaugeRows[0].namesRead != gaugeRows[1].namesRead
		#expect(rowsReadNamesApart || betaScreen.builtWholeReason != nil, "\(report.printed)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsRowsAboveUnavailableDependencyApart_whenTwoRootsNameItsOverrideOtherwiseTwoLevelsUnderFrontier() async throws {
		var output: TestOutput?
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			let made = try await executeSafeDIToolTest(
				swiftFileContent: Self.unavailableDependencyTwoLevelsUnderFrontier,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
			output = made
			return made
		}
		// Nothing fulfills `Ticket`, so each mock takes an override of `ticket` that defaults to `nil` and binds it before
		// its nodes. `AlphaScreen` binds it under its label, so `Card`'s place of it writes nothing; `BetaScreen` forwards a
		// `ticket: String`, so the override is named apart and `Card`'s place binds `ticket` to it. Whether `mock()` binds the
		// override under its label is a question `ticket`'s own row logs, so the two worlds take two rows of `ticket`, and so
		// two of `card` and of `panel`, the frontier: no world lays out a row with the other's place of `ticket`.
		#expect(report.printed == """
		rows:
		0: panel: Panel, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: card: Card, reading sendableConfigurationTypeNames(): []
		2: ticket: Ticket?, reading unavailableDependencyOverrideName(ticket: Ticket?): ticket
		0: panel: Panel, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: card: Card, reading sendableConfigurationTypeNames(): []
		2: ticket: Ticket?, reading unavailableDependencyOverrideName(ticket: Ticket?): ticket_Ticket
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 4
		BetaScreen: clean, own 1, shared 1, built whole 4
		differences:
		""")
		let files = try #require(output?.mockFiles)
		#expect(files["AlphaScreen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension AlphaScreen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init(),
		            ticket: Ticket? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		            self.ticket = ticket
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }
		        let ticket: Ticket?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaScreen {
		        let ticket: Ticket? = safeDIOverrides.ticket
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let card: Card = __safeDI_card(safeDIOverrides: safeDIOverrides.card)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(card) } else { Panel(card: card) }
		        }
		        func __safeDI_card(safeDIOverrides: ((Ticket?) -> Card)?) -> Card {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(ticket) } else { Card(ticket: ticket) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Shell(panel: panel) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return AlphaScreen(shell: shell)
		    }
		}
		#endif
		""")
		#expect(files["BetaScreen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension BetaScreen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init(),
		            ticket_Ticket: Ticket? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		            self.ticket_Ticket = ticket_Ticket
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }
		        let ticket_Ticket: Ticket?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        ticket: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BetaScreen {
		        let ticket_Ticket: Ticket? = safeDIOverrides.ticket_Ticket
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let card: Card = __safeDI_card(safeDIOverrides: safeDIOverrides.card)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(card) } else { Panel(card: card) }
		        }
		        func __safeDI_card(safeDIOverrides: ((Ticket?) -> Card)?) -> Card {
		            let ticket: Ticket? = ticket_Ticket
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(ticket) } else { Card(ticket: ticket) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Shell(panel: panel) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return BetaScreen(ticket: ticket, shell: shell)
		    }
		}
		#endif
		""")
	}

	/// A row whose subtree requires a value each mock takes as a flat parameter reads it typed by the root's binding, so
	/// the module's pass of rows keys the row's parameters as each world asks for them and lays no world out again whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsRowsFromPass_whenRowReceivesValueEachMockTakesAsParameter() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct Screen0: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated let panel: Panel
				}

				@Instantiable(generateMock: true)
				public struct Screen1: Instantiable {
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
				    public init(consumer: Consumer) {
				        self.consumer = consumer
				    }

				    @Instantiated let consumer: Consumer
				}

				@Instantiable
				public struct Consumer: Instantiable {
				    public init(name: Name) {
				        self.name = name
				    }

				    @Received let name: Name
				}

				public struct Name {}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.worldsLaidOutAgainWholeCount == 0)
		#expect(report.differences == [])
	}

	/// Each root builds `ticker` itself, and so does `Section`, which the roots share: the roots' own `ticker` stays in each
	/// world's top graph, and `Section`'s is a row of the shared graph, which both worlds take, laid out as built whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRowOfSharedDeclaration_whenRootAndSharedDeclarationBuildOneLabel() async throws {
		let screens = ["AlphaScreen", "BetaScreen"].map { name in
			"""
			@Instantiable(generateMock: true)
			public struct \(name): Instantiable {
			    public init(ticker: Ticker, panel: Panel) {
			        self.ticker = ticker
			        self.panel = panel
			    }

			    @Instantiated let ticker: Ticker
			    @Instantiated let panel: Panel
			}
			"""
		}
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: screens + [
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
					    public init(ticker: Ticker) {
					        self.ticker = ticker
					    }

					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Ticker: Instantiable {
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
		0: section: Section, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: ticker: Ticker, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 2, shared 1, built whole 3
		BetaScreen: clean, own 2, shared 1, built whole 3
		differences:
		""")
		#expect(report.differences == [])
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSharedRowsOnce_whenEveryMockRootNamesDeepUncoveredDependencyApart(rootCount: Int) async throws {
		var declarations = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(panel: Panel, extra: Extra\(index)) {
			        self.panel = panel
			        self.extra = extra
			    }

			    @Instantiated let panel: Panel
			    @Instantiated let extra: Extra\(index)
			}

			@Instantiable
			public struct Extra\(index): Instantiable {
			    public init(gadget: Gadget\(index)) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: Gadget\(index)
			}

			public struct Gadget\(index) {}
			"""
		}
		declarations += [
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
		let source = declarations.joined(separator: "\n\n")
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": source],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// Nothing builds `Gadget` or any `GadgetN`, so each mock takes them as parameters, and since each root's tree
		// instantiates `gadget` in two types, it names both apart: `Gauge`'s record, deep in the subtree the roots share,
		// reads the name its root gives that parameter (`MockRootNames.uncoveredParameterName(of:)`), and each root's tree
		// holds a different other declaration of the label. `panel` is each root's own child, which the table keeps in the
		// world's graph. The work counted: the row of the shared subtree, `gauge`, is built once however many roots there
		// are, since every root answers its names alike; a row per root's answer would make `rootCount` rows and fail at 4
		// and 8 roots. Each root's own `extra` is its world's alone and is not counted. Every world stays clean and sharing
		// changes no record.
		let sharedRows = report.rows.filter { $0.label == "panel" || $0.label == "gauge" }
		#expect(sharedRows.map(\.label) == ["gauge"], "\(report.printed)")
		#expect(report.worlds.map(\.mockedType) == (0..<rootCount).map { "Screen\($0)" })
		#expect(report.worlds.allSatisfy { $0.builtWholeReason == nil }, "\(report.printed)")
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_changesNoRecord_whenBuilderLoopIsWhollyInsideSharedSubtree() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct NorthShell: Instantiable {
					    public init(pane: Pane) {
					        self.pane = pane
					    }

					    @Instantiated let pane: Pane
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct SouthShell: Instantiable {
					    public init(pane: Pane) {
					        self.pane = pane
					    }

					    @Instantiated let pane: Pane
					}
					""",
					"""
					@Instantiable
					public struct Alpha: Instantiable {
					    public init(betaBuilder: Instantiator<Beta>, clock: Clock) {
					        self.betaBuilder = betaBuilder
					        self.clock = clock
					    }

					    @Received let betaBuilder: Instantiator<Beta>
					    @Instantiated let clock: Clock
					}
					""",
					"""
					@Instantiable
					public struct Beta: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>, ticker: Ticker) {
					        self.alphaBuilder = alphaBuilder
					        self.ticker = ticker
					    }

					    @Received let alphaBuilder: Instantiator<Alpha>
					    @Instantiated let ticker: Ticker
					}
					""",
					"""
					@Instantiable
					public struct Ticker: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>) {
					        self.alphaBuilder = alphaBuilder
					    }

					    @Received let alphaBuilder: Instantiator<Alpha>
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
					public struct Pane: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>, betaBuilder: Instantiator<Beta>) {
					        self.alphaBuilder = alphaBuilder
					        self.betaBuilder = betaBuilder
					    }

					    @Instantiated let alphaBuilder: Instantiator<Alpha>
					    @Instantiated let betaBuilder: Instantiator<Beta>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `pane` holds the loop of `alphaBuilder` and `betaBuilder`, and `ticker`, beneath `betaBuilder`, receives
		// `alphaBuilder`, which `betaBuilder`'s rebinding answers. Loop members become rows in a later step, once the
		// made-again facts are part of a shared variant's key; until then which of the subtree's declarations are rows
		// is left open, and only what holds either way is asserted: sharing changes no record, every row is one of the
		// subtree's declarations, only `pane`'s has the root as every parent, and the two worlds, which build the same
		// subtree, make as many records each when built whole.
		#expect(report.differences == [])
		#expect(report.rows.allSatisfy { ["pane", "alphaBuilder", "betaBuilder", "clock", "ticker"].contains($0.label) }, "\(report.printed)")
		#expect(report.rows.filter(\.isEveryParentTheRoot).allSatisfy { $0.label == "pane" }, "\(report.printed)")
		#expect(report.worlds.map(\.mockedType) == ["NorthShell", "SouthShell"])
		#expect(Set(report.worlds.map(\.recordCountBuiltWhole)).count == 1, "\(report.printed)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_changesNoRecord_whenBuilderLoopIsAboveSharedSubtree() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>, betaBuilder: Instantiator<Beta>) {
					        self.alphaBuilder = alphaBuilder
					        self.betaBuilder = betaBuilder
					    }

					    @Instantiated let alphaBuilder: Instantiator<Alpha>
					    @Instantiated let betaBuilder: Instantiator<Beta>
					}
					""",
					"""
					@Instantiable
					public struct Alpha: Instantiable {
					    public init(betaBuilder: Instantiator<Beta>, clock: Clock) {
					        self.betaBuilder = betaBuilder
					        self.clock = clock
					    }

					    @Received let betaBuilder: Instantiator<Beta>
					    @Instantiated let clock: Clock
					}
					""",
					"""
					@Instantiable
					public struct Beta: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>) {
					        self.alphaBuilder = alphaBuilder
					    }

					    @Received let alphaBuilder: Instantiator<Alpha>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Other: Instantiable {
					    public init(helper: Helper) {
					        self.helper = helper
					    }

					    @Instantiated let helper: Helper
					}
					""",
					"""
					@Instantiable
					public struct Helper: Instantiable {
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
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `alphaBuilder` and `betaBuilder` are a loop of builders beneath `Root`, which stays in `Root`'s world's top
		// graph, and the sharing frontier runs beneath it: `clock`, beneath `alphaBuilder`, is the declaration `Other`'s
		// world reaches beneath `helper`. Loop members become rows in a later step; until then only what holds either way
		// is asserted: sharing changes no record, every row is a declaration both worlds or `Other`'s alone reach, and
		// `Other`'s world, which holds no loop, takes rows.
		#expect(report.differences == [])
		#expect(report.rows.allSatisfy { ["helper", "clock", "alphaBuilder", "betaBuilder"].contains($0.label) }, "\(report.printed)")
		let other = try #require(report.worlds.first { $0.mockedType == "Other" })
		#expect(other.builtWholeReason == nil && other.sharedRecordCount > 0, "\(report.printed)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldWhole_whenCycleRunsThroughItsRoot() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Dashboard: Instantiable {
					    public init(detailBuilder: Instantiator<Detail>, banner: Banner) {
					        self.detailBuilder = detailBuilder
					        self.banner = banner
					    }

					    @Instantiated let detailBuilder: Instantiator<Detail>
					    @Instantiated let banner: Banner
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
					    public init(banner: Banner) {
					        self.banner = banner
					    }

					    @Instantiated let banner: Banner
					}
					""",
					"""
					@Instantiable
					public struct Banner: Instantiable {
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
		// `Dashboard`'s root is on the cycle through `detailBuilder` and `dashboardBuilder`, a cycle that is its world's
		// own, so its world takes no row: it makes every record itself, as it does built whole. `dashboardBuilder` builds
		// `banner` and `icon` again on the cycle, and nothing reached through a cycle member is shared, so `Sidebar`'s world
		// takes no row either: it is clean, with every record its own. What lifts it: sharing what a cycle reaches, once a
		// cycle's entered slots and twins are decided apart from the world's paths; the test then shows `icon`'s row.
		#expect(report.differences == [])
		#expect(report.rows.map(\.printed) == [])
		#expect(report.worlds.map(\.mockedType) == ["Dashboard", "Sidebar"])
		let dashboard = try #require(report.worlds.first)
		#expect(dashboard.builtWholeReason == .rootOnCycle)
		// `Dashboard`'s root is left with no tree and its world built whole, so it folds its imports over its world: the one
		// world folded for imports.
		#expect(report.worldsWalkedForImports == 1)
		#expect(dashboard.sharedRecordCount == 0)
		#expect(dashboard.ownRecordCount == dashboard.recordCountBuiltWhole)
		#expect(report.worlds.last?.printed == "Sidebar: clean, own 2, shared 0, built whole 2")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldWhole_whenPublicMockRootReachesHole() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: .public)
					public struct Screen: Instantiable {
					    public init(panel: Panel, badge: Badge) {
					        self.panel = panel
					        self.badge = badge
					    }

					    @Instantiated let panel: Panel
					    @Instantiated let badge: Badge
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(gadget: Gadget) {
					        self.gadget = gadget
					    }

					    @Instantiated let gadget: Gadget
					}
					""",
					"""
					public struct Gadget {}
					""",
					"""
					@Instantiable
					public struct Badge: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Sidebar: Instantiable {
					    public init(badge: Badge) {
					        self.badge = badge
					    }

					    @Instantiated let badge: Badge
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// Nothing the module sees fulfills `gadget`, so the public mock's world holds it as a hole, which its builder
		// fills: the world is built whole and takes no row. Nothing of a world that holds a hole is shared, `badge`
		// included, which is also `Sidebar`'s root's own child, so `Sidebar`'s world is clean with every record its own.
		#expect(report.differences == [])
		#expect(report.rows.map(\.printed) == [])
		#expect(report.worlds.map(\.mockedType) == ["Screen", "Sidebar"])
		let screen = try #require(report.worlds.first)
		#expect(screen.builtWholeReason == .rootReachesHole)
		// The public mock keeps its tree, which its imports are read from, and `Sidebar` is clean: no world is folded for
		// imports.
		#expect(report.worldsWalkedForImports == 0)
		#expect(screen.sharedRecordCount == 0)
		#expect(screen.ownRecordCount == screen.recordCountBuiltWhole)
		#expect(report.worlds.last?.printed == "Sidebar: clean, own 1, shared 0, built whole 1")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesRowsOfWorldWhoseRootKeepsTree_whenTreeCheckNeedsTree() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(token: Token, panel: Panel, badge: Badge) {
					        self.token = token
					        self.panel = panel
					        self.badge = badge
					    }

					    @Instantiated let token: Token
					    @Instantiated let panel: Panel
					    @Instantiated let badge: Badge
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Sidebar: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable {
					    public init(token: Token, clock: Clock) {
					        self.token = token
					        self.clock = clock
					    }

					    @Received let token: Token
					    @Instantiated let clock: Clock
					}
					""",
					"""
					@Instantiable
					public final class Badge: Instantiable {
					    public init(token: Token?) {
					        self.token = token
					    }

					    @Received(onlyIfAvailable: true) let token: Token?
					}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Clock: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		// `Screen` declares `token` again beneath it in two forms, so the check of cycle labels needs its tree and the root
		// keeps it; its world still names it, so the pre-pass names it from its world and its world takes `clock`'s row
		// beside `Sidebar`'s. Its records, made with the world's names, equal those the tree's names make built whole.
		#expect(report.printed == """
		rows:
		0: clock: Clock, reading sendableConfigurationTypeNames(): []
		worlds:
		Screen: clean, own 3, shared 1, built whole 4
		Sidebar: clean, own 2, shared 1, built whole 3
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRowsOfRootLeftUnbuilt_whenRootsCallOfAnotherModulesPublicMockFillsNothingAndPassesNothingUp() async throws {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": """
			import SafeDI

			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(analytics: Analytics) {
			        self.analytics = analytics
			    }

			    @Instantiated let analytics: Analytics
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen, banner: Banner) {
			        self.screen = screen
			        self.banner = banner
			    }

			    @Instantiated let screen: Screen
			    @Instantiated let banner: Banner
			}

			@Instantiable(generateMock: true)
			public final class Sidebar: Instantiable {
			    public init(banner: Banner) {
			        self.banner = banner
			    }

			    @Instantiated let banner: Banner
			}

			@Instantiable
			public final class Banner: Instantiable {
			    public init(icon: Icon) {
			        self.icon = icon
			    }

			    @Instantiated let icon: Icon
			}

			@Instantiable
			public final class Icon: Instantiable {
			    public init() {}
			}
			"""], dependencies: ["Feed"]),
		]
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		// `Root`'s call of `Feed`'s public mock fills no builder and passes none up, so it is a leaf its world names as any
		// node (`MockRootTreeChecks.callsThatNeedTree`): `Root` is left unbuilt and clean, as `Sidebar` is, and both take
		// `icon`'s row.
		#expect(report.printed == """
		rows:
		0: icon: Icon, reading sendableConfigurationTypeNames(): []
		worlds:
		Root: clean, own 2, shared 1, built whole 3
		Sidebar: clean, own 1, shared 1, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldsWholeAsTheirRootsKeepTrees_whenTwinsAreBeneathWhatWouldBeTheirFrontier() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensWhoseSectionHoldsClockTwins, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// `section`'s `x` and `holder`'s lazy `x` are twins, which the table shares nothing of nor of what reaches them
		// (`MockWorldsTable`), so each world's top graph holds both, as its world built whole does, which cannot name its
		// root (`MockTreeNamesFromWorld.Refusal.twin`): each root keeps its tree and its world takes no row.
		#expect(report.printed == """
		rows:
		worlds:
		AlphaScreen: built whole (rootKeepsTree), own 5, shared 0, built whole 5
		BetaScreen: built whole (rootKeepsTree), own 5, shared 0, built whole 5
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldsWholeAsTheirRootsKeepTrees_whenTwinsSitOnEitherSideOfWhatWouldBeTheFrontier() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensBuildingClockBesidePanelWhoseHolderBuildsItLazily, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// Each screen's own `x` and the lazy `x` its `panel`'s `holder` builds are twins, so the table shares nothing that
		// reaches the lazy one (`MockWorldsTable`): each world's top graph holds both, as its world built whole does, which
		// cannot name its root (`MockTreeNamesFromWorld.Refusal.twin`). Each root keeps its tree and its world takes no row.
		#expect(report.printed == """
		rows:
		worlds:
		AlphaScreen: built whole (rootKeepsTree), own 5, shared 0, built whole 5
		BetaScreen: built whole (rootKeepsTree), own 5, shared 0, built whole 5
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesDeclarationOfOneTypeInTwoScopeMaps_whenPublicMockAndInternalMocksBuildItAsValue() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensReachingClock(panelBuilds: ("clock", "Clock"), entryHasPublicMock: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// `Entry`'s public mock builds its world over a scope map of its own, so its `clock` is another record of the
		// declaration the internal mocks build, of one cycle identity and one property: no twins, so the two internal
		// worlds share `clock`'s row (each root builds `panel` itself, which stays in its own graph).
		#expect(report.printed == """
		rows:
		0: clock: Clock, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		Entry: built whole (rootKeepsTree), own 2, shared 0, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesDeclarationOfOneTypeInTwoScopeMaps_whenPublicMockAndInternalMocksBuildItLazily() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensReachingClock(panelBuilds: ("clock", "LazilyInstantiated<Clock>"), entryHasPublicMock: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// As with a value: `Entry`'s record of the lazy `clock` builds the property the internal mocks' record builds, so
		// they are no twins, and the internal worlds share `clock`'s row.
		#expect(report.printed == """
		rows:
		0: clock: LazilyInstantiated<Clock>, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 1, shared 1, built whole 2
		Entry: built whole (rootKeepsTree), own 2, shared 0, built whole 2
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesNothingReachingTwins_whenOneWorldBuildsValueAndAnotherBuildsItLazily() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensReachingClock(panelBuilds: ("clock", "Clock"), holderBuilds: ("clock", "LazilyInstantiated<Clock>")), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// `panel`'s `clock` and `holder`'s lazy `clock` are twins in the union of the worlds, so the table shares neither,
		// though `AlphaScreen`'s world holds only one: no row. `BetaScreen`'s world holds both, so it cannot name its root
		// (`MockTreeNamesFromWorld.Refusal.twin`).
		#expect(report.printed == """
		rows:
		worlds:
		AlphaScreen: clean, own 2, shared 0, built whole 2
		BetaScreen: built whole (rootKeepsTree), own 4, shared 0, built whole 4
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesNothingReachingTwins_whenOneWorldBuildsValueAndAnotherBuildsItSendablyLazily() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensReachingClock(panelBuilds: ("clock", "Clock"), holderBuilds: ("clock", "SendableLazilyInstantiated<Clock>")), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// A `SendableLazilyInstantiated` is a lazy wrapper too, a twin of the value.
		#expect(report.printed == """
		rows:
		worlds:
		AlphaScreen: clean, own 2, shared 0, built whole 2
		BetaScreen: built whole (rootKeepsTree), own 4, shared 0, built whole 4
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesNothingReachingTwins_whenWorldsBuildBothKindsOfLazyWrapper() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensReachingClock(panelBuilds: ("clock", "LazilyInstantiated<Clock>"), holderBuilds: ("clock", "SendableLazilyInstantiated<Clock>")), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// Both kinds of lazy wrapper of one label and type are of one cycle identity and build different properties: twins.
		#expect(report.printed == """
		rows:
		worlds:
		AlphaScreen: clean, own 2, shared 0, built whole 2
		BetaScreen: built whole (rootKeepsTree), own 4, shared 0, built whole 4
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesDeclaration_whenWorldsBuildOneTypeUnderTwoLabels() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screensReachingClock(panelBuilds: ("clock", "Clock"), holderBuilds: ("timer", "LazilyInstantiated<Clock>")), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// `clock` and the lazy `timer` are of other cycle identities, so they are no twins: both worlds share `clock`'s row,
		// and `BetaScreen`'s world takes `timer`'s.
		#expect(report.printed == """
		rows:
		0: clock: Clock, reading sendableConfigurationTypeNames(): []
		1: timer: LazilyInstantiated<Clock>, reading firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 1, shared 1, built whole 2
		BetaScreen: clean, own 2, shared 2, built whole 4
		differences:
		""")
	}

	/// `Root` and `Store` are mock roots, and `Root`'s world builds the actor `Store` beneath its root, so the shared graph
	/// holds `Store`'s subtree and `workerBuilder`, a wrapper the actor is sent, is a frontier of `Root`'s clean world: a
	/// leaf of its top graph. Its override is read into a local before the actor's function, named and typed as a
	/// configuration's (`__safeDI_workerBuilder__overrides`, `Worker.SafeDIMockConfiguration`), since `Worker` builds `leaf`
	/// with an override of its own, which the top graph answers as the shared graph does
	/// (`TypeFactsGraph.FrontierRows.buildsMockChildWithOverride`), so the clean world lays out as the world built whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldAsWorldBuiltWhole_whenActorIsSentWrapperOfTypeThatBuildsChild() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.actorBuildingEveryKindOfWrapper, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(report.printed == """
		rows:
		0: workerBuilder: Instantiator<Worker>, reading isSentToActor(d0): true, sendableConfigurationTypeNames(): [Worker], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d0): false
		1: leaf: Leaf, reading sendableConfigurationTypeNames(): [Worker]
		2: lazyLeaf: LazilyInstantiated<Leaf>, reading isSentToActor(d2): true, sendableConfigurationTypeNames(): [Worker]
		3: serviceBuilder: ErasedInstantiator<(), AnyService>, reading isSentToActor(d3): true, sendableConfigurationTypeNames(): [Worker]
		4: leafBuilder: Instantiator<Leaf>, reading firstParentCapturesOverridesLocal(d4): false, sendableConfigurationTypeNames(): [Worker]
		worlds:
		Root: clean, own 2, shared 4, built whole 7
		Store: clean, own 3, shared 1, built whole 4
		differences:
		""")
		#expect(report.differences == [])
	}

	/// Each world's `page` builds `sharedBuilder`, a `SendableInstantiator` and a frontier of both clean worlds: a leaf of
	/// their top graphs. Its override is read into a local before its `@Sendable` function, named and typed as a
	/// configuration's (`__safeDI_sharedBuilder__overrides`, `Shared.SafeDIMockConfiguration`), since `Shared` builds
	/// `first` with an override of its own, which each top graph answers as the shared graph does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldAsWorldBuiltWhole_whenWorldsCallSharedSubtreeThroughSendableInstantiator() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct Screen0: Instantiable {
				    public init(theme: Theme, page: Page) {
				        self.theme = theme
				        self.page = page
				    }

				    @Instantiated let theme: Theme
				    @Instantiated let page: Page
				}

				@Instantiable(generateMock: true)
				public struct Screen1: Instantiable {
				    public init(theme: Theme, page: Page) {
				        self.theme = theme
				        self.page = page
				    }

				    @Instantiated let theme: Theme
				    @Instantiated let page: Page
				}

				@Instantiable
				public struct Page: Instantiable {
				    public init(sharedBuilder: SendableInstantiator<Shared>) {
				        self.sharedBuilder = sharedBuilder
				    }

				    @Instantiated let sharedBuilder: SendableInstantiator<Shared>
				}

				@Instantiable
				public struct Shared: Instantiable {
				    public init(first: First, theme: Theme) {
				        self.first = first
				        self.theme = theme
				    }

				    @Instantiated let first: First
				    @Received let theme: Theme
				}

				@Instantiable
				public struct First: Instantiable {
				    public init(theme: Theme) {
				        self.theme = theme
				    }

				    @Received let theme: Theme
				}

				@Instantiable
				public struct Theme: Instantiable, Sendable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: sharedBuilder: SendableInstantiator<Shared>, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], hasExactlyOneParent(d0): true, sendableConfigurationTypeNames(): [Shared], edgesConfigurationsLeaveOut(): [], firstParentCapturesOverridesLocal(d0): false
		1: first: First, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], sendableConfigurationTypeNames(): [Shared]
		worlds:
		Screen0: clean, own 2, shared 1, built whole 4
		Screen1: clean, own 2, shared 1, built whole 4
		differences:
		""")
		#expect(report.differences == [])
	}

	/// `section`, a row each world reaches through its own `panel`, is read as a leaf: the world does not read the rows
	/// beneath it, yet claims their function names in the order the world built whole claims them, so `badge`, the row
	/// `section` reaches, takes the name `badge` before the world's own `badge`, built after `panel`, does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_claimsNamesOfRowsLeafReaches_whenWorldBuildsLabelOfThoseRowsAfterLeaf() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct Screen0: Instantiable {
				    public init(panel: Panel, badge: TopBadge) {
				        self.panel = panel
				        self.badge = badge
				    }

				    @Instantiated let panel: Panel
				    @Instantiated let badge: TopBadge
				}

				@Instantiable(generateMock: true)
				public struct Screen1: Instantiable {
				    public init(panel: Panel, badge: TopBadge) {
				        self.panel = panel
				        self.badge = badge
				    }

				    @Instantiated let panel: Panel
				    @Instantiated let badge: TopBadge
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
				    public init(badge: Badge) {
				        self.badge = badge
				    }

				    @Instantiated let badge: Badge
				}

				@Instantiable
				public struct Badge: Instantiable {
				    public init(dot: Dot) {
				        self.dot = dot
				    }

				    @Instantiated let dot: Dot
				}

				@Instantiable
				public struct Dot: Instantiable {
				    public init() {}
				}

				@Instantiable
				public struct TopBadge: Instantiable {
				    public init(mark: Mark) {
				        self.mark = mark
				    }

				    @Instantiated let mark: Mark
				}

				@Instantiable
				public struct Mark: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: section: Section, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: badge: Badge, reading sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		2: dot: Dot, reading sendableConfigurationTypeNames(): []
		3: mark: Mark, reading sendableConfigurationTypeNames(): []
		worlds:
		Screen0: clean, own 2, shared 2, built whole 6
		Screen1: clean, own 2, shared 2, built whole 6
		differences:
		""")
		#expect(report.worldsReadingRowsAsLeavesCount == 2)
		#expect(report.worldsLaidOutAgainWholeCount == 0)
		#expect(report.differences == [])
	}

	/// `source`, the rename of a row beneath `section`, builds `Service` as each world's own `service` does, so the world
	/// built whole joins the two into one class, which a leaf would hide: each world walks its rows instead of reading
	/// `section` as a leaf, and lays out as the world built whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksRowsBeneathFrontier_whenRowBeneathItBuildsTypeAsWorldsOwnPlaceDoes() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct Screen0: Instantiable {
				    public init(service: Service, panel: Panel) {
				        self.service = service
				        self.panel = panel
				    }

				    @Instantiated let service: Service
				    @Instantiated let panel: Panel
				}

				@Instantiable(generateMock: true)
				public struct Screen1: Instantiable {
				    public init(service: Service, panel: Panel) {
				        self.service = service
				        self.panel = panel
				    }

				    @Instantiated let service: Service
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
				    public init(consumer: Consumer) {
				        self.consumer = consumer
				    }

				    @Instantiated let consumer: Consumer
				}

				@Instantiable
				public struct Consumer: Instantiable {
				    public init(source: Service) {
				        self.source = source
				    }

				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let source: Service
				}

				@Instantiable
				public struct Service: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: section: Section, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: consumer: Consumer, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], sendableConfigurationTypeNames(): []
		2: source: Service, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): []
		worlds:
		Screen0: clean, own 2, shared 1, built whole 5
		Screen1: clean, own 2, shared 1, built whole 5
		differences:
		""")
		#expect(report.worldsReadingRowsAsLeavesCount == 0)
		#expect(report.worldsLaidOutAgainWholeCount == 0)
		#expect(report.differences == [])
	}

	/// `leafBuilder` is a row each world reads beneath its own `first` and also a row beneath `panel`, another row beneath
	/// its own `second`: the world built whole lays it out as one function, so each world walks its rows rather than
	/// reading them as leaves, which would declare that function again for `panel`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksRows_whenRowWorldReadsAsLeafIsAlsoBeneathAnotherLeaf() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct Screen0: Instantiable {
				    public init(first: First, second: Second) {
				        self.first = first
				        self.second = second
				    }

				    @Instantiated let first: First
				    @Instantiated let second: Second
				}

				@Instantiable(generateMock: true)
				public struct Screen1: Instantiable {
				    public init(first: First, second: Second) {
				        self.first = first
				        self.second = second
				    }

				    @Instantiated let first: First
				    @Instantiated let second: Second
				}

				@Instantiable
				public struct First: Instantiable {
				    public init(leafBuilder: Instantiator<Leaf>) {
				        self.leafBuilder = leafBuilder
				    }

				    @Instantiated let leafBuilder: Instantiator<Leaf>
				}

				@Instantiable
				public struct Second: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated let panel: Panel
				}

				@Instantiable
				public struct Panel: Instantiable {
				    public init(leafBuilder: Instantiator<Leaf>) {
				        self.leafBuilder = leafBuilder
				    }

				    @Instantiated let leafBuilder: Instantiator<Leaf>
				}

				@Instantiable
				public struct Leaf: Instantiable {
				    public init(mark: Mark) {
				        self.mark = mark
				    }

				    @Instantiated let mark: Mark
				}

				@Instantiable
				public struct Mark: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: leafBuilder: Instantiator<Leaf>, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: mark: Mark, reading sendableConfigurationTypeNames(): []
		2: panel: Panel, reading firstParentCapturesOverridesLocal(d2): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		worlds:
		Screen0: clean, own 2, shared 2, built whole 5
		Screen1: clean, own 2, shared 2, built whole 5
		differences:
		""")
		#expect(report.worldsReadingRowsAsLeavesCount == 0)
		#expect(report.worldsLaidOutAgainWholeCount == 0)
		#expect(report.differences == [])
	}

	/// Each feature builds `leaf0Builder` and `leaf1Builder` and the builder of the next feature, so each world reaches the
	/// leaves' rows both as its own and beneath the next feature's row: the world built whole declares each leaf's function
	/// once, so a world walks every row that would declare one a second time and reads the others as leaves.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresEachLeafFunctionOnce_whenEveryFeatureBuildsLeavesAndNextFeaturesBuilder() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Features.swift": """
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(feature0Builder: Instantiator<Feature0>) {
				        self.feature0Builder = feature0Builder
				    }

				    @Instantiated private let feature0Builder: Instantiator<Feature0>
				}

				@Instantiable(generateMock: true)
				public final class Feature0: Instantiable {
				    public init(feature1Builder: Instantiator<Feature1>, leaf0Builder: Instantiator<Leaf0>, leaf1Builder: Instantiator<Leaf1>) {
				        self.feature1Builder = feature1Builder
				        self.leaf0Builder = leaf0Builder
				        self.leaf1Builder = leaf1Builder
				    }

				    @Instantiated private let feature1Builder: Instantiator<Feature1>
				    @Instantiated private let leaf0Builder: Instantiator<Leaf0>
				    @Instantiated private let leaf1Builder: Instantiator<Leaf1>
				}

				@Instantiable(generateMock: true)
				public final class Feature1: Instantiable {
				    public init(feature2Builder: Instantiator<Feature2>, leaf0Builder: Instantiator<Leaf0>, leaf1Builder: Instantiator<Leaf1>) {
				        self.feature2Builder = feature2Builder
				        self.leaf0Builder = leaf0Builder
				        self.leaf1Builder = leaf1Builder
				    }

				    @Instantiated private let feature2Builder: Instantiator<Feature2>
				    @Instantiated private let leaf0Builder: Instantiator<Leaf0>
				    @Instantiated private let leaf1Builder: Instantiator<Leaf1>
				}

				@Instantiable(generateMock: true)
				public final class Feature2: Instantiable {
				    public init(leaf0Builder: Instantiator<Leaf0>, leaf1Builder: Instantiator<Leaf1>) {
				        self.leaf0Builder = leaf0Builder
				        self.leaf1Builder = leaf1Builder
				    }

				    @Instantiated private let leaf0Builder: Instantiator<Leaf0>
				    @Instantiated private let leaf1Builder: Instantiator<Leaf1>
				}

				@Instantiable
				public final class Leaf0: Instantiable {
				    public init(mark: Mark0) {
				        self.mark = mark
				    }

				    @Instantiated private let mark: Mark0
				}

				@Instantiable
				public final class Mark0: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Leaf1: Instantiable {
				    public init(mark: Mark1) {
				        self.mark = mark
				    }

				    @Instantiated private let mark: Mark1
				}

				@Instantiable
				public final class Mark1: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: feature2Builder: Instantiator<Feature2>, reading isSentToActor(d0): false, firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: leaf0Builder: Instantiator<Leaf0>, reading isSentToActor(d1): false, firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: mark: Mark0, reading sendableConfigurationTypeNames(): []
		3: leaf1Builder: Instantiator<Leaf1>, reading isSentToActor(d3): false, firstParentCapturesOverridesLocal(d3): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		2: mark: Mark1, reading sendableConfigurationTypeNames(): []
		worlds:
		Feature0: clean, own 3, shared 3, built whole 6
		Feature1: clean, own 3, shared 2, built whole 5
		Feature2: clean, own 2, shared 2, built whole 4
		differences:
		""")
		#expect(report.differences == [])
	}

	/// `BetaScreen` builds `name` as a `LazilyInstantiated<Name>` and `AlphaScreen` takes a `Name` as its mock's parameter,
	/// and `consumer`, a row beneath each world's `panel`, receives `name: Name`: Beta's row reads the wrapper's instance,
	/// Alpha's the value itself, so the two worlds' rows are spelled apart.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsRowsReadApart_whenOneRootBuildsReadValueLazilyAndOtherTakesItAsParameter() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct AlphaScreen: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated let panel: Panel
				}

				@Instantiable(generateMock: true)
				public struct BetaScreen: Instantiable {
				    public init(name: LazilyInstantiated<Name>, panel: Panel) {
				        self.name = name
				        self.panel = panel
				    }

				    @Instantiated let name: LazilyInstantiated<Name>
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
				    public init(consumer: Consumer) {
				        self.consumer = consumer
				    }

				    @Instantiated let consumer: Consumer
				}

				@Instantiable
				public struct Consumer: Instantiable {
				    public init(name: Name) {
				        self.name = name
				    }

				    @Received let name: Name
				}

				@Instantiable
				public struct Name: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: section: Section, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: consumer: Consumer, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], sendableConfigurationTypeNames(): []
		0: section: Section, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: consumer: Consumer, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 2, shared 1, built whole 4
		BetaScreen: clean, own 2, shared 1, built whole 4
		differences:
		""")
		#expect(report.worldsReadingRowsAsLeavesCount == 0)
		#expect(report.worldsLaidOutAgainWholeCount == 0)
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_importsModuleOfTypeTwoDeclarationsBeneathFrontier_whenCleanRootReadsItsImportsFromSharedGraph() async throws {
		var output: MultiModuleTestOutput?
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			let made = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolMockRootNamesFromFactsTests.screensWhoseHolderBuildsWorkerOfAnotherModule, integration: .moduleInfo, filesToDelete: &filesToDelete)
			output = made
			return made
		}
		// Each screen's world is clean, `section` its frontier: only `worker`, two declarations beneath it, needs `Core`
		// imported, and each root reads it from the shared graph's own imports beneath its frontier, folding no world.
		#expect(report.worlds.map(\.printed) == ["AlphaScreen: clean, own 1, shared 1, built whole 4", "BetaScreen: clean, own 1, shared 1, built whole 4"])
		#expect(report.worldsWalkedForImports == 0)
		#expect(output?.modules["Feature"]?.generatedFiles == [
			"Feature.swift": generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension AlphaScreen {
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
			    ) -> AlphaScreen {
			        func __safeDI_section(safeDIOverrides: Section.SafeDIMockConfiguration) -> Section {
			            let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder) } else { Section(holder: holder) }
			        }
			        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let worker: any Working = if let safeDIBuilder = safeDIOverrides.worker { safeDIBuilder() } else { CoreWorker() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(worker) } else { Holder(worker: worker) }
			        }
			        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
			            let section: Section = __safeDI_section(safeDIOverrides: safeDIOverrides.section)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(section) } else { Panel(section: section) }
			        }
			        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
			        return AlphaScreen(panel: panel)
			    }
			}
			#endif

			#if DEBUG
			extension BetaScreen {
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
			    ) -> BetaScreen {
			        func __safeDI_section(safeDIOverrides: Section.SafeDIMockConfiguration) -> Section {
			            let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder) } else { Section(holder: holder) }
			        }
			        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let worker: any Working = if let safeDIBuilder = safeDIOverrides.worker { safeDIBuilder() } else { CoreWorker() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(worker) } else { Holder(worker: worker) }
			        }
			        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
			            let section: Section = __safeDI_section(safeDIOverrides: safeDIOverrides.section)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(section) } else { Panel(section: section) }
			        }
			        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
			        return BetaScreen(panel: panel)
			    }
			}
			#endif

			#if DEBUG
			extension Holder {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            worker: (() -> any Working)? = nil,
			            _ safeDIBuilder: ((any Working) -> Holder)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var worker: (() -> any Working)? { __safeDI_storage.worker }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((any Working) -> Holder)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                worker: (() -> any Working)?,
			                safeDIBuilder: ((any Working) -> Holder)?
			            ) {
			                self.worker = worker
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let worker: (() -> any Working)?
			            let safeDIBuilder: ((any Working) -> Holder)?
			        }
			    }
			}

			extension Section {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            holder: Holder.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Holder) -> Section)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holder: holder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Holder) -> Section)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holder: Holder.SafeDIMockConfiguration,
			                safeDIBuilder: ((Holder) -> Section)?
			            ) {
			                self.holder = holder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let holder: Holder.SafeDIMockConfiguration
			            let safeDIBuilder: ((Holder) -> Section)?
			        }
			    }
			}

			extension Panel {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            section: Section.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Section) -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                section: section,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var section: Section.SafeDIMockConfiguration { __safeDI_storage.section }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Section) -> Panel)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                section: Section.SafeDIMockConfiguration,
			                safeDIBuilder: ((Section) -> Panel)?
			            ) {
			                self.section = section
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let section: Section.SafeDIMockConfiguration
			            let safeDIBuilder: ((Section) -> Panel)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsNoCleanWorldForImports_whenMockRootsShareChainWhoseLevelsNeedImports(rootCount: Int) async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolMockRootNamesFromFactsTests.screensWhoseChainBuildsWorkersOfAnotherModule(depth: 3, rootCount: rootCount), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		// Every world is clean, and each root's imports visit only the shared declarations beneath its frontiers, `worker1`,
		// `level2` and the three beneath `level2`, so the visits grow with the roots, five each, and no world is folded.
		#expect(report.cleanWorldsLoweredCount == rootCount)
		#expect(report.worldsWalkedForImports == 0)
		#expect(report.sharedDeclarationsVisitedForImports == 5 * rootCount)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Two mock roots, `AlphaScreen` and `BetaScreen`, each instantiating `panel: Panel`, the top of the subtree they
	/// share, which each test declares.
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

	/// A shared declaration two shared parents build in one world, where the path through `Panel` passes a sibling built
	/// before and the path through `Dock` passes on what the world's call of `Dock` is handed: the shared graph tells the
	/// two calls of `Ticker` apart by the class its read of `logger` is offered (a parameter bound inside the shared graph,
	/// and what the world's call offers), which the world built whole joins into one variant, so each world is built whole
	/// and no row answers the read by a path its variant is not called by.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldsWhole_whenTwoSharedParentsInOneWorldOfferOnlyIfAvailableReadInTwoClasses() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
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
					    public init(hub: Hub) {
					        self.hub = hub
					    }

					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(panel: Panel, dock: Dock) {
					        self.panel = panel
					        self.dock = dock
					    }

					    @Instantiated let panel: Panel
					    @Instantiated let dock: Dock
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
		worlds:
		AlphaScreen: built whole (callsSharedDeclarationInOtherClasses), own 5, shared 0, built whole 5
		BetaScreen: built whole (callsSharedDeclarationInOtherClasses), own 5, shared 0, built whole 5
		differences:
		""")
	}

	/// Two children of one mock root's tree that share the label `viewModel` (`First`'s and `Second`'s), the second
	/// beneath a receive only if available of a label the outer mock root receives: every variant of the clean world's
	/// top graph is one the world built whole has.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_pairsEveryTopVariantWithWorldBuiltWhole_whenSiblingSubtreesDeclareOneLabelAndOneReadsAnotherOnlyIfAvailable() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable
					public final class Session: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Home: Instantiable {
					    public init(session: Session, screen: Screen) {
					        self.session = session
					        self.screen = screen
					    }

					    @Received public let session: Session
					    @Instantiated public let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(first: First, second: Second) {
					        self.first = first
					        self.second = second
					    }

					    @Instantiated public let first: First
					    @Instantiated public let second: Second
					}
					""",
					"""
					@Instantiable
					public final class First: Instantiable {
					    public init(viewModel: FirstChild) {
					        self.viewModel = viewModel
					    }

					    @Instantiated public let viewModel: FirstChild
					}
					""",
					"""
					@Instantiable
					public final class FirstChild: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Second: Instantiable {
					    public init(viewModel: SecondChild) {
					        self.viewModel = viewModel
					    }

					    @Instantiated public let viewModel: SecondChild
					}
					""",
					"""
					@Instantiable
					public final class SecondChild: Instantiable {
					    public init(session: Session?) {
					        self.session = session
					    }

					    @Received(onlyIfAvailable: true) public let session: Session?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: first: First, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: viewModel: FirstChild, reading sendableConfigurationTypeNames(): []
		worlds:
		Home: clean, own 4, shared 1, built whole 6
		Screen: clean, own 3, shared 1, built whole 4
		differences:
		""")
		#expect(report.differences == [])
	}

	/// The shape above with a second pair of children that share a label, `repository`, one level deeper (`FirstChild`'s
	/// and `SecondChild`'s): every variant of the clean world's top graph, and every call of one, is one the world built
	/// whole has.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_pairsEveryTopVariantAndCallWithWorldBuiltWhole_whenSiblingSubtreesDeclareTwoLabelsAndOneReadsAnotherOnlyIfAvailable() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable
					public final class Session: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Home: Instantiable {
					    public init(session: Session, screen: Screen) {
					        self.session = session
					        self.screen = screen
					    }

					    @Received public let session: Session
					    @Instantiated public let screen: Screen
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(first: First, second: Second) {
					        self.first = first
					        self.second = second
					    }

					    @Instantiated public let first: First
					    @Instantiated public let second: Second
					}
					""",
					"""
					@Instantiable
					public final class First: Instantiable {
					    public init(viewModel: FirstChild) {
					        self.viewModel = viewModel
					    }

					    @Instantiated public let viewModel: FirstChild
					}
					""",
					"""
					@Instantiable
					public final class FirstChild: Instantiable {
					    public init(repository: FirstRepository) {
					        self.repository = repository
					    }

					    @Instantiated public let repository: FirstRepository
					}
					""",
					"""
					@Instantiable
					public final class FirstRepository: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Second: Instantiable {
					    public init(viewModel: SecondChild) {
					        self.viewModel = viewModel
					    }

					    @Instantiated public let viewModel: SecondChild
					}
					""",
					"""
					@Instantiable
					public final class SecondChild: Instantiable {
					    public init(session: Session?, repository: SecondRepository) {
					        self.session = session
					        self.repository = repository
					    }

					    @Received(onlyIfAvailable: true) public let session: Session?
					    @Instantiated public let repository: SecondRepository
					}
					""",
					"""
					@Instantiable
					public final class SecondRepository: Instantiable {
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
		0: first: First, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: viewModel: FirstChild, reading firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		2: repository: FirstRepository, reading sendableConfigurationTypeNames(): []
		3: repository: SecondRepository, reading sendableConfigurationTypeNames(): []
		worlds:
		Home: clean, own 4, shared 2, built whole 8
		Screen: clean, own 3, shared 2, built whole 6
		differences:
		""")
		#expect(report.differences == [])
	}

	/// `SafeDIToolNodeRecordsMockActorTests`’ wrapper fixture: `Root` builds the actor `Store`, which builds an instantiator,
	/// a lazy wrapper and an erased instantiator, and the actor `MockedStore`, built with its hand-written mock; `Root` and
	/// `Store` are mock roots.
	private static let actorBuildingEveryKindOfWrapper: [String: String] = [
		"Leaf.swift": """
		@Instantiable
		public final class Leaf: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"MockedStore.swift": """
		@Instantiable
		public actor MockedStore: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		        marker = "built"
		    }

		    public static func mock(leafBuilder: Instantiator<Leaf>) -> MockedStore {
		        MockedStore(marker: leafBuilder.instantiate().marker)
		    }

		    private init(marker: String) {
		        leafBuilder = Instantiator { Leaf() }
		        self.marker = marker
		    }

		    @Instantiated public let leafBuilder: Instantiator<Leaf>
		    public nonisolated let marker: String
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(store: Store, mockedStore: MockedStore) {
		        self.store = store
		        self.mockedStore = mockedStore
		    }

		    @Instantiated let store: Store
		    @Instantiated let mockedStore: MockedStore
		}
		""",
		"Service.swift": """
		public protocol Service {}

		public final class AnyService: Service {
		    public init(_ service: some Service) {
		        self.service = service
		    }

		    public let service: any Service
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
		"Store.swift": """
		@Instantiable(generateMock: true)
		public actor Store: Instantiable {
		    public init(workerBuilder: Instantiator<Worker>, lazyLeaf: LazilyInstantiated<Leaf>, serviceBuilder: ErasedInstantiator<(), AnyService>) {
		        self.workerBuilder = workerBuilder
		        self.lazyLeaf = lazyLeaf
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated public let workerBuilder: Instantiator<Worker>
		    @Instantiated public let lazyLeaf: LazilyInstantiated<Leaf>
		    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) public let serviceBuilder: ErasedInstantiator<(), AnyService>
		}
		""",
		"Worker.swift": """
		@Instantiable
		public final class Worker: Instantiable, Marked {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated public let leaf: Leaf
		    public var marker = "built"
		}
		""",
	]

	/// `Tile` is a frontier of each world, built by `Worker`, which a `@Sendable` function builds, and by `Frame`, which the
	/// shared graph builds: the world built whole lays out `Worker`'s function, whose child has two parents (approved mock
	/// difference 41), and so does the clean world, whose top graph asks `Tile`'s parents across the shared graph
	/// (`TypeFactsGraph.parentsAcrossSharedGraph`), so neither world falls back.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorldAsWorldBuiltWhole_whenSendableFunctionBuildsFrontierThatSharedDeclarationBuildsToo() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingWorkerAndPanel + [
					"""
					@Instantiable
					public struct Worker: Instantiable, Sendable {
					    public init(tile: Tile) {
					        self.tile = tile
					    }

					    @Instantiated let tile: Tile
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(frame: Frame) {
					        self.frame = frame
					    }

					    @Instantiated let frame: Frame
					}
					""",
					"""
					@Instantiable
					public struct Frame: Instantiable {
					    public init(tile: Tile) {
					        self.tile = tile
					    }

					    @Instantiated let tile: Tile
					}
					""",
					"""
					@Instantiable
					public struct Tile: Instantiable, Sendable {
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
		0: tile: Tile, reading sendableConfigurationTypeNames(): [Worker]
		1: frame: Frame, reading firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): [Worker], edgesConfigurationsLeaveOut(): []
		0: tile: Tile, reading sendableConfigurationTypeNames(): [Worker]
		worlds:
		AlphaScreen: clean, own 2, shared 2, built whole 5
		BetaScreen: clean, own 2, shared 2, built whole 5
		differences:
		""")
		#expect(report.cleanWorldsLoweredCount == 2)
		#expect(report.cleanWorldFallbackCount == 0)
	}

	/// `workerBuilder` is each root's own child, which the world keeps in its top graph, and a child of `Frame`, which the
	/// shared graph builds: the world built whole refuses its `@Sendable` function, built by two parents
	/// (`NodeRecords.mockSendableRefusals(of:in:)`), and so does the row of the shared variant beneath `frame`, which asks
	/// every parent the world reaches it through (`MockWorldParents`), so no world is decided clean.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_decidesNoWorldClean_whenRootsSendableBuilderIsBuiltBySharedDeclarationToo() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screensInstantiatingWorkerAndPanel + [
					"""
					@Instantiable
					public struct Worker: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(frame: Frame) {
					        self.frame = frame
					    }

					    @Instantiated let frame: Frame
					}
					""",
					"""
					@Instantiable
					public struct Frame: Instantiable {
					    public init(workerBuilder: SendableInstantiator<Worker>) {
					        self.workerBuilder = workerBuilder
					    }

					    @Instantiated let workerBuilder: SendableInstantiator<Worker>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: frame: Frame, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		worlds:
		AlphaScreen: built whole (recordsRefused), own 3, shared 0, built whole 3
		BetaScreen: built whole (recordsRefused), own 3, shared 0, built whole 3
		differences:
		""")
		#expect(report.cleanWorldsLoweredCount == 0)
	}

	/// Two mock roots that each instantiate `workerBuilder: SendableInstantiator<Worker>` and `panel: Panel`.
	private static let screensInstantiatingWorkerAndPanel = ["AlphaScreen", "BetaScreen"].map { name in
		"""
		@Instantiable(generateMock: true)
		public struct \(name): Instantiable {
		    public init(workerBuilder: SendableInstantiator<Worker>, panel: Panel) {
		        self.workerBuilder = workerBuilder
		        self.panel = panel
		    }

		    @Instantiated let workerBuilder: SendableInstantiator<Worker>
		    @Instantiated let panel: Panel
		}
		"""
	}

	/// `rootCount` mock roots `Screen<i>`, each instantiating `Shared`, which receives a `Log` only if available and
	/// instantiates a chain of `chainLength` declarations, `Chain0` to `Chain<chainLength - 1>`, whose `Chain1` requires an
	/// `Instantiator<Log>`: no one declaration provides both, so every mock passes `Shared` `nil` for `log` wherever
	/// `Shared` is built (`TypeFactsMockRootPins`), and the chain is shared by every world.
	private static func pinFixture(rootCount: Int, chainLength: Int) -> [String] {
		var fixture = (0..<rootCount).map { root in
			seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let shared: Shared"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		}
		fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let chain0: Chain0", "@Received(onlyIfAvailable: true) let log: Log?"]))
		for link in 0..<chainLength {
			var declarations = [String]()
			if link + 1 < chainLength {
				declarations.append("@Instantiated let chain\(link + 1): Chain\(link + 1)")
			}
			if link == 1 {
				declarations.append("@Received let log: Instantiator<Log>")
			}
			fixture.append(seamFixtureType(named: "Chain\(link)", isFinalClass: true, declarations: declarations))
		}
		fixture.append(seamFixtureType(named: "Log", declarations: []))
		return fixture
	}

	/// `section` is shared, and the world of `AlphaScreen` reaches it beneath `left`, which declares `theme: Theme`, and
	/// beneath `right`, which declares `theme: Palette`. `section` declares `theme` itself, so no read beneath it reads
	/// either declaration: the world built whole passes both calls one variant of `section`, and so does the clean world,
	/// whose rows `theme`, `section` and `label` are shared with `BetaScreen`'s world, with no difference from the world
	/// built whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutCleanWorld_whenCallsAnswerLabelApartAtSharedDeclarationThatDoesNotReadIt() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct AlphaScreen: Instantiable {
				    public init(left: LeftPanel, right: RightPanel) {
				        self.left = left
				        self.right = right
				    }

				    @Instantiated let left: LeftPanel
				    @Instantiated let right: RightPanel
				}

				@Instantiable(generateMock: true)
				public struct BetaScreen: Instantiable {
				    public init(section: Section) {
				        self.section = section
				    }

				    @Instantiated let section: Section
				}

				@Instantiable
				public struct LeftPanel: Instantiable {
				    public init(theme: Theme, section: Section) {
				        self.theme = theme
				        self.section = section
				    }

				    @Instantiated let theme: Theme
				    @Instantiated let section: Section
				}

				@Instantiable
				public struct RightPanel: Instantiable {
				    public init(theme: Palette, section: Section) {
				        self.theme = theme
				        self.section = section
				    }

				    @Instantiated let theme: Palette
				    @Instantiated let section: Section
				}

				@Instantiable
				public struct Section: Instantiable {
				    public init(theme: Theme, label: Label) {
				        self.theme = theme
				        self.label = label
				    }

				    @Instantiated let theme: Theme
				    @Instantiated let label: Label
				}

				@Instantiable
				public struct Label: Instantiable {
				    public init(theme: Theme?) {
				        self.theme = theme
				    }

				    @Received(onlyIfAvailable: true) let theme: Theme?
				}

				@Instantiable
				public struct Theme: Instantiable {
				    public init() {}
				}

				@Instantiable
				public struct Palette: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: theme: Theme, reading sendableConfigurationTypeNames(): []
		1: section: Section, reading firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		2: label: Label, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], answersAbove(d2 theme: Theme?): [value theme: Theme], sendableConfigurationTypeNames(): []
		3: theme: Palette, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: clean, own 2, shared 3, built whole 6
		BetaScreen: clean, own 1, shared 2, built whole 3
		differences:
		""")
		#expect(report.differences == [])
	}

	/// `AlphaScreen`'s mock promotes `panel` and the `theme` it receives, so `panel` and `frame` are in the world's top
	/// graph, and `Panel`'s own world shares `frame`'s `theme`: `frame` builds `theme`, a top declaration the shared
	/// `frame` builds too. `panel` renames `theme` only if available, so the world follows the label: through the top
	/// `frame`'s call, `theme` sees the promoted `theme` above `frame` (hidden by itself), and through the shared one it sees
	/// none. The world built whole folds both calls into one variant and refuses it first, so the world is built whole
	/// (`recordsRefused`) before the pre-pass's own reasons are asked.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWorldWhole_whenCallsOfTopDeclarationSharedOneBuildsAnswerRenamedLabelApart() async throws {
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Screens.swift": """
				@Instantiable(generateMock: true)
				public struct AlphaScreen: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Received let panel: Panel
				}

				@Instantiable(generateMock: true)
				public struct Panel: Instantiable {
				    public init(frame: Frame, style: Theme?, theme: Theme) {
				        self.frame = frame
				        self.style = style
				        self.theme = theme
				    }

				    @Instantiated let frame: Frame
				    @Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self, onlyIfAvailable: true) let style: Theme?
				    @Received let theme: Theme
				}

				@Instantiable
				public struct Frame: Instantiable {
				    public init(theme: Theme) {
				        self.theme = theme
				    }

				    @Instantiated let theme: Theme
				}

				@Instantiable
				public struct Theme: Instantiable {
				    public init() {}
				}
				"""],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.printed == """
		rows:
		0: frame: Frame, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: theme: Theme, reading sendableConfigurationTypeNames(): []
		worlds:
		AlphaScreen: built whole (recordsRefused), own 4, shared 0, built whole 4
		Panel: clean, own 3, shared 0, built whole 3
		differences:
		""")
		#expect(report.differences == [])
	}

	/// One label: `leafBuilder` is a row that `panel` reaches and that the row `card`, beneath `frameBuilder`, reaches too.
	/// `Frame` calls `cardBuilder` at its frontier and `Root` calls `leafBuilder` beneath it, so the module's pass of rows
	/// lays `leafBuilder` out beneath `cardBuilder` alone, and the clean world shares one function for both calls, as the
	/// world built whole does: no difference. Before a row beneath another input of the pass was dropped as an input of its
	/// own, the pass laid `leafBuilder` out a second time and the clean world copied it for its second call (approved
	/// difference 43), under one order of the worlds only.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesRowFunctionForSecondCall_whenTwoCallsOfRowShareOneLabel() async throws {
		let (report, approvedEntries) = try await rowCopyApprovals(fixture: """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(session: Session, panel: Panel, frameBuilder: Instantiator<Frame>) {
		        self.session = session
		        self.panel = panel
		        self.frameBuilder = frameBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let panel: Panel
		    @Instantiated let frameBuilder: Instantiator<Frame>
		}

		@Instantiable(generateMock: true)
		public struct Frame: Instantiable {
		    public init(cardBuilder: Instantiator<Card>) {
		        self.cardBuilder = cardBuilder
		    }

		    @Instantiated let cardBuilder: Instantiator<Card>
		}

		@Instantiable
		public struct Panel: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let leafBuilder: Instantiator<Leaf>
		}

		@Instantiable
		public struct Card: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let leafBuilder: Instantiator<Leaf>
		}

		@Instantiable
		public struct Leaf: Instantiable {
		    public init(session: Session) {
		        self.session = session
		    }

		    @Received let session: Session
		}

		@Instantiable
		public struct Session: Instantiable {
		    public init() {}
		}
		""")
		#expect(report.printed == """
		rows:
		0: leafBuilder: Instantiator<Leaf>, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): []
		1: cardBuilder: Instantiator<Card>, reading isSentToActor(d1): false, firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		worlds:
		Frame: clean, own 2, shared 1, built whole 3
		Root: clean, own 3, shared 2, built whole 5
		differences:
		""")
		#expect(approvedEntries == [])
	}

	/// Two labels: `panelLeafBuilder` and `cardLeafBuilder` are rows of one type, which the clean world builds with the
	/// first label's function, as the world built whole does: no difference and no approval. Before the seam line's row
	/// layout, the clean world declared a function for each label, a copy approved difference 43 approved here. `Leaf`
	/// forwards a value, as the rows of seed 1544 do.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesOneRowFunction_whenRowsOfOneTypeAreDeclaredUnderTwoLabels() async throws {
		let (report, approvedEntries) = try await rowCopyApprovals(fixture: """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(session: Session, panel: Panel) {
		        self.session = session
		        self.panel = panel
		    }

		    @Instantiated let session: Session
		    @Instantiated let panel: Panel
		}

		@Instantiable
		public struct Panel: Instantiable {
		    public init(frameBuilder: Instantiator<Frame>, cardLeafBuilder: Instantiator<Leaf>) {
		        self.frameBuilder = frameBuilder
		        self.cardLeafBuilder = cardLeafBuilder
		    }

		    @Instantiated let frameBuilder: Instantiator<Frame>
		    @Instantiated let cardLeafBuilder: Instantiator<Leaf>
		}

		@Instantiable(generateMock: true)
		public struct Frame: Instantiable {
		    public init(panelLeafBuilder: Instantiator<Leaf>) {
		        self.panelLeafBuilder = panelLeafBuilder
		    }

		    @Instantiated let panelLeafBuilder: Instantiator<Leaf>
		}

		@Instantiable
		public struct Leaf: Instantiable {
		    public init(name: String, session: Session) {
		        self.name = name
		        self.session = session
		    }

		    @Forwarded let name: String
		    @Received let session: Session
		}

		@Instantiable
		public struct Session: Instantiable {
		    public init() {}
		}
		""")
		#expect(report.printed == """
		rows:
		0: frameBuilder: Instantiator<Frame>, reading firstParentCapturesOverridesLocal(d0): false, sendableConfigurationTypeNames(): [], edgesConfigurationsLeaveOut(): []
		1: panelLeafBuilder: Instantiator<Leaf>, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], isSentToActor(d1): false, firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): []
		2: cardLeafBuilder: Instantiator<Leaf>, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], firstParentCapturesOverridesLocal(d2): false, sendableConfigurationTypeNames(): []
		worlds:
		Frame: clean, own 2, shared 0, built whole 2
		Root: clean, own 2, shared 2, built whole 5
		differences:
		""")
		#expect(approvedEntries == [])
	}

	/// `Store`'s frontier row `shelf` calls the row `frameBuilder` beneath it, which the other mocked type calls at its own
	/// frontier. The worlds are ordered by their mocked types' names, so `Gallery` comes before `Store` and `Window` after
	/// it, while the files, and so the source order, stay the same. The module's pass of rows lays out `frameBuilder`
	/// beneath `shelf` alone either way, so `Store`'s clean world shares one function for both labels of `Leaf` under both
	/// namings, never a copy under one naming and a shared function under the other (seed 1544's shape).
	@Test(arguments: ["Gallery", "Window"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRowsAlike_whenWorldsOrderedEitherWayCallRowAndRowBeneathIt(otherMockedType: String) async throws {
		let output = try await Self.bindingSharingSwitches(sharesMockWorlds: true) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Store.swift": """
					@Instantiable(generateMock: true)
					public struct Store: Instantiable {
					    public init(session: Session, shelf: Shelf) {
					        self.session = session
					        self.shelf = shelf
					    }

					    @Instantiated let session: Session
					    @Instantiated let shelf: Shelf
					}
					""",
					"Other.swift": """
					@Instantiable(generateMock: true)
					public struct \(otherMockedType): Instantiable {
					    public init(session: Session, frameBuilder: Instantiator<Frame>) {
					        self.session = session
					        self.frameBuilder = frameBuilder
					    }

					    @Instantiated let session: Session
					    @Instantiated let frameBuilder: Instantiator<Frame>
					}
					""",
					"Parts.swift": """
					@Instantiable
					public struct Shelf: Instantiable {
					    public init(frameBuilder: Instantiator<Frame>, cardLeafBuilder: Instantiator<Leaf>) {
					        self.frameBuilder = frameBuilder
					        self.cardLeafBuilder = cardLeafBuilder
					    }

					    @Instantiated let frameBuilder: Instantiator<Frame>
					    @Instantiated let cardLeafBuilder: Instantiator<Leaf>
					}

					@Instantiable
					public struct Frame: Instantiable {
					    public init(panelLeafBuilder: Instantiator<Leaf>) {
					        self.panelLeafBuilder = panelLeafBuilder
					    }

					    @Instantiated let panelLeafBuilder: Instantiator<Leaf>
					}

					@Instantiable
					public struct Leaf: Instantiable {
					    public init(name: String, session: Session) {
					        self.name = name
					        self.session = session
					    }

					    @Forwarded let name: String
					    @Received let session: Session
					}

					@Instantiable
					public struct Session: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.mockFiles["Store+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            shelf: Shelf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                shelf: shelf
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var shelf: Shelf.SafeDIMockConfiguration { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                shelf: Shelf.SafeDIMockConfiguration
		            ) {
		                self.session = session
		                self.shelf = shelf
		            }

		            let session: (() -> Session)?
		            let shelf: Shelf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_frameBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panelLeafBuilder = Instantiator<Leaf> {
		                __safeDI_panelLeafBuilder(name: $0, safeDIOverrides: safeDIOverrides.panelLeafBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panelLeafBuilder) } else { Frame(panelLeafBuilder: panelLeafBuilder) }
		        }
		        func __safeDI_panelLeafBuilder(name: String, safeDIOverrides: ((String, Session) -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(name, session) } else { Leaf(name: name, session: session) }
		        }
		        func __safeDI_shelf(safeDIOverrides: Shelf.SafeDIMockConfiguration) -> Shelf {
		            let frameBuilder = Instantiator<Frame> {
		                __safeDI_frameBuilder(safeDIOverrides: safeDIOverrides.frameBuilder)
		            }
		            let cardLeafBuilder = Instantiator<Leaf> {
		                __safeDI_panelLeafBuilder(name: $0, safeDIOverrides: safeDIOverrides.cardLeafBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frameBuilder, cardLeafBuilder) } else { Shelf(frameBuilder: frameBuilder, cardLeafBuilder: cardLeafBuilder) }
		        }
		        let shelf: Shelf = __safeDI_shelf(safeDIOverrides: safeDIOverrides.shelf)
		        return Store(session: session, shelf: shelf)
		    }
		}
		#endif
		""")
	}

	/// A row only a `@Sendable` builder function calls: `r0`, beneath `m0Builder`, a `SendableInstantiator` of `P0`, which
	/// `M0`'s own mock and `P3` build by value. `P0`'s world is clean: its row of `r0` logs the answers beneath the
	/// `@Sendable` node (`hasParentBuiltInSendableFunction`, `firstParentCapturesOverridesLocal`, and the path it hands
	/// `r0`, from `__safeDI_m0Builder__overrides`), so it is apart from the row of `r0` the worlds that build `M0` by value
	/// take, and every file is the file generated with sharing off, with no approved difference. Shrunk from seed 1010 of
	/// the base corpus, which `sendableFunctionBuildsSharedSubtree` built whole before rows logged those answers.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesFilesOfSharingOff_whenOnlyASendableBuilderFunctionCallsARowOtherWorldsBuildByValue() async throws {
		let (report, approvedEntries) = try await rowCopyApprovals(fixture: """
		public protocol Q0: Sendable {}

		@Instantiable
		public final class X0: Instantiable, Q0 {
		    public init() {}
		}

		@Instantiable(generateMock: true)
		public final class R0: Instantiable, Sendable {
		    public init(r0x0: X0) {
		        self.r0x0 = r0x0
		    }

		    @Received(fulfilledByDependencyNamed: "x0", ofType: X0.self) let r0x0: X0
		}

		@Instantiable(generateMock: true)
		public final class M0: Instantiable, @unchecked Sendable {
		    public init(r0: LazilyInstantiated<R0>) {
		        self.r0 = r0
		    }

		    @Instantiated let r0: LazilyInstantiated<R0>
		}

		@Instantiable(generateMock: true)
		public final class P0: Instantiable, Sendable {
		    public init(x0: X0, m0Builder: SendableInstantiator<M0>) {
		        self.x0 = x0
		        self.m0Builder = m0Builder
		    }

		    @Instantiated let x0: X0
		    @Instantiated let m0Builder: SendableInstantiator<M0>
		}

		@Instantiable(generateMock: true)
		public final class P3: Instantiable, Sendable {
		    public init(m0: M0, x0: X0) {
		        self.m0 = m0
		        self.x0 = x0
		    }

		    @Instantiated let m0: M0
		    @Instantiated let x0: X0
		}
		""")
		#expect(report.printed == """
		rows:
		0: r0x0: X0, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): []
		1: r0: LazilyInstantiated<R0>, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], isSentToActor(d1): false, hasParentBuiltInSendableFunction(d1): true, hasExactlyOneParent(d1): true, firstParentCapturesOverridesLocal(d1): true, sendableConfigurationTypeNames(): [M0], overridesHandedToChildren(d1): __safeDI_m0Builder__overrides: M0.SafeDIMockConfiguration.r0
		0: r0x0: X0, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): []
		1: r0: LazilyInstantiated<R0>, reading namesBoundAgain(): [], wrapperBindingNames(): [], labelsOfUncoveredParametersNamedApart(): [], isSentToActor(d1): false, hasParentBuiltInSendableFunction(d1): false, firstParentCapturesOverridesLocal(d1): false, sendableConfigurationTypeNames(): [M0]
		worlds:
		M0: clean, own 2, shared 1, built whole 3
		P0: clean, own 2, shared 1, built whole 4
		P3: clean, own 2, shared 1, built whole 4
		R0: clean, own 2, shared 0, built whole 2
		differences:
		""")
		#expect(approvedEntries == [])
	}

	/// Generates `fixture` with sharing on and off, approving entry 43 where the files are compared, and returns the
	/// sharing report and the entries the check of node records approves for each report that holds a difference.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func rowCopyApprovals(fixture: String) async throws -> (report: MockWorldSharingReport, approvedEntries: [[Int]]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let report = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await Self.sharingReport(filesToDelete: &filesToDelete, approvingRowCopies: true) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [],
					swiftFileContentByFilePath: ["Screens.swift": fixture],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		continuation.finish()
		var approvedEntries = [[Int]]()
		for await nodeRecordsReport in stream where !nodeRecordsReport.differences.isEmpty {
			approvedEntries.append(NodeRecordsChecks.outcome(of: nodeRecordsReport).approvedEntries)
		}
		return (report, approvedEntries)
	}

	/// What naming the mock roots of `chainOfSharedLinks(k:)` costs, with mock roots laid out from their records and sharing
	/// on: the declarations of every facts graph built (a run with no observer but the work's, so no oracle builds a graph),
	/// and, from the sharing report of a second run, the worlds built whole for the roots' names, the declarations the top
	/// graphs' tree names visit, and the shared declarations the names and the imports read beneath the frontiers.
	struct ChainNamingWork: CustomStringConvertible {
		var graphDeclarationsBuilt = 0
		var worldsBuiltWholeForNames = 0
		var topGraphDeclarationsVisitedForNames = 0
		var sharedDeclarationsReadForNames = 0
		var sharedDeclarationsVisitedForImports = 0
		var roundsAdded = 0
		var sharedOutcomeVariants = 0
		var roundsAddedOnePerWorld = 0
		var sharedOutcomeVariantsOnePerWorld = 0

		var description: String {
			"graphs \(graphDeclarationsBuilt), whole \(worldsBuiltWholeForNames), top visits \(topGraphDeclarationsVisitedForNames), shared reads \(sharedDeclarationsReadForNames), imports \(sharedDeclarationsVisitedForImports), rounds \(roundsAdded), outcomes \(sharedOutcomeVariants), rounds one per world \(roundsAddedOnePerWorld), outcomes one per world \(sharedOutcomeVariantsOnePerWorld)"
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func chainNamingWork(k: Int) async throws -> ChainNamingWork {
		var work = ChainNamingWork()
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolTest(swiftFileContent: Self.chainOfSharedLinks(k: k), buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
				}
			}
		}
		continuation.finish()
		for await counted in stream {
			if counted.step == .buildingTypeFactsGraphs {
				work.graphDeclarationsBuilt += counted.elementCount
			} else if counted.step == .addingRoundToSharedGraph {
				work.roundsAdded += 1
			} else if counted.step == .findingSharedGraphOutcomes {
				work.sharedOutcomeVariants += counted.elementCount
			}
		}
		// The table's observer adds the rounds' oracle, whose graph adds one world per round, beside generation's.
		let (oracleStream, oracleContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockWorldsTableObservation.$observer.withValue(TaskLocalFunction { _ in }) {
					try await GenerationWork.$observer.withValue(TaskLocalFunction { oracleContinuation.yield($0) }) {
						_ = try await executeSafeDIToolTest(swiftFileContent: Self.chainOfSharedLinks(k: k), buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
					}
				}
			}
		}
		oracleContinuation.finish()
		for await counted in oracleStream {
			if counted.step == .addingRoundToSharedGraph {
				work.roundsAddedOnePerWorld += 1
			} else if counted.step == .findingSharedGraphOutcomes {
				work.sharedOutcomeVariantsOnePerWorld += counted.elementCount
			}
		}
		// That run also builds generation's graph and the table's own, each of one round as the first run's is.
		work.roundsAddedOnePerWorld -= 2 * work.roundsAdded
		work.sharedOutcomeVariantsOnePerWorld -= 2 * work.sharedOutcomeVariants
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.chainOfSharedLinks(k: k), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		work.worldsBuiltWholeForNames = report.worldsBuiltWholeForNames
		work.topGraphDeclarationsVisitedForNames = report.topGraphDeclarationsVisitedForNames
		work.sharedDeclarationsReadForNames = report.sharedDeclarationsReadForNames
		work.sharedDeclarationsVisitedForImports = report.sharedDeclarationsVisitedForImports
		return work
	}

	/// The work each of `steps` counts generating the mocks of `swiftFileContent` with mock roots laid out from their
	/// records and sharing on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func work(of steps: Set<GenerationWork.Step>, swiftFileContent: [String]) async throws -> [GenerationWork.Step: Int] {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolTest(swiftFileContent: swiftFileContent, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
				}
			}
		}
		continuation.finish()
		var work = [GenerationWork.Step: Int]()
		for await counted in stream where steps.contains(counted.step) {
			work[counted.step, default: 0] += counted.elementCount
		}
		return work
	}

	/// The slots of columns by variant the mock worlds' rows' making writes (`GenerationWork.Step.writingMockWorldsRowColumns`),
	/// generating the mocks of `swiftFileContent` with mock roots laid out from their records and sharing on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func rowColumnSlotsWritten(swiftFileContent: [String]) async throws -> Int {
		try await work(by: .writingMockWorldsRowColumns, swiftFileContent: swiftFileContent)
	}

	/// The work `step` counts generating the mocks of `swiftFileContent` with mock roots laid out from their records and
	/// sharing on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func work(by step: GenerationWork.Step, swiftFileContent: [String]) async throws -> Int {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolTest(swiftFileContent: swiftFileContent, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
				}
			}
		}
		continuation.finish()
		var elementCount = 0
		for await counted in stream where counted.step == step {
			elementCount += counted.elementCount
		}
		return elementCount
	}

	/// Two mock roots that build `shell: Shell`, which builds the shared frontier `panel: Panel`, which builds `card: Card`,
	/// which instantiates only if available `ticket: Ticket?`, which nothing fulfills. `BetaScreen` forwards a
	/// `ticket: String`, so its mock names the override of `ticket` apart, where `AlphaScreen`'s binds it under its label.
	private static let unavailableDependencyTwoLevelsUnderFrontier = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(shell: Shell) {
		        self.shell = shell
		    }

		    @Instantiated let shell: Shell
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(ticket: String, shell: Shell) {
		        self.ticket = ticket
		        self.shell = shell
		    }

		    @Forwarded let ticket: String
		    @Instantiated let shell: Shell
		}
		""",
		"""
		@Instantiable
		public struct Shell: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}
		""",
		"""
		@Instantiable
		public struct Panel: Instantiable {
		    public init(card: Card) {
		        self.card = card
		    }

		    @Instantiated let card: Card
		}
		""",
		"""
		@Instantiable
		public struct Card: Instantiable {
		    public init(ticket: Ticket?) {
		        self.ticket = ticket
		    }

		    @Instantiated(onlyIfAvailable: true) let ticket: Ticket?
		}
		""",
		"""
		public struct Ticket {}
		""",
	]

	/// `k` mock roots, `Screen0` to `Screen<k-1>`, each but the last building the next, `screen<i+1>: Screen<i+1>`, and
	/// each a leaf of its own, `leaf<i>: Leaf<i>`.
	private static func nestedMockRoots(k: Int) -> [String] {
		var fixture = (0..<k).map { root in
			seamFixtureType(named: "Screen\(root)", declarations: root < k - 1 ? ["@Instantiated let screen\(root + 1): Screen\(root + 1)", "@Instantiated let leaf\(root): Leaf\(root)"] : ["@Instantiated let leaf\(root): Leaf\(root)"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		}
		fixture += (0..<k).map { seamFixtureType(named: "Leaf\($0)", declarations: []) }
		return fixture
	}

	/// `k` mock roots, `Screen0` to `Screen<k-1>`, in pairs: the two roots of pair `j` each build `hub: Hub<j>`, whose
	/// chain, `Link<j>` then `Tail<j>`, the pair's two worlds share and no other world reaches.
	private static func pairsSharingChains(k: Int) -> [String] {
		var fixture = (0..<k).map { root in
			seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let hub: Hub\(root / 2)"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		}
		for pair in 0..<(k / 2) {
			fixture.append(seamFixtureType(named: "Hub\(pair)", declarations: ["@Instantiated let link: Link\(pair)"]))
			fixture.append(seamFixtureType(named: "Link\(pair)", declarations: ["@Instantiated let tail: Tail\(pair)"]))
			fixture.append(seamFixtureType(named: "Tail\(pair)", declarations: []))
		}
		return fixture
	}

	/// `k` mock roots, `Screen0` to `Screen<k-1>`, each building `shared: Shared`, whose chain of `k` links, `Link1` to
	/// `Link<k>`, every world shares.
	/// `AlphaScreen` and `BetaScreen` each build `shell`, which builds `panel`, which builds `card`, which instantiates
	/// `ticket: Ticket?` only if available, which nothing fulfills; `BetaScreen` forwards a `ticket` of its own, so its
	/// mock names the override apart and the two worlds take two rows of `ticket`, `card` and `panel` each.
	private static let twoRootsNamingUnavailableDependencyOtherwise = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(shell: Shell) {
		        self.shell = shell
		    }

		    @Instantiated let shell: Shell
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(ticket: String, shell: Shell) {
		        self.ticket = ticket
		        self.shell = shell
		    }

		    @Forwarded let ticket: String
		    @Instantiated let shell: Shell
		}
		""",
		"""
		@Instantiable
		public struct Shell: Instantiable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated let panel: Panel
		}
		""",
		"""
		@Instantiable
		public struct Panel: Instantiable {
		    public init(card: Card) {
		        self.card = card
		    }

		    @Instantiated let card: Card
		}
		""",
		"""
		@Instantiable
		public struct Card: Instantiable {
		    public init(ticket: Ticket?) {
		        self.ticket = ticket
		    }

		    @Instantiated(onlyIfAvailable: true) let ticket: Ticket?
		}
		""",
		"""
		public struct Ticket {}
		""",
	]

	/// `chainOfSharedLinks(k:)` with each root building `shared` in a `@Sendable` function of its own
	/// (`SendableInstantiator<Shared>`), so `link1`, each world's frontier, is a child of that function and every link beneath
	/// it is beneath such a child.
	private static func chainOfSharedLinksBuiltInSendableFunction(k: Int) -> [String] {
		var fixture = (0..<k).map { root in
			seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let sharedBuilder: SendableInstantiator<Shared>"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		}
		fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let link1: Link1"], conformances: ", Sendable"))
		for link in 1...k {
			fixture.append(seamFixtureType(named: "Link\(link)", declarations: link < k ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : [], conformances: ", Sendable"))
		}
		return fixture
	}

	private static func chainOfSharedLinks(k: Int) -> [String] {
		var fixture = (0..<k).map { root in
			seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let shared: Shared"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		}
		fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let link1: Link1"]))
		for link in 1...k {
			fixture.append(seamFixtureType(named: "Link\(link)", declarations: link < k ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []))
		}
		return fixture
	}

	/// The work the mock worlds' pre-pass counts folding the pin columns and finding each world's pins, generating the
	/// mocks of `pinFixture(rootCount:chainLength:)` with mock roots laid out from their records and sharing on, where a test
	/// observes the sharing: only its report finds the pins (`MockWorldsSharing.pinsByWorld()`).
	private mutating func pinWork(rootCount: Int, chainLength: Int, observesSharing: Bool = true) async throws -> (foldingColumns: Int, findingPins: Int) {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await Self.bindingSharingSwitches(sharesMockWorlds: true) {
			try await MockWorldSharingObservation.$observer.withValue(observesSharing ? TaskLocalFunction { _ in } : nil) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					_ = try await executeSafeDIToolTest(swiftFileContent: Self.pinFixture(rootCount: rootCount, chainLength: chainLength), buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
				}
			}
		}
		continuation.finish()
		var work = (foldingColumns: 0, findingPins: 0)
		for await counted in stream {
			if counted.step == .foldingMockRootPinColumns {
				work.foldingColumns += counted.elementCount
			} else if counted.step == .findingMockRootPins {
				work.findingPins += counted.elementCount
			}
		}
		return work
	}

	/// Lays out mock roots from their records and binds `sharesMockWorlds` around `body`. Swift 6.2.4's release builds on
	/// Linux abort in `swift_task_dealloc` ("freed pointer was not the last allocation") when nested async `withValue`
	/// calls are inlined into a test's frame (verify.yml run 46293603730, in the rows suite, which nests as this suite
	/// does), so they stay out of line and unoptimized here, as the graph fuzzer's long run binds its switches.
	@inline(never) @_optimize(none)
	private static func bindingSharingSwitches<Output>(sharesMockWorlds: Bool, _ body: () async throws -> Output) async throws -> Output {
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
				try await body()
			}
		}
	}

	/// `AlphaScreen` and `BetaScreen`, each building `panel`, which builds `panelBuilds`, a property of `Clock`;
	/// `BetaScreen` also builds `holder`, which builds `holderBuilds`, where it is given; and where `entryHasPublicMock`,
	/// `Entry`, whose public mock builds `panel` too.
	private static func screensReachingClock(panelBuilds: (label: String, type: String), holderBuilds: (label: String, type: String)? = nil, entryHasPublicMock: Bool = false) -> [String] {
		var files = [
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
			@Instantiable
			public struct Panel: Instantiable {
			    public init(\(panelBuilds.label): \(panelBuilds.type)) {
			        self.\(panelBuilds.label) = \(panelBuilds.label)
			    }

			    @Instantiated let \(panelBuilds.label): \(panelBuilds.type)
			}
			""",
			"""
			@Instantiable
			public struct Clock: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		if let holderBuilds {
			files += [
				"""
				@Instantiable(generateMock: true)
				public struct BetaScreen: Instantiable {
				    public init(panel: Panel, holder: Holder) {
				        self.panel = panel
				        self.holder = holder
				    }

				    @Instantiated let panel: Panel
				    @Instantiated let holder: Holder
				}
				""",
				"""
				@Instantiable
				public struct Holder: Instantiable {
				    public init(\(holderBuilds.label): \(holderBuilds.type)) {
				        self.\(holderBuilds.label) = \(holderBuilds.label)
				    }

				    @Instantiated let \(holderBuilds.label): \(holderBuilds.type)
				}
				""",
			]
		} else {
			files.append(
				"""
				@Instantiable(generateMock: true)
				public struct BetaScreen: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated let panel: Panel
				}
				""",
			)
		}
		if entryHasPublicMock {
			files.append(
				"""
				@Instantiable(generateMock: .public)
				public struct Entry: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated let panel: Panel
				}
				""",
			)
		}
		return files
	}

	/// `AlphaScreen` and `BetaScreen`, each building `x: Clock` and `panel`, whose `section` builds `holder`, which builds `x`
	/// again as a `LazilyInstantiated<Clock>`: twins on either side of what would be each world's frontier, `panel`.
	private static let screensBuildingClockBesidePanelWhoseHolderBuildsItLazily = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(x: Clock, panel: Panel) {
		        self.x = x
		        self.panel = panel
		    }

		    @Instantiated let x: Clock
		    @Instantiated let panel: Panel
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(x: Clock, panel: Panel) {
		        self.x = x
		        self.panel = panel
		    }

		    @Instantiated let x: Clock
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

	/// The one sharing report the module's mock generation hands the observer while `body` runs, with mock roots laid out
	/// from their records and sharing on. `body` runs again with sharing off, and every file it generates must be the
	/// same bytes with sharing on: a root whose world the pre-pass decides clean is laid out from its top graph and its
	/// rows, and builds no world whole but the oracle's.
	private static func sharingReport(
		filesToDelete: inout [URL],
		approvingRowCopies: Bool = false,
		_ body: (inout [URL]) async throws -> some GeneratedFilesByName,
	) async throws -> MockWorldSharingReport {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldSharingReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let sharedOutput = try await bindingSharingSwitches(sharesMockWorlds: true) {
			try await MockWorldSharingObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [MockWorldSharingReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.count <= 1, "The module’s mock generation handed the sharing observer \(reports.count) reports")
		let report = try #require(reports.first, "The mock worlds’ pre-pass never called the sharing observer")
		// Every clean world's configuration records, made from the rows' entries, are those of the world built whole.
		#expect(report.configurationDifferences == [])
		// The module expands each configuration entry its lowering made once into its roots' records.
		#expect(report.configurationEntriesExpandedCount == report.moduleConfigurationEntryCount)
		// Every root laid out from its clean world is one the report finds clean, and no clean root's lowering builds its
		// world whole. A world the pre-pass decides clean whose clean records refuse it falls back to its world built whole,
		// which the report finds refused too, or whose clean records it finds refused; a root that keeps its tree is lowered
		// from its tree whatever the report finds.
		#expect(report.cleanWorldsLoweredCount <= report.worlds.count { $0.builtWholeReason == nil })
		#expect(report.worldsBuiltWholeForCleanRootsCount == 0)
		let unsharedOutput = try await bindingSharingSwitches(sharesMockWorlds: false) {
			try await body(&filesMade)
		}
		let sharedFiles = try #require(sharedOutput.generatedFilesByName)
		let unsharedFiles = try #require(unsharedOutput.generatedFilesByName)
		#expect(sharedFiles.keys.sorted() == unsharedFiles.keys.sorted())
		for (name, unsharedFile) in unsharedFiles.sorted(by: { $0.key < $1.key }) {
			// Where the test approves entry 43, a file generated with sharing on may hold copies of a row's function that the
			// world built whole shares, and must be the file generated with sharing off once they are removed.
			let sharedFile = approvingRowCopies ? sharedFiles[name].map { RowCopyRewrite.rewritten($0, treeText: unsharedFile) ?? $0 } : sharedFiles[name]
			#expect(sharedFile == unsharedFile, "\(name) is generated otherwise with sharing on")
		}
		return report
	}

	struct ImportsWork: CustomStringConvertible {
		var rootVisits = 0
		var rowsVisited = 0
		var hostedVisits = 0

		var description: String {
			"root visits \(rootVisits), rows \(rowsVisited), hosted \(hostedVisits)"
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_collectsImportsOfEachRootFromItsOwnLevel_whenEachOfKRootsCallsHomeOfSharedChainOfKLinks() async throws {
		for k in [4, 8, 16] {
			let work = try await importsWork(of: Self.chainOfSharedLinks(k: k))
			// Each world calls `Link1`'s home, so each root's imports visit its top graph alone (its root, `shared` and the
			// frontier `link1`) and no row; each link's home, hosted once, visits its own row, and `Link<k-1>`'s also
			// `Link<k>`'s, which has no home: once per module.
			#expect(work.description == "root visits \(3 * k), rows \(0), hosted \(k)", "k = \(k)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_collectsImportsOfEachRootFromItsOwnLevel_whenOneRootReachesChainNoOtherWorldReaches() async throws {
		for k in [4, 8, 16] {
			var fixture = Self.chainOfSharedLinks(k: k)
			fixture.append(seamFixtureType(named: "Solo", declarations: ["@Instantiated let soloShared: SoloShared"]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"))
			fixture.append(seamFixtureType(named: "SoloShared", declarations: ["@Instantiated let soloLink1: SoloLink1"]))
			for link in 1...k {
				fixture.append(seamFixtureType(named: "SoloLink\(link)", declarations: link < k ? ["@Instantiated let soloLink\(link + 1): SoloLink\(link + 1)"] : []))
			}
			let work = try await importsWork(of: fixture)
			// `Solo` alone reaches its chain, whose homes it hosts: its imports visit its top graph, three declarations like
			// each other root's, and the homes of both chains visit each link once.
			#expect(work.description == "root visits \(3 * (k + 1)), rows \(0), hosted \(2 * k)", "k = \(k)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_collectsImportsOfRowsEachRootSpells_whenRenameBeneathSharedRowKeepsItInEveryWorld() async throws {
		for k in [4, 8, 16] {
			var fixture = (0..<k).map { root in
				seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let shared: Shared"])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
			}
			fixture.append(seamFixtureType(named: "Token", declarations: []))
			fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let link1: Link1"]))
			fixture.append(seamFixtureType(named: "Link1", declarations: ["@Instantiated let token: Token", "@Instantiated let middle: Middle"]))
			fixture.append(seamFixtureType(named: "Middle", declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self) let renamedToken: Token"#, "@Instantiated let link2: Link2"]))
			for link in 2...k {
				fixture.append(seamFixtureType(named: "Link\(link)", declarations: link < k ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []))
			}
			let work = try await importsWork(of: fixture)
			// `Middle` calls a rename, so no home stands for it or for `Link1`, which calls it: every world spells the rows
			// of `link1`, `token`, `middle` and the rename, and calls `Link2`'s home: each root's imports visit its top graph (its root, `shared` and the frontier
			// `link1`) and those four rows, the same at every chain length; the homes of `Link2` to `Link<k-1>` visit each
			// link once.
			#expect(work.description == "root visits \(7 * k), rows \(4 * k), hosted \(k - 1)", "k = \(k)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_addsOnlyLaidOutWorldsToSharedGraph_whenEachOfNRootsBuildsFeatureNoRootLaysOut() async throws {
		for rootCount in [2, 4, 8] {
			let work = try await outWorldWork(of: Self.outWorldRootsFixture(rootCount: rootCount))
			// Every `Root<i>` is laid out and `Feature`, beneath them all, is out: the rounds add the `n` laid-out worlds and
			// seed one frontier call each, while the stand-in makes a top graph for every world and stands in for `Feature`'s.
			#expect(work.description == "laid out \(rootCount), round seeds \(rootCount), top graphs \(rootCount + 1), out 1", "n = \(rootCount)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_addsOnlyLaidOutWorldsToSharedGraph_whenRootBuildsChainOfKMockedLinks() async throws {
		for linkCount in [4, 8, 16] {
			let work = try await outWorldWork(of: Self.outWorldChainFixture(linkCount: linkCount))
			// `Root` is laid out and each of the `k` links, beneath it, is out: the rounds add one world, seeded once.
			#expect(work.description == "laid out 1, round seeds 1, top graphs \(linkCount + 1), out \(linkCount)", "k = \(linkCount)")
		}
	}

	/// What the shared graph of mock worlds counts for worlds laid out and worlds left out.
	private struct OutWorldWork: CustomStringConvertible {
		var laidOut = 0
		var roundSeeds = 0
		var topGraphs = 0
		var standingIn = 0

		var description: String {
			"laid out \(laidOut), round seeds \(roundSeeds), top graphs \(topGraphs), out \(standingIn)"
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func outWorldWork(of fixture: [String]) async throws -> OutWorldWork {
		var work = OutWorldWork()
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
					}
				}
			}
		}
		continuation.finish()
		for await counted in stream {
			switch counted.step {
			case .walkingMockWorldsForRows: work.laidOut += counted.elementCount
			case .addingRoundToSharedGraph: work.roundSeeds += counted.elementCount
			case .makingMockWorldTopGraphs: work.topGraphs += counted.elementCount
			case .standingInForWorldsNotAdded: work.standingIn += counted.elementCount
			default: break
			}
		}
		return work
	}

	/// `rootCount` mocked roots, each building a `Screen` that builds the mocked `Feature`, whose world no root lays out.
	private static func outWorldRootsFixture(rootCount: Int) -> [String] {
		var fixture = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Root\(index): Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			"""
		}
		fixture += [
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: Feature) {
			        self.feature = feature
			    }

			    @Instantiated let feature: Feature
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Feature: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public struct Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
		return fixture
	}

	/// One mocked root building a `Screen` over a chain of `linkCount` mocked types, each building the next.
	private static func outWorldChainFixture(linkCount: Int) -> [String] {
		var fixture = [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(link0: Link0) {
			        self.link0 = link0
			    }

			    @Instantiated let link0: Link0
			}
			""",
		]
		for link in 0..<linkCount {
			let label = link + 1 == linkCount ? "leaf" : "link\(link + 1)"
			let type = link + 1 == linkCount ? "Leaf" : "Link\(link + 1)"
			fixture.append("""
			@Instantiable(generateMock: true)
			public struct Link\(link): Instantiable {
			    public init(\(label): \(type)) {
			        self.\(label) = \(label)
			    }

			    @Instantiated let \(label): \(type)
			}
			""")
		}
		fixture.append("""
		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		}
		""")
		return fixture
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func importsWork(of fixture: [String]) async throws -> ImportsWork {
		var work = ImportsWork()
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let (reports, reportContinuation) = AsyncStream.makeStream(of: MockWorldSharingReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockWorldSharingObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
						try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
							_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
						}
					}
				}
			}
		}
		continuation.finish()
		reportContinuation.finish()
		for await counted in stream {
			switch counted.step {
			case .collectingImportsOfLaidOutRoots: work.rootVisits += counted.elementCount
			case .collectingImportsOfHostedRows: work.hostedVisits += counted.elementCount
			default: break
			}
		}
		for await report in reports {
			work.rowsVisited += report.sharedDeclarationsVisitedForImports
		}
		return work
	}
}

/// What a run generated, each file by name, which `sharingReport` compares between sharing on and off.
private protocol GeneratedFilesByName {
	var generatedFilesByName: [String: String]? { get }
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension TestOutput: GeneratedFilesByName {
	fileprivate var generatedFilesByName: [String: String]? {
		generatedFiles
	}
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension MultiModuleTestOutput: GeneratedFilesByName {
	/// Every module's generated files, each named after its module.
	fileprivate var generatedFilesByName: [String: String]? {
		var files = [String: String]()
		for moduleName in moduleNames {
			for (name, file) in modules[moduleName]?.generatedFiles ?? [:] {
				files["\(moduleName)/\(name)"] = file
			}
		}
		return files
	}
}

extension MockWorldSharingReport {
	/// The report as the tests compare it: its rows, its worlds and its differences, a line each, under a heading each.
	fileprivate var printed: String {
		var lines = ["rows:"]
		lines.append(contentsOf: rows.map(\.printed))
		lines.append("worlds:")
		lines.append(contentsOf: worlds.map(\.printed))
		lines.append("differences:")
		lines.append(contentsOf: differences)
		return lines.joined(separator: "\n")
	}
}

extension MockWorldSharingReport.Row {
	/// `<declaration>: <label>: <type>`, then `, every parent the root` where every parent is the root, then
	/// `, reading <name>, <name>` where the record read names of a root's.
	fileprivate var printed: String {
		var line = "\(declaration): \(label): \(type)"
		if isEveryParentTheRoot {
			line += ", every parent the root"
		}
		if !namesRead.isEmpty {
			line += ", reading \(namesRead.joined(separator: ", "))"
		}
		return line
	}
}

extension MockWorldSharingReport.World {
	/// `<mocked type>: clean` or `built whole (<reason>)`, then the records it made, took, and makes built whole.
	fileprivate var printed: String {
		let state = builtWholeReason.map { "built whole (\($0.rawValue))" } ?? "clean"
		return "\(mockedType): \(state), own \(ownRecordCount), shared \(sharedRecordCount), built whole \(recordCountBuiltWhole)"
	}
}
