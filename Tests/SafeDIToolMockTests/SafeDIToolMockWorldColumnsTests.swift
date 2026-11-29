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

/// The mock worlds' columns (`MockWorldColumnsObservation`): each world's answers joined from its top graph and the
/// columns its frontiers carry, folded once per declaration of the shared graph, must equal the answers of the world
/// built whole. Each test reads the one report the mock worlds' pre-pass hands the observer, whose differences are the
/// oracle; a root the conservative twin column refuses where its world answers is listed apart, never as a difference.
struct SafeDIToolMockWorldColumnsTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenMockRootsShareChain(rootCount: Int, chainLength: Int) async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screens(count: rootCount) + Self.chain(length: chainLength), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: \(rootCount)
		union twin refusals:
		differences:
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsColumnsOnceWhateverTheRoots_whenMockRootsShareChain() async throws {
		var foldWork = [Int: Int]()
		for (rootCount, chainLength) in [(2, 4), (4, 4), (8, 4), (2, 16), (4, 16), (8, 16)] {
			let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: Self.screens(count: rootCount) + Self.chain(length: chainLength), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			#expect(foldWork[chainLength].map { $0 == report.foldWork } ?? true, "The fold of a chain of \(chainLength) did \(report.foldWork) at \(rootCount) roots, \(foldWork[chainLength] ?? 0) before")
			foldWork[chainLength] = report.foldWork
		}
		// One step per shared declaration, the chain's, and none written: nothing in the chain is uncovered.
		#expect(foldWork == [4: 4, 16: 16])
	}

	/// A chain beneath the frontier whose deepest type instantiates a type nothing fulfills, beneath a type that declares
	/// its label, inside a `Sendable` wrapper, beside an erased instantiator.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenSharedChainHidesSendableUncoveredDependencyBesideErasedInstantiator() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screens(count: 2) + Self.featuredChain, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// The frontier is entered inside a `@Sendable` builder function: each root holds the shared type in a `Sendable`
	/// wrapper.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenRootsEnterFrontierInsideSendableFunction() async throws {
		let screens = (0..<2).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(sharedBuilder: SendableInstantiator<Shared>) {
			        self.sharedBuilder = sharedBuilder
			    }

			    @Instantiated let sharedBuilder: SendableInstantiator<Shared>
			}
			"""
		}
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: screens + Self.featuredChain, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A type above the frontier, the shared type, declares the label of a dependency the chain instantiates that nothing
	/// fulfills, so the frontier's entry is hidden from above it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenTypeAboveFrontierDeclaresUncoveredLabel() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screens(count: 2) + [
					"""
					@Instantiable
					public struct Shared: Instantiable {
					    public init(engine: EngineLog, chain0: Chain0) {
					        self.engine = engine
					        self.chain0 = chain0
					    }

					    @Instantiated let engine: EngineLog
					    @Instantiated let chain0: Chain0
					}
					""",
					Self.chainLink(0, next: "chain1: Chain1"),
					Self.chainLink(1, next: "engine: Engine"),
					Self.engineLog,
					Self.engine,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// The roots reach the shared chain through a lazy cycle of their own, which keeps those types in each world's top
	/// graph, above the frontier.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenCycleLiesAboveFrontier() async throws {
		let screens = (0..<2).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(hub: Hub) {
			        self.hub = hub
			    }

			    @Instantiated let hub: Hub
			}
			"""
		}
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: screens + [
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(spokeBuilder: Instantiator<Spoke>, shared: Shared) {
					        self.spokeBuilder = spokeBuilder
					        self.shared = shared
					    }

					    @Instantiated let spokeBuilder: Instantiator<Spoke>
					    @Instantiated let shared: Shared
					}
					""",
					"""
					@Instantiable
					public struct Spoke: Instantiable {
					    public init(hubBuilder: Instantiator<Hub>) {
					        self.hubBuilder = hubBuilder
					    }

					    @Instantiated let hubBuilder: Instantiator<Hub>
					}
					""",
				] + Self.featuredChain,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// The chain renames a dependency, receives one only if available, instantiates one only if available that nothing
	/// fulfills, and holds one lazily.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenSharedChainRenamesReceivesOnlyIfAvailableAndHoldsLazily() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screens(count: 2) + [
					Self.chainLink(-1, next: "chain0: Chain0", typeName: "Shared"),
					"""
					@Instantiable
					public struct Chain0: Instantiable {
					    public init(clock: Clock, timer: Clock, token: Token?, plugin: Plugin?, chain1: LazilyInstantiated<Chain1>) {
					        self.clock = clock
					        self.timer = timer
					        self.token = token
					        self.plugin = plugin
					        self.chain1 = chain1
					    }

					    @Instantiated let clock: Clock
					    @Received(fulfilledByDependencyNamed: "clock", ofType: Clock.self) let timer: Clock
					    @Received(onlyIfAvailable: true) let token: Token?
					    @Instantiated(onlyIfAvailable: true) let plugin: Plugin?
					    @Instantiated let chain1: LazilyInstantiated<Chain1>
					}
					""",
					Self.chainLink(1, next: "engine: Engine"),
					"""
					@Instantiable
					public struct Clock: Instantiable {
					    public init() {}
					}
					""",
					"""
					public struct Token {}
					""",
					"""
					public struct Plugin {}
					""",
					Self.engine,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A shared type's two children each instantiate the same dependency nothing fulfills, so the fold meets its entry
	/// twice and keeps one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenTwoChildrenOfSharedTypeInstantiateSameUncoveredDependency() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screens(count: 2) + [
					Self.chainLink(-1, next: "chain0: Chain0", typeName: "Shared"),
					"""
					@Instantiable
					public struct Chain0: Instantiable {
					    public init(left: Left, right: Right) {
					        self.left = left
					        self.right = right
					    }

					    @Instantiated let left: Left
					    @Instantiated let right: Right
					}
					""",
					Self.chainLink(0, next: "engine: Engine", typeName: "Left"),
					Self.chainLink(0, next: "engine: Engine", typeName: "Right"),
					Self.engine,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A type of the shared chain instantiates only if available a dependency nothing fulfills, which its column lists as
	/// unavailable.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenSharedChainInstantiatesOnlyIfAvailableDependencyNothingFulfills() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.screens(count: 2) + [
					Self.chainLink(-1, next: "chain0: Chain0", typeName: "Shared"),
					Self.chainLink(0, next: "chain1: Chain1"),
					"""
					@Instantiable
					public struct Chain1: Instantiable {
					    public init(plugin: Plugin?) {
					        self.plugin = plugin
					    }

					    @Instantiated(onlyIfAvailable: true) let plugin: Plugin?
					}
					""",
					"""
					public struct Plugin {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// The shared chain builds a type another module declares, which the mock's file imports for it.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenSharedChainBuildsFulfillerOfAnotherModule(integration: MultiModuleIntegration) async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Contracts", packageName: "App", swiftFileContent: ["""
					public protocol Thing {}

					public struct AnyThing: Thing {
					    public init(_ thing: some Thing) {
					        self.thing = thing
					    }

					    let thing: any Thing
					}
					"""]),
					ModuleFixture(name: "Impl", packageName: "App", swiftFileContent: ["""
					import Contracts

					@Instantiable
					public struct DefaultThing: Instantiable, Thing {
					    public init() {}
					}
					"""], dependencies: ["Contracts"]),
					ModuleFixture(name: "App", packageName: "App", swiftFileContent: Self.screens(count: 2) + [
						Self.chainLink(-1, next: "chain0: Chain0", typeName: "Shared"),
						"""
						import Contracts

						@Instantiable
						public struct Chain0: Instantiable {
						    public init(thing: AnyThing) {
						        self.thing = thing
						    }

						    @Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) let thing: AnyThing
						}
						""",
					], dependencies: ["Contracts", "Impl"]),
				],
				integration: integration,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// One root builds a value of the shared type and another a lazy wrapper of it, which share one cycle identity in the
	/// union of the worlds and none in either world: the twin column refuses both roots, and the report lists them apart
	/// from the differences.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_listsRootsTheUnionTwinRefuses_whenOneWorldBuildsValueAndAnotherItsLazyWrapper() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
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
					    public init(hub: LazyHub) {
					        self.hub = hub
					    }

					    @Instantiated let hub: LazyHub
					}
					""",
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(shared: Shared) {
					        self.shared = shared
					    }

					    @Instantiated let shared: Shared
					}
					""",
					"""
					@Instantiable
					public struct LazyHub: Instantiable {
					    public init(shared: LazilyInstantiated<Shared>) {
					        self.shared = shared
					    }

					    @Instantiated let shared: LazilyInstantiated<Shared>
					}
					""",
				] + Self.chain(length: 2),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals: AlphaScreen, BetaScreen
		differences:
		""")
	}

	/// An actor's mock and a struct's share the chain: the actor's initializer is handed the shared type, so its world
	/// enters the frontier inside an actor's argument and the struct's outside, and the module folds each shared type in
	/// both contexts, as each world built whole does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsSendableConfigurationsAsBuiltWhole_whenActorRootAndStructRootShareChain() async throws {
		let roots = [
			"""
			@Instantiable(generateMock: true)
			public actor StoreScreen: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct PlainScreen: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }

			    @Instantiated let shared: Shared
			}
			""",
		]
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: roots + Self.chain(length: 3), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A type of the chain is built again beneath a lazy cycle above the frontier, under another label: its declaration
	/// there repeats a cycle key of the chain's on the cycle's paths, which the module's fold of `Sendable` configurations
	/// never meets on a shared declaration, since everything beneath a cycle stays in the world's own graph
	/// (`MockWorldsTable`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsSendableConfigurationsAsBuiltWhole_whenLazyCycleAboveFrontierBuildsChainTypeUnderAnotherLabel() async throws {
		let screens = (0..<2).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(hub: Hub, shared: Shared) {
			        self.hub = hub
			        self.shared = shared
			    }

			    @Instantiated let hub: Hub
			    @Instantiated let shared: Shared
			}
			"""
		}
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: screens + [
					"""
					@Instantiable
					public struct Hub: Instantiable {
					    public init(spokeBuilder: Instantiator<Spoke>) {
					        self.spokeBuilder = spokeBuilder
					    }

					    @Instantiated let spokeBuilder: Instantiator<Spoke>
					}
					""",
					"""
					@Instantiable
					public struct Spoke: Instantiable {
					    public init(hubBuilder: Instantiator<Hub>, spokeLink: Chain3) {
					        self.hubBuilder = hubBuilder
					        self.spokeLink = spokeLink
					    }

					    @Instantiated let hubBuilder: Instantiator<Hub>
					    @Instantiated let spokeLink: Chain3
					}
					""",
				] + Self.featuredChain,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A `@Sendable` builder function of the chain reads an `Instantiator` each root declares above the frontier: the
	/// capture check over the top graph and the shared variants finds the capture the world built whole finds, and the
	/// tree reports it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableCaptureAsBuiltWhole_whenSharedSendableFunctionReadsInstantiatorRootsDeclare() async throws {
		let screens = (0..<2).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(logBuilder: Instantiator<Log>, shared: Shared) {
			        self.logBuilder = logBuilder
			        self.shared = shared
			    }

			    @Instantiated let logBuilder: Instantiator<Log>
			    @Instantiated let shared: Shared
			}
			"""
		}
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			await Self.expectingCaptureError(of: screens + Self.sinkChain(declaringLog: false, logWrapper: "Instantiator"), expectedError: { fixtures in
				"""
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen0 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen0.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen1 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen1`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen1.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				"""
			}, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A `@Sendable` builder function of the chain reads an `Instantiator` a type of the chain declares: the capture lies
	/// in the shared variants alone.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableCaptureAsBuiltWhole_whenSharedSendableFunctionReadsInstantiatorChainDeclares() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			await Self.expectingCaptureError(of: Self.screens(count: 2) + Self.sinkChain(declaringLog: true, logWrapper: "Instantiator"), expectedError: { fixtures in
				"""
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen0 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Chain0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Chain0`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Chain0.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen1 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Chain0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Chain0`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Chain0.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				"""
			}, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A `@Sendable` builder function of the chain reads a `SendableInstantiator` the chain declares, which it may capture.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsNoSendableCaptureAsBuiltWhole_whenSharedSendableFunctionReadsSendableInstantiator() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.screens(count: 2) + Self.sinkChain(declaringLog: true, logWrapper: "SendableInstantiator"), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// Each root is a public mock, which keeps its tree, and no scope holds a `Sendable` wrapper, so only the comparison of
	/// the tree's checks asks the world's capture check, which reads the top graph and the shared graph's column once the
	/// pre-pass has run.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersTreeChecksCaptureComparisonFromSharedGraph_whenPublicMockRootsKeepTrees() async throws {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootTreeChecksComparison.self)
		let (work, workContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			try await MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { workContinuation.yield($0) }) {
					try await executeSafeDIToolTest(swiftFileContent: Self.screens(count: 2, generateMock: ".public") + Self.chain(length: 2), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				}
			}
		}
		continuation.finish()
		workContinuation.finish()
		var findings = [String]()
		for await comparison in comparisons {
			findings.append("\(comparison.root): world \(comparison.sendableCaptureFinding.world.map(String.init) ?? "unchecked") tree \(comparison.sendableCaptureFinding.tree)")
		}
		var worldsBuilt = 0
		for await work in work where work.step == .buildingMockRootWorld {
			worldsBuilt += work.elementCount
		}
		#expect(findings.sorted() == [
			"Screen0: world false tree false",
			"Screen1: world false tree false",
		])
		// One world per root, six declarations each (the root, its two leaves, `Shared`, `Chain0` and `Chain1`): the one that
		// names the root for the pre-pass (`UnbuiltMockRoot.namedFromWorld`). The comparison's capture check answers from
		// each world's top graph and the graph's column, and a public mock holds a call (`MockRootTreeChecks.holdsCall`),
		// whose cycle-label answer the world does not give, so its checks build no world
		// (`DependencyTreeGenerator.worldAnswers(of:captureCheckMockRoot:keepsTree:graph:)`).
		#expect(worldsBuilt == 2 * 6)
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}


	/// A `@Sendable` builder function of a shared type reads an `Instantiator` that type is handed as a forwarded property,
	/// one call beneath another shared type: the capture column's fold finds it bound inside the shared graph, and hands
	/// it up through the type above.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableCaptureAsBuiltWhole_whenSharedSendableFunctionReadsInstantiatorSharedTypeForwards() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			await Self.expectingCaptureError(of: Self.screens(count: 2) + Self.forwardingChain(above: "Outer", optional: false), expectedError: { fixtures in
				"""
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen0 -> Shared -> Outer -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Chain0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Chain0`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Chain0.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen1 -> Shared -> Outer -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Chain0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Chain0`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Chain0.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				"""
			}, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A `@Sendable` builder function of a shared type receives only if available an optional `Instantiator` that type is
	/// handed as a forwarded property: bound beside the call, so not passed `nil`, it is a capture the fold finds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableCaptureAsBuiltWhole_whenSharedSendableFunctionReceivesOnlyIfAvailableInstantiatorSharedTypeForwards() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			await Self.expectingCaptureError(of: Self.screens(count: 2) + Self.forwardingChain(above: nil, optional: true), expectedError: { fixtures in
				"""
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>?` cannot be received inside a `@Sendable` function in chain: Screen0 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>?` on `Chain0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Chain0`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Chain0.swift"]):8:5: note: `logBuilder: Instantiator<Log>?` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>?` cannot be received inside a `@Sendable` function in chain: Screen1 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>?` on `Chain0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Chain0`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Chain0.swift"]):8:5: note: `logBuilder: Instantiator<Log>?` is declared here
				"""
			}, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// A `@Sendable` builder function of the chain receives only if available an `Instantiator` each root declares: the
	/// column hands the read up as one only if available, which the check judges against the roots' declarations.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableCaptureAsBuiltWhole_whenSharedSendableFunctionReceivesInstantiatorOnlyIfAvailableRootsDeclare() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			await Self.expectingCaptureError(of: Self.screensDeclaringLog(entering: ["shared: Shared"]) + [Self.chainLink(-1, next: "chain0: Chain0", typeName: "Shared"), Self.chainLink(0, next: "sinkBuilder: SendableInstantiator<Sink>")] + Self.sinkAndLog(onlyIfAvailable: true), expectedError: { fixtures in
				"""
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>?` cannot be received inside a `@Sendable` function in chain: Screen0 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen0.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>?` cannot be received inside a `@Sendable` function in chain: Screen1 -> Shared -> Chain0 -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Chain0` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen1`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen1.swift"]):8:5: note: `logBuilder: Instantiator<Log>` is declared here
				"""
			}, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	/// Each root enters the shared graph twice, once at the type with the `@Sendable` builder function and once at a type
	/// that calls it, which the fold meets first: the caller is folded again once the summary of the type it calls grows.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSendableCaptureAsBuiltWhole_whenSharedTypeIsFoldedAfterSharedTypeThatCallsIt() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			await Self.expectingCaptureError(of: Self.screensDeclaringLog(entering: ["shared: Shared", "mid: Mid"]) + [Self.chainLink(-1, next: "common: Common", typeName: "Shared"), Self.chainLink(-1, next: "middle: Middle", typeName: "Mid"), Self.chainLink(-1, next: "common: Common", typeName: "Middle"), Self.chainLink(-1, next: "sinkBuilder: SendableInstantiator<Sink>", typeName: "Common")] + Self.sinkAndLog(onlyIfAvailable: false), expectedError: { fixtures in
				"""
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen0 -> Mid -> Middle -> Common -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Common` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen0.swift"]):9:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen0 -> Shared -> Common -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Common` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen0`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen0.swift"]):9:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen1 -> Mid -> Middle -> Common -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Common` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen1`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen1.swift"]):9:5: note: `logBuilder: Instantiator<Log>` is declared here
				\(fixtures["Sink.swift"]):7:5: error: @Received property `logBuilder: Instantiator<Log>` cannot be received inside a `@Sendable` function in chain: Screen1 -> Shared -> Common -> Sink. SafeDI builds `sinkBuilder: SendableInstantiator<Sink>` on `Common` in a `@Sendable` function, which cannot capture `logBuilder: Instantiator<Log>` on `Screen1`, because `Instantiator<Log>` is not `Sendable`. Declare `logBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Log>` to fix. `SendableInstantiator<Log>` builds `Log` in a `@Sendable` function, so what the tree of `Log` receives from outside that function must be `Sendable` too.
				\(fixtures["Screen1.swift"]):9:5: note: `logBuilder: Instantiator<Log>` is declared here
				"""
			}, filesToDelete: &filesToDelete)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		union twin refusals:
		differences:
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Shared`, instantiating `Chain0`, which builds a `Sink` in a `@Sendable` builder function that receives a `logBuilder`
	/// of `logWrapper`, which `Chain0` declares where `declaringLog`, and else the roots above.
	private static func sinkChain(declaringLog: Bool, logWrapper: String) -> [String] {
		[
			chainLink(-1, next: "chain0: Chain0", typeName: "Shared"),
			declaringLog
				? """
				@Instantiable
				public struct Chain0: Instantiable {
				    public init(logBuilder: \(logWrapper)<Log>, sinkBuilder: SendableInstantiator<Sink>) {
				        self.logBuilder = logBuilder
				        self.sinkBuilder = sinkBuilder
				    }

				    @Instantiated let logBuilder: \(logWrapper)<Log>
				    @Instantiated let sinkBuilder: SendableInstantiator<Sink>
				}
				"""
				: chainLink(0, next: "sinkBuilder: SendableInstantiator<Sink>"),
			"""
			@Instantiable
			public struct Sink: Instantiable {
			    public init(logBuilder: \(logWrapper)<Log>) {
			        self.logBuilder = logBuilder
			    }

			    @Received let logBuilder: \(logWrapper)<Log>
			}
			""",
			"""
			@Instantiable
			public struct Log: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	/// `Shared`, instantiating `Chain0` with an `Instantiator` (through `above` where one is given), which is handed
	/// `logBuilder: Instantiator<Log>` (optional where `optional`) as a forwarded property and builds a `Sink` that receives
	/// it in a `@Sendable` builder function.
	private static func forwardingChain(above: String?, optional: Bool) -> [String] {
		let logType = optional ? "Instantiator<Log>?" : "Instantiator<Log>"
		var chain = [chainLink(-1, next: above.map { "\($0.prefix(1).lowercased() + $0.dropFirst()): \($0)" } ?? "chain0Builder: Instantiator<Chain0>", typeName: "Shared")]
		if let above {
			chain.append(chainLink(-1, next: "chain0Builder: Instantiator<Chain0>", typeName: above))
		}
		chain.append("""
		@Instantiable
		public struct Chain0: Instantiable {
		    public init(logBuilder: \(logType), sinkBuilder: SendableInstantiator<Sink>) {
		        self.logBuilder = logBuilder
		        self.sinkBuilder = sinkBuilder
		    }

		    @Forwarded let logBuilder: \(logType)
		    @Instantiated let sinkBuilder: SendableInstantiator<Sink>
		}
		""")
		return chain + sinkAndLog(onlyIfAvailable: optional)
	}

	/// Two mock roots, each declaring `logBuilder: Instantiator<Log>` and instantiating each `label: Type` of `entering`.
	private static func screensDeclaringLog(entering: [String]) -> [String] {
		let labels = entering.map { String($0.prefix { $0 != ":" }) }
		return (0..<2).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Screen\(index): Instantiable {
			    public init(logBuilder: Instantiator<Log>, \(entering.joined(separator: ", "))) {
			        self.logBuilder = logBuilder
			\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			    @Instantiated let logBuilder: Instantiator<Log>
			\(entering.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	/// `Sink`, receiving `logBuilder: Instantiator<Log>` (only if available where `onlyIfAvailable`), and `Log`.
	private static func sinkAndLog(onlyIfAvailable: Bool) -> [String] {
		let received = onlyIfAvailable ? "@Received(onlyIfAvailable: true) let logBuilder: Instantiator<Log>?" : "@Received let logBuilder: Instantiator<Log>"
		let logType = onlyIfAvailable ? "Instantiator<Log>?" : "Instantiator<Log>"
		return [
			"""
			@Instantiable
			public struct Sink: Instantiable {
			    public init(logBuilder: \(logType)) {
			        self.logBuilder = logBuilder
			    }

			    \(received)
			}
			""",
			"""
			@Instantiable
			public struct Log: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	/// Generates `swiftFileContent`, whose tree reports a `@Sendable` builder function that captures a wrapper that is not
	/// `Sendable`.
	private static func expectingCaptureError(of swiftFileContent: [String], expectedError: (_ fixtures: FixturePaths) -> String, filesToDelete: inout [URL]) async {
		await assertThrowsError(diagnostics: expectedError) {
			try await executeSafeDIToolTest(swiftFileContent: swiftFileContent, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// `count` mock roots, each instantiating the shared type and two leaves of its own.
	private static func screens(count: Int, generateMock: String = "true") -> [String] {
		var screens = (0..<count).map { index in
			"""
			@Instantiable(generateMock: \(generateMock))
			public struct Screen\(index): Instantiable {
			    public init(shared: Shared, first: First\(index), second: Second\(index)) {
			        self.shared = shared
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let shared: Shared
			    @Instantiated let first: First\(index)
			    @Instantiated let second: Second\(index)
			}
			"""
		}
		for index in 0..<count {
			for leaf in ["First", "Second"] {
				screens.append("""
				@Instantiable
				public struct \(leaf)\(index): Instantiable {
				    public init() {}
				}
				""")
			}
		}
		return screens
	}

	/// `Shared`, instantiating `Chain0`, then a chain of `length` types, each instantiating the next.
	private static func chain(length: Int) -> [String] {
		var chain = [chainLink(-1, next: "chain0: Chain0", typeName: "Shared")]
		for index in 0..<length {
			chain.append(chainLink(index, next: index + 1 < length ? "chain\(index + 1): Chain\(index + 1)" : nil))
		}
		return chain
	}

	/// `Chain<index>` (or `typeName`), instantiating `next`, a `label: Type` pair, where one is given.
	private static func chainLink(_ index: Int, next: String?, typeName: String? = nil) -> String {
		let name = typeName ?? "Chain\(index)"
		guard let next else {
			return """
			@Instantiable
			public struct \(name): Instantiable {
			    public init() {}
			}
			"""
		}
		let label = String(next.prefix { $0 != ":" })
		let type = String(next.drop { $0 != ":" }.dropFirst().drop { $0 == " " })
		return """
		@Instantiable
		public struct \(name): Instantiable {
		    public init(\(label): \(type)) {
		        self.\(label) = \(label)
		    }

		    @Instantiated let \(label): \(type)
		}
		"""
	}

	private static let engine = """
	public struct Engine {
	    public init() {}
	}
	"""

	private static let engineLog = """
	@Instantiable
	public struct EngineLog: Instantiable {
	    public init() {}
	}
	"""

	/// `Shared`, then `Chain0` to `Chain5`: `Chain1` declares `engine` of another type than the `Engine` nothing fulfills
	/// that `Chain5` instantiates, `Chain2` holds `Chain3` in a `Sendable` wrapper, and `Chain4` holds `Chain5` in an erased
	/// instantiator.
	private static let featuredChain = [
		chainLink(-1, next: "chain0: Chain0", typeName: "Shared"),
		chainLink(0, next: "chain1: Chain1"),
		"""
		@Instantiable
		public struct Chain1: Instantiable {
		    public init(engine: EngineLog, chain2: Chain2) {
		        self.engine = engine
		        self.chain2 = chain2
		    }

		    @Instantiated let engine: EngineLog
		    @Instantiated let chain2: Chain2
		}
		""",
		chainLink(2, next: "chain3Builder: SendableInstantiator<Chain3>"),
		chainLink(3, next: "chain4: Chain4"),
		"""
		public protocol Tail {}
		""",
		"""
		@Instantiable
		public struct Chain4: Instantiable {
		    public init(tailBuilder: ErasedInstantiator<(), any Tail>) {
		        self.tailBuilder = tailBuilder
		    }

		    @Instantiated(fulfilledByType: "Chain5") let tailBuilder: ErasedInstantiator<(), any Tail>
		}
		""",
		"""
		@Instantiable
		public struct Chain5: Instantiable, Tail {
		    public init(engine: Engine) {
		        self.engine = engine
		    }

		    @Instantiated let engine: Engine
		}
		""",
		engineLog,
		engine,
	]

	/// The one report the module's mock generation hands the columns' observer under node records and the worlds'
	/// sharing, and the work of the columns' fold.
	private static func columnsReport(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> some Any,
	) async throws -> (report: MockWorldColumnsReport, foldWork: Int) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldColumnsReport.self)
		let (work, workContinuation) = AsyncStream.makeStream(of: Int.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { work in
					if work.step == .foldingMockWorldColumns {
						workContinuation.yield(work.elementCount)
					}
				}) {
					try await MockWorldColumnsObservation.$comparesWorldBuiltWhole.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await body(&filesMade)
					}
				}
			}
		}
		continuation.finish()
		workContinuation.finish()
		var reports = [MockWorldColumnsReport]()
		for await report in stream {
			reports.append(report)
		}
		var foldWork = 0
		for await elementCount in work {
			foldWork += elementCount
		}
		#expect(reports.count <= 1, "The module’s mock generation handed the columns’ observer \(reports.count) reports")
		return try (#require(reports.first, "The mock worlds’ pre-pass never called the columns’ observer"), foldWork)
	}
}

extension MockWorldColumnsReport {
	/// The report as the tests compare it.
	fileprivate var printed: String {
		var lines = ["worlds compared: \(worldsCompared)"]
		lines.append("union twin refusals:" + (unionTwinRefusals.isEmpty ? "" : " " + unionTwinRefusals.joined(separator: ", ")))
		lines.append("differences:")
		lines.append(contentsOf: differences)
		return lines.joined(separator: "\n")
	}
}
