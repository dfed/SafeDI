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
/// Each test pins, step by step, what one more root adds: work(R + 1) − work(R). A root its world decides clean is
/// named from its top graph and answers its erased instantiators from the columns, so those steps add t; the steps that
/// still add t + c·S, the same for every R, walk the promoted scope's tree or a world built whole for the tree's checks.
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
		// The world of an added root holds the root, its own leaves, `Shared` and the chain: t − 1 + S declarations. Its top
		// graph holds the root, its own leaves, `Shared` and the frontier `Chain0`: t. The root is named from its top graph
		// (`MockWorldsTopGraphNaming`); the steps that still grow with S walk the promoted scope or a world built for the
		// oracles.
		#expect(work == [
			// No world built whole: the root's scopes ask nothing of its world, and the one the executor's
			// `MockRootTreeChecksOracle` has built to compare the tree's checks is no work of generation's (before, it counted
			// t − 1 + S).
			.buildingMockRootWorld: 0,
			// Every declaration of the top graph.
			.readingMockTreeNamesReach: t,
			// Every declaration of the top graph but the root.
			.readingMockTreeNamesInGenerationOrder: t - 1,
			.readingMockTreeNamesInDeclarationOrder: t - 1,
			// No dependency is uncovered, so nothing is hidden.
			.readingMockTreeNamesHidden: 0,
			// The root's own children, `Shared` and its own leaves.
			.readingMockRootInputs: t - 2,
			// The world's top graph, the frontier `Chain0` standing for the chain with its column's bit
			// (`MockWorldsSharedColumns`): t (over the world built whole: t − 1 + S).
			.scanningMockWorldForErased: t,
			// No world's fold of its `Sendable` configuration names: the module folds them once for every root left unbuilt.
			.foldingMockSendableConfigurations: 0,
			// The module's fold of `Sendable` configuration names opens only the added root's own leaves: `Shared` and the
			// chain were folded for the first root, in the same context.
			.foldingMockWorldsSendableNames: t - 3,
			// No capture check: the one the oracle's comparison asks for is no work of generation's (before, it scanned every
			// declaration of the world: t − 1 + S).
			.findingMockSendableCapture: 0,
			// The reach of unpassable cycle labels, which reads the root's own children's folded subtrees and inserts none of
			// the root's own labels, since no label of the module is received in two forms (`MockRootCycleSubtrees`,
			// `candidateLabels`): t − 2; the cycle check, which walks the root and skips each child's subtree, whose closable
			// labels no entry above it carries: 1; the root's own children whose records' tree holdings `MockRootTreeChecks`
			// joins: t − 2; and the forwarded-property check of the root and its own leaves, the chain's scopes being
			// validated by the first root: 3. Inserting the root's own labels, the reach added t − 2 more; before the fold, the
			// reach and the cycle check each walked the promoted scope's whole tree: 2(t − 1 + S) + (t − 2) + 3.
			.promotingMockRoot: 2 * t,
			// A clean world's imports are read beneath its frontiers from the shared graph
			// (`MockWorldsSharing.imports(ofCleanMockedType:sharedDeclarationsVisited:)`), which this step does not count.
			.collectingTypesOfATree: 0,
			// No receive is required, so no column holds a set and no label is pinnable: nothing to fold or walk.
			.foldingMockRootPinColumns: 0,
			.findingMockRootPins: 0,
			// The columns are folded once per module over the shared chain, which an added root does not change.
			.foldingMockWorldColumns: 0,
			// The children's trees are checked once per module: the added root's own leaves, `Shared` passed for the first root.
			.validatingMockRootChildrenRequiringEachOther: t - 3,
			// The root promotes nothing.
			.foldingPromotedTreesHiddenReceives: 0,
			// No label of the module is received in two forms, so the reach of unpassable cycle labels keeps none.
			.foldingMockRootCycleLabelReach: 0,
		])
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.leftUnbuilt) })
		#expect(sharingDifferences == [])
	}

	/// The facts the fold of received properties reads of every scope of the mock scope map (`FulfillmentFold`'s
	/// `ReceivedCycleFacts`) are folded once per module, over the map, and a mock root's promotion adds only the scopes of
	/// its own validation the map does not hold.
	@Test(arguments: [2, 4, 8], [4, 16])
	mutating func generate_foldsReceivedCycleFactsOncePerModule_whenMockRootsShareChain(rootCount: Int, chainLength: Int) async throws {
		let (workBefore, _, _, _) = try await work(rootCount: rootCount, chainLength: chainLength, isFeatured: false)
		let (workAfter, _, _, _) = try await work(rootCount: rootCount + 1, chainLength: chainLength, isFeatured: false)
		let t = Self.ownLeafCount + 3
		// The added root and its own leaves join the map: t − 2 (before, every promotion folded the whole map, which grows
		// with the roots).
		#expect(workAfter[.foldingReceivedCycleFacts, default: 0] - workBefore[.foldingReceivedCycleFacts, default: 0] == t - 2)
	}

	/// A mock root's promotion folds the facts of no scope the map holds, so what an added root costs there does not grow
	/// with the plain chain beneath it.
	@Test(arguments: [16, 64, 256])
	mutating func generate_foldsReceivedCycleFactsInWorkNotGrowingWithChain_whenMockRootIsAdded(chainLength: Int) async throws {
		let (workBefore, _, _, _) = try await work(rootCount: 2, chainLength: chainLength, isFeatured: false)
		let (workAfter, _, _, _) = try await work(rootCount: 3, chainLength: chainLength, isFeatured: false)
		let t = Self.ownLeafCount + 3
		let s = chainLength
		var added = [GenerationWork.Step: Int]()
		for step in [GenerationWork.Step.foldingReceivedCycleFacts, .askingMockRootWorld, .promotingMockRoot] {
			added[step] = workAfter[step, default: 0] - workBefore[step, default: 0]
		}
		#expect(added == [
			// The added root and its own leaves join the map, which is folded once.
			.foldingReceivedCycleFacts: t - 2,
			// The root's scopes hold no `Sendable` wrapper and no call, so they ask its world nothing.
			.askingMockRootWorld: 0,
			// The reach of unpassable cycle labels and the cycle check, each reading the subtrees folded once per module
			// (`MockRootCycleSubtrees`), the root's own children whose records' tree holdings `MockRootTreeChecks` joins, and
			// the forwarded-property check of the root and its own leaves, as in the cell above (before the fold, two walks
			// of the promoted scope's whole tree, which grew with the chain: 2(t − 1 + S) + (t − 2) + 3).
			.promotingMockRoot: 2 * t,
		])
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
			// Two worlds built whole: the one its lowering builds once its clean records refuse it
			// (`UnbuiltMockRoot.worldBuiltWhole()`), and the one the tree's walk lays it out from. The module's fold clears the
			// capture question, so generation asks no world of the tree's checks (before the fold was exact, two more, one for
			// the root left unbuilt and one for the tree built after its records refuse it: 4(t + 2 + S)). The root is named
			// from its top graph.
			.buildingMockRootWorld: 2 * (t + 2 + s),
			// Every declaration of the top graph.
			.readingMockTreeNamesReach: t,
			// Every declaration of the top graph but the root.
			.readingMockTreeNamesInGenerationOrder: t - 1,
			.readingMockTreeNamesInDeclarationOrder: t - 1,
			// Every node of the top graph, once, for the uncovered `engine` `Chain1`'s `engine` hides, the frontier answering
			// for the chain beneath it.
			.readingMockTreeNamesHidden: t,
			// The root's own children.
			.readingMockRootInputs: t - 2,
			// The world's top graph, the frontier `Chain0` standing for the chain, whose column folds `Chain3`'s erased
			// instantiators: t (over the world built whole: t + 2 + S).
			.scanningMockWorldForErased: t,
			// The module's fold of `Sendable` configuration names, as without the features.
			.foldingMockSendableConfigurations: 0,
			.foldingMockWorldsSendableNames: t - 3,
			// The module's fold clears the capture question: `Chain2`'s `SendableInstantiator` opens a `@Sendable` function
			// that reads no wrapper from above, so no world is scanned (before, two scans of the world built whole for a
			// `@Sendable` function, visiting its variants: 2(t + 7 + S), which grew with the chain).
			.findingMockSendableCapture: 0,
			// As without the features: the chain's subtree closes no cycle, so neither the reach nor the cycle check walks
			// it, and the reach inserts none of the root's own labels (before the fold, over the larger world:
			// 2(t + 2 + S) + (t − 2) + 3).
			.promotingMockRoot: 2 * t,
			// The tree built after the records refuse the root reads its imports from the fold over its world, which this
			// step does not count.
			.collectingTypesOfATree: 0,
			// No receive is required, so no column holds a set and no label is pinnable: nothing to fold or walk.
			.foldingMockRootPinColumns: 0,
			.findingMockRootPins: 0,
			// The columns are folded once per module over the shared chain, which an added root does not change.
			.foldingMockWorldColumns: 0,
			// The children's trees are checked once per module: the added root's own leaves, `Shared` passed for the first root.
			.validatingMockRootChildrenRequiringEachOther: t - 3,
			// The root promotes nothing.
			.foldingPromotedTreesHiddenReceives: 0,
			// No label of the module is received in two forms, so the reach of unpassable cycle labels keeps none.
			.foldingMockRootCycleLabelReach: 0,
		])
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.builtAfterRecordsRefused) })
		#expect(sharingDifferences == [])
		// No root's imports are compared with a fold over its world built whole: a root whose records refuse it reads them
		// from that fold.
		#expect(importComparisons == [])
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

	@Test(arguments: [2, 4], [16, 64])
	mutating func generate_skipsSharedChainsCycleWalkPerAddedMockRoot_whenEveryLinkReceivesLabelItsRootBuilds(rootCount: Int, chainLength: Int) async throws {
		let (work, _, sharingDifferences, _) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true)
		let t = Self.ownLeafCount + 3
		#expect(sharingDifferences == [])
		// Every link of the chain holds two dependencies that might close a cycle, the constant instantiation of the next
		// link and the receive of `theme`, which the root builds beside `Shared`, so no entry of the stack carries it. The
		// module folds `Shared`, `Theme` and the chain once (`MockRootCycleSubtrees`), and each added root's reach of
		// unpassable cycle labels reads its own children's folded subtrees and inserts none of its own labels, `theme` being
		// received in one form only: t − 1; its cycle check walks only the root, whose children's subtrees close no cycle: 1;
		// `MockRootTreeChecks` joins its own children's holdings: t − 1; and the forwarded-property check visits the root and
		// its own leaves: 3. Inserting its own labels into `Shared`'s, the reach added t − 1 more; without the fold, the reach
		// and the cycle check each walked every scope of the promoted tree: 2(t + S).
		#expect(work[.promotingMockRoot] == 3 * (t - 1))
	}

	/// Each mock root promotes a wrapper of its own whose tree is the chain the roots share, so each root's promoted tree is
	/// one no root validated before, and the fold of its hidden receives (`promotedTreesMayHideReceive`) stops at `Shared`,
	/// whose tree the first root's validation passed, reading what that tree reads from above once for the module.
	@Test(arguments: [16, 64, 256])
	mutating func generate_foldsPromotedTreesInWorkNotGrowingWithChain_whenEachMockRootPromotesItsOwnWrapperOverSharedChain(chainLength: Int) async throws {
		let (work, _, _, _) = try await workOfAddedRoot(rootCount: 2, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true, promotesOwnWrapper: true)
		// The fold reaches the added root's own wrapper and stops at `Shared`, whose reads from above (`theme`) were folded
		// once, for the second root: 2. Without the stop it reaches the whole chain: S + 2.
		#expect(work[.foldingPromotedTreesHiddenReceives] == 2)
		// The children's trees are checked once per module: the added root's own leaves and its wrapper, whose `Shared` the
		// first root's check passed.
		#expect(work[.validatingMockRootChildrenRequiringEachOther] == Self.ownLeafCount + 1)
	}

	/// As `generate_foldsPromotedTreesInWorkNotGrowingWithChain_whenEachMockRootPromotesItsOwnWrapperOverSharedChain`, where
	/// the chain's last link closes a ring back to its first through an instantiator, so the validated `Shared` the fold
	/// stops at reaches a ring, whose reads from above are folded for the ring as a whole.
	@Test(arguments: [16, 64, 256])
	mutating func generate_foldsPromotedTreesInWorkNotGrowingWithChain_whenSharedChainClosesRing(chainLength: Int) async throws {
		let (work, _, _, _) = try await workOfAddedRoot(rootCount: 2, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true, promotesOwnWrapper: true, closesRing: true)
		// As without the ring: the ring's reads from above are folded once, for the ring as a whole, beneath `Shared`.
		#expect(work[.foldingPromotedTreesHiddenReceives] == 2)
		#expect(work[.validatingMockRootChildrenRequiringEachOther] == Self.ownLeafCount + 1)
		// The ring's cycle walk is read from the subtree the module walked once (`MockRootCycleSubtrees.firstErrorInside`), so
		// the added root's promotion is the same at every chain length: 22, and 27 while the reach inserted the root's own
		// labels, though no label is received in two forms. Walking the ring for the root, it grew with S.
		#expect(work[.promotingMockRoot] == 22)
	}

	@Test(arguments: [2, 4], [16, 64])
	mutating func generate_skipsSharedRingsCycleWalkPerAddedMockRoot_whenSharedChainClosesRing(rootCount: Int, chainLength: Int) async throws {
		let (work, _, sharingDifferences, _) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true, closesRing: true)
		let t = Self.ownLeafCount + 3
		#expect(sharingDifferences == [])
		// The chain beneath `Shared` closes a lazy cycle, so the walks cannot skip `Shared`'s subtree for closing no cycle
		// inside it. What a walk finds inside it is the same beneath every root whose stack carries none of its labels,
		// so the module walks it once (`MockRootCycleSubtrees.firstErrorInside`), and the added root's walks read that,
		// as on the chain that closes no ring: 3(t − 1). Walking the ring for every root, they grew with it: 2S + 30.
		#expect(work[.promotingMockRoot] == 3 * (t - 1))
	}

	@Test(arguments: [16, 64, 256])
	mutating func generate_foldsCycleSubtreesInWorkLinearInChain_whenEveryLinkReceivesLabelItsRootBuilds(chainLength: Int) async throws {
		let (work, _, _, _) = try await work(rootCount: 2, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true)
		let s = chainLength
		// Each link inserts the labels of its dependencies that might close a cycle, the receive of `theme` and, but for the
		// last, the instantiation of the next link (2S − 1), and of its entries, the next link but for the last (S − 1);
		// `Shared` inserts `chain0` as both (2); and each root inserts `shared`, `theme` and its two own leaves as both (8),
		// each record keeping its largest child's set rather than copying it (`MockRootCycleSubtrees`): 3S + 16. Copying
		// every child's set into its parent's, each record would insert every label beneath it as well.
		#expect(work[.foldingMockRootCycleSubtrees] == 3 * s + 16)
	}

	@Test(arguments: [16, 64, 256])
	mutating func generate_walksCycleSubtreesOncePerMapInWorkLinearInChain_whenEveryLinkReceivesLabelItsRootBuilds(chainLength: Int) async throws {
		let (work, _, _, _) = try await work(rootCount: 2, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true)
		let s = chainLength
		// The module decides what the walk finds in each record's subtree once (`MockRootCycleSubtrees.firstErrorInside`),
		// each record after the records it builds, whose subtrees it reads: each of the S links, `Shared`, `Theme`, the two
		// roots and their four own leaves walks itself alone: S + 8.
		#expect(work[.walkingMockRootCycleSubtrees] == s + 8)
	}

	@Test(arguments: [16, 64, 256])
	mutating func generate_walksCycleSubtreesOncePerMapInWorkLinearInChain_whenSharedChainClosesRing(chainLength: Int) async throws {
		let (work, _, _, _) = try await work(rootCount: 2, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true, closesRing: true)
		let s = chainLength
		// The links make one strongly connected component, which shares one subtree and is walked wherever it is reached:
		// once per map, by the walk of `Shared`'s subtree, which walks `Shared`, every link, and `Chain0` again beneath
		// `chain0Builder`, whose `chain1` repeats an entry (S + 2); `Theme`, the two roots and their four own leaves each
		// walk themselves (7): S + 9.
		#expect(work[.walkingMockRootCycleSubtrees] == s + 9)
		// The chain's inserts, with the entry and the declared label of `chain0Builder` (one each): 3S + 17. The reach keeps
		// no label, since none is received in two forms; its fold of a label that is is the next cell's.
		#expect(work[.foldingMockRootCycleSubtrees] == 3 * s + 17)
		#expect(work[.foldingMockRootCycleLabelReach] == 0)
	}

	@Test(arguments: [16, 64, 256])
	mutating func generate_foldsCycleLabelReachInWorkLinearInChain_whenEveryLinkReceivesLabelItsRootBuilds(chainLength: Int) async throws {
		let (work, _, _, _) = try await work(rootCount: 2, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true, themeReceivedInTwoForms: true)
		let s = chainLength
		// What the reach of unpassable cycle labels reads of each record's subtree (`MockRootCycleSubtrees.CycleLabelReach`),
		// which keeps only `theme`, the one label received in two forms (`ThemeReader`'s `Theme?` beside the links' `Theme`):
		// each link inserts the form of `theme` it receives (S); `ThemeReader` inserts its own (1); and each root inserts the
		// `theme` it declares (1 each), each record keeping its largest child's sets: S + 3. Keeping every label, the links
		// inserted the labels of the next link too, and `Shared` and the roots theirs: 2S + 8.
		#expect(work[.foldingMockRootCycleLabelReach] == s + 3)
	}

	@Test(arguments: [2, 4], [16, 64])
	mutating func generate_foldsCycleLabelReachPerAddedMockRoot_whenEveryLinkReceivesLabelInTwoForms(rootCount: Int, chainLength: Int) async throws {
		let (work, _, sharingDifferences, _) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, everyLinkReceivesTheme: true, themeReceivedInTwoForms: true)
		#expect(sharingDifferences == [])
		// The reach of unpassable cycle labels is folded once per module (`MockRootCycleSubtrees.CycleLabelReach`), over the
		// records of the map: the added root's record keeps its largest child's sets, `Shared`'s, and inserts only the
		// `theme` it declares: 1, at every chain length and number of roots. Copying `Shared`'s sets, which hold the form of
		// `theme` each link receives, into the root's, it grew with the chain for every root.
		#expect(work[.foldingMockRootCycleLabelReach] == 1)
	}

	@Test(arguments: [2, 4], [4, 16, 64])
	mutating func generate_promotesMockRootInWorkNotGrowingWithChains_whenEachMockRootBuildsTwoChainsReceivingNoLabelInTwoForms(rootCount: Int, chainLength: Int) async throws {
		let (work, reports, sharingDifferences, _) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, buildsSecondChain: true)
		let m = Self.ownLeafCount
		// The added root's own children are `Shared`, `Other` and its m own leaves. The reach of unpassable cycle labels
		// reads each child's folded subtree (m + 2) and inserts nothing: no label of the module is received in two forms, so
		// no subtree keeps a label (`MockRootCycleSubtrees.candidateLabels`). Without that, it inserted the S labels of the
		// smaller chain's subtree into the larger's, and the root's own m + 2 labels, for every root. The cycle check walks
		// the root and skips each child's subtree (1); `MockRootTreeChecks` joins the tree holdings of the root's own
		// children (m + 2); the forwarded-property check reads the root and its own leaves (m + 1): 3m + 6.
		#expect(work[.promotingMockRoot] == 3 * m + 6)
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.leftUnbuilt) })
		#expect(sharingDifferences == [])
	}

	@Test(arguments: [2, 4, 8], [4, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_countsNoImportFoldPerAddedMockRoot_whenSharedChainBuildsTypeAnotherModuleFulfills(rootCount: Int, chainLength: Int) async throws {
		let (work, reports, sharingDifferences, importComparisons) = try await workOfAddedRoot(rootCount: rootCount, chainLength: chainLength, isFeatured: false, fulfillsAcrossModules: true)
		#expect(reports == (0...rootCount).map { MockRootTreeSkipReport(root: "Screen\($0)", outcome: MockRootTreeSkipReport.leftUnbuilt) })
		#expect(sharingDifferences == [])
		// Every world is clean, so its imports, `Impl` for the `DefaultThing` `Chain1` builds among them, are read beneath
		// its frontiers from the shared graph (`MockWorldsSharing.imports(ofCleanMockedType:sharedDeclarationsVisited:)`),
		// with no fold over a world built whole to compare them with, and no work this step counts.
		#expect(importComparisons == [])
		#expect(work[.collectingTypesOfATree] == 0)
	}

	@Test(arguments: [4, 16])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksWhetherEachFileIsOwnOncePerAddedMockRoot_whenSharedChainIsDeclaredInOneFile(chainLength: Int) async throws {
		// The run answers whether each file its declarations record is one of its own once, before any tree asks, so one
		// more root adds the answers for its own two files, the root's and its own leaf's, whatever the chain its tree
		// holds, all of it declared in one file. Asked for each construction of each tree, one more root asked about every
		// declaration of every tree its checks walk: 4·S + 15 asks.
		var asks = [Int]()
		for rootCount in [2, 3] {
			var chain = [seamFixtureType(named: "Shared", declarations: ["@Instantiated let chain0: Chain0"])]
			for link in 0..<chainLength {
				chain.append(seamFixtureType(named: "Chain\(link)", declarations: link + 1 < chainLength ? ["@Instantiated let chain\(link + 1): Chain\(link + 1)"] : []))
			}
			var fixture = [chain.joined(separator: "\n\n")]
			for root in 0..<rootCount {
				fixture.append(seamFixtureType(named: "Screen\(root)", declarations: ["@Instantiated let shared: Shared", "@Instantiated let own\(root): Own\(root)"])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"))
				fixture.append(seamFixtureType(named: "Own\(root)", declarations: []))
			}
			// Internal declarations, whose constructions the module checks: a module of public ones checks none.
			fixture = fixture.map { $0.replacingOccurrences(of: "public ", with: "") }
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
				var filesMade = [URL]()
				defer {
					for file in filesMade {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
			}
			continuation.finish()
			var askCount = 0
			for await work in stream where work.step == .askingWhetherFileIsOwn {
				askCount += work.elementCount
			}
			asks.append(askCount)
		}
		#expect(asks[0] > 0, "\(asks)")
		#expect(asks[1] - asks[0] == 2, "\(asks)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksEachConfigurationFieldArgumentOfItsLabelsDependenciesAlone_whenMockedTypeTakesManyDependencies() async throws {
		// A mock's node of a type that takes D dependencies, each an argument of its initializer, asks each argument of the
		// one dependency of its label, so doubling D doubles the asks. Asked of every dependency, each argument was compared
		// with all D: doubling D made four times the asks.
		var asks = [Int]()
		for dependencyCount in [8, 16] {
			let leaves = (0..<dependencyCount).map { "@Instantiated let leaf\($0): Leaf\($0)" }
			var fixture = [
				seamFixtureType(named: "Screen", declarations: ["@Instantiated let wide: Wide"])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
				seamFixtureType(named: "Wide", declarations: leaves),
			]
			fixture += (0..<dependencyCount).map { seamFixtureType(named: "Leaf\($0)", declarations: []) }
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
					var filesMade = [URL]()
					defer {
						for file in filesMade {
							try? FileManager.default.removeItem(at: file)
						}
					}
					return try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
				}
			}
			continuation.finish()
			var askCount = 0
			for await work in stream where work.step == .askingConfigurationFieldArgument {
				askCount += work.elementCount
			}
			asks.append(askCount)
		}
		#expect(asks[0] > 0, "\(asks)")
		#expect(asks[1] <= 2 * asks[0], "\(asks)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksConfigurationFieldArgumentsOncePerType_whenPublicMockHoldsManyPlaces() async throws {
		// A public mock whose type builds P places, each a hole its module cannot fill, lays each place out as a child of
		// the root's body. Each place is a leaf of the type that declares it, so asking whether the place is overridden by
		// its configuration asks of that type's P arguments: asked once per place, doubling P made four times the asks.
		var asks = [Int]()
		for placeCount in [8, 16] {
			var fixture = (0..<placeCount).map { "public protocol Api\($0) {}" }
			fixture.append(
				seamFixtureType(named: "Panel", declarations: (0..<placeCount).map { "@Instantiated let api\($0): any Api\($0)" })
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
			)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$laysOutPublicMockPlaces.withValue(true) {
					try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
						var filesMade = [URL]()
						defer {
							for file in filesMade {
								try? FileManager.default.removeItem(at: file)
							}
						}
						return try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
					}
				}
			}
			continuation.finish()
			var askCount = 0
			for await work in stream where work.step == .askingConfigurationFieldArgument {
				askCount += work.elementCount
			}
			asks.append(askCount)
		}
		#expect(asks[0] > 0, "\(asks)")
		#expect(asks[1] <= 2 * asks[0], "\(asks)")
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
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let chain0: Chain0 = Chain0.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.chain0)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain0) } else { Shared(chain0: chain0) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        let own0x0 = if let safeDIBuilder = safeDIOverrides.own0x0 { safeDIBuilder() } else { Own0x0() }
			        let own0x1 = if let safeDIBuilder = safeDIOverrides.own0x1 { safeDIBuilder() } else { Own0x1() }
			        return Screen0(shared: shared, own0x0: own0x0, own0x1: own0x1)
			    }
			}
			#endif

			#if DEBUG
			extension Chain0 {
			    static func __safeDI_mockBuilder(safeDIOverrides: Chain0.SafeDIMockConfiguration) -> Chain0 {
			        let chain1: Chain1 = Chain1.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.chain1)
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain1) } else { Chain0(chain1: chain1) }
			    }
			}

			extension Chain1 {
			    static func __safeDI_mockBuilder(safeDIOverrides: Chain1.SafeDIMockConfiguration) -> Chain1 {
			        let chain2: Chain2 = Chain2.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.chain2)
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain2) } else { Chain1(chain2: chain2) }
			    }
			}

			extension Chain2 {
			    static func __safeDI_mockBuilder(safeDIOverrides: Chain2.SafeDIMockConfiguration) -> Chain2 {
			        let chain3 = if let safeDIBuilder = safeDIOverrides.chain3 { safeDIBuilder() } else { Chain3() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chain3) } else { Chain2(chain3: chain3) }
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
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let chain0: Chain0 = Chain0.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.chain0)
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

	@Test
	mutating func mock_entersEachConfigurationPlaceOnBoundedEntries_whenEveryScreenBuildsEveryScreenOfNextLayer() async throws {
		// A mocked root builds three screens, each of which builds every screen of the next layer through an instantiator, so
		// the root's world holds a path to a screen of layer i for each of 3^(i + 1) choices. The configuration walk enters a
		// place again only on a new entry (`NodeRecords.mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`),
		// at most sixteen per declaration, where it entered one per path, over a thousand at six layers.
		for layerCount in [3, 6] {
			let declarationCount = 3 * layerCount + 2
			#expect(try await configurationWalkWork(layerCount: layerCount) <= 16 * declarationCount)
		}
	}

	@Test
	mutating func mock_entersEachConfigurationPlaceOnBoundedEntriesBesideFrontiers_whenScreensOfEachLayerBuildEachOther() async throws {
		// Each screen has a generated mock and builds the other two screens of its layer and its twin in the next layer, so
		// every world is on a cycle, and paths through the cycles multiply with the layers; each screen also instantiates a
		// gadget, which the worlds share, so each world's walk is beside a frontier. The configuration walk enters a place
		// again only on a new entry there too (`NodeRecords.mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`),
		// at most sixteen per declaration in each world.
		for layerCount in [2, 4] {
			let declarationCount = 3 * layerCount + 2
			let worldCount = 3 * layerCount + 1
			#expect(try await frontierConfigurationWalkWork(layerCount: layerCount) <= 16 * declarationCount * worldCount)
		}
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
		.foldingMockWorldsSendableNames,
		.findingMockSendableCapture,
		.promotingMockRoot,
		.collectingTypesOfATree,
		.foldingMockRootPinColumns,
		.findingMockRootPins,
		.foldingMockWorldColumns,
		.validatingMockRootChildrenRequiringEachOther,
		.foldingPromotedTreesHiddenReceives,
		.foldingMockRootCycleLabelReach,
	]

	/// The work each loop step does for the mock root added to `rootCount` roots over a chain of `chainLength`, the
	/// outcomes of the larger module's roots, each way sharing changed a world in either module
	/// (`MockWorldSharingReport.differences`), and the larger module's comparisons of its mock roots' imports
	/// (`TypeFactsImportsObservation`), sorted.
	private mutating func workOfAddedRoot(rootCount: Int, chainLength: Int, isFeatured: Bool, pinsReceiveTwoLevelsAbove: Bool = false, fulfillsAcrossModules: Bool = false, everyLinkReceivesTheme: Bool = false, promotesOwnWrapper: Bool = false, closesRing: Bool = false, buildsSecondChain: Bool = false, themeReceivedInTwoForms: Bool = false) async throws -> ([GenerationWork.Step: Int], [MockRootTreeSkipReport], [String], [String]) {
		let (workBefore, _, differencesBefore, _) = try await work(rootCount: rootCount, chainLength: chainLength, isFeatured: isFeatured, pinsReceiveTwoLevelsAbove: pinsReceiveTwoLevelsAbove, fulfillsAcrossModules: fulfillsAcrossModules, everyLinkReceivesTheme: everyLinkReceivesTheme, promotesOwnWrapper: promotesOwnWrapper, closesRing: closesRing, buildsSecondChain: buildsSecondChain, themeReceivedInTwoForms: themeReceivedInTwoForms)
		let (workAfter, reports, differencesAfter, importComparisons) = try await work(rootCount: rootCount + 1, chainLength: chainLength, isFeatured: isFeatured, pinsReceiveTwoLevelsAbove: pinsReceiveTwoLevelsAbove, fulfillsAcrossModules: fulfillsAcrossModules, everyLinkReceivesTheme: everyLinkReceivesTheme, promotesOwnWrapper: promotesOwnWrapper, closesRing: closesRing, buildsSecondChain: buildsSecondChain, themeReceivedInTwoForms: themeReceivedInTwoForms)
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
	private mutating func work(rootCount: Int, chainLength: Int, isFeatured: Bool, pinsReceiveTwoLevelsAbove: Bool = false, fulfillsAcrossModules: Bool = false, everyLinkReceivesTheme: Bool = false, promotesOwnWrapper: Bool = false, closesRing: Bool = false, buildsSecondChain: Bool = false, themeReceivedInTwoForms: Bool = false) async throws -> ([GenerationWork.Step: Int], [MockRootTreeSkipReport], [String], [String]) {
		let fixture = Self.fixture(rootCount: rootCount, chainLength: chainLength, isFeatured: isFeatured, pinsReceiveTwoLevelsAbove: pinsReceiveTwoLevelsAbove, fulfillsAcrossModules: fulfillsAcrossModules, everyLinkReceivesTheme: everyLinkReceivesTheme, promotesOwnWrapper: promotesOwnWrapper, closesRing: closesRing, buildsSecondChain: buildsSecondChain, themeReceivedInTwoForms: themeReceivedInTwoForms)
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
	/// Where `themeReceivedInTwoForms` is set, the module also declares `ThemeReader`, which no tree builds and which
	/// receives `theme` only if available as `Theme?`, so `theme` is received in two forms in the module and the reach of
	/// unpassable cycle labels keeps it (`MockRootCycleSubtrees.candidateLabels`).
	///
	/// Where `buildsSecondChain` is set, each root also builds `Other`, which builds a second chain of `chainLength`,
	/// `OtherChain0` to `OtherChain<S - 1>`, so that the root builds two children whose subtrees each declare S labels.
	///
	/// Where `closesRing` is set, the last link instantiates an `Instantiator` of `Chain0`, so the chain closes a lazy cycle
	/// beneath `Shared`.
	///
	/// Where `fulfillsAcrossModules` is set, `Chain1` builds its `AnyThing` as a `DefaultThing` that `Impl` declares and no
	/// file imports, as `SafeDIToolFulfillerImportTests` draws it, so every mock's file imports `Impl` for a type its shared
	/// subtree builds.
	private static func fixture(rootCount: Int, chainLength: Int, isFeatured: Bool, pinsReceiveTwoLevelsAbove: Bool = false, fulfillsAcrossModules: Bool = false, everyLinkReceivesTheme: Bool = false, promotesOwnWrapper: Bool = false, closesRing: Bool = false, buildsSecondChain: Bool = false, themeReceivedInTwoForms: Bool = false) -> [String] {
		var fixture = [String]()
		for root in 0...rootCount - 1 {
			let ownLeaves = (0..<ownLeafCount).map { "Own\(root)x\($0)" }
			fixture.append(seamFixtureType(
				named: "Screen\(root)",
				declarations: [promotesOwnWrapper ? "@Received let wrapper\(root): Wrapper\(root)" : "@Instantiated let shared: Shared"] + (everyLinkReceivesTheme ? ["@Instantiated let theme: Theme"] : []) + (buildsSecondChain ? ["@Instantiated let other: Other"] : []) + ownLeaves.map { "@Instantiated let \($0.prefix(1).lowercased() + $0.dropFirst()): \($0)" },
			).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"))
			for leaf in ownLeaves {
				fixture.append(seamFixtureType(named: leaf, declarations: []))
			}
			if promotesOwnWrapper {
				fixture.append(seamFixtureType(named: "Wrapper\(root)", declarations: ["@Instantiated let shared: Shared"]))
			}
		}
		fixture.append(seamFixtureType(named: "Shared", declarations: ["@Instantiated let chain0: Chain0"] + (pinsReceiveTwoLevelsAbove ? ["@Received(onlyIfAvailable: true) let log: Log?"] : [])))
		for link in 0..<chainLength {
			var declarations = [String]()
			if link + 1 < chainLength {
				declarations.append(isFeatured && link == 2 ? "@Instantiated let chain3Builder: SendableInstantiator<Chain3>" : "@Instantiated let chain\(link + 1): Chain\(link + 1)")
			}
			if closesRing, link + 1 == chainLength {
				declarations.append("@Instantiated let chain0Builder: Instantiator<Chain0>")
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
			if everyLinkReceivesTheme {
				declarations.append("@Received let theme: Theme")
			}
			fixture.append(seamFixtureType(named: "Chain\(link)", isFinalClass: true, declarations: declarations))
		}
		if buildsSecondChain {
			fixture.append(seamFixtureType(named: "Other", declarations: ["@Instantiated let otherChain0: OtherChain0"]))
			for link in 0..<chainLength {
				fixture.append(seamFixtureType(named: "OtherChain\(link)", isFinalClass: true, declarations: link + 1 < chainLength ? ["@Instantiated let otherChain\(link + 1): OtherChain\(link + 1)"] : []))
			}
		}
		if pinsReceiveTwoLevelsAbove {
			fixture.append(seamFixtureType(named: "Log", declarations: []))
		}
		if everyLinkReceivesTheme {
			fixture.append(seamFixtureType(named: "Theme", declarations: []))
		}
		if themeReceivedInTwoForms {
			fixture.append(seamFixtureType(named: "ThemeReader", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?"]))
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

	/// The places the configuration walk of a mocked root enters, whose three screens each build every screen of the next
	/// of `layerCount` layers through an instantiator, the last layer's building a gadget.
	/// The places the configuration walks enter in a module of `layerCount` layers of three screens with generated mocks,
	/// each building the other two screens of its layer, its twin in the next layer, and a gadget the worlds share, with
	/// the mock worlds shared, so that each world's walk is beside a frontier.
	private mutating func frontierConfigurationWalkWork(layerCount: Int) async throws -> Int {
		var fixture = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen0x0Builder: Instantiator<Screen0x0>"])
			.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)")]
		for layer in 0..<layerCount {
			for screen in 0..<3 {
				let builders = (0..<3).filter { $0 != screen }.map { "@Instantiated let screen\(layer)x\($0)Builder: Instantiator<Screen\(layer)x\($0)>" }
					+ (layer + 1 < layerCount ? ["@Instantiated let screen\(layer + 1)x\(screen)Builder: Instantiator<Screen\(layer + 1)x\(screen)>"] : [])
				fixture.append(seamFixtureType(named: "Screen\(layer)x\(screen)", isFinalClass: true, declarations: ["@Instantiated let gadget: Gadget"] + builders)
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"))
			}
		}
		fixture.append(seamFixtureType(named: "Gadget", declarations: []))
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) { [fixture] in
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
				}
			}
		}
		continuation.finish()
		var enteredPlaces = 0
		for await work in stream where work.step == .enteringMockConfigurationPlaces {
			enteredPlaces += work.elementCount
		}
		return enteredPlaces
	}

	private mutating func configurationWalkWork(layerCount: Int) async throws -> Int {
		var fixture = [seamFixtureType(named: "Root", isRoot: true, declarations: (0..<3).map { "@Instantiated let screen0x\($0)Builder: Instantiator<Screen0x\($0)>" })
			.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)")]
		for layer in 0..<layerCount {
			for screen in 0..<3 {
				fixture.append(seamFixtureType(named: "Screen\(layer)x\(screen)", isFinalClass: true, declarations: layer + 1 < layerCount
						? (0..<3).map { "@Instantiated let screen\(layer + 1)x\($0)Builder: Instantiator<Screen\(layer + 1)x\($0)>" }
						: ["@Instantiated let gadget: Gadget"]))
			}
		}
		fixture.append(seamFixtureType(named: "Gadget", declarations: []))
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var enteredPlaces = 0
		for await work in stream where work.step == .enteringMockConfigurationPlaces {
			enteredPlaces += work.elementCount
		}
		return enteredPlaces
	}
}
