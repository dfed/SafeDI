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

import Testing
@testable import SafeDIToolTestSupport

/// The base corpus's remedy oracle: each remedy a rejected graph's error states, applied to the graph's declarations,
/// must leave no error where the error was. One representative graph per remedy, each written as the fuzzer writes a
/// graph. See "Remedy oracle" in `.claude/rules/fuzzer-remedy-oracle.md`.
struct Old412SafeDIToolGraphFuzzerRemedyTests {
	// MARK: Remedies

	// MARK: Known issues

	// The minimal graph of each shape `SafeDIToolGraphFuzzerTests.knownIssues` records under `remedyLeavesErrorAtSite`:
	// advice that does not fix its error. Each expects the advice to work, as a known issue, so fixing the diagnostic fails
	// the test until its known issue goes.

	// MARK: Seam fills

	// The errors of a fill that reads a value its builder is not handed. Each remedy edits declarations besides the fill's
	// receive, so its verdict also counts an error it introduces at a type it edits or whose declaration it moves. The
	// shapes an adopter reported are each a graph here, and a graph whose advice does not work is a known issue.

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func remedyRuns_receiveTheValueOnTheTypeTheCycleBuildsAgainAndLeaveNoErrorAtTheReceive_whenOnlyTheDeclarationTheCycleRepeatsDeclaresTheLabel() async throws {
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: Self.cycleRedeclarationGraph(rootDeclaresCache: false))

		let runs = try await Self.remedyRuns(of: fixture)

