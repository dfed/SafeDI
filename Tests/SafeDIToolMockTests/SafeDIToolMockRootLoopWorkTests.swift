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

/// The work `generateMockCode`'s loop over its mock roots does for each mock root a module adds, where node records lay
/// mock roots out and the mock worlds' pre-pass runs. R mock roots `Screen<i>` each build `m` leaves of their own and a
/// `Shared` that builds a chain of S declarations, `Chain0` to `Chain<S - 1>`, which every root's world holds. The
/// declarations of an added root's world outside the chain the roots share, the root, its own leaves, `Shared` and
/// the chain's first declaration, number t = m + 3.
///
/// Each test pins, step by step, what one more root adds: work(R + 1) − work(R). Today each root builds and walks its
/// whole world, so most steps add t + c·S; once the loop reads each root's answers from columns of the worlds' shared
/// graph, each walk adds t and no world is built, and each expectation below says which it will be.
struct SafeDIToolMockRootLoopWorkTests: ~Copyable {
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

	@Test(arguments: [2, 4, 8], [4, 16])
	mutating func generate_countsLoopWorkPerAddedMockRoot_whenMockRootsShareChain(rootCount: Int, chainLength: Int) async throws {
		let (work, reports, sharingDifferences, _) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false)
		let t = Self.ownLeafCount + 3
		let s = chainLength
		// The world of an added root holds the root, its own leaves, `Shared` and the chain: t − 1 + S declarations.
		#expect(work == [
			// Today: the world `UnbuiltMockRoot.leavingTreeUnbuilt` builds. The capture check no longer builds a world for a
			// root only the executor's `MockRootTreeChecksOracle` asks about: a root left unbuilt has no tree to compare, and
			// a root that keeps its tree is answered from its top graph and the shared variants once the pre-pass has run.
			// Once the columns join: 0.
			.buildingMockRootWorld: t - 1 + s,
			// Today: every declaration of the world. Once the columns join: t.
			.readingMockTreeNamesReach: t - 1 + s,
			// Today: every declaration but the root. Once the columns join: t − 1.
			.readingMockTreeNamesInGenerationOrder: t - 2 + s,
			// Today: every declaration but the root. Once the columns join: t − 1.
			.readingMockTreeNamesInDeclarationOrder: t - 2 + s,
			// No dependency is uncovered, so nothing is hidden.
			.readingMockTreeNamesHidden: 0,
			// The root's own children, `Shared` and its own leaves, read from the join's top graph: t − 2.
			.readingMockRootInputs: t - 2,
			// The world's top graph, the frontier `Chain0` standing for the chain with its column's bit: t (before the
			// columns joined, every declaration of the world: t − 1 + S).
			.scanningMockWorldForErased: t,
			// The module's union folds each shared declaration once per context: the added world's declarations up to its
			// frontier, the root, its own leaves, `Shared` and `Chain0` (t), and the states of its own leaves and `Shared`
			// (t − 2); `Chain0` is entered in the context every root enters it in, which the module folded already.
			.foldingMockSendableConfigurations: 2 * t - 2,
			// No scope holds a `Sendable` wrapper, so the tool asks no world, and the root, left unbuilt, keeps no tree for
			// the oracle to compare: no capture check runs.
			.findingMockSendableCapture: 0,
			// Today: three walks of the promoted scope's whole tree (`MockRootTreeChecks`, `canHoldUnpassableCycleLabel`,
			// the cycle check), and the forwarded-property check of the root and its own leaves, the chain's scopes being
			// validated by the first root. It grows with S, which brings promotion into the column work (ruling Q5).
			.promotingMockRoot: 3 * (t - 1 + s) + 3,
			// The imports join each top declaration's own fulfillers with the distinct sets of the frontiers' columns
			// (`MockWorldColumnsJoin.fulfillers`): every declaration of the top graph, t. Folded over the world built whole,
			// they were t − 1 + S.
			.collectingTypesOfATree: t,
			// No receive is required, so no column holds a set and no label is pinnable: nothing to fold or walk.
			.foldingMockRootPinColumns: 0,
			.findingMockRootPins: 0,
		])
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.leftUnbuilt) })
		#expect(sharingDifferences == [])
	}

	@Test(arguments: [2, 4, 8], [4, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_countsLoopWorkPerAddedMockRoot_whenSharedChainHoldsEveryFeature(rootCount: Int, chainLength: Int) async throws {
		let (work, reports, sharingDifferences, importComparisons) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: true)
		let t = Self.ownLeafCount + 3
		let s = chainLength
		// The world of an added root holds the root, its own leaves, `Shared`, the chain, `EngineHost`, `LiveService` and
		// `DefaultThing`: t + 2 + S declarations. The erased instantiator forwards its type's properties, so it keeps no
		// tree; the records refuse each root, whose tree is then built.
		#expect(work == [
			// The world `leavingTreeUnbuilt` builds for its names, and the one the tree the root keeps builds for the
			// cycle-label answer the test's comparison of its checks reads. Neither capture check builds one: every root is
			// promoted before any decides, so each reads the mock worlds' graph (where each built its world: 3 (t + 2 + S)).
			.buildingMockRootWorld: 2 * (t + 2 + s),
			// Today: every declaration of the world. Once the columns join: t.
			.readingMockTreeNamesReach: t + 2 + s,
			// Today: every declaration but the root. Once the columns join: t − 1.
			.readingMockTreeNamesInGenerationOrder: t + 1 + s,
			// Today: every declaration but the root. Once the columns join: t − 1.
			.readingMockTreeNamesInDeclarationOrder: t + 1 + s,
			// Today: every node of the built graph, once, for the uncovered `engine` `Chain1`'s `engine` hides. Once the
			// hidden bit is a column: t.
			.readingMockTreeNamesHidden: t + 2 + s,
			// The root's own children, read from the join's top graph: t − 2.
			.readingMockRootInputs: t - 2,
			// The world's top graph, the frontier `Chain0` standing for the chain, whose column folds `Chain3`'s erased
			// instantiators: t (before the columns joined, every declaration of the world: t + 2 + S).
			.scanningMockWorldForErased: t,
			// The module's union folds each shared declaration once per context: the added world's declarations up to its
			// frontier (t) and the states of its own leaves and `Shared` (t − 2), as without the features.
			.foldingMockSendableConfigurations: 2 * t - 2,
			// Two capture checks (the one `leavingTreeUnbuilt` is handed and the kept tree's), each reading the world's top
			// graph and one column lookup per frontier landing: the `@Sendable` function `Chain2`'s `SendableInstantiator`
			// opens beneath the frontier is folded once per module into the capture column, so neither check walks the
			// chain: t + 4 each, the same for every S.
			.findingMockSendableCapture: 2 * (t + 4),
			// Today: as without the features, over the larger world.
			.promotingMockRoot: 3 * (t + 2 + s) + 3,
			// The root is left unbuilt before its records refuse it, so its imports are joined as without the features
			// (`MockWorldColumnsJoin.fulfillers`), and its tree, built after, reads them: every declaration of the top graph,
			// t. Folded over the world built whole, they were t + 2 + S.
			.collectingTypesOfATree: t,
			// No receive is required, so no column holds a set and no label is pinnable: nothing to fold or walk.
			.foldingMockRootPinColumns: 0,
			.findingMockRootPins: 0,
		])
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.builtAfterRecordsRefused) })
		#expect(sharingDifferences == [])
		// Each root's imports are joined when it is left unbuilt, against the fold over its world built whole, and its file
		// takes them once its records refuse it and its tree is built, against the walk of that tree: twice each, `Impl`
		// for `Chain3`'s `DefaultThing` among them.
		#expect(importComparisons == (0...rootCount).flatMap { root in
			Array(repeating: "mock of Screen\(root): joined [\(Self.featuredFulfillers)] built whole [\(Self.featuredFulfillers)]", count: 2)
		})
	}

	@Test(arguments: [2, 4, 8], [4, 16])
	mutating func generate_findsPinThroughColumnsPerAddedMockRoot_whenRequiredReceiveTwoLevelsIntoSharedChainPinsReceiveAbove(rootCount: Int, chainLength: Int) async throws {
		let (work, _, sharingDifferences, _) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, pinsReceiveTwoLevelsAbove: true)
		let t = Self.ownLeafCount + 3
		// The pin of `Shared`'s `log` is found in every world, from its top graph and `Chain0`'s column, as in the world
		// built whole; without the columns no world finds it.
		#expect(sharingDifferences == [])
		// The columns are folded once per module over the shared chain, which an added root does not change.
		#expect(work[.foldingMockRootPinColumns] == 0)
		// The added world's walk for `log`: from the root and the `Instantiator<Log>` it promotes through every top
		// declaration, the root, its own leaves, `Shared` and the frontier `Chain0` (t + 1), and beneath `Shared`, the
		// receiver, to `Chain0`, whose column stands for the chain (2). Without the columns: t + 3 + S.
		#expect(work[.findingMockRootPins] == t + 3)
	}

	@Test(arguments: [2, 4, 8], [4, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsImportsOfAddedMockRoot_whenSharedChainBuildsTypeAnotherModuleFulfills(rootCount: Int, chainLength: Int) async throws {
		let (work, reports, sharingDifferences, importComparisons) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, fulfillsAcrossModules: true)
		let t = Self.ownLeafCount + 3
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.leftUnbuilt) })
		#expect(sharingDifferences == [])
		// Every root's imports, joined from its top graph and `Chain0`'s column, name `Impl` for the `DefaultThing` `Chain1`
		// builds, as the fold over the world built whole does.
		#expect(importComparisons == (0...rootCount).map { root in
			"mock of Screen\(root): joined [\(Self.implFulfiller)] built whole [\(Self.implFulfiller)]"
		})
		// The top graph's declarations, t, where the world built whole holds t + S, `DefaultThing` among them.
		#expect(work[.collectingTypesOfATree] == t)
	}

	@Test
	mutating func mock_buildsEachRootFromItsRecords_whenTwoMockRootsShareChainOfFour() async throws {
		// The compiled case of the counted shape: two roots over a chain of four, each left unbuilt.
		let (output, reports) = try await layingOutMockRoots(of: Self.fixture(rootCount: 2, chainLength: 4, isFeatured: false))
		#expect(reports == (0..<2).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.leftUnbuilt) })
		#expect(output.mockFiles == [
			"Screen0+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen0 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            shared: Shared.SafeDIMockConfiguration = .init(),
			            own0x0: (() -> Own0x0)? = nil,
			            own0x1: (() -> Own0x1)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                shared: shared,
			                own0x0: own0x0,
			                own0x1: own0x1
			            )
			        }

			        var shared: Shared.SafeDIMockConfiguration { __safeDI_storage.shared }
			        var own0x0: (() -> Own0x0)? { __safeDI_storage.own0x0 }
			        var own0x1: (() -> Own0x1)? { __safeDI_storage.own0x1 }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                shared: Shared.SafeDIMockConfiguration,
			                own0x0: (() -> Own0x0)?,
			                own0x1: (() -> Own0x1)?
			            ) {
			                self.shared = shared
			                self.own0x0 = own0x0
			                self.own0x1 = own0x1
			            }

			            let shared: Shared.SafeDIMockConfiguration
			            let own0x0: (() -> Own0x0)?
			            let own0x1: (() -> Own0x1)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen0 {
			        func __safeDI_chain0(safeDIOverrides: Chain0.SafeDIMockConfiguration) -> Chain0 {
			            let chain1: Chain1 = __safeDI_chain1(safeDIOverrides: safeDIOverrides.chain1)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain1) } else { Chain0(chain1: chain1) }
			        }
			        func __safeDI_chain1(safeDIOverrides: Chain1.SafeDIMockConfiguration) -> Chain1 {
			            let chain2: Chain2 = __safeDI_chain2(safeDIOverrides: safeDIOverrides.chain2)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain2) } else { Chain1(chain2: chain2) }
			        }
			        func __safeDI_chain2(safeDIOverrides: Chain2.SafeDIMockConfiguration) -> Chain2 {
			            let chain3 = if let safeDIBuilder = safeDIOverrides.chain3 { safeDIBuilder() } else { Chain3() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain3) } else { Chain2(chain3: chain3) }
			        }
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let chain0: Chain0 = __safeDI_chain0(safeDIOverrides: safeDIOverrides.chain0)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain0) } else { Shared(chain0: chain0) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        let own0x0 = if let safeDIBuilder = safeDIOverrides.own0x0 { safeDIBuilder() } else { Own0x0() }
			        let own0x1 = if let safeDIBuilder = safeDIOverrides.own0x1 { safeDIBuilder() } else { Own0x1() }
			        return Screen0(shared: shared, own0x0: own0x0, own0x1: own0x1)
			    }
			}
			#endif
			""",
			"Screen1+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen1 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            shared: Shared.SafeDIMockConfiguration = .init(),
			            own1x0: (() -> Own1x0)? = nil,
			            own1x1: (() -> Own1x1)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                shared: shared,
			                own1x0: own1x0,
			                own1x1: own1x1
			            )
			        }

			        var shared: Shared.SafeDIMockConfiguration { __safeDI_storage.shared }
			        var own1x0: (() -> Own1x0)? { __safeDI_storage.own1x0 }
			        var own1x1: (() -> Own1x1)? { __safeDI_storage.own1x1 }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                shared: Shared.SafeDIMockConfiguration,
			                own1x0: (() -> Own1x0)?,
			                own1x1: (() -> Own1x1)?
			            ) {
			                self.shared = shared
			                self.own1x0 = own1x0
			                self.own1x1 = own1x1
			            }

			            let shared: Shared.SafeDIMockConfiguration
			            let own1x0: (() -> Own1x0)?
			            let own1x1: (() -> Own1x1)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen1 {
			        func __safeDI_chain0(safeDIOverrides: Chain0.SafeDIMockConfiguration) -> Chain0 {
			            let chain1: Chain1 = __safeDI_chain1(safeDIOverrides: safeDIOverrides.chain1)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain1) } else { Chain0(chain1: chain1) }
			        }
			        func __safeDI_chain1(safeDIOverrides: Chain1.SafeDIMockConfiguration) -> Chain1 {
			            let chain2: Chain2 = __safeDI_chain2(safeDIOverrides: safeDIOverrides.chain2)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain2) } else { Chain1(chain2: chain2) }
			        }
			        func __safeDI_chain2(safeDIOverrides: Chain2.SafeDIMockConfiguration) -> Chain2 {
			            let chain3 = if let safeDIBuilder = safeDIOverrides.chain3 { safeDIBuilder() } else { Chain3() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain3) } else { Chain2(chain3: chain3) }
			        }
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let chain0: Chain0 = __safeDI_chain0(safeDIOverrides: safeDIOverrides.chain0)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain0) } else { Shared(chain0: chain0) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        let own1x0 = if let safeDIBuilder = safeDIOverrides.own1x0 { safeDIBuilder() } else { Own1x0() }
			        let own1x1 = if let safeDIBuilder = safeDIOverrides.own1x1 { safeDIBuilder() } else { Own1x1() }
			        return Screen1(shared: shared, own1x0: own1x0, own1x1: own1x1)
			    }
			}
			#endif
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The output of generating `fixture`, compiled, with node records laying mock roots out and the mock worlds' pre-pass
	/// on, and each root's outcome.
	private mutating func layingOutMockRoots(of fixture: [String]) async throws -> (TestOutput, [MockRootTreeSkipReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootTreeSkipReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockRootTreeSkipObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [MockRootTreeSkipReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}

	/// The leaves each mock root builds of its own, m.
	private static let ownLeafCount = 2

	/// The steps the loop over a module's mock roots counts.
	private static let loopSteps: [GenerationWork.Step] = [
		.buildingMockRootWorld,
		.readingMockTreeNamesReach,
		.readingMockTreeNamesInGenerationOrder,
		.readingMockTreeNamesInDeclarationOrder,
		.readingMockTreeNamesHidden,
		.readingMockRootInputs,
		.scanningMockWorldForErased,
		.foldingMockSendableConfigurations,
		.findingMockSendableCapture,
		.promotingMockRoot,
		.collectingTypesOfATree,
		.foldingMockRootPinColumns,
		.findingMockRootPins,
	]

	/// The work each loop step does for the mock root added to `rootCount` roots over a chain of `chainLength`, the
	/// outcomes of the larger module's roots, each way sharing changed a world in either module
	/// (`MockWorldSharingReport.differences`), and the larger module's comparisons of its mock roots' imports
	/// (`TypeFactsImportsObservation`), sorted.
	private mutating func workOfAddedRoot(rootCount: Int, chainLength: Int, isFeatured: Bool, pinsReceiveTwoLevelsAbove: Bool = false, fulfillsAcrossModules: Bool = false) async throws -> ([GenerationWork.Step: Int], [MockRootTreeSkipReport], [String], [String]) {
		let (workBefore, _, differencesBefore, _) = try await work(rootCount: rootCount, chainLength: chainLength, isFeatured: isFeatured, pinsReceiveTwoLevelsAbove: pinsReceiveTwoLevelsAbove, fulfillsAcrossModules: fulfillsAcrossModules)
		let (workAfter, reports, differencesAfter, importComparisons) = try await work(rootCount: rootCount + 1, chainLength: chainLength, isFeatured: isFeatured, pinsReceiveTwoLevelsAbove: pinsReceiveTwoLevelsAbove, fulfillsAcrossModules: fulfillsAcrossModules)
		var added = [GenerationWork.Step: Int]()
		for step in Self.loopSteps {
			added[step] = workAfter[step, default: 0] - workBefore[step, default: 0]
		}
		return (added, reports, differencesBefore + differencesAfter, importComparisons)
	}

	/// The work each loop step does generating `rootCount` roots over a chain of `chainLength`, the roots' outcomes, each
	/// way sharing changed a world (`MockWorldSharingReport.differences`), and each comparison of a mock root's imports
	/// (`TypeFactsImportsObservation`) as a line, sorted. Observing the sharing counts no work: its report is made after
	/// the loop, from graphs no step counts; nor does comparing the imports, whose fold over the world built whole is
	/// uncounted.
	private mutating func work(rootCount: Int, chainLength: Int, isFeatured: Bool, pinsReceiveTwoLevelsAbove: Bool = false, fulfillsAcrossModules: Bool = false) async throws -> ([GenerationWork.Step: Int], [MockRootTreeSkipReport], [String], [String]) {
		let fixture = Self.fixture(rootCount: rootCount, chainLength: chainLength, isFeatured: isFeatured, pinsReceiveTwoLevelsAbove: pinsReceiveTwoLevelsAbove, fulfillsAcrossModules: fulfillsAcrossModules)
		let (importStream, importContinuation) = AsyncStream.makeStream(of: TypeFactsImportsComparison.self)
		let (workStream, workContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: MockRootTreeSkipReport.self)
		let (sharingStream, sharingContinuation) = AsyncStream.makeStream(of: MockWorldSharingReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockRootTreeSkipObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
					try await MockWorldSharingObservation.$observer.withValue(TaskLocalFunction { sharingContinuation.yield($0) }) {
						try await TypeFactsImportsObservation.$comparesWalk.withValue(TaskLocalFunction { importContinuation.yield($0) }) {
							try await GenerationWork.$observer.withValue(TaskLocalFunction { workContinuation.yield($0) }) {
								if isFeatured || fulfillsAcrossModules {
									_ = try await executeSafeDIToolMultiModuleTest(
										modules: [
											Self.contracts,
											Self.impl,
											ModuleFixture(name: "App", packageName: "App", swiftFileContent: fixture, dependencies: ["Contracts", "Impl"]),
										],
										integration: .moduleInfo,
										compileVerification: .skipped,
										filesToDelete: &filesMade,
									)
								} else {
									_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
								}
							}
						}
					}
				}
			}
		}
		importContinuation.finish()
		workContinuation.finish()
		reportContinuation.finish()
		sharingContinuation.finish()
		var workByStep = [GenerationWork.Step: Int]()
		for await work in workStream {
			workByStep[work.step, default: 0] += work.elementCount
		}
		var reports = [MockRootTreeSkipReport]()
		for await report in reportStream {
			reports.append(report)
		}
		var sharingDifferences = [String]()
		for await report in sharingStream {
			sharingDifferences += report.differences
		}
		var importComparisons = [String]()
		for await comparison in importStream {
			let joined = comparison.foldedFulfillers.map { String(describing: $0) }.sorted().joined(separator: ", ")
			let builtWhole = comparison.walkedFulfillers.map { String(describing: $0) }.sorted().joined(separator: ", ")
			importComparisons.append("\(comparison.root): joined [\(joined)] built whole [\(builtWhole)]")
		}
		return (workByStep, reports.sorted { $0.root < $1.root }, sharingDifferences, importComparisons.sorted())
	}

	/// `rootCount` mock roots over a chain of `chainLength`. The featured chain adds, on `Chain1`, a declaration of
	/// `engine` that hides the uncovered `engine` the last declaration of the chain instantiates; on `Chain2`, a
	/// `SendableInstantiator` of `Chain3`; and on `Chain3`, an `ErasedInstantiator` and a type another module fulfills.
	///
	/// Where `pinsReceiveTwoLevelsAbove` is set, `Shared` receives a `Log` only if available and `Chain1`, two levels
	/// beneath it, requires an `Instantiator<Log>`, which no one declaration provides with it, so every mock passes
	/// `Shared` `nil` for it wherever `Shared` is built (`TypeFactsMockRootPins`); `Chain0`'s subtree is shared, so a
	/// world finds that pin only through the pin columns.
	///
	/// Where `fulfillsAcrossModules` is set, `Chain1` builds its `AnyThing` as a `DefaultThing` that `Impl` declares and no
	/// file imports, as `SafeDIToolFulfillerImportTests` draws it, so every mock's file imports `Impl` for a type its shared
	/// subtree builds.
	private static func fixture(rootCount: Int, chainLength: Int, isFeatured: Bool, pinsReceiveTwoLevelsAbove: Bool = false, fulfillsAcrossModules: Bool = false) -> [String] {
		var fixture = [String]()
		for root in 0...rootCount - 1 {
			let ownLeaves = (0..<ownLeafCount).map { "Own\(root)x\($0)" }
			fixture.append(seamFixtureType(
				named: "Screen\(root)",
				declarations: ["@Instantiated let shared: Shared"] + ownLeaves.map { "@Instantiated let \($0.prefix(1).lowercased() + $0.dropFirst()): \($0)" },
			).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"))
			for leaf in ownLeaves {
				fixture.append(seamFixtureType(named: leaf, declarations: []))
			}
		}
		fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let chain0: Chain0"] + (pinsReceiveTwoLevelsAbove ? ["@Received(onlyIfAvailable: true) let log: Log?"] : [])))
		for link in 0..<chainLength {
			var declarations = [String]()
			if link + 1 < chainLength {
				declarations.append(isFeatured && link == 2 ? "@Instantiated let chain3Builder: SendableInstantiator<Chain3>" : "@Instantiated let chain\(link + 1): Chain\(link + 1)")
			}
			if isFeatured, link == 1 {
				declarations.append("@Instantiated let engine: EngineHost")
			}
			if pinsReceiveTwoLevelsAbove, link == 1 {
				declarations.append("@Received let log: Instantiator<Log>")
			}
			if fulfillsAcrossModules, link == 1 {
				declarations.append(#"@Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) let thing: AnyThing"#)
			}
			if isFeatured, link == 3 {
				declarations.append(#"@Instantiated(fulfilledByType: "LiveService") let serviceBuilder: ErasedInstantiator<Void, any Service>"#)
				declarations.append(#"@Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) let thing: AnyThing"#)
			}
			if isFeatured, link == chainLength - 1 {
				declarations.append("@Instantiated let engine: Engine")
			}
			fixture.append(seamFixtureType(named: "Chain\(link)", isFinalClass: true, declarations: declarations))
		}
		if pinsReceiveTwoLevelsAbove {
			fixture.append(seamFixtureType(named: "Log", declarations: []))
		}
		if isFeatured {
			fixture.append(seamFixtureType(named: "EngineHost", declarations: []))
			fixture.append("""
			public final class Engine {}

			public protocol Service {}
			""")
			fixture.append("""
			@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
			public final class LiveService: Service, Instantiable {
			    public init() {}
			}
			""")
		}
		if isFeatured || fulfillsAcrossModules {
			fixture = fixture.map { "import Contracts\n\n" + $0 }
		}
		return fixture
	}

	/// The fulfillers of the featured chain, as a comparison of imports spells them.
	private static let featuredFulfillers = #"Fulfiller(moduleName: "App", outermostTypeName: "LiveService", isMadeVisibleByImportOfItsType: true), Fulfiller(moduleName: "Impl", outermostTypeName: "DefaultThing", isMadeVisibleByImportOfItsType: true)"#

	/// The fulfiller of `DefaultThing`, which `Impl` declares, as a comparison of imports spells it.
	private static let implFulfiller = #"Fulfiller(moduleName: "Impl", outermostTypeName: "DefaultThing", isMadeVisibleByImportOfItsType: true)"#

	private static let contracts = ModuleFixture(name: "Contracts", packageName: "App", swiftFileContent: ["""
	public protocol Thing {}

	public struct AnyThing: Thing {
	    public init(_ thing: some Thing) {
	        self.thing = thing
	    }

	    let thing: any Thing
	}
	"""])

	private static let impl = ModuleFixture(name: "Impl", packageName: "App", swiftFileContent: ["""
	import Contracts

	@Instantiable
	public struct DefaultThing: Instantiable, Thing {
	    public init() {}
	}
	"""], dependencies: ["Contracts"])
}
