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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What makes `generate` build a root's place tree (`TreeForcer`): a root node records lay out, which nothing else reads
/// the tree of, builds none, a root of a module with seams that is none of its own seams included, and
/// `--tree-forcers-output` lists, for each root and seam, what made the run build its tree.
struct SafeDIToolTreeForcerTests: ~Copyable {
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
	mutating func generate_buildsNoTree_whenNodeRecordsLayOutEveryRootAndNothingElseReadsTrees() async throws {
		// `Looping`'s cycle runs through `Inner`, beneath which `Detail` receives `tag` lazily and `Badge` receives it by
		// value: the labels its world's facts find no one parameter can pass are none, so its records lay it out, cycle and
		// all, as they lay out `Plain`.
		let (forcers, heldTaskCounts) = try await treeForcers(of: Self.plainAndLoopingRoots)
		#expect(forcers == """
		Looping\tnone
		Plain\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
		// A tree's code tasks are counted once its code is planned: no root built one.
		#expect(heldTaskCounts == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_listsEachMockRootWithWhatItsWalkFellBackFor_whenRunGeneratesMocks() async throws {
		let (forcers, _) = try await treeForcersAndGeneratedFiles(of: [
			"""
			public protocol Api: Sendable {}

			@Instantiable(generateMock: .public)
			public struct Holder: Instantiable {
			    init(api: any Api) {
			        self.api = api
			    }

			    @Instantiated let api: any Api
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Plain: Instantiable {
			    public init(service: Service) {
			        self.service = service
			    }

			    @Instantiated let service: Service
			}
			""",
			seamFixtureType(named: "Service", declarations: []),
		], generatesAsRunNoTestObserves: true)
		// As a build runs it: `Plain`'s mock is laid out from its node records; `Holder`'s public mock instantiates a
		// protocol no type in the module fulfills, a hole its world answers the check of fills for, so it is laid out from
		// its world too. Neither counts toward the roots that built a tree, which are the module's production roots and seams.
		#expect(forcers == """
		mock root\tHolder\tnone
		mock root\tPlain\tnone
		roots that built a tree: 0 of 0
		mock roots listed: 2

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_listsWhatMockRootsWalkFellBackFor_whenItsRecordsRefuseIt() async throws {
		let (forcers, _) = try await treeForcersAndGeneratedFiles(of: [
			"""
			@Instantiable(generateMock: true)
			public actor Root: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"""
			@Instantiable
			public actor Worker: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(tag: @autoclosure @escaping @Sendable () -> String = "tag") {
			        self.tag = tag
			    }

			    let tag: @Sendable () -> String
			}
			""",
		], generatesAsRunNoTestObserves: true)
		// `Root`'s `Worker`, an actor, is handed `Leaf`, whose `@Sendable` autoclosure default `Root`'s records do not lay out
		// yet, so `Root`'s mock is walked from its tree and lists why.
		#expect(forcers == """
		mock root\tRoot\tmock built after records refused (mockDefaultValuedParameter)
		roots that built a tree: 0 of 0
		mock roots listed: 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_listsMockRootsWalk_whenLoopMemberIsMadeAgainWithoutItsLevelByAnotherMember() async throws {
		let (forcers, _) = try await treeForcersAndGeneratedFiles(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(t5Builder: SendableInstantiator<T5>, t1: T1, anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>, service: Service) {
			        self.t5Builder = t5Builder
			        self.t1 = t1
			        self.anyT3Builder = anyT3Builder
			        self.service = service
			    }

			    @Instantiated let t5Builder: SendableInstantiator<T5>
			    @Instantiated let t1: T1
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>
			    @Instantiated let service: Service
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable, @unchecked Sendable {
			    public init(anyT5Builder: ErasedInstantiator<T2, AnyT5>, anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>?) {
			        self.anyT5Builder = anyT5Builder
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<T2, AnyT5>
			    @Received(onlyIfAvailable: true) let anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>?
			}
			""",
			"""
			@Instantiable
			public final class T2: Instantiable, @unchecked Sendable {
			    public init(t3Builder: Instantiator<T3>, t5Builder: SendableInstantiator<T5>) {
			        self.t3Builder = t3Builder
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t3Builder: Instantiator<T3>
			    @Received let t5Builder: SendableInstantiator<T5>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable, @unchecked Sendable {
			    public init(t1: T3?, t2Builder: SendableInstantiator<T2>, t5Builder: SendableInstantiator<T5>) {
			        self.t1 = t1
			        self.t2Builder = t2Builder
			        self.t5Builder = t5Builder
			    }

			    @Forwarded let t1: T3?
			    @Instantiated let t2Builder: SendableInstantiator<T2>
			    @Received let t5Builder: SendableInstantiator<T5>
			}

			public final class AnyT3: Sendable {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}
			""",
			"""
			@Instantiable
			public final class T5: Instantiable, @unchecked Sendable {
			    public init(t2: T2, t1Builder: SendableInstantiator<T1>, service: Service) {
			        self.t2 = t2
			        self.t1Builder = t1Builder
			        self.service = service
			    }

			    @Forwarded let t2: T2
			    @Instantiated let t1Builder: SendableInstantiator<T1>
			    @Received let service: Service
			}

			public final class AnyT5: Sendable {
			    public init(_ value: T5) {
			        self.value = value
			    }

			    public let value: T5
			}
			""",
			"""
			@Instantiable
			public final class Service: Instantiable, Sendable {
			    public init() {}
			}
			""",
		], generatesAsRunNoTestObserves: true)
		// `anyT3Builder` and `t5Builder` make each other again, through `T3` and `T2`, with no level of the loop to hand
		// their functions the places entered above them, so `Root`'s mock keeps its walk, which compiles.
		#expect(forcers == """
		mock root\tRoot\tmock built after records refused (cycleMemberBuiltTwoWays)
		roots that built a tree: 0 of 0
		mock roots listed: 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForTheDOTGraph_whenRunDrawsDOTGraph() async throws {
		// The graph is drawn from each root's world's facts (`TypeFactsDOT.init(graph:)`), so drawing it forces no tree:
		// both roots, `Looping`'s cycle included, are laid out from their records, as they are without the graph.
		let (forcers, heldTaskCounts) = try await treeForcers(of: Self.plainAndLoopingRoots, buildDOTFileOutput: true)
		#expect(forcers == """
		Looping\tnone
		Plain\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
		#expect(heldTaskCounts == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenItsNodeRecordsAcceptItsWorld() async throws {
		let (forcers, heldTaskCounts) = try await treeForcers(
			of: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
				seamFixtureType(named: "Service", declarations: []),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		// Node records lay out the root's world, which calls the seam and passes it no fill, and the seam's own world, so
		// neither builds a tree.
		#expect(forcers == """
		Root\tnone
		Screen\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
		#expect(heldTaskCounts == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryTreeOfSeamWorld_whenSeamWorldLayoutIsSwitchedOff() async throws {
		let (forcers, _) = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await treeForcers(
				of: [
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
					seamFixtureType(named: "Service", declarations: []),
				],
				moduleMembershipArguments: ["--module-name", "Feature"],
			)
		}
		// The world node records lay out with the switch on (`generate_buildsNoTreeForSeamsOwnRoot_whenItsNodeRecordsAcceptItsWorld`)
		// builds both trees with it off.
		#expect(forcers == """
		Root\tseam world
		Screen\tseam world
		roots that built a tree: 2 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRootFromNodeRecords_whenRunNoTestObservesBuildsItsTree() async throws {
		// With the seam world's layout switched off the seam's own root keeps its tree, and a run no test observes, which
		// keeps the root's scope for `--tree-forcers-output`, lays the root out from its node records, which accept its
		// world (`laidOutOwnSeamRootCode`): the code the observed run plans from the tree.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
			seamFixtureType(named: "Service", declarations: []),
		]
		let observed = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await treeForcersAndGeneratedFiles(of: files, generatesAsRunNoTestObserves: false)
		}
		let unobserved = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await treeForcersAndGeneratedFiles(of: files, generatesAsRunNoTestObserves: true)
		}
		#expect(unobserved.forcers == """
		Root\tseam world
		Screen\tseam world
		roots that built a tree: 2 of 2
		mock roots listed: 0

		""")
		#expect(unobserved.generatedFiles == observed.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRootWithNoComparisonTree_whenRunNoTestObservesListsTreeForcers() async throws {
		// A run no test observes that lists what forced each tree lays the seam's own root out from its node records and
		// builds no tree beside them to compare: the code the observed run lays out.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
			seamFixtureType(named: "Service", declarations: []),
		]
		let observed = try await treeForcersAndGeneratedFiles(of: files, generatesAsRunNoTestObserves: false)
		let unobserved = try await treeForcersAndGeneratedFiles(of: files, generatesAsRunNoTestObserves: true)
		#expect(unobserved.forcers == """
		Root\tnone
		Screen\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
		#expect(unobserved.generatedFiles == observed.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenItsWorldCallsAnotherSeam() async throws {
		let (forcers, _) = try await treeForcers(
			of: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: Service"]),
				seamFixtureType(named: "Service", declarations: []),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		// Node records answer a call of a seam as the tree's checks would: they refuse a filled call, and their reads refuse a
		// call whose tier omits a value the world provides (`ownSeamRootLayout`), so the seam that makes the call builds no
		// tree either.
		#expect(forcers == """
		Root\tnone
		Panel\tnone
		Screen\tnone
		roots that built a tree: 0 of 3
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenCycleMemberOfItsWorldMayBeBuiltTwoWays() async throws {
		let (forcers, _) = try await treeForcers(of: Self.seamWithLinkBack(leafReceivesOnlyIfAvailable: false), moduleMembershipArguments: ["--module-name", "Feature"])
		// `First` is built beneath `Home` and again by the builder beneath `Second`: node records lay the world out from the
		// per-type plan of its cycles, as they lay out a root's, and every test compares that code with the tree's
		// (`NodeRecordsChecks`).
		#expect(forcers == """
		Home\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeOfPlacelessSeam_whenRunNoTestObservesLaysItsOwnRootOutFromNodeRecords() async throws {
		// `Screen`'s tree holds no place, so its signature is read from its facts, and a run no test observes, which names
		// no refusal, lays its own root out from its node records: no tree is built of it, or of the root that calls it.
		let fallbacks = try await treeFallbacksOfRunNoTestObserves(of: Self.rootCallingPlacelessSeam)

		#expect(fallbacks == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeOfSeamHoldingHoleSite_whenRunNoTestObservesLaysItsOwnRootOutFromNodeRecords() async throws {
		// `Home`'s `Screen` instantiates `any Api`, which `Feature` does not fulfill: a site of `Home`'s own, whose hole its
		// facts give, so its signature's pass builds no tree, and a run no test observes lays its own root out from its node
		// records, which write the site's code from the seam's holes.
		let fallbacks = try await treeFallbacksOfRunNoTestObserves(of: [
			"public protocol Api {}",
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", declarations: ["@Instantiated let api: any Api"]),
		])

		#expect(fallbacks == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_countsTreeOfPlacelessSeamWithItsReason_whenSeamWorldLayoutIsSwitchedOff() async throws {
		// The same run with the seam world's layout switched off builds both trees, each counted with why.
		let fallbacks = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await treeFallbacksOfRunNoTestObserves(of: Self.rootCallingPlacelessSeam)
		}

		// The root's tree counts as a seam-world root's and as a production root's (`TreeFallback`).
		#expect(fallbacks == [
			"Root\tproduction root tree\tseam world",
			"Root\tseam-world root tree\tseam world",
			"Screen\tseam own root tree\tseam world layout switched off",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenCycleMemberMayBeBuiltTwoWaysAndTypeReceivesOnlyIfAvailable() async throws {
		let (forcers, _) = try await treeForcers(of: Self.seamWithLinkBack(leafReceivesOnlyIfAvailable: true), moduleMembershipArguments: ["--module-name", "Feature"])
		// Node records accept the world, whose variants' functions take a read only if available as a parameter, so a seam's
		// own world is laid out from them as a root's is (`ownSeamRootLayout`).
		#expect(forcers == """
		Home\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenEveryCycleMemberOfItsWorldIsBuiltOneWay() async throws {
		let (forcers, _) = try await treeForcers(
			of: [
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let first: First"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let secondBuilder: Instantiator<Second>"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let firstBuilder: Instantiator<First>"]),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		// A world whose cycles close on the place that builds each member is laid out from its node records, as a root's is.
		#expect(forcers == """
		Home\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenItsWorldHoldsHole() async throws {
		// `Home`'s `Screen` instantiates `any Api`, which `Feature` does not fulfill: a hole, whose site's code node records
		// write from the seam's holes, which its signature settled.
		let forcersByRoot = try await treeForcersReported(byModules: [
			ModuleFixture(
				name: "Feature",
				packageName: "App",
				swiftFileContent: [
					"public protocol Api {}",
					seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let screen: Screen"]),
					seamFixtureType(named: "Screen", declarations: ["@Instantiated let api: any Api"]),
				],
				dependencies: [],
			),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class DefaultApi: Instantiable, Api {
				    public init() {}
				}
				""",
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
			], dependencies: ["Feature"]),
		])
		#expect(forcersByRoot["Home"] == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsOnlySeamsOwnRootsTree_whenRunDrawsDOTGraph() async throws {
		// A seam's own root is drawn from the tree its signature keeps; every other root is drawn from its world's facts.
		let (forcers, _) = try await treeForcers(
			of: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
				seamFixtureType(named: "Service", declarations: []),
			],
			buildDOTFileOutput: true,
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tnone
		Screen\tseam world
		roots that built a tree: 1 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppRootsTree_whenModuleHoldsSeamAndNodeRecordsRefuseRootsWorld() async throws {
		// `Root` builds `Step` through an `Instantiator` and through a `SendableInstantiator`, whose cycles today's tree
		// writes once per family, which node records refuse (`cycleMemberBuiltTwoWays`).
		let (forcers, _) = try await treeForcers(
			of: Self.rootCallingOwnSeam(rootDeclarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let sendableStepBuilder: SendableInstantiator<Step>"]) + [
				seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"], conformances: ", @unchecked Sendable"),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tkind cycleMemberBuiltTwoWays
		Screen\tnone
		roots that built a tree: 1 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAppRoot_whenModuleHoldsSeamAndRootsWorldHoldsCycle() async throws {
		// `Root`'s world closes a cycle of builders, `Step` to `Detail` and back, which a root of a module without seams is
		// laid out from its records with: so is a root of a module with seams that is none of its own seams.
		let (forcers, _) = try await treeForcers(
			of: Self.rootCallingOwnSeam(rootDeclarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]) + [
				seamFixtureType(named: "Step", declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tnone
		Screen\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAppRoot_whenModuleHoldsSeamAndCycleRedeclaresLabelItsTreeReceivesInTwoForms() async throws {
		// `Root`'s cycle runs through `Inner`, beneath which `Detail` receives `tag` lazily and `Badge` receives it by value:
		// the root's world's facts find no label no one parameter can pass, so its records lay it out, as in a module
		// without seams.
		let (forcers, _) = try await treeForcers(
			of: Self.rootCallingOwnSeam(rootDeclarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]) + [
				seamFixtureType(named: "Step", declarations: ["@Instantiated let tag: LazilyInstantiated<Tag>", "@Instantiated let innerBuilder: Instantiator<Inner>"]),
				seamFixtureType(named: "Inner", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail", "@Instantiated let badge: Badge"]),
				seamFixtureType(named: "Detail", declarations: ["@Received let tag: LazilyInstantiated<Tag>"]),
				seamFixtureType(named: "Badge", declarations: ["@Received let tag: Tag"]),
				seamFixtureType(named: "Tag", declarations: []),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tnone
		Screen\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesKindNodeRecordsRefuse_whenSeamsOwnWorldBuildsItsTree() async throws {
		// `Other` builds `aBuilder` outside any loop, while `Screen` builds it in its loop with `bBuilder`, whose members
		// each declare a hole, `widget` or `gadget`, instantiated only if available. Node records refuse the world as a
		// boxed loop, the seam's own root keeps its tree, and the report names, after the seam world, the kind they refuse
		// it with (`nodeRecordRefusal(ofSeamWorldRoot:typeFacts:declaredTypeNames:)`).
		let (forcers, _) = try await treeForcers(
			of: [
				"public protocol Widget {}",
				"public protocol Gadget {}",
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: []),
				seamFixtureType(named: "A", declarations: ["@Instantiated let mark: Mark", "@Received let bBuilder: Instantiator<B>", "@Instantiated(onlyIfAvailable: true) let widget: (any Widget)?"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated let mark: Mark", "@Received let aBuilder: Instantiator<A>", "@Instantiated(onlyIfAvailable: true) let gadget: (any Gadget)?"]),
				seamFixtureType(named: "Other", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let other: Other"]),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tnone
		Screen\tseam world, kind builderLoopBoxed
		roots that built a tree: 1 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRootHasNoDependencies() async throws {
		// A root with no dependencies has no generated initializer, which the engine lays out from its records as the tree
		// writes it.
		let (forcers, _) = try await treeForcers(of: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAppRoot_whenRootsSeamCallDefersParameterSendable() async throws {
		// `Screen`'s `Panel`, built in a `SendableInstantiator`'s `@Sendable` function, receives `token`, so the seam defers
		// its pass-through `token` `@Sendable`: `Root`'s call reads it from inside a `@Sendable` closure, which captures a
		// `Token`, no wrapper, so the capture check (`DeclarationsAnsweringReads`) refuses nothing. `Screen`'s own root's
		// keys are seeded from its parameters, so node records lay it out with no tree.
		let (forcers, _) = try await treeForcers(
			of: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
				seamFixtureType(named: "Panel", declarations: ["@Received let token: Token"], conformances: ", Sendable"),
				seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tnone
		Screen\tnone
		roots that built a tree: 0 of 2
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTree_whenCycleMemberIsBuiltBeneathTwoScreensAndNoScreenReceivesLabel() async throws {
		// Screens open each other through builders whose labels each screen declares again, `S2` is built beneath `S0`
		// and beneath `S1`, and no screen receives anything: the node records lay the root out from one body per screen,
		// and no reader or label passed around the cycle needs its tree.
		let (forcers, _) = try await treeForcers(of: [
			"""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let home: S0
			    public init(home: S0) { self.home = home }
			}

			@Instantiable public final class S0: Instantiable {
			    @Instantiated let s1Builder: Instantiator<S1>
			    @Instantiated let s2Builder: Instantiator<S2>
			    public init(s1Builder: Instantiator<S1>, s2Builder: Instantiator<S2>) { self.s1Builder = s1Builder; self.s2Builder = s2Builder }
			}

			@Instantiable public final class S1: Instantiable {
			    @Instantiated let s2Builder: Instantiator<S2>
			    public init(s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder }
			}

			@Instantiable public final class S2: Instantiable {
			    @Instantiated let s1Builder: Instantiator<S1>
			    public init(s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder }
			}
			""",
		])
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test(arguments: [3, 4, 5, 6, 7])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTree_whenLayersThatEachBuildTheLayerAboveAgainReachSendableBuilder(depth: Int) async throws {
		// Two screens a layer, each building both screens of the layer beneath it and, below the top, an `Instantiator` of
		// the first screen of the layer above; the last layer builds a `SendableInstantiator` of `Leaf`. The facts' fold of
		// closing calls meets a variant again on a path that lacks the place it closed on, so node records once refused the
		// world (`closingOfVariantMetAgainDropped`): the root then built its tree, which holds a place per path up to the
		// tree limit, at several times 2.4.5's work (the growth sweep's back draws). The records lay the root out at every
		// depth, as 2.4.5 did, so no root builds a tree.
		let (forcers, _) = try await treeForcers(of: [Self.layersBuildingTheLayerAboveAgain(depth: depth)])
		#expect(forcers == """
		Layer0_0\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	/// `depth` layers of two screens, `Layer0_0` the root: each screen builds both screens of the next layer and, below the
	/// top, `upBuilder`, an `Instantiator` of the first screen of the layer above; each screen of the last layer builds
	/// `leafBuilder`, a `SendableInstantiator` of `Leaf`.
	private static func layersBuildingTheLayerAboveAgain(depth: Int) -> String {
		var declarations = [
			"""
			@Instantiable public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		for layer in 0..<depth {
			for screen in 0..<2 {
				var dependencies = layer + 1 < depth
					? [("next0", "Layer\(layer + 1)_0"), ("next1", "Layer\(layer + 1)_1")]
					: [("leafBuilder", "SendableInstantiator<Leaf>")]
				if layer > 0 {
					dependencies.append(("upBuilder", "Instantiator<Layer\(layer - 1)_0>"))
				}
				let attribute = layer == 0 && screen == 0 ? "@Instantiable(isRoot: true)" : "@Instantiable"
				declarations.append("""
				\(attribute) public final class Layer\(layer)_\(screen): Instantiable {
				\(dependencies.map { "    @Instantiated let \($0.0): \($0.1)" }.joined(separator: "\n"))
				    public init(\(dependencies.map { "\($0.0): \($0.1)" }.joined(separator: ", "))) {
				\(dependencies.map { "        self.\($0.0) = \($0.0)" }.joined(separator: "\n"))
				    }
				}
				""")
			}
		}
		return declarations.joined(separator: "\n\n")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenCycleMemberIsBuiltBeneathTwoScreensThroughSendableBuilder() async throws {
		// `S2` is built beneath `S0` through a `SendableInstantiator` and beneath `S1` through an `Instantiator`, on a cycle
		// that closes on `S1` through a `SendableInstantiator`: the plan's one function of `S2` is `@Sendable`, as the facts
		// mark it, but beneath `S0` the tree builds again the `S1` it closed on beneath `S1`, a closing no shared variant
		// says. The records read no closing-call mark: the cycle's members are built two ways, from the per-type plan, so the root
		// is laid out from them.
		let (forcers, _) = try await treeForcers(of: [
			"""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let home: S0
			    public init(home: S0) { self.home = home }
			}

			@Instantiable public final class S0: Instantiable {
			    @Instantiated let s1Builder: Instantiator<S1>
			    @Instantiated let s2Builder: SendableInstantiator<S2>
			    public init(s1Builder: Instantiator<S1>, s2Builder: SendableInstantiator<S2>) { self.s1Builder = s1Builder; self.s2Builder = s2Builder }
			}

			@Instantiable public final class S1: Instantiable {
			    @Instantiated let s2Builder: Instantiator<S2>
			    public init(s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder }
			}

			@Instantiable public final class S2: Instantiable, Sendable {
			    @Instantiated let s1Builder: SendableInstantiator<S1>
			    public init(s1Builder: SendableInstantiator<S1>) { self.s1Builder = s1Builder }
			}
			""",
		])
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenSendableCycleMemberIsCalledFromPlainFunctionOfAnotherProperty() async throws {
		// `Middle` is built by value beneath `Root`'s `Top`, a plain function, and beneath `Top`'s own `topBuilder`, inside
		// the `@Sendable` function `Middle`'s `SendableInstantiator<Loop>` opens: the tree writes one body of `Middle`, as
		// `middle`, which its `@Sendable` call marks, and both calls make it. The plan's one `@Sendable` function of `Middle`
		// is that body, so the root is laid out from its records.
		let (forcers, _) = try await treeForcers(of: [
			"""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let top: Top
			    public init(top: Top) { self.top = top }
			}

			@Instantiable public final class Top: Instantiable, @unchecked Sendable {
			    @Instantiated let middle: Middle
			    @Instantiated let loopBuilder: Instantiator<Loop>
			    public init(middle: Middle, loopBuilder: Instantiator<Loop>) { self.middle = middle; self.loopBuilder = loopBuilder }
			}

			@Instantiable public final class Middle: Instantiable, @unchecked Sendable {
			    @Instantiated let loopBuilder: SendableInstantiator<Loop>
			    public init(loopBuilder: SendableInstantiator<Loop>) { self.loopBuilder = loopBuilder }
			}

			@Instantiable public final class Loop: Instantiable, @unchecked Sendable {
			    @Instantiated let topBuilder: Instantiator<Top>
			    public init(topBuilder: Instantiator<Top>) { self.topBuilder = topBuilder }
			}
			""",
		])
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTree_whenAFunctionOfThePerTypePlanTakesALabelALoopOfBuildersMakesAgain() async throws {
		// `T2` and `T3` are built two ways, and `Root`'s `t5Builder` and `anyT3Builder` form a loop whose member `T5` makes
		// `anyT3Builder` again inside its function, where `T1` receives it only if available. The per-type plan's function of
		// `T5` takes `anyT3Builder` as a parameter, and `Root`'s call goes through `T5`'s `_received` function, which makes
		// `anyT3Builder` again first, as the tree builds it afresh, rather than passing `nil` before `Root` builds it.
		let (forcers, _) = try await treeForcers(of: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t5Builder: SendableInstantiator<T5>, t1: T1, t0: T0, anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>) {
			        self.t5Builder = t5Builder
			        self.t1 = t1
			        self.t0 = t0
			        self.anyT3Builder = anyT3Builder
			    }
			    @Instantiated let t5Builder: SendableInstantiator<T5>
			    @Instantiated let t1: T1
			    @Instantiated let t0: T0
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>
			}
			@Instantiable
			public final class T1: Instantiable, @unchecked Sendable {
			    public init(anyT5Builder: ErasedInstantiator<T2, AnyT5>, anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>?) {
			        self.anyT5Builder = anyT5Builder
			        self.anyT3Builder = anyT3Builder
			    }
			    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<T2, AnyT5>
			    @Received(onlyIfAvailable: true) let anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>?
			}
			@Instantiable
			public final class T2: Instantiable, @unchecked Sendable {
			    public init(t3Builder: Instantiator<T3>, t5Builder: SendableInstantiator<T5>) {
			        self.t3Builder = t3Builder
			        self.t5Builder = t5Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Received let t5Builder: SendableInstantiator<T5>
			}
			@Instantiable
			public final class T3: Instantiable, @unchecked Sendable {
			    public init(t1: T3?, t2Builder: SendableInstantiator<T2>, t5Builder: SendableInstantiator<T5>) {
			        self.t1 = t1
			        self.t2Builder = t2Builder
			        self.t5Builder = t5Builder
			    }
			    @Forwarded let t1: T3?
			    @Instantiated let t2Builder: SendableInstantiator<T2>
			    @Received let t5Builder: SendableInstantiator<T5>
			}
			@Instantiable
			public final class T5: Instantiable, @unchecked Sendable {
			    public init(t2: T2, t1Builder: SendableInstantiator<T1>) {
			        self.t2 = t2
			        self.t1Builder = t1Builder
			    }
			    @Forwarded let t2: T2
			    @Instantiated let t1Builder: SendableInstantiator<T1>
			}
			public final class AnyT3: Sendable {
			    public init(_ value: T3) { self.value = value }
			    public let value: T3
			}
			public final class AnyT5: Sendable {
			    public init(_ value: T5) { self.value = value }
			    public let value: T5
			}
			@Instantiable
			public final class T0: Instantiable, @unchecked Sendable {
			    public init(t2: T2) {
			        self.t2 = t2
			    }
			    @Instantiated let t2: T2
			}
			""",
		])
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsRootsTree_whenRootBuildsCycleMemberThroughPlainAndSendableBuilder() async throws {
		// `Root` builds `Step` through an `Instantiator` and through a `SendableInstantiator`, and `Step`'s `Detail` closes the
		// cycle on the nearest builder of `Step` above it: the tree writes `Step`'s cycle twice, a plain family closing on
		// `stepBuilder` and a `@Sendable` one closing on `sendableStepBuilder`, where the plan holds one function of each
		// member, so the root keeps its tree.
		let (forcers, _) = try await treeForcers(of: [
			"""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let stepBuilder: Instantiator<Step>
			    @Instantiated let sendableStepBuilder: SendableInstantiator<Step>
			    public init(stepBuilder: Instantiator<Step>, sendableStepBuilder: SendableInstantiator<Step>) { self.stepBuilder = stepBuilder; self.sendableStepBuilder = sendableStepBuilder }
			}

			@Instantiable public final class Step: Instantiable, @unchecked Sendable {
			    @Instantiated let detailBuilder: Instantiator<Detail>
			    public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
			}

			@Instantiable public final class Detail: Instantiable, @unchecked Sendable {
			    @Instantiated let stepBuilder: Instantiator<Step>
			    public init(stepBuilder: Instantiator<Step>) { self.stepBuilder = stepBuilder }
			}
			""",
		])
		#expect(forcers == """
		Root\tkind cycleMemberBuiltTwoWays
		roots that built a tree: 1 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRenameOfSharedTypeIsFulfilledByWrapperOnFirstPathAndValueOnSecond() async throws {
		let (forcers, _) = try await treeForcers(of: Self.renameFulfilledByWrapperAndValue(lazyParentFirst: true))
		// The rename beneath both parents keys its read of `x` by the form that answers it, so it has a variant beneath each,
		// and each variant's record binds it as its own key says: `x.instance` beneath `LazyParent`, `x` beneath `Holder`.
		// Every test compares the records' code with the tree's (`NodeRecordsChecks`).
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAppRoot_whenRootsSeamCallOmitsParameterNoDeclarationProvides() async throws {
		// `Library`'s `Panel`, whose `public` tier omits the `token` its `Badge` receives only if available, since `Token`
		// is internal: `Root`'s world holds no `token`, so its call passes `nil` as the inline build would, and the facts'
		// check (`DeclarationsAnsweringReads.seamCallOmitsProvidedValue`) finds no value to judge.
		let forcersByRoot = try await treeForcersReported(byModules: [
			ModuleFixture(
				name: "Library",
				packageName: "App",
				swiftFileContent: [
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let badge: Badge"]),
					"""
					@Instantiable
					public struct Badge: Instantiable {
					    init(token: Token?) {
					        self.token = token
					    }

					    @Received(onlyIfAvailable: true) let token: Token?
					}
					""",
					"""
					@Instantiable
					struct Token: Instantiable {
					    init() {}
					}
					""",
				],
				dependencies: [],
			),
			ModuleFixture(name: "Feature", packageName: "Other", swiftFileContent: [
				"import Library\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
			], dependencies: ["Library"]),
		])
		#expect(forcersByRoot["Root"] == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRenameOfSharedTypeIsFulfilledByValueOnFirstPathAndWrapperOnSecond() async throws {
		let (forcers, _) = try await treeForcers(of: Self.renameFulfilledByWrapperAndValue(lazyParentFirst: false))
		// The same world with the root's properties swapped: which record each variant gets does not follow which parent is
		// declared first.
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesNoNodeRecordsOfAppRoot_whenRootsSeamCallPassesFill() async throws {
		// `Library`'s seam `Panel` instantiates `Service`, which only `Feature` implements, so `Feature`'s call of `Panel`
		// fills that hole. The walk of `Root`'s world finds the fill before node records are made, so the forcer is the
		// walk's, not the kind node records would refuse the world with (`kind fill`).
		let forcersByRoot = try await treeForcersReported(byModules: [
			ModuleFixture(
				name: "Library",
				packageName: "App",
				swiftFileContent: [
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"]),
					"""
					public protocol Service {}
					""",
				],
				dependencies: [],
			),
			ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
				"import Library\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
				"""
				import Library

				@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
				public struct DefaultService: Instantiable, Service {
				    public init() {}
				}
				""",
			], dependencies: ["Library"]),
		])
		// Where records of filled calls are on, they judge the world, and nothing forces the tree.
		#expect(forcersByRoot["Root"] == (NodeRecordsChecks.recordsFilledCalls ? [] : ["seam call passes a fill"]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRenameKeepingItsLabelReadsInstanceOfLazilyInstantiatedPropertyAbove() async throws {
		// `Settings` renames `analytics` under its own label, so its scope binds the label the rename reads: the rename's
		// key names the wrapper above, which its record reads the instance of, as the tree does.
		let (forcers, _) = try await treeForcers(of: Self.keepLabelRenames(nestedRename: false))
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRenameKeepingItsLabelReadsRenameKeepingItsLabelAbove() async throws {
		// `Detail`, beneath `Settings`, renames `analytics` under its own label too: its key names `Settings`' rename, the
		// nearest declaration, never the wrapper above `Settings`, so its record matches the tree's code
		// (`NodeRecordsChecks`), and the engine lays the root out, the rename read before its binding as one from outside.
		let (forcers, _) = try await treeForcers(of: Self.keepLabelRenames(nestedRename: true))
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	@Test(arguments: [
		(analyticsType: "Analytics", analyticsFirst: true),
		(analyticsType: "Analytics", analyticsFirst: false),
		(analyticsType: "LazilyInstantiated<Analytics>", analyticsFirst: true),
		(analyticsType: "LazilyInstantiated<Analytics>", analyticsFirst: false),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRenameKeepingItsLabelOnlyIfAvailableReadsDeclarationAbove(analyticsType: String, analyticsFirst: Bool) async throws {
		// `Settings` renames `analytics` only if available under its own label: its optional reads of the label reach past
		// its scope's own binding to the value or the wrapper above, whichever the root declares first, as the tree reads it.
		let (forcers, _) = try await treeForcers(of: Self.keepLabelRenames(nestedRename: false, analyticsType: analyticsType, analyticsFirst: analyticsFirst, onlyIfAvailable: true))
		#expect(forcers == """
		Root\tnone
		roots that built a tree: 0 of 1
		mock roots listed: 0

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Plain`, a root node records lay out, and `Looping`, a root a run no test observes keeps on its tree: `Step` and
	/// `Inner` open each other through instantiators, `Step` declares `tag`, and `Inner`'s tree receives it in two forms,
	/// so a label may be passed around the cycle in forms no one parameter can take (`mayHaveUnpassableCycleLabel`).
	private static let plainAndLoopingRoots = [
		seamFixtureType(named: "Looping", isRoot: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]),
		seamFixtureType(named: "Plain", isRoot: true, declarations: ["@Instantiated let service: Service"]),
		seamFixtureType(named: "Step", declarations: ["@Instantiated let tag: LazilyInstantiated<Tag>", "@Instantiated let innerBuilder: Instantiator<Inner>"]),
		seamFixtureType(named: "Inner", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail", "@Instantiated let badge: Badge"]),
		seamFixtureType(named: "Detail", declarations: ["@Received let tag: LazilyInstantiated<Tag>"]),
		seamFixtureType(named: "Badge", declarations: ["@Received let tag: Tag"]),
		seamFixtureType(named: "Tag", declarations: []),
		seamFixtureType(named: "Service", declarations: []),
	]

	/// `Root`, which builds `Screen`, a seam of its own module, beside `rootDeclarations`, and `Screen`'s `Service`.
	private static func rootCallingOwnSeam(rootDeclarations: [String]) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"] + rootDeclarations),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
			seamFixtureType(named: "Service", declarations: []),
		]
	}

	/// A root that instantiates `analytics` as a `LazilyInstantiated<Analytics>` and builds `Settings`, which renames it under
	/// its own label as an `EventTracker`; with `nestedRename`, `Settings` builds `Detail`, which renames `Settings`' rename
	/// under the same label as an `AnyTracker`. `analyticsType` is the type the root instantiates `analytics` as,
	/// `analyticsFirst` orders the root's two properties, and `onlyIfAvailable` makes `Settings`' rename one only if available.
	private static func keepLabelRenames(nestedRename: Bool, analyticsType: String = "LazilyInstantiated<Analytics>", analyticsFirst: Bool = true, onlyIfAvailable: Bool = false) -> [String] {
		let rootProperties = ["@Instantiated let analytics: \(analyticsType)", "@Instantiated let settingsBuilder: Instantiator<Settings>"]
		var files = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(analytics: \(analyticsType), settingsBuilder: Instantiator<Settings>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    \((analyticsFirst ? rootProperties : rootProperties.reversed()).joined(separator: "\n    "))
			}
			""",
			"""
			public protocol EventTracker {}

			@Instantiable
			public final class Analytics: EventTracker, Instantiable {
			    public init() {}
			}
			""",
		]
		if nestedRename {
			files.append("""
			@Instantiable
			public final class Settings: Instantiable {
			    public init(analytics: EventTracker, detail: Detail) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
			    @Instantiated let detail: Detail
			}
			""")
			files.append("""
			public struct AnyTracker: EventTracker {
			    public init(_ tracker: EventTracker) {}
			}

			@Instantiable
			public final class Detail: Instantiable {
			    public init(analytics: AnyTracker) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(fulfilledByDependencyNamed: "analytics", ofType: EventTracker.self, erasedToConcreteExistential: true) let analytics: AnyTracker
			}
			""")
		} else {
			files.append("""
			@Instantiable
			public final class Settings: Instantiable {
			    public init(analytics: EventTracker\(onlyIfAvailable ? "?" : "")) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self\(onlyIfAvailable ? ", onlyIfAvailable: true" : "")) let analytics: EventTracker\(onlyIfAvailable ? "?" : "")
			}
			""")
		}
		return files
	}

	/// A root whose two parents each build a `Reader` whose rename is fulfilled by `x`: `LazyParent` declares `x` as a
	/// `LazilyInstantiated<X>` and builds `Reader` through an `Instantiator`, and `ValueParent` declares `x` as an `X`
	/// and builds `Reader` beneath `Holder`. `lazyParentFirst` orders the root's two properties.
	private static func renameFulfilledByWrapperAndValue(lazyParentFirst: Bool) -> [String] {
		let parents = ["@Instantiated let lazyParent: LazyParent", "@Instantiated let valueParent: ValueParent"]
		return [
			seamFixtureType(named: "Root", isRoot: true, declarations: lazyParentFirst ? parents : parents.reversed()),
			seamFixtureType(named: "LazyParent", declarations: ["@Instantiated let readerBuilder: Instantiator<Reader>", "@Instantiated let x: LazilyInstantiated<X>"]),
			seamFixtureType(named: "ValueParent", declarations: ["@Instantiated let x: X", "@Instantiated let holder: Holder"]),
			seamFixtureType(named: "Holder", declarations: ["@Instantiated let reader: Reader"]),
			seamFixtureType(named: "Reader", declarations: [#"@Received(fulfilledByDependencyNamed: "x", ofType: X.self) let renamed: X"#]),
			seamFixtureType(named: "X", declarations: []),
		]
	}

	/// What `--tree-forcers-output` holds once `files` are generated, and the code tasks each tree the run built still
	/// held once its code was planned, in the order the trees were counted.
	/// A seam, `Home`, that builds `First` and `Second`, each of which builds `Left` and `Right`, whose builders link back to
	/// `First`: beneath `Second` each builder builds `First` anew, so a member of the cycle may be built two ways, and the
	/// per-type plan of cycles holds a variant for it. With `leafReceivesOnlyIfAvailable`, the `Leaf` each screen builds
	/// receives the `token` `Home` forwards only if available.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func seamWithLinkBack(leafReceivesOnlyIfAvailable: Bool) -> [String] {
		[
			"public struct Token {}",
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: (leafReceivesOnlyIfAvailable ? ["@Forwarded let token: Token"] : []) + ["@Instantiated let first: First", "@Instantiated let second: Second"]),
			seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
			seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
			seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let firstBuilder: Instantiator<First>"]),
			seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let firstBuilder: Instantiator<First>"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: leafReceivesOnlyIfAvailable ? ["@Received(onlyIfAvailable: true) let token: Token?"] : []),
		]
	}

	private mutating func treeForcers(of files: [String], buildDOTFileOutput: Bool = false, moduleMembershipArguments: [String] = []) async throws -> (forcers: String, heldTaskCounts: [Int]) {
		let output = TestTemporaryDirectory.uniquePath(prefix: "TreeForcers", pathExtension: "txt")
		filesToDelete.append(output)
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await HeldCodeTasks.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: files,
				buildSwiftOutputDirectory: true,
				buildDOTFileOutput: buildDOTFileOutput,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: moduleMembershipArguments,
				treeForcersOutput: output,
			)
		}
		continuation.finish()
		var heldTaskCounts = [Int]()
		for await count in stream {
			heldTaskCounts.append(count)
		}
		return (try String(contentsOf: output, encoding: .utf8), heldTaskCounts)
	}

	/// What `--tree-forcers-output` lists of a run of `files` in a module named `Feature`, and the files the run generates,
	/// read from the run a test observes or from one no test observes.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let rootCallingPlacelessSeam = [
		seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
		seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let service: Service"]),
		seamFixtureType(named: "Service", declarations: []),
	]

	/// Each fallback to the place tree a run no test observes makes over `files`, as `root`, kind and reason, sorted
	/// (`TreeFallbackObservation`).
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func treeFallbacksOfRunNoTestObserves(of files: [String]) async throws -> [String] {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		_ = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in continuation.yield("\(root)\t\(fallback.kind)\t\(fallback.reason)") }) {
			try await executeSafeDIToolTest(
				swiftFileContent: files,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "Feature"],
				generatesAsRunNoTestObserves: true,
			)
		}
		continuation.finish()
		var fallbacks = [String]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		return fallbacks.sorted()
	}

	private mutating func treeForcersAndGeneratedFiles(of files: [String], generatesAsRunNoTestObserves: Bool) async throws -> (forcers: String, generatedFiles: [String: String]?) {
		let output = TestTemporaryDirectory.uniquePath(prefix: "TreeForcers", pathExtension: "txt")
		filesToDelete.append(output)
		let testOutput = try await executeSafeDIToolTest(
			swiftFileContent: files,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "Feature"],
			treeForcersOutput: output,
			generatesAsRunNoTestObserves: generatesAsRunNoTestObserves,
		)
		return (try String(contentsOf: output, encoding: .utf8), testOutput.generatedFiles)
	}

	/// What made the run of each of `modules` build each root's tree, by root, as the node records report each root a run
	/// generates (`NodeRecordsReport.treeForcers`): empty for a root laid out from its node records alone.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func treeForcersReported(byModules modules: [ModuleFixture]) async throws -> [String: [String]] {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var forcersByRoot = [String: [String]]()
		for await report in stream where !report.isMockRoot {
			forcersByRoot[report.root] = report.treeForcers.map(\.description)
		}
		return forcersByRoot
	}
}
