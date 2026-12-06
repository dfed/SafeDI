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
	mutating func treeNames_equalTreesNames_whenUncoveredDependencyIsHiddenByBuilderFunctionOnOnePathAndNotOnAnother() async throws {
		// `Car` instantiates an `Engine` no declaration fulfills. `Dashboard` builds `Car` directly, where nothing hides
		// the parameter, and through `Garage`, whose builder function declares an `engine` of its own.
		let report = try await report(of: "Dashboard", in: [
			"""
			public final class Engine {}

			@Instantiable(generateMock: true)
			public final class Dashboard: Instantiable {
			    public init(car: Car, garage: Garage) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let car: Car
			    @Instantiated let garage: Garage
			}
			""",
			"""
			@Instantiable
			public final class Garage: Instantiable {
			    public init(engine: Toolbox, car: Car) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Toolbox
			    @Instantiated let car: Car
			}
			""",
			"""
			@Instantiable
			public final class Car: Instantiable {
			    public init(engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: true sendable: false creatingTypes: [Car]")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenUncoveredDependencyIsInstantiatedInsideSendableInstantiatorsTree() async throws {
		// `Garage` builds `Car` inside a `SendableInstantiator`'s builder function first, then by value: `Car`'s `engine`
		// is instantiated inside a `@Sendable` function, and its `radio`, which nothing fulfills, is bound to `nil` outside
		// one, so the mock takes an override of it.
		let report = try await report(of: "Dashboard", in: [
			"""
			public final class Engine: Sendable {}

			public final class Radio: Sendable {}

			@Instantiable(generateMock: true)
			public final class Dashboard: Instantiable {
			    public init(garage: Garage) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let garage: Garage
			}
			""",
			"""
			@Instantiable
			public final class Garage: Instantiable {
			    public init(carBuilder: SendableInstantiator<Car>, car: Car) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let carBuilder: SendableInstantiator<Car>
			    @Instantiated let car: Car
			}
			""",
			"""
			@Instantiable
			public final class Car: Instantiable {
			    public init(engine: Engine, radio: Radio?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			    @Instantiated(onlyIfAvailable: true) let radio: Radio?
			}
			""",
		], buildingTree: true)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: false sendable: true creatingTypes: [Car]")
		#expect(report.worldValue(of: "unavailableDependencyProperties") == "radio: Radio?")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenDependencyInstantiatedOnlyIfAvailableIsFulfilledByNothing() async throws {
		// The mocked type and a type of its tree each instantiate, only if available, a type no declaration fulfills.
		let report = try await report(of: "Root", in: [
			"""
			public final class Logger {}

			public final class Tracker {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(logger: Logger?, child: Child) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated(onlyIfAvailable: true) let logger: Logger?
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(tracker: Tracker?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated(onlyIfAvailable: true) let tracker: Tracker?
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "unavailableDependencyProperties") == "logger: Logger?, tracker: Tracker?")
		#expect(report.worldValue(of: "rootHoleSiteProperties") == "logger: Logger?")
		#expect(report.worldValue(of: "rootProperties") == "child: Child")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenTypeReachedAlongTwoPathsIsBuiltInAnOrderOtherThanItsDeclarations() async throws {
		// `Root` declares `a` before `b`, but builds `b` first, since `A` receives it. `C` is reached through both, and `D`
		// only through `B`, so the walk in generation order meets `gauge` before `engine`, which `A` instantiates too.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

			public final class Gauge {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(a: A, b: B) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: A
			    @Instantiated let b: B
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(b: B, c: C, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let b: B
			    @Instantiated let c: C
			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(d: D, c: C) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let d: D
			    @Instantiated let c: C
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class D: Instantiable {
			    public init(gauge: Gauge) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let gauge: Gauge
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "rootProperties") == "b: B, a: A")
		#expect(report.worldValue(of: "uncoveredDependencies") == "gauge: Gauge instantiates Gauge hidden: false sendable: false creatingTypes: [D]; engine: Engine instantiates Engine hidden: false sendable: false creatingTypes: [A, C]")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenTwentyPromotedSiblingsAreReceivedInAnOrderTheirNamesDoNotSort() async throws {
		// The mock promotes each dependency `Root` receives, in the order `Root` declares them, which is not their labels'
		// order nor their types'.
		let indices = (0..<20).map { ($0 * 7) % 20 }
		let labels = indices.map { "dependency\(String(format: "%02d", 19 - $0))" }
		let types = indices.map { "Type\(String(format: "%02d", $0))" }
		var fixture = ["""
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(\(zip(labels, types).map { "\($0): \($1)" }.joined(separator: ", "))) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }

		\(zip(labels, types).map { "    @Received let \($0): \($1)" }.joined(separator: "\n"))
		}
		"""]
		for type in types {
			fixture.append("""
			@Instantiable
			public final class \(type): Instantiable {
			    public init() {}
			}
			""")
		}
		let report = try await report(of: "Root", in: fixture)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "rootProperties") == zip(labels, types).map { "\($0): \($1)" }.joined(separator: ", "))
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenMockedTypeAndTypeOfItsTreeInstantiateDependencyNothingFulfills() async throws {
		// `Root` instantiates an `Engine` no declaration fulfills, as does `Child`, which `Root` builds after a lazily
		// instantiated `Cache`.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(engine: Engine, cache: LazilyInstantiated<Cache>, child: Child) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			    @Instantiated let cache: LazilyInstantiated<Cache>
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Cache: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "rootProperties") == "cache: LazilyInstantiated<Cache>, child: Child")
		#expect(report.worldValue(of: "mockedTypeUncoveredDependencies") == "engine: Engine instantiates Engine")
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: false sendable: false creatingTypes: [Root, Child]")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesInputs_whenOnlyCallOfAnotherModulesPublicMockReceivesOverrideOnlyIfAvailable() async throws {
		// `Screen` calls `Cache`'s public mock, which takes `filter` because the `TokenCache` it builds receives it only if
		// available, and `Log` receives `token` only if available beside the call: `filter` is received only by the call,
		// which passes it.
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolMultiModuleTest(modules: Self.callReceivingOnlyIfAvailableModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let report = try #require(reports.first { $0.root == "Screen" })
		#expect(reports.count { $0.root == "Screen" } == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "receivedOnlyByPublicMockCalls") == "filter: (any FilterProtocol)?")
		#expect(report.worldValue(of: "passedByPublicMockCalls") == "filter: (any FilterProtocol)?")
	}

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

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesInputs_whenAnotherReceiverAlsoReceivesWhatCallOfAnotherModulesPublicMockReceivesOnlyIfAvailable() async throws {
		// `Log` receives `filter` only if available too, so `filter` is not the call's alone.
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolMultiModuleTest(modules: Self.callReceivingOnlyIfAvailableModules(logReceives: "filter: (any FilterProtocol)?"), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let report = try #require(reports.first { $0.root == "Screen" })
		#expect(reports.count { $0.root == "Screen" } == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "receivedOnlyByPublicMockCalls") == "")
		#expect(report.worldValue(of: "passedByPublicMockCalls") == "")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesFindings_whenPublicMocksRequiredReceivedParameterIsNarrower() async throws {
		// `Left` and `Right` each receive an `internal` `Token`, which `Service`'s `public` tier cannot take, so the mock is
		// not generated: its world names both receivers, as its tree does.
		let reports = try await observingReports { filesToDelete in
			do {
				_ = try await executeSafeDIToolTest(swiftFileContent: [
					"""
					@Instantiable(generateMock: .public)
					public struct Service: Instantiable {
					    init(left: Left, right: Right) {
					        self.left = left
					        self.right = right
					    }

					    @Instantiated let left: Left
					    @Instantiated let right: Right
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
					"""
					@Instantiable
					public struct Right: Instantiable {
					    init(token: Token) {
					        self.token = token
					    }

					    @Received let token: Token
					}
					""",
					"struct Token {}",
				], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				Issue.record("The public mock of `Service` was generated")
			} catch {}
		}
		let report = try #require(reports.first { $0.root == "Service" })
		#expect(reports.count { $0.root == "Service" } == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockFindings")?.contains("cannot take `token: Token`, which the initializers of `Left` and `Right` receive") == true)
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

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenPublicMockBuildsHoleAtItsRoot() async throws {
		// No declaration fulfills `Widget`, so `Service`'s own `widget` is a site of a hole, which `mock()` takes a builder
		// for: the world names it a site, building nothing beneath it, as the tree does.
		let report = try await report(of: "Service", in: [
			"""
			@Instantiable(generateMock: .public)
			public struct Service: Instantiable {
			    public init(child: Child, widget: Widget) {
			        self.child = child
			        self.widget = widget
			    }

			    @Instantiated let child: Child
			    @Instantiated let widget: Widget
			}
			""",
			"""
			@Instantiable
			public struct Child: Instantiable {
			    public init() {}
			}
			""",
			"public struct Widget {}",
		])
		#expect(report.refusal == nil)
		#expect(report.differences.filter { !Self.fieldsTheBuildersDecide.contains($0.field) } == [])
		#expect(report.worldValue(of: "rootHoleSiteProperties") == "widget: Widget")
		#expect(report.worldValue(of: "rootProperties") == "child: Child")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesRootLevel_whenPublicMockBuildsHoleBesideForwardedAndReceivedValues() async throws {
		// `Service`'s root level holds its forwarded `id`, the `token` its child receives, which the mock cannot build, and
		// its child: the world reads that level, and each field's receivers, from its names, as the tree does.
		let report = try await report(of: "Service", in: [
			"""
			@Instantiable(generateMock: .public)
			public struct Service: Instantiable {
			    public init(id: String, child: Child, widget: Widget) {
			        self.id = id
			        self.child = child
			        self.widget = widget
			    }

			    @Forwarded let id: String
			    @Instantiated let child: Child
			    @Instantiated let widget: Widget
			}
			""",
			"""
			@Instantiable
			public struct Child: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"public struct Token {}",
			"public struct Widget {}",
		])
		#expect(report.refusal == nil)
		#expect(report.differences.filter { !Self.fieldsTheBuildersDecide.contains($0.field) } == [])
		#expect(report.worldValue(of: "publicMockRootLevelFields") == "id: String public; token: Token public")
		#expect(report.worldValue(of: "publicMockRootLevelReceivers") == "token: Token: Child token: Token")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenPublicMockBuildsHoleBeneathItsRoot() async throws {
		// No declaration fulfills `Widget`, so `Child`'s `widget` is a site of a hole beneath the root: the world counts its
		// label among `Child`'s children, so it is no uncovered dependency, as the tree does.
		let report = try await report(of: "Service", in: [
			"""
			@Instantiable(generateMock: .public)
			public struct Service: Instantiable {
			    public init(child: Child) {
			        self.child = child
			    }

			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public struct Child: Instantiable {
			    public init(widget: Widget) {
			        self.widget = widget
			    }

			    @Instantiated let widget: Widget
			}
			""",
			"public struct Widget {}",
		])
		#expect(report.refusal == nil)
		#expect(report.differences.filter { !Self.fieldsTheBuildersDecide.contains($0.field) } == [])
		#expect(report.worldValue(of: "rootHoleSiteProperties") == "")
		#expect(report.worldValue(of: "uncoveredDependencies") == "")
	}

	// MARK: Answered on a cycle

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenEveryTypeOfRingOfSixIsMocked() async throws {
		// Each `Ring<i>` builds the next through an `Instantiator`. `Ring3` instantiates an `Engine` no declaration
		// fulfills, and `Ring1` declares an `engine` of its own, which hides the parameter on the paths through it.
		var fixture = [String]()
		for index in 0..<6 {
			let next = (index + 1) % 6
			var properties = ["@Instantiated let ring\(next)Builder: Instantiator<Ring\(next)>"]
			var parameters = ["ring\(next)Builder: Instantiator<Ring\(next)>"]
			if index == 1 {
				properties.append("@Instantiated let engine: Toolbox")
				parameters.append("engine: Toolbox")
			}
			if index == 3 {
				properties.append("@Instantiated let engine: Engine")
				parameters.append("engine: Engine")
			}
			let initializerParameters = parameters.joined(separator: ", ")
			let propertyLines = properties.joined(separator: "\n    ")
			fixture.append("""
			@Instantiable(generateMock: true)
			public final class Ring\(index): Instantiable {
			    public init(\(initializerParameters)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    \(propertyLines)
			}
			""")
		}
		fixture.append("""
		public final class Engine {}

		@Instantiable
		public final class Toolbox: Instantiable {
		    public init() {}
		}
		""")
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.root).sorted() == (0..<6).map { "Ring\($0)" })
		#expect(reports.filter { $0.refusal != nil }.map(\.root) == [])
		#expect(reports.filter { !$0.differences.isEmpty }.map(\.root) == [])
		let uncoveredByRoot = Dictionary(grouping: reports, by: \.root).mapValues { $0.map { $0.worldValue(of: "uncoveredDependencies") } }
		#expect(uncoveredByRoot["Ring0"] == ["engine: Engine instantiates Engine hidden: true sendable: false creatingTypes: [Ring3]"])
		#expect(uncoveredByRoot["Ring2"] == ["engine: Engine instantiates Engine hidden: false sendable: false creatingTypes: [Ring3]"])
		#expect(uncoveredByRoot["Ring3"] == ["engine: Engine instantiates Engine hidden: true sendable: false creatingTypes: [Ring3]"])
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenRingClosesThroughLazilyInstantiatedEdge() async throws {
		let report = try await report(of: "Root", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(c: LazilyInstantiated<C>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let c: LazilyInstantiated<C>
			}
			""",
			"""
			public final class Engine {}

			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let engine: Engine
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: false sendable: false creatingTypes: [C]")
		#expect(report.worldValue(of: "builderFunctionNames") == "__safeDI_bBuilder, __safeDI_c")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenLabelIsDeclaredOnLoopAndNotOnShortPathToCreator() async throws {
		// `A` builds `B`, which builds `A` again, and `N`, which instantiates an `Engine` nothing fulfills. `B` declares an
		// `engine` of its own, but `N` is built only beneath `A`, on no path through `B`.
		let report = try await report(of: "Root", in: [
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
			    public init(bBuilder: Instantiator<B>, n: N) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let n: N
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, engine: Toolbox) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let engine: Toolbox
			}
			""",
			"""
			public final class Engine {}

			@Instantiable
			public final class N: Instantiable {
			    public init(engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: false sendable: false creatingTypes: [N]")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenLabelDeclaredOnCycleHidesCreatorOnPathTheWalkDoesNotTakeFirst() async throws {
		// `One` and `Two` build each other, and `Two` instantiates an `Engine` nothing fulfills, which `One` declares. The
		// walk first reaches `One` through `Two`, but the root also builds `One` through `Three`, beneath which `One`'s
		// builder function declares `engine` around `Two`.
		let report = try await report(of: "Root", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"""
			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Toolbox) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Toolbox
			}
			""",
			"""
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let one: Instantiator<One>
			}
			""",
			"""
			public final class Engine {}

			@Instantiable
			public final class Two: Instantiable {
			    public init(one: Instantiator<One>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let one: Instantiator<One>
			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: true sendable: false creatingTypes: [Two]")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenEveryTypeOfRingOfSixtyIsMocked() async throws {
		// Every seventh type declares an `engine` of its own, and every eleventh instantiates one nothing fulfills.
		let count = 60
		let fixture = Self.ring(count: count, declaringEngineEvery: 7, instantiatingUnfulfilledEngineEvery: 11)
		// The test reads the names each root's world reports, not the code: the ring of six beside it compiles what a ring
		// generates, and compiling the mocks of sixty takes the compiler minutes.
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		#expect(reports.map(\.root).sorted() == (0..<count).map { "Orbit\($0)" }.sorted())
		#expect(reports.filter { $0.refusal != nil }.map(\.root) == [])
		#expect(reports.filter { !$0.differences.isEmpty }.map(\.root) == [])
		#expect(reports.contains { $0.worldValue(of: "uncoveredDependencies")?.contains("hidden: true") == true })
		// Every root’s signature is compared, and the mock of a type that instantiates the unfulfilled `Engine` takes it,
		// named apart from the `engine: Toolbox` its tree declares.
		#expect(reports.allSatisfy { report in Self.signatureFields.allSatisfy { report.worldValue(of: $0) != nil } })
		#expect(reports.first { $0.root == "Orbit0" }?.worldValue(of: "uncoveredParameters") == "engine_Engine: Engine = none for engine: Engine")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_visitsDeclarationsLinearlyInRingSize_whenEveryTypeOfRingIsMocked() async throws {
		for count in [8, 16, 32] {
			let fixture = Self.ring(count: count, declaringEngineEvery: nil, instantiatingUnfulfilledEngineEvery: nil)
			// The test counts the declarations each world visits, not the code, which the ring of six compiles.
			let reports = try await observingReports { filesToDelete in
				_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			#expect(reports.filter { $0.refusal != nil || !$0.differences.isEmpty }.map(\.root) == [])
			// Each root's world holds the mocked type and a declaration of each type of the ring, which the reach visits
			// once each and the walk in generation order and the walk in declaration order once each but the root.
			#expect(reports.map(\.declarationVisits) == Array(repeating: 3 * count + 1, count: count))
		}
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesSignature_whenTreeReceivesValueAndValueOnlyIfAvailableThatMockCannotBuild() async throws {
		// `Child` requires a `Service` and receives a `Log` only if available, neither of which any declaration fulfills:
		// `mock()` takes the one as a flat parameter and the other as an override.
		let report = try await report(of: "Root", in: [
			"""
			public final class Service {}

			public final class Log {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(child: Child) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(service: Service, log: Log?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let service: Service
			    @Received(onlyIfAvailable: true) let log: Log?
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "flatReceivedParameters") == "service: Service = none for service: Service")
		#expect(report.worldValue(of: "onlyIfAvailableOverrides") == "log: Log? for log: Log?")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_spellsSignatureAsMockRootBindsValue_whenTwoReceiversSpellProtocolApart() async throws {
		// `First` spells the protocol without `any` and `Second` with it: the mock root binds the most explicit spelling,
		// which `mock()` takes.
		let report = try await report(of: "Lone", in: [
			"""
			public protocol Service: Sendable {}

			@Instantiable(generateMock: true)
			public final class Lone: Instantiable {
			    public init(first: First, second: Second) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let first: First
			    @Instantiated let second: Second
			}
			""",
			"""
			@Instantiable
			public final class First: Instantiable {
			    public init(shared: Service) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let shared: Service
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable {
			    public init(shared: any Service) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let shared: any Service
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences.filter { Self.signatureFields.contains($0.field) } == [])
		#expect(report.worldValue(of: "flatReceivedParameters") == "shared: any Service = none for shared: any Service")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenTreeReceivesValueTheMockedTypeForwards() async throws {
		// `Child` receives the `name` `Root` forwards, which the mock root binds as `mock()`'s forwarded parameter and so
		// never among what it binds of its tree's receives: the world takes the receive's own spelling, which the
		// classification reads as forwarded, as it reads the tree's.
		let report = try await report(of: "Root", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(name: String, child: Child) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Forwarded let name: String
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(name: String) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let name: String
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "forwardedParameters") == "name: String = none for name: String")
		#expect(report.worldValue(of: "flatReceivedParameters") == "")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenLazyWrapperClosesCycleOnValueOfItsLabelAndTypeAboveUncoveredDependency() async throws {
		// `B`, beneath the lazy `a` that closes the cycle, instantiates an `Engine` nothing fulfills, whose name reads the path.
		// `Root`'s `a` is above `B`'s on every path, so the world closes `B`'s on it, as the tree does.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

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
			    public init(a: LazilyInstantiated<A>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: LazilyInstantiated<A>
			    @Instantiated let engine: Engine
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
	}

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

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenThreeTwinsLieOnOneChainAboveUncoveredDependency() async throws {
		// `A` is built as a value at the root, lazily beneath it in `B`, and through an `Instantiator` beneath that in `D`:
		// each lower twin closes on the topmost one, as the tree closes both on the root's `a`.
		let report = try await report(of: "Root", in: [
			"""
			public final class Engine {}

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
			    public init(bBuilder: Instantiator<B>, engine: Engine) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let engine: Engine
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(a: LazilyInstantiated<A>, d: D) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let a: LazilyInstantiated<A>
			    @Instantiated let d: D
			}
			""",
			"""
			@Instantiable
			public final class D: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_closesTwinsInWorkLinearInDeclarations_whenChainHoldsTwinPairAtEveryLayer() async throws {
		// Each layer of the chain builds `A<i>` as a value, and beneath it, through an `Instantiator` of `B<i>`, lazily again
		// beside an `Engine` nothing fulfills, and `B<i>` builds the next layer's `A`: every lower twin is closed on the one
		// above it, and finding which visits each node of the reach once.
		var workPerLayer = [Double]()
		for layerCount in [2, 4, 8] {
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			let fixture = Self.twinChain(layerCount: layerCount)
			let answer = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await report(of: "Root", in: fixture)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .closingTwinsInMockTreeNamesReach {
				work += counted.elementCount
			}
			#expect(answer.refusal == nil)
			#expect(answer.differences == [])
			workPerLayer.append(Double(work) / Double(layerCount))
		}
		#expect(workPerLayer.allSatisfy { $0 > 0 })
		#expect(workPerLayer.allSatisfy { $0 <= workPerLayer[0] * 1.1 }, "work per layer at 2, 4 and 8 layers: \(workPerLayer)")
	}

	// MARK: Refused

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenLazyWrapperClosesCycleOnValueOfItsLabelAndTypeAndNoNameReadsBeneathIt() async throws {
		// The tree closes a cycle from `B`'s lazy `a` on the value `a` above it, which the world holds no edge to, but no name
		// of the tree reads what lies beneath either: nothing beneath the root is uncovered, bound to `nil`, or a call.
		let report = try await report(of: "Root", in: [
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
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "rootProperties") == "a: A")
	}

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

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenSendableInstantiatorIsOnCycleAndNoNameReadsWhetherItIsBuiltInsideSendableFunction() async throws {
		// The cycle through `bBuilder` makes `A`'s builder function `@Sendable` on some paths and not on others, but no name of
		// the tree reads which: nothing beneath the root is uncovered, bound to `nil`, or a call.
		let report = try await report(of: "Root", in: [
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
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "rootProperties") == "aBuilder: Instantiator<A>")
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

	@Test(.mocksByTheWalk)
	mutating func treeNames_equalTreesInputs_whenMockRootListsPropertyAgainThatPromotedDependencyReceives() async throws {
		// The mock root lists `bBuilder` again where the promoted `xBuilder`'s tree receives it, and builds only the first
		// listing, as the world's build order does once it drops the second.
		let report = try await report(of: "Root", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(bBuilder: Instantiator<B>, xBuilder: Instantiator<X>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			    @Received let xBuilder: Instantiator<X>
			}
			""",
			"""
			@Instantiable
			public final class X: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "childrenInBuildOrder") == "bBuilder: Instantiator<B>, xBuilder: Instantiator<X>")
	}

	@Test(.mocksByTheWalk)
	mutating func treeNames_equalTreesNames_whenMockPassesNilToReceivePinnedByRequiredReceive() async throws {
		// `Screen`'s required `token: Instantiator<Token>` pins the `Leaf` `Screen` builds, which the mock passes `nil`
		// (`MockReceivesPassedNil`), so `leaf` waits on no promoted `token: Token` and keeps its declaration's place, while
		// the `Leaf` the promoted `source` builds reads `token: Token`, so `source` waits on it.
		let report = try await report(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf, source: Source) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			    @Received let source: Source
			}
			""",
			"""
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let token: Token
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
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
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "childrenInBuildOrder") == "leaf: Leaf, token: Instantiator<Token>, token: Token, source: Source")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesInputs_whenMockedTypeAliasesOnlyIfAvailableLabelThatChildsRequiredReceivePins() async throws {
		// `Panel`'s required `log: Instantiator<Log>` pins `Meter`'s `log: Log?` beneath it, so the root's level is read with
		// the pins applied (`TypeFactsGraph.rootLevelReceives`), and `Screen`'s own alias of `log` only if available is the
		// root's own receive, which nothing is above: the promoted `log` it reads stays among the root's receives.
		let report = try await report(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(maybeLog: Instantiator<Log>?, panel: Panel) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(fulfilledByDependencyNamed: "log", ofType: Instantiator<Log>.self, onlyIfAvailable: true) let maybeLog: Instantiator<Log>?
			    @Instantiated let panel: Panel
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable {
			    public init(log: Instantiator<Log>, meter: Meter) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let log: Instantiator<Log>
			    @Instantiated let meter: Meter
			}
			""",
			"""
			@Instantiable
			public final class Meter: Instantiable {
			    public init(log: Log?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(onlyIfAvailable: true) let log: Log?
			}
			""",
			"""
			@Instantiable
			public final class Log: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "childrenInBuildOrder") == "log: Instantiator<Log>, maybeLog: Instantiator<Log>?, panel: Panel")
	}

	@Test(.mocksByTheWalk)
	mutating func treeNames_equalTreesInputs_whenMockedTypesRequiredWrapperPinsReceiveOfOtherKindOnlyIfAvailable() async throws {
		// `A`'s required `token: LazilyInstantiated<Token>` pins both `Leaf`s' `SendableLazilyInstantiated<Token>?`, so the
		// root's subtree receives the pinned form from nowhere: the mock neither binds nor offers it.
		let report = try await report(of: "A", in: [
			"""
			@Instantiable
			public struct Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(onlyIfAvailable: true) let token: SendableLazilyInstantiated<Token>?
			}
			""",
			"""
			@Instantiable
			public final class Source: Instantiable {
			    public init(token: Token, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let token: Token
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(token: LazilyInstantiated<Token>, source: Source, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let token: LazilyInstantiated<Token>
			    @Instantiated let source: Source
			    @Instantiated let leaf: Leaf
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "receivedProperties") == "token: LazilyInstantiated<Token>")
	}

	@Test(.mocksByTheWalk)
	mutating func treeNames_equalTreesNames_whenRequiredReceiveInPromotedTreePinsReceiveBeneathIt() async throws {
		// The promoted `Source` requires `token: Instantiator<Token>`, which pins the `Leaf` it builds, so `source` waits on
		// the promoted `token: Token` that `Screen` requires no longer, only on the instantiator.
		let report = try await report(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(source: Source, token: Token) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let source: Source
			    @Received let token: Token
			}
			""",
			"""
			@Instantiable
			public final class Source: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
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
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "childrenInBuildOrder") == "token: Instantiator<Token>, source: Source, token: Token")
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

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenMockIsPublic() async throws {
		// `Panel`'s public mock builds `Child`, which receives the `Logger` the mock promotes, and holds no hole, so its
		// world answers its names and what its plan reads of the types its tree builds.
		let report = try await report(of: "Panel", in: [
			"""
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    public init(child: Child) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(logger: Logger) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let logger: Logger
			}
			""",
			"""
			@Instantiable
			public final class Logger: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "publicMockReceiverModules") == "logger: none")
		#expect(report.worldValue(of: "publicMockTreeReceivers") == "Panel child: Child; Child logger: Logger")
		#expect(report.worldValue(of: "publicMockParameters") == "logger: Logger? = nil public; safeDIOverrides: SafeDIOverrides = .init() public")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_answers_whenTreeCallsAnotherModulesPublicMockThatBindsNothing() async throws {
		// The call fills no builder, passes none up and receives nothing only if available, so the world names it as a leaf.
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
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			"""], dependencies: ["Feed"]),
		]
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter { $0.root == "Root" }.map(\.refusal) == [nil])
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

	/// A root and `layerCount` layers, each `A<i>` building `B<i>` through an `Instantiator`, and `B<i>` building `A<i>`
	/// again lazily, an `Engine` nothing fulfills, and the next layer's `A`.
	private static func twinChain(layerCount: Int) -> [String] {
		var fixture = ["""
		public final class Engine {}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(a0: A0) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }

		    @Instantiated let a0: A0
		}
		"""]
		for index in 0..<layerCount {
			var properties = ["@Instantiated let a\(index): LazilyInstantiated<A\(index)>", "@Instantiated let engine: Engine"]
			var parameters = ["a\(index): LazilyInstantiated<A\(index)>", "engine: Engine"]
			if index + 1 < layerCount {
				properties.append("@Instantiated let a\(index + 1): A\(index + 1)")
				parameters.append("a\(index + 1): A\(index + 1)")
			}
			let initializerParameters = parameters.joined(separator: ", ")
			let propertyLines = properties.joined(separator: "\n    ")
			fixture.append("""
			@Instantiable
			public final class A\(index): Instantiable {
			    public init(b\(index)Builder: Instantiator<B\(index)>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let b\(index)Builder: Instantiator<B\(index)>
			}

			@Instantiable
			public final class B\(index): Instantiable {
			    public init(\(initializerParameters)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    \(propertyLines)
			}
			""")
		}
		return fixture
	}

	/// A ring of `count` types, `Orbit<i>`, each mocked and building the next through an `Instantiator`; every
	/// `declaringEngineEvery`th type declares an `engine` of its own, and every `instantiatingUnfulfilledEngineEvery`th
	/// type instantiates an `Engine` nothing fulfills.
	private static func ring(count: Int, declaringEngineEvery: Int?, instantiatingUnfulfilledEngineEvery: Int?) -> [String] {
		var fixture = ["""
		public final class Engine {}

		@Instantiable
		public final class Toolbox: Instantiable {
		    public init() {}
		}
		"""]
		for index in 0..<count {
			let next = (index + 1) % count
			var properties = ["@Instantiated let orbit\(next)Builder: Instantiator<Orbit\(next)>"]
			var parameters = ["orbit\(next)Builder: Instantiator<Orbit\(next)>"]
			if let instantiatingUnfulfilledEngineEvery, index % instantiatingUnfulfilledEngineEvery == 0 {
				properties.append("@Instantiated let engine: Engine")
				parameters.append("engine: Engine")
			} else if let declaringEngineEvery, index % declaringEngineEvery == 0 {
				properties.append("@Instantiated let engine: Toolbox")
				parameters.append("engine: Toolbox")
			}
			let initializerParameters = parameters.joined(separator: ", ")
			let propertyLines = properties.joined(separator: "\n    ")
			fixture.append("""
			@Instantiable(generateMock: true)
			public final class Orbit\(index): Instantiable {
			    public init(\(initializerParameters)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    \(propertyLines)
			}
			""")
		}
		return fixture
	}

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
	private mutating func report(of root: String, in fixture: [String], buildingTree: Bool = false) async throws -> MockTreeNamesReport {
		let reports = try await observingReports { filesToDelete in
			if buildingTree {
				try await NodeRecordsObservation.$laysOutMockRoots.withValue(false) {
					_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				}
			} else {
				_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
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
	mutating func treeNames_equalTreesNames_whenEveryCycleOfComponentPassesSendableInstantiator() async throws {
		// `B` builds `A` again, which closes the cycle on `A` from inside `B`'s `SendableInstantiator` builder function, so
		// `A`'s own builder function is `@Sendable` though its wrapper is not: `A`'s `engine` is instantiated inside a
		// `@Sendable` function, and its `radio`, which nothing fulfills, is bound to `nil` only inside one.
		let report = try await report(of: "Root", in: Self.sendableCycleDeclarations(rootBuilds: "aBuilder: Instantiator<A>"), buildingTree: true)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: false sendable: true creatingTypes: [A]")
		#expect(report.worldValue(of: "unavailableDependencyProperties") == "")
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
	mutating func treeNames_equalTreesNames_whenRootEntersSendableCycleAtSendableInstantiatorsType() async throws {
		// The root builds `B` by value, outside the cycle, and enters the cycle at the `A` that `B` builds: the cycle closes
		// on that `A` from inside the `SendableInstantiator` of the `B` beneath it, so `A`'s builder function is `@Sendable`.
		let report = try await report(of: "Root", in: Self.sendableCycleDeclarations(rootBuilds: "b: B"), buildingTree: true)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "uncoveredDependencies") == "engine: Engine instantiates Engine hidden: false sendable: true creatingTypes: [A]")
		#expect(report.worldValue(of: "unavailableDependencyProperties") == "")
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
