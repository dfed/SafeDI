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
	mutating func generate_buildsTreeOnlyForRootNodeRecordsRefuse_whenNothingElseReadsTrees() async throws {
		let (forcers, heldTaskCounts) = try await treeForcers(of: Self.plainAndLoopingRoots)
		#expect(forcers == """
		Looping\tkind cycle
		Plain\tnone
		roots that built a tree: 1 of 2

		""")
		// A tree's code tasks are counted once its code is planned: only `Looping` built one.
		#expect(heldTaskCounts == [0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRootsTree_whenRunDrawsDOTGraph() async throws {
		let (forcers, heldTaskCounts) = try await treeForcers(of: Self.plainAndLoopingRoots, buildDOTFileOutput: true)
		#expect(forcers == """
		Looping\tkind cycle, DOT graph
		Plain\tDOT graph
		roots that built a tree: 2 of 2

		""")
		#expect(heldTaskCounts == [0, 0])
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

		""")
		#expect(heldTaskCounts == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreeForSeamsOwnRoot_whenItsWorldCallsAnotherSeam() async throws {
		let (forcers, _) = try await treeForcers(
			of: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: Service"]),
				seamFixtureType(named: "Service", declarations: []),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		// A call of a seam is checked on the tree of the seam that makes it (`validateNoSeamTierOmitsProvidedValue`).
		#expect(forcers == """
		Root\tnone
		Panel\tnone
		Screen\tseam world
		roots that built a tree: 1 of 3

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

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreeForSeamsOwnRoot_whenCycleMemberMayBeBuiltTwoWaysAndTypeReceivesOnlyIfAvailable() async throws {
		let (forcers, _) = try await treeForcers(of: Self.seamWithLinkBack(leafReceivesOnlyIfAvailable: true), moduleMembershipArguments: ["--module-name", "Feature"])
		// The per-type plan of cycles answers a read only if available alike at every call of a variant, so the world keeps
		// its tree, as a root's does, and the records name the refusal.
		#expect(forcers == """
		Home\tseam world, kind cycleMemberBuiltTwoWays
		roots that built a tree: 1 of 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForSeamsOwnRoot_whenCycleVariantReadsValueSeamDeclaresOnce() async throws {
		let (forcers, _) = try await treeForcers(of: Self.linkBackReadingToken(isSeam: true, tokenDeclaredBy: .home), moduleMembershipArguments: ["--module-name", "Feature"])
		// Every call of `Left`'s and `Right`'s variants, from `First`'s body and from `Second`'s, resolves the `token` the
		// `Leaf` beneath them receives to `Home`'s one declaration of it, so their functions capture it, as the tree's do.
		#expect(forcers == """
		Home\tnone
		roots that built a tree: 0 of 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForRoot_whenCycleVariantReadsValueRootDeclaresOnce() async throws {
		let (forcers, _) = try await treeForcers(of: Self.linkBackReadingToken(isSeam: false, tokenDeclaredBy: .home))
		#expect(forcers == """
		Home\tnone
		roots that built a tree: 0 of 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoTreeForRoot_whenTypeCycleClosesOnReadsValueRootDeclaresOnce() async throws {
		let (forcers, _) = try await treeForcers(of: Self.linkBackReadingToken(isSeam: false, tokenDeclaredBy: .home, firstReceivesToken: true))
		// `First`, which the cycles close on, receives `token` itself, beside the `Leaf`s beneath it.
		#expect(forcers == """
		Home\tnone
		roots that built a tree: 0 of 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreeForSeamsOwnRoot_whenCallsOfCycleVariantResolveItsReadToOtherDeclarations() async throws {
		let (forcers, _) = try await treeForcers(of: Self.linkBackReadingToken(isSeam: true, tokenDeclaredBy: .homeAndSecond), moduleMembershipArguments: ["--module-name", "Feature"])
		// The calls from `First`'s body resolve `token` to `Home`'s declaration and those from `Second`'s to `Second`'s own, so
		// no one capture gives every call its value, and the world keeps its tree.
		#expect(forcers == """
		Home\tseam world
		roots that built a tree: 1 of 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreeForSeamsOwnRoot_whenValueCycleVariantReadsIsDeclaredWhereItsFunctionIsNotPlaced() async throws {
		let (forcers, _) = try await treeForcers(of: Self.linkBackReadingToken(isSeam: true, tokenDeclaredBy: .middle), moduleMembershipArguments: ["--module-name", "Feature"])
		// Every call resolves `token` to `Middle`'s one declaration, which the root's body, where the variants' functions are
		// declared, cannot see, so the world keeps its tree.
		#expect(forcers == """
		Home\tseam world
		roots that built a tree: 1 of 1

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreeForSeamsOwnRoot_whenEveryCycleMemberOfItsWorldIsBuiltOneWay() async throws {
		let (forcers, _) = try await treeForcers(
			of: [
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let first: First"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let secondBuilder: Instantiator<Second>"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let firstBuilder: Instantiator<First>"]),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		// A world whose cycles close on the place that builds each member keeps its tree, as a root's does.
		#expect(forcers == """
		Home\tseam world
		roots that built a tree: 1 of 1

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
	mutating func generate_buildsSeamsOwnRootsTree_whenRunDrawsDOTGraph() async throws {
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
		Root\tDOT graph
		Screen\tseam world
		roots that built a tree: 2 of 2

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppRootsTree_whenModuleHoldsSeamAndNodeRecordsRefuseRootsWorld() async throws {
		// `Root`'s tree builds `Step` again through an `Instantiator` that `Detail` receives, a loop node records refuse.
		let (forcers, _) = try await treeForcers(
			of: Self.rootCallingOwnSeam(rootDeclarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]) + [
				seamFixtureType(named: "Step", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", declarations: ["@Received let stepBuilder: Instantiator<Step>"]),
			],
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
		#expect(forcers == """
		Root\tkind cycle
		Screen\tnone
		roots that built a tree: 1 of 2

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

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppRootsTree_whenRootsSeamCallDefersParameterSendable() async throws {
		// `Screen`'s `Panel`, built in a `SendableInstantiator`'s `@Sendable` function, receives `token`, so the seam defers
		// its pass-through `token` `@Sendable`, and the capture check reads `Root`'s call of it from `Root`'s tree. `Screen`'s
		// own root's keys are seeded from its parameters, so node records lay it out with no tree.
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
		Root\tseam call defers a parameter @Sendable
		Screen\tnone
		roots that built a tree: 1 of 2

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

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTree_whenCycleMemberIsBuiltBeneathTwoScreensThroughSendableBuilder() async throws {
		// `S2` is built beneath `S0` through a `SendableInstantiator` and beneath `S1` through an `Instantiator`, on a cycle
		// that closes on `S1` through a `SendableInstantiator`: today's tree builds `S2` in a `@Sendable` function and in one
		// that is not, where the per-type plan holds one function per screen, so the root keeps its tree.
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
		Root\tkind cycleMemberBuiltTwoWays
		roots that built a tree: 1 of 1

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

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppRootsTree_whenRootsSeamCallOmitsParameter() async throws {
		// `Library`'s `Panel`, whose `public` tier omits the `token` its `Badge` receives only if available, since `Token`
		// is internal: `App`'s call of that tier is one `validateNoSeamTierOmitsProvidedValue` judges from `Root`'s tree.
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
		#expect(forcersByRoot["Root"] == ["seam call omits a parameter"])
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
		#expect(forcersByRoot["Root"] == ["seam call passes a fill"])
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

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Plain`, a root node records lay out, and `Looping`, a root they refuse, since a type of its tree builds itself
	/// again through an `Instantiator` and a type beneath it receives a `LazilyInstantiated` wrapper.
	private static let plainAndLoopingRoots = [
		seamFixtureType(named: "Looping", isRoot: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]),
		seamFixtureType(named: "Plain", isRoot: true, declarations: ["@Instantiated let service: Service"]),
		seamFixtureType(named: "Step", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let tag: LazilyInstantiated<Tag>", "@Instantiated let detail: Detail"]),
		seamFixtureType(named: "Detail", declarations: ["@Received let tag: LazilyInstantiated<Tag>"]),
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

	/// Which types of `linkBackReadingToken(isSeam:tokenDeclaredBy:)` instantiate `token`.
	private enum TokenDeclarer {
		/// `Home` alone.
		case home
		/// `Home`, and `Second` again beneath it.
		case homeAndSecond
		/// `Middle`, which `Home` instantiates and which builds `First` and `Second` in its place.
		case middle
	}

	/// `seamWithLinkBack(leafReceivesOnlyIfAvailable: false)`'s cycles, with a `Leaf` that receives a `token` declared as
	/// `tokenDeclaredBy` says, beneath `Home`, a seam or a root.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func linkBackReadingToken(isSeam: Bool, tokenDeclaredBy: TokenDeclarer, firstReceivesToken: Bool = false) -> [String] {
		let screens = ["@Instantiated let first: First", "@Instantiated let second: Second"]
		var files = [
			seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Home", isSeam: isSeam, isRoot: !isSeam, isFinalClass: true, declarations: tokenDeclaredBy == .middle ? ["@Instantiated let middle: Middle"] : ["@Instantiated let token: Token"] + screens),
			seamFixtureType(named: "First", isFinalClass: true, declarations: (firstReceivesToken ? ["@Received let token: Token"] : []) + ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
			seamFixtureType(named: "Second", isFinalClass: true, declarations: (tokenDeclaredBy == .homeAndSecond ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
			seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let firstBuilder: Instantiator<First>"]),
			seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let firstBuilder: Instantiator<First>"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received let token: Token"]),
		]
		if tokenDeclaredBy == .middle {
			files.append(seamFixtureType(named: "Middle", isFinalClass: true, declarations: ["@Instantiated let token: Token"] + screens))
		}
		return files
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
