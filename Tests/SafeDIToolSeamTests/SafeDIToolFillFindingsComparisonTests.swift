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

/// Every root whose generator tree is built hands a test its fill findings from the tree and from its world
/// (`FillFindingsObservation`), before the tree's check throws, and `FillFindingsOracle` fails a test whose world answers
/// a kind otherwise than its tree reports it.
struct SafeDIToolFillFindingsComparisonTests: ~Copyable {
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
	mutating func generate_comparesFillFindingsOfMockRoot_whenItsTreeReportsOne() async {
		// `Live`, which fills `api` of `Home`'s public mock, receives `cache`, which the cycle of `Screen` and `Step`
		// declares again, so the mock of `Root` is rejected. Its comparison is made before the error is thrown.
		let comparisons = await fillFindingsComparisons(homeAttribute: "@Instantiable(generateMock: .public)", rootAttribute: "@Instantiable(generateMock: true)")
		// A run that read another module's stored plan and throws runs again computing it, so the root is compared once
		// per run.
		#expect(comparisons.filter { !$0.tree.isEmpty }.map(\.root) == ["mock of Root", "mock of Root"])
		#expect(comparisons.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		// The world answers the finding as the tree reports it.
		#expect(comparisons.flatMap(\.facts) == comparisons.flatMap(\.tree))
		#expect(comparisons.compactMap(\.declined) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_comparesFillFindingsOfProductionRoot_whenItsTreeReportsOne() async {
		// The same graph with `Home` a seam and `Root` a production root, whose tree fills the seam's hole.
		let comparisons = await fillFindingsComparisons(homeAttribute: "@Instantiable(generateDependencyTree: true)", rootAttribute: "@Instantiable(isRoot: true)")
		// A run that read another module's stored signature and throws runs again computing it, so the root is compared
		// once per run.
		#expect(comparisons.filter { !$0.tree.isEmpty }.map(\.root) == ["Root", "Root"])
		#expect(comparisons.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		// The world answers the finding as the tree reports it.
		#expect(comparisons.flatMap(\.facts) == comparisons.flatMap(\.tree))
		#expect(comparisons.compactMap(\.declined) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsReceiversBeneathFillOncePerDeclaration_whenEachLayerOfReadersSharesTheNext() async {
		// Each layer adds two types and doubles the paths from `Live` to a type that receives `cache`. The world's work
		// grows by the same count with each layer, which a count per path, doubling, would not.
		var workByLayers = [Int: Int]()
		for layers in [3, 4, 5] {
			let comparisons = await fillFindingsComparisons(homeAttribute: "@Instantiable(generateDependencyTree: true)", rootAttribute: "@Instantiable(isRoot: true)", live: Self.liveOverSharedReaders(layers: layers))
			#expect(comparisons.compactMap(\.declined) == [])
			// Each of the last layer's two types receives `cache`, in each of the two runs.
			#expect(comparisons.flatMap(\.tree).map(\.kindName) == Array(repeating: "declarationBoundOnCycleReentry", count: 4))
			#expect(comparisons.flatMap(\.facts) == comparisons.flatMap(\.tree))
			workByLayers[layers] = comparisons.first { $0.root == "Root" }?.factsWork
		}
		let work = [3, 4, 5].compactMap { workByLayers[$0] }
		#expect(work.count == 3)
		if work.count == 3 {
			#expect(work[1] > work[0])
			#expect(work[2] - work[1] == work[1] - work[0])
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersFindingOfRename_whenFillsTypeRenamesValueCycleDeclaresAgain() async {
		// `Live` reads `cache` only through a rename, whose fulfilling property is the receive the tree reports.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(store: Cache) {
			        self.store = store
			    }

			    @Received(fulfilledByDependencyNamed: "cache", ofType: Cache.self) let store: Cache
			}
			""",
		)
		#expect(comparisons.compactMap(\.declined) == [])
		#expect(comparisons.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(comparisons.flatMap(\.facts) == comparisons.flatMap(\.tree))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersFindingOnceForPathThatLeavesFill_whenTypeIsReachedUnderTwoParentsOnlyOneOfWhichProvidesLabel() async {
		// `Reader` receives `cache` beneath `Provider`, which declares it, and beneath `Bare`, which does not: only the
		// second path's receive leaves the fill.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(provider: Provider, bare: Bare) {
			        self.provider = provider
			        self.bare = bare
			    }

			    @Instantiated let provider: Provider
			    @Instantiated let bare: Bare
			}

			@Instantiable
			public final class Provider: Instantiable {
			    public init(cache: Cache, reader: Reader) {
			        self.cache = cache
			        self.reader = reader
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let reader: Reader
			}

			@Instantiable
			public final class Bare: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }

			    @Instantiated let reader: Reader
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}
			""",
		)
		#expect(comparisons.compactMap(\.declined) == [])
		#expect(comparisons.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(comparisons.flatMap(\.facts) == comparisons.flatMap(\.tree))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersFindingAtCallOfSeam_whenFillHoldsCallThatPassesValueCycleDeclaresAgain() async {
		// `Live` builds `Panel`, another seam of `Feat`, which receives `cache`: the call inside the fill of `api` passes it on,
		// so the fill reads the `cache` that `Screen` declares again on the cycle, at the call.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			otherSeam: """
			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    init(cache: Cache, store: Cache) {
			        self.cache = cache
			        self.store = store
			    }

