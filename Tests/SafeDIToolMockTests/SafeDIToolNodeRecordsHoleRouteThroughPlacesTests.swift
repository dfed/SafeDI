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

/// A hole of `Two`'s public mock beneath a cycle whose members are each built two ways: the mock calls one function per
/// member, which 2.4.5 builds as a new place on one path and closes on a place above on another. Each function that reads
/// a struct of the hole's route, or calls one that does, takes the places entered above it, each holding its member's
/// struct (`MockRouteChain`): a call 2.4.5 closes on a place above returns to that place's struct, and a call that enters
/// a new place makes the struct its edge binds of the caller's. Each value cell spells the builder of 2.4.5's generated
/// code each route reaches, from graph fuzzer kit seeds.
struct SafeDIToolNodeRecordsHoleRouteThroughPlacesTests: ~Copyable {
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
	mutating func mock_handsEachCycleFunctionThePlacesHoldingItsRoutesStruct_whenFunctionBuiltTwoWaysReadsStructOfPlaceAbove() async throws {
		let (output, reports) = try await mockOfTwo(graph: Self.closerAboveGraph)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == """
		PENDING
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachRoutesHoleWithTheBuilderOfThePlaceItReturnsTo_whenFunctionBuiltTwoWaysReadsStructOfPlaceAbove() async throws {
		let description = try await describe(graph: Self.closerAboveGraph, routes: Self.closerAboveRoutes, routesFile: Self.closerAboveRoutesFile(rootMembers: ["a", "b", "two"]))
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		PENDING
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachRoutesHoleWithTheBuilderOfThePlaceItReturnsTo_whenTypesAreDeclaredInReverse() async throws {
		let description = try await describe(graph: Self.closerAboveDeclaredInReverseGraph, routes: Self.closerAboveRoutes, routesFile: Self.closerAboveRoutesFile(rootMembers: ["a", "b", "two"]))
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		PENDING
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachRoutesHoleWithTheBuilderOfThePlaceItReturnsTo_whenRootBuildsItsOwnTypeFirst() async throws {
		let description = try await describe(graph: Self.rootBuildsItsOwnTypeFirstGraph, routes: Self.closerAboveRoutes, routesFile: Self.closerAboveRoutesFile(rootMembers: ["two", "b", "a"]))
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		PENDING
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesTheStructOfAPlaceOfTheCallersStruct_whenEdgeEntersPlaceBeneathWhichNoHoleIsNew() async throws {
		let (output, reports) = try await mockOfTwo(graph: Self.structlessPlaceGraph)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output == """
		PENDING
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachRoutesHoleWithTheBuilderOfThePlaceItReturnsTo_whenEdgeEntersPlaceBeneathWhichNoHoleIsNew() async throws {
		let description = try await describe(graph: Self.structlessPlaceGraph, routes: Self.structlessPlaceRoutes, routesFile: Self.structlessPlaceRoutesFile)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		PENDING
		""")
	}

	@Test(arguments: [
		RouteGrowth(holeCount: 2, memberCount: 2, expectedWork: 0),
		RouteGrowth(holeCount: 4, memberCount: 2, expectedWork: 0),
		RouteGrowth(holeCount: 2, memberCount: 4, expectedWork: 0),
		RouteGrowth(holeCount: 4, memberCount: 4, expectedWork: 0),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_routesHoleStructsThroughPlacesInWorkLinearInHolesAndMembers_whenHolesAndMembersOfCycleGrow(growth: RouteGrowth) async throws {
		let workTotals = GenerationWorkTotals()
		let (output, reports) = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await mockOfTwo(graph: Self.growthGraph(holeCount: growth.holeCount, memberCount: growth.memberCount), compileVerification: false)
		}
		var work = 0
		for counted in workTotals.recorded where counted.step == .routingHoleStructsThroughEnteredPlaces {
			work += counted.elementCount
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		let lines = output?.split(separator: "\n") ?? []
		// Every member's function takes the places once, and every call hands them once.
		#expect(lines.count(where: { $0.contains("func __safeDI_") && $0.contains("__safeDI_routes: __safeDI_Entered<") }) == growth.memberCount + 2)
		#expect(lines.filter { $0.components(separatedBy: "__safeDI_routes: ").count > 2 && !$0.contains("func __safeDI_") }.isEmpty)
		#expect(work == growth.expectedWork)
	}

	struct RouteGrowth: CustomTestStringConvertible, Sendable {
		let holeCount: Int
		let memberCount: Int
		/// The work counted for this growth, measured: linear in the holes and in the members.
		let expectedWork: Int

		var testDescription: String {
			"\(holeCount) holes, \(memberCount) members"
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The mock file of `Two`, generated of `graph`, and the node records reports of its root.
	private mutating func mockOfTwo(graph: String, compileVerification: Bool = true) async throws -> (String?, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Graph.swift": graph],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesMade,
				skipCompileVerification: !compileVerification,
			)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Two" {
			reports.append(report)
		}
		return (output.mockFiles["Two+SafeDIMock.swift"], reports)
	}

	/// The engine each of `routes` reaches in the mock generated of `graph`, whose builder `engineRoutes()`, which
	/// `routesFile` declares, names each engine by the route of cases it is built along: each route is the properties read
	/// from `Two`'s mock.
	private mutating func describe(graph: String, routes: [String], routesFile: String) async throws -> String? {
		let fixtureFiles = ["Graph.swift": graph, "Routes.swift": routesFile]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		return try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: routes.map { route in
				DifferentialValueProbe(name: route, expression: "Two.__safeDI_mock(engineBuilder: engineRoutes()).\(route).engine")
			},
			filesToDelete: &filesToDelete,
		)
	}

	private static let engine = """
	public final class Engine {
	    public init(_ route: String) {
	        self.route = route
	    }

	    public let route: String
	}

	"""

	private static func instantiable(_ name: String, _ properties: [(label: String, type: String)], isMockRoot: Bool = false) -> String {
		"""
		@Instantiable\(isMockRoot ? "(generateMock: .public)" : "")
		public final class \(name): Instantiable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}

	private static let a = instantiable("A", [("b", "Instantiator<B>"), ("two", "Instantiator<Two>")])
	private static let b = instantiable("B", [("engine", "Engine")])
	private static let two = instantiable("Two", [("a", "Instantiator<A>"), ("b", "Instantiator<B>"), ("two", "Instantiator<Two>")], isMockRoot: true)

	/// Kit seed 1496: `Two` builds `A`, `B` and `Two`, and `A` builds `B` and `Two`, so `Two`'s function is a new place
	/// beneath the root and beneath `A`, and closes on the place above beneath itself; only `B` holds the hole.
	private static let closerAboveGraph = engine + a + b + two

	/// `closerAboveGraph`, its types declared in reverse.
	private static let closerAboveDeclaredInReverseGraph = engine + two + b + a

	/// `closerAboveGraph` whose `Two` declares its properties in reverse.
	private static let rootBuildsItsOwnTypeFirstGraph = engine + a + b + instantiable("Two", [("two", "Instantiator<Two>"), ("b", "Instantiator<B>"), ("a", "Instantiator<A>")], isMockRoot: true)

	/// The routes of `closerAboveGraph` and its twins, each to a `B`: every path of two laps.
	private static let closerAboveRoutes = [
		"b.instantiate()",
		"a.instantiate().b.instantiate()",
		"a.instantiate().two.instantiate().b.instantiate()",
		"a.instantiate().two.instantiate().a.instantiate().b.instantiate()",
		"a.instantiate().two.instantiate().two.instantiate().b.instantiate()",
		"a.instantiate().two.instantiate().a.instantiate().two.instantiate().b.instantiate()",
		"two.instantiate().b.instantiate()",
		"two.instantiate().a.instantiate().b.instantiate()",
		"two.instantiate().a.instantiate().two.instantiate().b.instantiate()",
		"two.instantiate().a.instantiate().two.instantiate().a.instantiate().b.instantiate()",
		"two.instantiate().two.instantiate().a.instantiate().b.instantiate()",
		"two.instantiate().two.instantiate().a.instantiate().two.instantiate().b.instantiate()",
	]

	/// Kit seed 51: `Two` builds `Two`, `A` and `B`, `A` builds `B` and `A`, and `B` holds the hole and builds `Two`. 2.4.5
	/// binds no struct where `B` builds `Two`: every place beneath closes on one above. `Two`'s function reads its struct
	/// where it is entered beneath the root, so where `B` enters it, it is handed the struct `B`'s builder makes, which
	/// nothing beneath reads.
	private static let structlessPlaceGraph = engine
		+ instantiable("A", [("b", "B"), ("a", "Instantiator<A>")])
		+ instantiable("B", [("engine", "Engine"), ("two", "Instantiator<Two>")])
		+ instantiable("Two", [("two", "Instantiator<Two>"), ("a", "Instantiator<A>"), ("b", "B")], isMockRoot: true)

	/// The routes of `structlessPlaceGraph`, each to a `B`.
	private static let structlessPlaceRoutes = [
		"b",
		"a.instantiate().b",
		"a.instantiate().a.instantiate().b",
		"b.two.instantiate().b",
		"b.two.instantiate().a.instantiate().b",
		"a.instantiate().b.two.instantiate().b",
		"a.instantiate().b.two.instantiate().a.instantiate().b",
		"two.instantiate().b",
		"two.instantiate().a.instantiate().b",
		"two.instantiate().b.two.instantiate().b",
		"two.instantiate().two.instantiate().a.instantiate().b",
		"two.instantiate().a.instantiate().b.two.instantiate().a.instantiate().b",
	]

	/// `closerAboveGraph` with `memberCount` members of `A`'s cycle, the last building `B` and `Two`, and a `B` of
	/// `holeCount` holes of one type.
	private static func growthGraph(holeCount: Int, memberCount: Int) -> String {
		var graph = engine
		for member in 1...memberCount {
			graph += instantiable("A\(member)", member < memberCount ? [("a\(member + 1)", "Instantiator<A\(member + 1)>")] : [("b", "Instantiator<B>"), ("two", "Instantiator<Two>")])
		}
		return graph
			+ instantiable("B", (0..<holeCount).map { ("engine\($0)", "Engine") })
			+ instantiable("Two", [("a1", "Instantiator<A1>"), ("b", "Instantiator<B>"), ("two", "Instantiator<Two>")], isMockRoot: true)
	}

	/// The builder `engineRoutes()` of `closerAboveGraph` and its twins, whose `Two` declares its properties in the order
	/// of `rootMembers`, which names each engine by the route of cases it is built along.
	private static func closerAboveRoutesFile(rootMembers: [String]) -> String {
		let members = [
			"a": "a: { _ in aRoutes(route + \".a\") }",
			"b": "b: { _ in bRoutes(route + \".b\") }",
			"two": "two: { _ in engineRoutes(route + \".two\") }",
		]
		return """
		#if DEBUG
		func engineRoutes(_ route: String = "engineBuilder") -> Two.SafeDIMockScope_Engine.__safeDI_Builder<Engine> {
		    .init(\(rootMembers.compactMap { members[$0] }.joined(separator: ", ")))
		}

		func aRoutes(_ route: String) -> Two.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in bRoutes(route + ".b") }, two: { _ in engineRoutes(route + ".two") })
		}

		func bRoutes(_ route: String) -> Two.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(engine: { _ in Engine(route + ".engine") })
		}
		#endif

		"""
	}

	/// The builder `engineRoutes()` of `structlessPlaceGraph`, which names each engine by the route of cases it is built
	/// along.
	private static let structlessPlaceRoutesFile = """
	#if DEBUG
	func engineRoutes(_ route: String = "engineBuilder") -> Two.SafeDIMockScope_Engine.__safeDI_Builder<Engine> {
	    .init(two: { _ in engineRoutes(route + ".two") }, a: { _ in aRoutes(route + ".a") }, b: { _ in bRoutes(route + ".b") })
	}

	func aRoutes(_ route: String) -> Two.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
	    .init(b: { _ in bRoutes(route + ".b") })
	}

	func bRoutes(_ route: String) -> Two.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
	    .init(engine: { _ in Engine(route + ".engine") }, two: { _ in engineRoutes(route + ".two") })
	}
	#endif

	"""
}
