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

/// The mock worlds' columns (`MockWorldColumnsObservation`): each world's answers to its root's decision, joined from its
/// top graph and the columns its frontiers carry, folded once per declaration of the shared graph
/// (`MockWorldsSharedColumns`), must equal the answers of the world built whole. Each test reads the one report the
/// module's mock generation hands the observer before any root decides, whose differences are the oracle.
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
		// One step per shared declaration, the chain's: `Shared` is built by each root, so it stays in each world's own graph.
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
		differences:
		""")
	}

	/// An actor's mock and a struct's share the chain: the actor's initializer is handed the shared type, so its world
	/// enters the frontier inside an actor's argument and the struct's outside.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenActorRootAndStructRootShareChain() async throws {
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
		differences:
		""")
	}

	/// A type of the chain is built again beneath a lazy cycle above the frontier, under another label, beside the shared
	/// type at the root's level: everything beneath a cycle stays in the world's own graph (`MockWorldsTable`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsEveryWorldsAnswersAsBuiltWhole_whenLazyCycleAboveFrontierBuildsChainTypeUnderAnotherLabel() async throws {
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
		differences:
		""")
	}

	/// `Link`, beneath the frontier, holds an erased instantiator of `NamedService`, which forwards a `String` it does not
	/// take: the frontier's column answers the mismatch the world built whole holds, and the run reports it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_joinsErasedInstantiatorMismatchAsBuiltWhole_whenMismatchLiesBeneathFrontier() async throws {
		let report = try await Self.columnsReport(filesToDelete: &filesToDelete) { filesToDelete in
			// The run ends with the mismatch's error, which the tree each root keeps reports as it is built.
			try? await executeSafeDIToolTest(
				swiftFileContent: Self.screens(count: 2) + [
					Self.chainLink(-1, next: "link: Link", typeName: "Shared"),
					"""
					public protocol Service {}
					""",
					"""
					@Instantiable
					public struct Link: Instantiable {
					    public init(serviceBuilder: ErasedInstantiator<Void, any Service>) {
					        self.serviceBuilder = serviceBuilder
					    }

					    @Instantiated(fulfilledByType: "NamedService") let serviceBuilder: ErasedInstantiator<Void, any Service>
					}
					""",
					"""
					@Instantiable
					public struct NamedService: Service, Instantiable {
					    public init(name: String) {
					        self.name = name
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(report.report.printed == """
		worlds compared: 2
		differences:
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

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
		lines.append("differences:")
		lines.append(contentsOf: differences)
		return lines.joined(separator: "\n")
	}
}