		#expect(runs.map(\.remedy.description) == ["declares `@Received let cache: S1_Cache` on `S1_Step`"])
		#expect(runs.map(\.errorsAtSite) == [[]])
	}

	// MARK: Verdict

	/// A type with a hand-written mock that takes its initializer's parameters and passes each on, as the base corpus's
	/// mock vocabulary draws one.
	private static let typeWithHandWrittenMock = GraphFuzzerFixture(seed: 1, swiftFileContent: [
		"""
		@Instantiable
		public final class S1_T1: Instantiable {
			public init(t0: S1_T0, t2: S1_T2, flag: Bool = true) {
				self.t0 = t0
				self.t2 = t2
			}

			@Received let t0: S1_T0
			@Received let t2: S1_T2

			#if DEBUG
			public static func mock(t0: S1_T0, t2: S1_T2, flag: Bool = true) -> S1_T1 {
				S1_T1(t0: t0, t2: t2, flag: flag)
			}
			#endif
		}
		""",
	])

	// MARK: Helpers

	/// A type that declares no property, as the fuzzer writes one.
	private static func leaf(_ name: String) -> String {
		"""
		@Instantiable
		public final class \(name): Instantiable {
			public init() {}
		}
		"""
	}

	/// A type of `module` that declares no property, as the fuzzer writes one.
	private static func leaf(_ name: String, module: String) -> String {
		"// module: \(module)\n\n" + leaf(name)
	}

	/// A seam of `FuzzFeature`, `S1_Outer`, that declares `logger: S1_Logger` and then calls `S1_Inner`, a seam whose hole
	/// `S1_Impl` fills in `FuzzApp`, receiving `logger: receivedType` with `receiveAttribute`: `S1_Outer` passes the builder up
	/// to the root, which cannot hand it `S1_Outer`'s `logger`.
	private static func passedUpBuilderGraph(receiveAttribute: String, receivedType: String) -> [String] {
		[
			"""
			// module: FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S1_Outer: Instantiable {
				public init(logger: S1_Logger, inner: S1_Inner) {
					self.logger = logger
					self.inner = inner
				}

				@Instantiated let logger: S1_Logger
				@Instantiated let inner: S1_Inner
			}
			""",
			"""
			// module: FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S1_Inner: Instantiable {
				public init(service: any S1_Service) {
					self.service = service
				}

				@Instantiated let service: any S1_Service
			}

			public protocol S1_Service {}
			""",
			leaf("S1_Logger", module: "FuzzFeature"),
			"""
			// module: FuzzApp
			import FuzzFeature

			@Instantiable(isRoot: true)
			public final class S1_Root0: Instantiable {
				public init(outer: S1_Outer) {
					self.outer = outer
				}

				@Instantiated let outer: S1_Outer
			}
			""",
			"""
			// module: FuzzApp, fills a hole
			import FuzzFeature

			@Instantiable(fulfillingAdditionalTypes: [S1_Service.self])
			public final class S1_Impl: Instantiable, S1_Service {
				public init(logger: \(receivedType)) {
					self.logger = logger
				}

				\(receiveAttribute) let logger: \(receivedType)
			}
			""",
		]
	}

	/// A seam of `FuzzFeature`, `S1_Home`, that builds `S1_Mid` through an instantiator, which forwards `id: Int` and builds
	/// `S1_Owner`, the owner of a place of `S1_Service`, in a `@Sendable` function, with `placeWrapper`. `S1_Impl` fills the
	/// place in `FuzzApp`, reading `id` where `userReceivesId` is `nil`, and otherwise `user: S1_User`, which `S1_Mid`
	/// instantiates beside the place, and which receives `id` where `userReceivesId` is `true`: a value bound outside the
	/// function that builds the place, which hands its fill only what it binds. Where `seamDeclaresUser` is `true`, `S1_Home`
	/// instantiates `user` in place of `S1_Mid`.
	///
	/// Where `rootBuildsOuterSeam` is `true`, the root builds `S1_Outer`, a seam of `FuzzFeature` that builds `S1_Home` and
	/// passes its builder up, in place of building `S1_Home` itself.
	private static func stationGraph(placeWrapper: String, userReceivesId: Bool?, seamDeclaresUser: Bool = false, rootBuildsOuterSeam: Bool = false) -> [String] {
		var midProperties = [(attribute: "@Forwarded", label: "id", type: "Int")]
		var homeProperties = [(label: "midBuilder", type: "Instantiator<S1_Mid>")]
		let implProperty = if userReceivesId == nil {
			(attribute: "@Received", label: "id", type: "Int")
		} else {
			(attribute: "@Received", label: "user", type: "S1_User")
		}
		if seamDeclaresUser {
			homeProperties.insert((label: "user", type: "S1_User"), at: 0)
		} else if userReceivesId != nil {
			midProperties.append((attribute: "@Instantiated", label: "user", type: "S1_User"))
		}
		midProperties.append((attribute: "@Instantiated", label: "owner", type: "\(placeWrapper)<S1_Owner>"))
		let rootProperty = rootBuildsOuterSeam ? (label: "outer", type: "S1_Outer") : (label: "home", type: "S1_Home")
		var files = rootBuildsOuterSeam ? [
			"""
			// module: FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S1_Outer: Instantiable, Sendable {
				public init(home: S1_Home) {
					self.home = home
				}

				@Instantiated let home: S1_Home
			}
			""",
		] : []
		files += [
			"""
			// module: FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S1_Home: Instantiable, Sendable {
				public init(\(homeProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(homeProperties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				}

			\(homeProperties.map { "\t@Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			public protocol S1_Service: Sendable {}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Mid: Instantiable, Sendable {
				public init(\(midProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(midProperties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				}

			\(midProperties.map { "\t\($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Owner: Instantiable, Sendable {
				public init(service: any S1_Service) {
					self.service = service
				}

				@Instantiated let service: any S1_Service
			}
			""",
		]
		if let userReceivesId {
			files.append(userReceivesId
				? """
				// module: FuzzFeature

				@Instantiable
				public final class S1_User: Instantiable, Sendable {
					public init(id: Int) {
						self.id = id
					}

					@Received let id: Int
				}
				"""
				: """
				// module: FuzzFeature

				@Instantiable
				public final class S1_User: Instantiable, Sendable {
					public init() {}
				}
				""")
		}
		files += [
			"""
			// module: FuzzApp
			import FuzzFeature

			@Instantiable(isRoot: true)
			public final class S1_Root0: Instantiable, Sendable {
				public init(\(rootProperty.label): \(rootProperty.type)) {
					self.\(rootProperty.label) = \(rootProperty.label)
				}

				@Instantiated let \(rootProperty.label): \(rootProperty.type)
			}
			""",
			"""
			// module: FuzzApp, fills a hole
			import FuzzFeature

			@Instantiable(fulfillingAdditionalTypes: [S1_Service.self])
			public final class S1_Impl: Instantiable, Sendable, S1_Service {
				public init(\(implProperty.label): \(implProperty.type)) {
					self.\(implProperty.label) = \(implProperty.label)
				}

				\(implProperty.attribute) let \(implProperty.label): \(implProperty.type)
			}
			""",
		]
		return files
	}

	/// A seam of `FuzzFeature`, `S1_Home`, whose `S1_Screen` declares `cache: S1_Cache` and builds `S1_Step`, the owner of a
	/// place of `S1_Service`, which builds `S1_Screen` again: a cycle that declares `cache` again at every level, while the
	/// fill, `S1_Impl` in `FuzzApp`, reads `cache` from a scope that holds the same values at every level. The root declares
	/// `cache` too where `rootDeclaresCache` is `true`.
	private static func cycleRedeclarationGraph(rootDeclaresCache: Bool) -> [String] {
		let rootProperties = rootDeclaresCache ? [(label: "cache", type: "S1_Cache"), (label: "home", type: "S1_Home")] : [(label: "home", type: "S1_Home")]
		return [
			"""
			// module: FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S1_Home: Instantiable {
				public init(screen: S1_Screen) {
					self.screen = screen
				}

				@Instantiated let screen: S1_Screen
			}

			public protocol S1_Service {}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Screen: Instantiable {
				public init(cache: S1_Cache, stepBuilder: Instantiator<S1_Step>) {
					self.cache = cache
					self.stepBuilder = stepBuilder
				}

				@Instantiated let cache: S1_Cache
				@Instantiated let stepBuilder: Instantiator<S1_Step>
			}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Step: Instantiable {
				public init(service: any S1_Service, screenBuilder: Instantiator<S1_Screen>) {
					self.service = service
					self.screenBuilder = screenBuilder
				}

				@Instantiated let service: any S1_Service
				@Instantiated let screenBuilder: Instantiator<S1_Screen>
			}
			""",
			leaf("S1_Cache", module: "FuzzFeature"),
			"""
			// module: FuzzApp
			import FuzzFeature

			@Instantiable(isRoot: true)
			public final class S1_Root0: Instantiable {
				public init(\(rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(rootProperties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				}

			\(rootProperties.map { "\t@Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			""",
			"""
			// module: FuzzApp, fills a hole
			import FuzzFeature

			@Instantiable(fulfillingAdditionalTypes: [S1_Service.self])
			public final class S1_Impl: Instantiable, S1_Service {
				public init(cache: S1_Cache) {
					self.cache = cache
				}

				@Received let cache: S1_Cache
			}
			""",
		]
	}

	/// Seed 1916's cycle, made minimal: a seam of `FuzzFeature`, `S1_Home`, declares `cache: cacheType` and builds
	/// `S1_Screen`, the owner of a place of `S1_Service`, in a `SendableInstantiator`; `S1_Screen` builds `S1_Step` in another,
	/// which declares `cache` again and builds `S1_Screen` again. The fill, `S1_Impl` in `FuzzApp`, receives `cache` only if
	/// available, from a scope that holds the same values at every level of the cycle, and `S1_Home`'s `cache` is outside the
	/// `@Sendable` function that builds `S1_Screen`.
	private static func sendableCycleRedeclarationGraph(cacheType: String = "S1_Cache") -> [String] {
		[
			"""
			// module: FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S1_Home: Instantiable, Sendable {
				public init(cache: \(cacheType), screenBuilder: SendableInstantiator<S1_Screen>) {
					self.cache = cache
					self.screenBuilder = screenBuilder
				}

				@Instantiated let cache: \(cacheType)
				@Instantiated let screenBuilder: SendableInstantiator<S1_Screen>
			}

			public protocol S1_Service: Sendable {}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Screen: Instantiable, Sendable {
				public init(service: any S1_Service, stepBuilder: SendableInstantiator<S1_Step>) {
					self.service = service
					self.stepBuilder = stepBuilder
				}

				@Instantiated let service: any S1_Service
				@Instantiated let stepBuilder: SendableInstantiator<S1_Step>
			}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Step: Instantiable, Sendable {
				public init(cache: \(cacheType), screenBuilder: SendableInstantiator<S1_Screen>) {
					self.cache = cache
					self.screenBuilder = screenBuilder
				}

				@Instantiated let cache: \(cacheType)
				@Instantiated let screenBuilder: SendableInstantiator<S1_Screen>
			}
			""",
			"""
			// module: FuzzFeature

			@Instantiable
			public final class S1_Cache: Instantiable, Sendable {
				public init() {}
			}
			""",
			"""
			// module: FuzzApp
			import FuzzFeature

			@Instantiable(isRoot: true)
			public final class S1_Root0: Instantiable, Sendable {
				public init(home: S1_Home) {
					self.home = home
				}

				@Instantiated let home: S1_Home
			}
			""",
			"""
			// module: FuzzApp, fills a hole
			import FuzzFeature

			@Instantiable(fulfillingAdditionalTypes: [S1_Service.self])
			public final class S1_Impl: Instantiable, Sendable, S1_Service {
				public init(cache: \(cacheType)?) {
					self.cache = cache
				}

				@Received(onlyIfAvailable: true) let cache: \(cacheType)?
			}
			""",
		]
	}

	/// A root that declares `user: S1_User` and builds a seam, which receives `user: seamType` with `seamAttribute` and
	/// builds a child that requires `user: S1_User`: one label in two forms of one type in the seam's tree.
	private static func seamFormsGraph(seamAttribute: String, seamType: String) -> [String] {
		[
			"""
			@Instantiable(isRoot: true)
			public final class S1_Root0: Instantiable {
				public init(user: S1_User, seam: S1_Seam) {
					self.user = user
					self.seam = seam
				}

				@Instantiated let user: S1_User
				@Instantiated let seam: S1_Seam
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class S1_Seam: Instantiable {
				public init(user: \(seamType), child: S1_Child) {
					self.user = user
					self.child = child
				}

				\(seamAttribute) let user: \(seamType)
				@Instantiated let child: S1_Child
			}
			""",
			"""
			@Instantiable
			public final class S1_Child: Instantiable {
				public init(user: S1_User) {
					self.user = user
				}

				@Received let user: S1_User
			}
			""",
			leaf("S1_User"),
		]
	}

	/// The remedy runs of `fixture`, which the tool must reject, and the sites of a family the oracle reads that get none.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func remedyRunsAndUnremediedSiteCount(of fixture: GraphFuzzerFixture) async throws -> ([GraphFuzzerRemedyRun], Int) {
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: fixture)
		guard case let .rejected(diagnostics) = outcome else {
			Issue.record("The tool accepts the graph:\n\(outcome.description)")
			return ([], 0)
		}
		let runs = try await GraphFuzzerOracle.remedyRuns(of: fixture, outcome: outcome)
		return (runs, GraphFuzzerRemedies.unremediedSiteCount(of: fixture, diagnostics: diagnostics))
	}

	/// The remedy runs of `fixture`, which the tool must reject.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func remedyRuns(of fixture: GraphFuzzerFixture) async throws -> [GraphFuzzerRemedyRun] {
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: fixture)
		guard case .rejected = outcome else {
			Issue.record("The tool accepts the graph:\n\(outcome.description)")
			return []
		}
		return try await GraphFuzzerOracle.remedyRuns(of: fixture, outcome: outcome)
	}
}