			    @Received let cache: Cache
			    @Instantiated let store: Cache
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(ofRoot.map(\.declined) == [nil, nil])
		#expect(ofRoot.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(ofRoot.flatMap(\.facts) == ofRoot.flatMap(\.tree))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersFindingOfFillsOwnReceiveAlone_whenFillOfCallInsideFillBindsValueItsTypeReceives() async {
		// `Live` builds `Panel`, another seam of `Feat`, whose place `tool` `LiveTool` fills. `LiveTool` receives `cache`, a
		// field of that place, so that receive never leaves the fill of `api`, whose cycle declares `cache` again: only
		// `Live`'s own receive of `cache` is a finding.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, panel: Panel) {
			        self.cache = cache
			        self.panel = panel
			    }

			    @Received let cache: Cache
			    @Instantiated let panel: Panel
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Tool).self])
			public final class LiveTool: Instantiable, Tool {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}
			""",
			otherSeam: """
			public protocol Tool {}

			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    init(cache: Cache, tool: any Tool) {
			        self.cache = cache
			        self.tool = tool
			    }

			    @Instantiated public let cache: Cache
			    @Instantiated let tool: any Tool
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(ofRoot.map(\.declined) == [nil, nil])
		#expect(ofRoot.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(ofRoot.flatMap(\.facts) == ofRoot.flatMap(\.tree))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersRootsFindings_whenCallInsideFillPassesEnclosingFillOn() async {
		// `Live` builds `Home` again, so the call inside the fill of `api` passes that fill on: the world answers what such a
		// call hides from the fill (`TypeFactsGraph.fillReentryHidings(ofFillsOf:…)`) as the tree does.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, homeBuilder: Instantiator<Home>) {
			        self.cache = cache
			        self.homeBuilder = homeBuilder
			    }

			    @Received let cache: Cache
			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(ofRoot.allSatisfy { $0.declined == nil })
		#expect(ofRoot.flatMap(\.facts) == ofRoot.flatMap(\.tree))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersRootsFindings_whenFillHoldsTwoCallsOfSeamWhosePlaceItDoesNotFill() async {
		// `Live`, the fill of `api`, calls `Other` from two builders, each of which fills `Other`'s place of `any Store`: the
		// world's fold reaches both calls inside the same fills, and inside each the same fills again, as the tree does.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, otherBuilder: Instantiator<Other>, anotherBuilder: Instantiator<Other>) {
			        self.cache = cache
			        self.otherBuilder = otherBuilder
			        self.anotherBuilder = anotherBuilder
			    }

			    @Received let cache: Cache
			    @Instantiated let otherBuilder: Instantiator<Other>
			    @Instantiated let anotherBuilder: Instantiator<Other>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Store).self])
			public final class LiveStore: Instantiable, Store {
			    public init() {}
			}
			""",
			otherSeam: """
			public protocol Store {}

			@Instantiable(generateDependencyTree: true)
			public final class Other: Instantiable {
			    init(store: any Store) {
			        self.store = store
			    }

			    @Instantiated let store: any Store
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(ofRoot.allSatisfy { $0.declined == nil })
		#expect(ofRoot.flatMap(\.facts) == ofRoot.flatMap(\.tree))
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ofRoot.flatMap(\.treeReentryHidings))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersHidingsOfCall_whenItsFillClosesOneSimpleCycleOnSomePathsOnlyAndBuildsSeamAgain() async {
		// `Live` builds `M1` and `M2`, each of which builds the other, so `M2`'s `m1Builder` closes a cycle beneath `Live`'s
		// `entry1Builder` and not beneath its `entry2Builder`; `M2` builds `Home` again, passing the fill of `api` on. The world
		// holds one `M1` and one `M2`, one simple cycle, so the step that closes is the one back to where each path entered
		// it: the world answers what the call hides as the tree's walk does.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: Self.liveBuildingCycle(ofLength: 2, enteredAt: [1, 2]),
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(!ofRoot.flatMap(\.factsReentryHidings).contains { $0.hasSuffix(FillFindingsOracle.declinedReentryHidingsSuffix) })
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ofRoot.flatMap(\.treeReentryHidings))
		// The tree's block of the call, whose lines name the fixtures' paths, hides from the fill of `api` the labels
		// declared on the paths to the call that builds `Home` again.
		let pathLabels = ofRoot.flatMap(\.factsReentryHidings).map { block in
			block.split(separator: "\n").compactMap { line in line.range(of: " path ").map { String(line[$0.upperBound...].prefix { $0 != ":" }) } }
		}
		#expect(pathLabels == [["entry1Builder", "entry2Builder", "homeBuilder", "m1Builder", "m2Builder"], ["entry1Builder", "entry2Builder", "homeBuilder", "m1Builder", "m2Builder"]])
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersHidingsOfCall_whenCallInsideFillsCycleIsReachedBeforeStepThatCloses() async {
		// `Live` enters the cycle `M1` → `M2` → `M3` → `M1` at `M2`, and `M3` builds `Home` again before its `m1Builder` leads
		// round to `M1`, whose `m2Builder` closes the cycle: the tree reaches the call along `M2` and `M3` alone, so `M1`'s
		// `m2Builder` hides nothing from the fill. A fold that took the step that closes would hide it.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: Self.liveBuildingCycle(ofLength: 3, enteredAt: [2]),
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(ofRoot.compactMap(\.declined) == [])
		let pathLabels = ofRoot.flatMap(\.factsReentryHidings).map { block in
			block.split(separator: "\n").compactMap { line in line.range(of: " path ").map { String(line[$0.upperBound...].prefix { $0 != ":" }) } }
		}
		#expect(pathLabels == [["entry2Builder", "homeBuilder", "m1Builder", "m3Builder"], ["entry2Builder", "homeBuilder", "m1Builder", "m3Builder"]])
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersHidingsOfCall_whenCycleMemberBuildingSeamAgainInstantiatesLabelFunctionItClosesOnReceives() async {
		// `M1` receives `cache`, which `M2`, between `M1` and the step that closes the cycle on it, instantiates, and `M2`
		// builds `Home` again. The world reads which parameters `M1`'s function takes from its cycle facts, as the tree
		// binds them, so it answers the call with the tree's path declarations.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, entryBuilder: Instantiator<M1>) {
			        self.cache = cache
			        self.entryBuilder = entryBuilder
			    }

			    @Received let cache: Cache
			    @Instantiated let entryBuilder: Instantiator<M1>
			}

			@Instantiable
			public final class M1: Instantiable {
			    public init(cache: Cache, m2Builder: Instantiator<M2>) {
			        self.cache = cache
			        self.m2Builder = m2Builder
			    }

			    @Received let cache: Cache
			    @Instantiated let m2Builder: Instantiator<M2>
			}

			@Instantiable
			public final class M2: Instantiable {
			    public init(cache: Cache, m1Builder: Instantiator<M1>, homeBuilder: Instantiator<Home>) {
			        self.cache = cache
			        self.m1Builder = m1Builder
			        self.homeBuilder = homeBuilder
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let m1Builder: Instantiator<M1>
			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(!ofRoot.flatMap(\.factsReentryHidings).contains { $0.hasSuffix(FillFindingsOracle.declinedReentryHidingsSuffix) })
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ofRoot.flatMap(\.treeReentryHidings))
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersHidingsOfCallWithCycleParameterOnPath_whenFunctionFillEntersCycleAtTakesCycleParameter() async {
		// `Live` enters the cycle `Join` → `Join2` → `Join` at `Join`, whose `Reader` receives `cache`, which `Join2`, between
		// `Join` and the step that closes the cycle on it, instantiates: `Join`'s function takes `cache` as a parameter, the
		// first declaration of `cache` on the path to `B`, which builds `Home` again. The world declares it at `Join`'s level,
		// read from its cycle facts, as the tree binds it.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, joinBuilder: Instantiator<Join>) {
			        self.cache = cache
			        self.joinBuilder = joinBuilder
			    }

			    @Received let cache: Cache
			    @Instantiated let joinBuilder: Instantiator<Join>
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}

			@Instantiable
			public final class Join: Instantiable {
			    public init(reader: Reader, join2Builder: Instantiator<Join2>, bBuilder: Instantiator<B>) {
			        self.reader = reader
			        self.join2Builder = join2Builder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let join2Builder: Instantiator<Join2>
			    @Instantiated let bBuilder: Instantiator<B>
			}

			@Instantiable
			public final class Join2: Instantiable {
			    public init(cache: Cache, joinBuilder: Instantiator<Join>) {
			        self.cache = cache
			        self.joinBuilder = joinBuilder
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let joinBuilder: Instantiator<Join>
			}

			@Instantiable
			public final class B: Instantiable {
			    public init(homeBuilder: Instantiator<Home>) {
			        self.homeBuilder = homeBuilder
			    }

			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(!ofRoot.flatMap(\.factsReentryHidings).contains { $0.hasSuffix(FillFindingsOracle.declinedReentryHidingsSuffix) })
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ofRoot.flatMap(\.treeReentryHidings))
		// The path's `cache` is the parameter `Join`'s function takes, declared where `Reader` receives it.
		let cacheLines = ofRoot.flatMap(\.factsReentryHidings).flatMap { $0.split(separator: "\n") }.filter { $0.contains(" path cache: ") }
		#expect(cacheLines.count == 2)
		#expect(cacheLines.allSatisfy { $0.contains("cache: Cache of Reader at ") && $0.contains(" taking Join reason other") })
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declinesHidingsOfCall_whenFunctionItsFillsCycleClosesOnTakesOtherParametersAtAnotherPlace() async {
		// `Live` builds both `Join` and `Join2`, which build each other, so the fill enters their cycle at either. Entered at
		// `Join`, the cycle closes on `Join`, whose function takes `cache`, which `Reader` receives and `Join2` instantiates;
		// entered at `Join2`, it closes on `Join2`, and `Join`'s function takes nothing. Which place a path builds follows the
		// members of the cycle above it, which the fold does not keep, so the world declines the call.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, joinBuilder: Instantiator<Join>, join2Builder: Instantiator<Join2>) {
			        self.cache = cache
			        self.joinBuilder = joinBuilder
			        self.join2Builder = join2Builder
			    }

			    @Received let cache: Cache
			    @Instantiated let joinBuilder: Instantiator<Join>
			    @Instantiated let join2Builder: Instantiator<Join2>
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}

			@Instantiable
			public final class Join: Instantiable {
			    public init(reader: Reader, join2Builder: Instantiator<Join2>, bBuilder: Instantiator<B>) {
			        self.reader = reader
			        self.join2Builder = join2Builder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let join2Builder: Instantiator<Join2>
			    @Instantiated let bBuilder: Instantiator<B>
			}

			@Instantiable
			public final class Join2: Instantiable {
			    public init(cache: Cache, joinBuilder: Instantiator<Join>) {
			        self.cache = cache
			        self.joinBuilder = joinBuilder
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let joinBuilder: Instantiator<Join>
			}

			@Instantiable
			public final class B: Instantiable {
			    public init(homeBuilder: Instantiator<Home>) {
			        self.homeBuilder = homeBuilder
			    }

			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ["call home: Home of Home\n  closes a cycle", "call home: Home of Home\n  closes a cycle"])
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersHidingsOfCallWithCycleParameterOnPath_whenFillsRootIsOnCycleItsFunctionClosesOn() async {
		// `Live`, the fill's root, receives `cache` and builds `M`, which instantiates `cache`, builds `Live` again and builds
		// `Home` again: the cycle closes on `Live`'s function, which takes `cache`, declared at the root's level as the
		// tree binds it.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, mBuilder: Instantiator<M>) {
			        self.cache = cache
			        self.mBuilder = mBuilder
			    }

			    @Received let cache: Cache
			    @Instantiated let mBuilder: Instantiator<M>
			}

			@Instantiable
			public final class M: Instantiable {
			    public init(cache: Cache, liveBuilder: Instantiator<Live>, homeBuilder: Instantiator<Home>) {
			        self.cache = cache
			        self.liveBuilder = liveBuilder
			        self.homeBuilder = homeBuilder
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let liveBuilder: Instantiator<Live>
			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(!ofRoot.flatMap(\.factsReentryHidings).contains { $0.hasSuffix(FillFindingsOracle.declinedReentryHidingsSuffix) })
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ofRoot.flatMap(\.treeReentryHidings))
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declinesHidingsOfCall_whenItsFillHoldsTwoCyclesSharingMemberAndBuildsSeamAgain() async {
		// `T` builds `C` and `D`, each of which builds `T` again, and `C` builds `Home` again: two cycles share `T`, so which
		// step closes beneath `T` follows the path, and the world declines the call.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, tBuilder: Instantiator<T>) {
			        self.cache = cache
			        self.tBuilder = tBuilder
			    }

			    @Received let cache: Cache
			    @Instantiated let tBuilder: Instantiator<T>
			}

			@Instantiable
			public final class T: Instantiable {
			    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {
			        self.cBuilder = cBuilder
			        self.dBuilder = dBuilder
			    }

			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let dBuilder: Instantiator<D>
			}

			@Instantiable
			public final class C: Instantiable {
			    public init(tBuilder: Instantiator<T>, homeBuilder: Instantiator<Home>) {
			        self.tBuilder = tBuilder
			        self.homeBuilder = homeBuilder
			    }

			    @Instantiated let tBuilder: Instantiator<T>
			    @Instantiated let homeBuilder: Instantiator<Home>
			}

			@Instantiable
			public final class D: Instantiable {
			    public init(tBuilder: Instantiator<T>) {
			        self.tBuilder = tBuilder
			    }

			    @Instantiated let tBuilder: Instantiator<T>
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(ofRoot.flatMap(\.factsReentryHidings) == ["call home: Home of Home\n  closes a cycle", "call home: Home of Home\n  closes a cycle"])
		#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsFillsCycleInWorkThatGrowsWithItsLength_whenCycleInsideFillGrows() async {
		// `Live` enters a cycle of `M1` … `Mn`, the last of which builds `Home` again: the fold keys each member by where its
		// path entered the cycle, once here, so its work grows by the same count with each four members, which a count per
		// path round the cycle, or per entry and member, would not. A world that holds a cycle keeps its tree in a build
		// (`NodeRecordRefusal.cycle`), so only the comparison runs the fold, and its work is the comparison's.
		var workByLength = [Int]()
		for length in [4, 8, 12] {
			let comparisons = await fillFindingsComparisons(
				homeAttribute: "@Instantiable(generateDependencyTree: true)",
				rootAttribute: "@Instantiable(isRoot: true)",
				live: Self.liveBuildingCycle(ofLength: length, enteredAt: [1]),
			)
			let ofRoot = comparisons.filter { $0.root == "Root" }
			#expect(ofRoot.compactMap(\.declined) == [])
			#expect(ofRoot.flatMap { FillFindingsOracle.issues(of: $0) } == [])
			workByLength.append(ofRoot.first?.factsWork ?? 0)
		}
		#expect(workByLength[1] > workByLength[0])
		#expect(workByLength[2] - workByLength[1] == workByLength[1] - workByLength[0])
	}

	/// `Live`, which fills `api`, builds the members of a cycle `M1` … `M<length>`, each building the next and the last the
	/// first, at the positions `enteredAt`, as `entry<position>Builder`; the last member builds `Home` again.
	private static func liveBuildingCycle(ofLength length: Int, enteredAt entries: [Int]) -> String {
		var declarations = """
		@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
		public final class Live: Instantiable, Api {
		    public init(cache: Cache\(entries.map { ", entry\($0)Builder: Instantiator<M\($0)>" }.joined())) {
		        self.cache = cache
		\(entries.map { "        self.entry\($0)Builder = entry\($0)Builder\n" }.joined())    }

		    @Received let cache: Cache
		\(entries.map { "    @Instantiated let entry\($0)Builder: Instantiator<M\($0)>\n" }.joined())}
		"""
		for member in 1...length {
			let next = member == length ? 1 : member + 1
			let buildsHome = member == length
			declarations += """


			@Instantiable
			public final class M\(member): Instantiable {
			    public init(m\(next)Builder: Instantiator<M\(next)>\(buildsHome ? ", homeBuilder: Instantiator<Home>" : "")) {
			        self.m\(next)Builder = m\(next)Builder
			\(buildsHome ? "        self.homeBuilder = homeBuilder\n" : "")    }

			    @Instantiated let m\(next)Builder: Instantiator<M\(next)>
			\(buildsHome ? "    @Instantiated let homeBuilder: Instantiator<Home>\n" : "")}
			"""
		}
		return declarations
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declinesRoot_whenFillClosesCycleOnItsPathBesideCallsFill() async {
		// `DefaultWidget`, which fills `widget` of `Inner`'s tree, builds `pane` for `PaneA` again, closing a cycle on the
		// path to its place, and calls `Deep`, whose `gizmo` it fills: the closer is the outer fill's to judge, while the
		// tree records none inside a call's fill, so the world declines the root.
		let comparisons = await fillFindingsComparisons(ofRootFilling: """
		@Instantiable(fulfillingAdditionalTypes: [(any Widget).self])
		public final class DefaultWidget: Instantiable, Widget {
		    public init(pane: any Pane, deep: Deep) {
		        self.pane = pane
		        self.deep = deep
		    }

		    @Instantiated(fulfilledByType: "PaneA") let pane: any Pane
		    @Instantiated let deep: Deep
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Gizmo).self])
		public final class DefaultGizmo: Instantiable, Gizmo {
		    public init() {}
		}
		""", throws: true)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(ofRoot.allSatisfy { $0.declined == "a fill that builds a scope of its place’s path holds a cycle" })
		#expect(ofRoot.flatMap(\.tree).map(\.kindName).allSatisfy { $0 == "closesCycleInSeamTree" })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersRoot_whenScopeBeneathFillBuildingRouteLabelIsReachedInsideAndOutsideCallsFill() async {
		// In `Root`'s mock, which calls `Inner`'s public mock, `DefaultWidget` fills `widget` and builds a `pane` of its own,
		// a label of the route to its place, and both it and `DefaultGizmo`,
		// which fills `Deep`'s `gizmo` inside it, build a `Log`, whose `sink` is one declaration of the world for two of the
		// tree's, one inside the call's fill and one outside it: the world records the open scope only on the route outside
		// the call's fill, as the tree does, and answers the root.
		let comparisons = await fillFindingsComparisons(ofRootFilling: """
		@Instantiable
		public final class Panel: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Sink: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Log: Instantiable {
		    public init(sink: Sink) {
		        self.sink = sink
		    }

		    @Instantiated let sink: Sink
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Widget).self])
		public final class DefaultWidget: Instantiable, Widget {
		    public init(pane: Panel, log: Log, deep: Deep) {
		        self.pane = pane
		        self.log = log
		        self.deep = deep
		    }

		    @Instantiated let pane: Panel
		    @Instantiated let log: Log
		    @Instantiated let deep: Deep
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Gizmo).self])
		public final class DefaultGizmo: Instantiable, Gizmo {
		    public init(log: Log) {
		        self.log = log
		    }

		    @Instantiated let log: Log
		}
		""", calledAttribute: "@Instantiable(generateMock: .public)", rootAttribute: "@Instantiable(generateMock: true)", throws: false)
		let ofRoot = comparisons.filter { $0.root == "mock of Root" }
		#expect(!ofRoot.isEmpty)
		#expect(ofRoot.allSatisfy { $0.declined == nil })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFindingFromWorldInPlaceOfTree_whenScopeBeneathFillBuildingRouteLabelIsReachedInsideAndOutsideSeamCallsFill() async {
		// As above, with `Inner` and `Deep` seams that `Root`'s tree calls, and `DefaultWidget` receiving `PaneA`'s `rowMaker`,
		// which builds the place `DefaultWidget` fills: `Log`'s `sink` is one declaration of the world for two of the tree's,
		// one inside `Deep`'s fill and one outside it. The world answers the root, whose finding a build reports from it in
		// place of the tree (`FillFindingsFromFacts.reportedInPlaceOfTree`), and the oracle holds its diagnostics to the tree's.
		let comparisons = await fillFindingsComparisons(ofRootFilling: """
		@Instantiable
		public final class Panel: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Sink: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Log: Instantiable {
		    public init(sink: Sink) {
		        self.sink = sink
		    }

		    @Instantiated let sink: Sink
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Widget).self])
		public final class DefaultWidget: Instantiable, Widget {
		    public init(pane: Panel, log: Log, deep: Deep, rowMaker: Instantiator<RowA>) {
		        self.rowMaker = rowMaker
		        self.pane = pane
		        self.log = log
		        self.deep = deep
		    }

		    @Instantiated let pane: Panel
		    @Instantiated let log: Log
		    @Instantiated let deep: Deep
		    @Received let rowMaker: Instantiator<RowA>
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Gizmo).self])
		public final class DefaultGizmo: Instantiable, Gizmo {
		    public init(log: Log) {
		        self.log = log
		    }

		    @Instantiated let log: Log
		}
		""", throws: true)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(!ofRoot.isEmpty)
		#expect(ofRoot.allSatisfy { $0.declined == nil && $0.facts.map(\.kindName) == ["receivesInstantiatorBuildingSite"] })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersFindingOfFillsOwnReceiveAlone_whenFillBuildingRouteLabelHoldsCallsFillReadingFieldItsCallCarries() async {
		// As above, with `Live` building a `screen` of its own, a label of the route to its place, so the world judges each
		// read on the routes that build the scopes above it, and enters `LiveTool`'s fill only beneath what it declares:
		// `LiveTool`'s receive of `cache` still never leaves the fill of `api`.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable
			public final class Gauge: Instantiable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache, screen: Gauge, panel: Panel) {
			        self.cache = cache
			        self.screen = screen
			        self.panel = panel
			    }

			    @Received let cache: Cache
			    @Instantiated let screen: Gauge
			    @Instantiated let panel: Panel
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Tool).self])
			public final class LiveTool: Instantiable, Tool {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}
			""",
			otherSeam: """
			public protocol Tool {}

			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    init(cache: Cache, tool: any Tool) {
			        self.cache = cache
			        self.tool = tool
			    }

			    @Instantiated public let cache: Cache
			    @Instantiated let tool: any Tool
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(ofRoot.map(\.declined) == [nil, nil])
		#expect(ofRoot.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(ofRoot.flatMap(\.facts) == ofRoot.flatMap(\.tree))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersReadEscapingOneOfTwoCallsFills_whenTwoCallsInsideFillShareFulfiller() async {
		// `Live` builds `Panel` and `Gauge`, two seams of `Feat`, and `LiveTool` fills the `tool` of both: one declaration of
		// the world beneath two fills that declare different fields. `LiveTool` receives `cache`, a field of `Panel`'s place
		// and not of `Gauge`'s, so beneath `Gauge`'s fill it reads the `cache` that `Screen` declares again on the cycle: the
		// world enters the shared node for every label some fill above it leaves undeclared, and reports what the tree
		// reports.
		let comparisons = await fillFindingsComparisons(
			homeAttribute: "@Instantiable(generateDependencyTree: true)",
			rootAttribute: "@Instantiable(isRoot: true)",
			live: """
			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(panel: Panel, gauge: Gauge) {
			        self.panel = panel
			        self.gauge = gauge
			    }

			    @Instantiated let panel: Panel
			    @Instantiated let gauge: Gauge
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Tool).self])
			public final class LiveTool: Instantiable, Tool {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}
			""",
			otherSeam: """
			public protocol Tool {}

			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    init(cache: Cache, tool: any Tool) {
			        self.cache = cache
			        self.tool = tool
			    }

			    @Instantiated public let cache: Cache
			    @Instantiated let tool: any Tool
			}

			@Instantiable(generateDependencyTree: true)
			public final class Gauge: Instantiable {
			    init(token: Cache, tool: any Tool) {
			        self.token = token
			        self.tool = tool
			    }

			    @Instantiated public let token: Cache
			    @Instantiated let tool: any Tool
			}
			""",
		)
		let ofRoot = comparisons.filter { $0.root == "Root" }
		#expect(ofRoot.map(\.declined) == [nil, nil])
		#expect(ofRoot.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(ofRoot.flatMap(\.facts) == ofRoot.flatMap(\.tree))
	}

	@Test
	func issues_isEmpty_whenWorldDeclinesRoot() {
		let finding = FillFindingsComparison.Finding(kindName: "fieldNotReadable", diagnostics: ["File.swift:1:1: error: unreadable"])
		#expect(FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: ["fieldNotReadable"], tree: [finding], facts: [], declined: "a route hands a fill a memo")) == [])
	}

	@Test
	func issues_namesRoot_whenTreeReportsFindingOfAnsweredKindItsWorldLacks() {
		let finding = FillFindingsComparison.Finding(kindName: "fieldNotReadable", diagnostics: ["File.swift:1:1: error: unreadable"])
		let issues = FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: ["fieldNotReadable"], tree: [finding], facts: []))
		#expect(issues == ["""
		The world of Root answers other fill findings than its tree reports.
		tree:
		fieldNotReadable: File.swift:1:1: error: unreadable
		world:
		"""])
	}

	@Test
	func issues_isEmpty_whenWorldAnswersTreesFindingsOfTheKindsItAnswers() {
		let answered = FillFindingsComparison.Finding(kindName: "fieldNotReadable", diagnostics: ["File.swift:1:1: error: unreadable"])
		let unanswered = FillFindingsComparison.Finding(kindName: "closesCycleInSeamTree", diagnostics: ["File.swift:2:1: error: cycle"])
		#expect(FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: ["fieldNotReadable"], tree: [unanswered, answered], facts: [answered])) == [])
	}

	@Test
	func issues_namesKind_whenWorldReportsFindingOfKindItDoesNotAnswer() {
		let finding = FillFindingsComparison.Finding(kindName: "closesCycleInSeamTree", diagnostics: ["File.swift:2:1: error: cycle"])
		let issues = FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: [], tree: [finding], facts: [finding]))
		#expect(issues == ["The world of Root reports fill findings of kinds it does not answer: [\"closesCycleInSeamTree\"]"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Live`, which fills `api` of `Home`'s tree, receiving `cache` itself.
	private static let liveReceivingCache = """
	@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
	public final class Live: Instantiable, Api {
	    public init(cache: Cache) {
	        self.cache = cache
	    }

	    @Received let cache: Cache
	}
	"""

	/// `Live` over `layers` layers of two types, each of which builds both types of the next layer, the last layer's
	/// receiving `cache`: the types grow by two a layer, and the paths from `Live` to a receive double.
	private static func liveOverSharedReaders(layers: Int) -> String {
		var declarations = ["""
		@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
		public final class Live: Instantiable, Api {
		    public init(first: Layer1First, second: Layer1Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: Layer1First
		    @Instantiated let second: Layer1Second
		}
		"""]
		for layer in 1...layers {
			for name in ["First", "Second"] {
				if layer == layers {
					declarations.append("""
					@Instantiable
					public final class Layer\(layer)\(name): Instantiable {
					    public init(cache: Cache) {
					        self.cache = cache
					    }

					    @Received let cache: Cache
					}
					""")
				} else {
					declarations.append("""
					@Instantiable
					public final class Layer\(layer)\(name): Instantiable {
					    public init(first: Layer\(layer + 1)First, second: Layer\(layer + 1)Second) {
					        self.first = first
					        self.second = second
					    }

					    @Instantiated let first: Layer\(layer + 1)First
					    @Instantiated let second: Layer\(layer + 1)Second
					}
					""")
				}
			}
		}
		return declarations.joined(separator: "\n\n")
	}

	/// The comparisons of the run of module `App`, which throws, over a graph whose fill of `Home`'s hole, built of
	/// `live`, reads a value a cycle of `Home`'s tree declares again.
	private mutating func fillFindingsComparisons(homeAttribute: String, rootAttribute: String, live: String = Self.liveReceivingCache, otherSeam: String = "") async -> [FillFindingsComparison] {
		let modules = [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContentByFilePath: ["Core.swift": """
			public protocol Api {}

			@Instantiable
			public final class Cache: Instantiable {
			    public init() {}
			}
			"""]),
			ModuleFixture(name: "Feat", packageName: "Shop", swiftFileContentByFilePath: ["Feat.swift": """
			import Core

			\(homeAttribute)
			public final class Home: Instantiable {
			    init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable
			public final class Screen: Instantiable {
			    init(cache: Cache, stepBuilder: Instantiator<Step>) {
			        self.cache = cache
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let stepBuilder: Instantiator<Step>
			}

			@Instantiable
			public final class Step: Instantiable {
			    init(api: any Api, screenBuilder: Instantiator<Screen>) {
			        self.api = api
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let api: any Api
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}

			\(otherSeam)
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["Live.swift": """
			import Core
			import Feat

			\(live)

			\(rootAttribute)
			public final class Root: Instantiable {
			    init(home: Home) {
			        self.home = home
			    }

			    @Instantiated let home: Home
			}
			"""], dependencies: ["Core", "Feat"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: FillFindingsComparison.self)
		await #expect(throws: (any Error).self) {
			try await FillFindingsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var comparisons = [FillFindingsComparison]()
		for await comparison in stream {
			comparisons.append(comparison)
		}
		return comparisons
	}

	/// The comparisons of a run whose module `App` declares `appDeclarations` and `Root`, which builds `Inner`, whose
	/// `widget` the declarations fill, beside `Deep`, whose `gizmo` they may fill: both of `Feature`, declared with
	/// `calledAttribute`, and `Root` with `rootAttribute`.
	private mutating func fillFindingsComparisons(ofRootFilling appDeclarations: String, calledAttribute: String = "@Instantiable(generateDependencyTree: true)", rootAttribute: String = "@Instantiable(isRoot: true)", throws expectsError: Bool) async -> [FillFindingsComparison] {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Feature.swift": """
			public protocol Pane {}

			public protocol Widget {}

			public protocol Gizmo {}

			@Instantiable
			public final class Cache: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class RowA: Instantiable {
			    public init(widget: any Widget) {
			        self.widget = widget
			    }

			    @Instantiated let widget: any Widget
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Pane).self])
			public final class PaneA: Instantiable, Pane {
			    public init(rowMaker: Instantiator<RowA>) {
			        self.rowMaker = rowMaker
			    }

			    @Instantiated let rowMaker: Instantiator<RowA>
			}

			\(calledAttribute)
			public final class Inner: Instantiable {
			    init(pane: any Pane, cache: Cache) {
			        self.pane = pane
			        self.cache = cache
			    }

			    @Instantiated(fulfilledByType: "PaneA") let pane: any Pane
			    @Instantiated let cache: Cache
			}

			@Instantiable
			public final class RowB: Instantiable {
			    public init(gizmo: any Gizmo) {
			        self.gizmo = gizmo
			    }

			    @Instantiated let gizmo: any Gizmo
			}

			\(calledAttribute)
			public final class Deep: Instantiable {
			    init(cache: Cache, row: RowB) {
			        self.cache = cache
			        self.row = row
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let row: RowB
			}
			"""]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["App.swift": """
			import Feature

			\(appDeclarations)

			\(rootAttribute)
			public final class Root: Instantiable {
			    public init(inner: Inner) {
			        self.inner = inner
			    }

			    @Instantiated let inner: Inner
			}
			"""], dependencies: ["Feature"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: FillFindingsComparison.self)
		do {
			try await FillFindingsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
			#expect(!expectsError)
		} catch {
			#expect(expectsError, "\(error)")
		}
		continuation.finish()
		var comparisons = [FillFindingsComparison]()
		for await comparison in stream {
			comparisons.append(comparison)
		}
		return comparisons
	}
}
