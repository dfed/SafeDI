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

/// The names `mock()`'s parameters are chosen from, read from a mock root's per-type world (`MockTreeNamesFromWorld`)
/// rather than walked from its generator tree path by path: each cell is a mock root whose world answers, with every
/// field equal to the tree's (`MockTreeNamesObservation`), and asserts the world's value of the field its shape is about,
/// so that a cell shows the shape was answered, not only that nothing differed. The refusal cells name what the world
/// refuses.
struct SafeDIToolMockTreeNamesWorldTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Answered

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesInputs_whenCallOfAnotherModulesPublicMockPassingValueOnlyIfAvailableIsBuiltInSendableFunction() async throws {
		// `Screen` builds `Cache` in a `SendableInstantiator`'s `@Sendable` function, so the call there passes `filter`
		// inside it: the mock binds no override of `filter`, which the function could not capture, and the call passes `nil`.
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolMultiModuleTest(modules: Self.callReceivingOnlyIfAvailableModules(screenBuildsCacheInSendableFunction: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let report = try #require(reports.first { $0.root == "Screen" })
		#expect(reports.count { $0.root == "Screen" } == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "passedByPublicMockCalls") == "filter: (any FilterProtocol)?")
		#expect(report.worldValue(of: "passedByPublicMockCallLabelsReadInsideSendableFunctions") == "filter")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_leavesPublicMockThatIsNotGeneratedUnbuilt_whenItBuildsAPlace() async throws {
		// `Service`'s `public` tier cannot take `token: Token`, so the mock is not generated, and its `Widget`, which no
		// declaration fulfills, is a place of its own tree, which the world names as a site and its facts shape a builder for:
		// the root is left unbuilt, and its world reports the finding, so no tree's names are compared.
		let reports = try await observingReports { filesToDelete in
			do {
				_ = try await executeSafeDIToolTest(swiftFileContent: [
					"""
					@Instantiable(generateMock: .public)
					public struct Service: Instantiable {
					    init(left: Left, widget: Widget) {
					        self.left = left
					        self.widget = widget
					    }

					    @Instantiated let left: Left
					    @Instantiated let widget: Widget
					}
					""",
					"""
					@Instantiable
					public struct Left: Instantiable {
					    init(token: Token) {
					        self.token = token
					    }

					    @Received let token: Token
					}
					""",
					"struct Token {}",
					"public struct Widget {}",
				], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				Issue.record("The public mock of `Service` was generated")
			} catch {
				#expect("\(error)".contains("cannot take `token: Token`, which the initializer of `Left` receives"), "\(error)")
			}
		}
		#expect(!reports.contains { $0.root == "Service" })
	}

	// MARK: Answered on a cycle

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_refuses_whenTwinsAreSiblingsAboveUncoveredDependency() async throws {
		// `Root` builds `A` as a value and through a lazy wrapper, side by side, and `A` instantiates an `Engine` nothing
		// fulfills beneath each. Neither twin dominates the other: telling that neither reaches the other from one that does
		// on some paths takes reachability between twins, which the world does not fold, so it refuses.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(a: A, c: C) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: A
			    @Instantiated let c: C
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(a: LazilyInstantiated<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: LazilyInstantiated<A>
			}
			""",
		])
		#expect(report.refusal == "twin")
		#expect(report.fields == [])
	}

	// MARK: Refused

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNoTreeForTreesNames_whenLazyWrapperClosesCycleOnValueOfItsLabelAndTypeAndNoNameReadsBeneathIt() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { _, fallback in continuation.yield(fallback) }) {
			_ = try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(a: A) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let a: A
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(bBuilder: Instantiator<B>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(a: LazilyInstantiated<A>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let a: LazilyInstantiated<A>
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		// The cycle's variants are read from a tree view of their own (`TreeFallback.cycleVariantTreeView`), which is not the
		// mock root's tree.
		var mockRootFallbacks = [String]()
		for await fallback in stream where fallback != .cycleVariantTreeView {
			mockRootFallbacks.append("\(fallback.kind): \(fallback.reason)")
		}
		#expect(mockRootFallbacks == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_refuses_whenLazyWrapperClosesCycleOnValueOfItsLabelAndTypeOnOnlySomePathsAboveUncoveredDependency() async throws {
		// `B` instantiates an `Engine` nothing fulfills, whose name reads the path. The tree builds `B` beneath `Root`'s `a`,
		// where `B`'s lazy `a` closes on it, and beneath `c`, where it opens: which depends on the path, and the world holds no
		// edge for it.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(a: A, c: C) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: A
			    @Instantiated let c: C
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(a: LazilyInstantiated<A>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: LazilyInstantiated<A>
			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
		])
		#expect(report.refusal == "twin")
		#expect(report.fields == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNoTreeForTreesNames_whenSendableInstantiatorIsOnCycleAndNoNameReadsWhetherItIsBuiltInsideSendableFunction() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { _, fallback in continuation.yield(fallback) }) {
			_ = try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(bBuilder: SendableInstantiator<B>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let bBuilder: SendableInstantiator<B>
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		// The cycle's variants are read from a tree view of their own (`TreeFallback.cycleVariantTreeView`), which is not the
		// mock root's tree.
		var mockRootFallbacks = [String]()
		for await fallback in stream where fallback != .cycleVariantTreeView {
			mockRootFallbacks.append("\(fallback.kind): \(fallback.reason)")
		}
		#expect(mockRootFallbacks == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_refuses_whenSendableInstantiatorIsOnCycleAboveUncoveredDependency() async throws {
		// `B`, on the cycle beneath `bBuilder`, instantiates an `Engine` nothing fulfills, whose name reads whether it is built
		// inside a `@Sendable` function. `B` and `C` close a second cycle of the same component through no `Sendable` wrapper,
		// so whether `B`'s builder function is `@Sendable` depends on the path.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
		])
		#expect(report.refusal == "sendableCycle")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_refuses_whenLabelDeclaredOnCycleReachesCreatorOnlyThroughDeclarationOnItsPath() async throws {
		// `Two` declares an `engine` and reaches `One`, which instantiates one nothing fulfills, only through `Three`;
		// the root reaches `Two` only through `One` or `Three`, so no path through `Two` to `One` repeats nothing, which
		// the world's bounds cannot tell.
		let report = try await report(of: "Root", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(one: Instantiator<One>, three: Instantiator<Three>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let one: Instantiator<One>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"""
			public final class Engine {}

			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>, two: Instantiator<Two>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let one: Instantiator<One>
			    @Instantiated let two: Instantiator<Two>
			}
			""",
			"""
			@Instantiable
			public final class Two: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let engine: Toolbox
			}
			""",
			"""
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == "hiddenOnCycle")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The fields of `mock()`'s signature the report compares (`MockTreeNamesObservation.fields(of:besideThoseOf:)` over two
	/// `MockLowering.RootSignature`s).
	private static let signatureFields: Set<String> = [
		"forwardedParameters",
		"rootDefaultParameters",
		"flatReceivedParameters",
		"uncoveredParameters",
		"uncoveredRootParameters",
		"sharedValueDocumentation",
		"onlyIfAvailableOverrides",
		"renamesByLabelAndType",
		"uncoveredParameterNamesByLabelAndType",
		"signatureTypesDeclaredEscaping",
		"lazilyInstantiatedBindings",
		"lazilyInstantiatedBindingNamesByLabelAndType",
		"signatureNamesDeclaredInBuilderFunctions",
		"unavailableDependencyOverrideNames",
		"builders",
	]

	/// A `Core` module declaring `Cache`, whose public mock takes `filter` because the `package` `TokenCache` it builds
	/// receives it only if available, and an `App` module whose mocked `Screen` calls that mock beside `Log`, which receives
	/// `logReceives` only if available; with `screenBuildsCacheInSendableFunction`, `Screen` builds `Cache` in a
	/// `SendableInstantiator`.
	private static func callReceivingOnlyIfAvailableModules(logReceives: String = "token: Token?", screenBuildsCacheInSendableFunction: Bool = false) -> [ModuleFixture] {
		let logLabel = String(logReceives.prefix { $0 != ":" })
		let cacheProperty = screenBuildsCacheInSendableFunction ? "cacheBuilder: SendableInstantiator<Cache>" : "cache: Cache"
		let cacheLabel = String(cacheProperty.prefix { $0 != ":" })
		return [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContentByFilePath: ["Cache.swift": """
			import SafeDI

			public protocol FilterProtocol {}
			public final class Token {}

			@Instantiable(generateMock: .public)
			public struct Cache: Instantiable {
			    package init(tokenCache: TokenCache) {
			        self.tokenCache = tokenCache
			    }

			    @Instantiated let tokenCache: TokenCache
			}

			@Instantiable
			package struct TokenCache: Instantiable {
			    package init(filter: (any FilterProtocol)?) {
			        self.filter = filter
			    }

			    @Received(onlyIfAvailable: true) let filter: (any FilterProtocol)?
			}
			"""]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["Screen.swift": """
			import Core
			import SafeDI

			@Instantiable
			public struct Log: Instantiable {
			    public init(\(logReceives)) {
			        self.\(logLabel) = \(logLabel)
			    }

			    @Received(onlyIfAvailable: true) let \(logReceives)
			}

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(\(cacheProperty), log: Log) {
			        self.\(cacheLabel) = \(cacheLabel)
			        self.log = log
			    }

			    @Instantiated let \(cacheProperty)
			    @Instantiated let log: Log
			}
			"""], dependencies: ["Core"]),
		]
	}

	private static var callReceivingOnlyIfAvailableModules: [ModuleFixture] {
		callReceivingOnlyIfAvailableModules()
	}

	/// The report of the mock root `root` of the module of `fixture`, which must be reported once.
	/// The fields a public mock's builders decide, which its world does not make yet: the holes and builders come from the
	/// facts in a later step (P3 of hole-site modeling), so a public mock with a hole compares its names alone until then.
	private static let fieldsTheBuildersDecide: Set<String> = ["mockBuilders", "publicMockGuardTypeName", "publicMockParameters"]

	/// With `buildingTree`, the root is lowered from its tree, which is then compared with its world, where node records
	/// would leave it unbuilt.
	private mutating func report(of root: String, in fixture: [String]) async throws -> MockTreeNamesReport {
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let reportsOfRoot = reports.filter { $0.root == root }
		#expect(reportsOfRoot.count == 1)
		return try #require(reportsOfRoot.first)
	}

	/// The reports of every mock root `body` lowers.
	private mutating func observingReports(_ body: (inout [URL]) async throws -> Void) async throws -> [MockTreeNamesReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: MockTreeNamesReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await MockTreeNamesObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [MockTreeNamesReport]()
		for await report in stream {
			reports.append(report)
		}
		return reports
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenCreatorBeneathSendableCycleIsAlsoReachedOutsideIt() async throws {
		// `Gauge` is built beneath the cycle, inside a `@Sendable` function, and by the root directly, outside every one:
		// its `engine` is instantiated inside a `@Sendable` function on one path, and its `radio` bound to `nil` outside
		// one on the other.
		let report = try await report(of: "Root", in: Self.sendableCycleDeclarations(rootBuilds: "aBuilder: Instantiator<A>, gauge: Gauge", aBuildsGauge: true))
		#expect(report.refusal == nil)
		#expect(report.differences == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_refuses_whenComponentHoldsCycleWithoutSendableInstantiator() async throws {
		// `A` and `C` build each other with no `Sendable` wrapper between them, beside the cycle through `B`'s
		// `SendableInstantiator`: whether `A`'s builder function is `@Sendable` depends on the path into the component.
		let report = try await report(of: "Root", in: Self.sendableCycleDeclarations(rootBuilds: "cBuilder: Instantiator<C>", aBuildsC: true))
		#expect(report.refusal == "sendableCycle")
	}

	/// The report of the mock root `root` of the module of `fixture`, which must be reported once.
	/// `Root`, which builds `rootBuilds`; `A`, which builds `B` in a `SendableInstantiator` and instantiates an `Engine` and
	/// a `Radio?` nothing builds; `B`, which builds `A` again; `C`, which builds `A`; and `Gauge`, which instantiates an
	/// `Engine` and a `Radio?` too. `aBuildsC` adds a `C` to `A`'s children, closing a cycle with no `Sendable` wrapper;
	/// `aBuildsGauge` adds a `Gauge`.
	private static func sendableCycleDeclarations(rootBuilds: String, aBuildsC: Bool = false, aBuildsGauge: Bool = false) -> [String] {
		let rootProperties = rootBuilds.split(separator: ",").map { "    @Instantiated let \($0.trimmingCharacters(in: .whitespaces))" }.joined(separator: "\n")
		var aChildren = ["bBuilder: SendableInstantiator<B>"]
		if aBuildsC {
			aChildren.append("cBuilder: Instantiator<C>")
		}
		if aBuildsGauge {
			aChildren.append("gauge: Gauge")
		}
		let aProperties = aChildren.map { "    @Instantiated let \($0)" }.joined(separator: "\n")
		return [
			"""
			public final class Engine: Sendable {}

			public final class Radio: Sendable {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(\(rootBuilds)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(rootProperties)
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(\(aChildren.joined(separator: ", ")), engine: Engine, radio: Radio?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(aProperties)
			    @Instantiated let engine: Engine
			    @Instantiated(onlyIfAvailable: true) let radio: Radio?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Gauge: Instantiable {
			    public init(engine: Engine, radio: Radio?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			    @Instantiated(onlyIfAvailable: true) let radio: Radio?
			}
			""",
		]
	}
}
