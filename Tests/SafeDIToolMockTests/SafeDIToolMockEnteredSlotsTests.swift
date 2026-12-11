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

/// The properties of a mock root's tree a path can close on (`NodeRecords.mockEnteredSlots(in:)`): the members of the
/// entered places the slot form of a mock's cycle declares, read from the facts of the mock's own world.
struct SafeDIToolMockEnteredSlotsTests: ~Copyable {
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
	mutating func mockEnteredSlots_holdsEachPropertyOfTheCycleOnce_whenRingOfInstantiatorsHasAMemberOffIt() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let ringBuilder: Instantiator<Ring>", "@Instantiated let leaf: Leaf"]),
			Self.type(named: "Ring", declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let ballBuilder: Instantiator<Ball>"]),
			Self.type(named: "Ball", declarations: ["@Instantiated let ringBuilder: Instantiator<Ring>"]),
			Self.type(named: "Leaf", declarations: []),
		])

		#expect(NodeRecords.mockEnteredSlots(in: graph) == [
			MockEnteredSlot(name: "ringBuilder", configurationType: .simple(name: "Ring"), nearestOfTypeSlotName: nil),
			MockEnteredSlot(name: "ballBuilder", configurationType: .simple(name: "Ball"), nearestOfTypeSlotName: nil),
		])
		let ring = try declaration(described: "Ring ", in: graph)
		let ball = try declaration(described: "Ball ", in: graph)
		let leaves = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Leaf ") }
		#expect(NodeRecords.mockEnteredSlot(of: ring, in: MockEnteredSlots(world: graph))?.name == "ringBuilder")
		#expect(NodeRecords.mockEnteredSlot(of: ball, in: MockEnteredSlots(world: graph))?.name == "ballBuilder")
		#expect(NodeRecords.takesMockEnteredPlaces(ring, in: MockEnteredSlots(world: graph)))
		#expect(NodeRecords.takesMockEnteredPlaces(ball, in: MockEnteredSlots(world: graph)))
		// Neither the root nor a leaf, under the root or on the cycle's member, is entered or hands the places on.
		#expect(!leaves.isEmpty)
		for declaration in [0] + leaves {
			#expect(NodeRecords.mockEnteredSlot(of: declaration, in: MockEnteredSlots(world: graph)) == nil)
			#expect(!NodeRecords.takesMockEnteredPlaces(declaration, in: MockEnteredSlots(world: graph)))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_givesValueTwinTheSlotOfItsLazyTwin_whenOnlyTheLazyTwinIsOnTheCycle() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let theme: Theme", "@Instantiated let aBuilder: Instantiator<A>"]),
			Self.type(named: "A", declarations: ["@Instantiated let midBuilder: Instantiator<Mid>"]),
			Self.type(named: "Mid", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>"]),
			Self.type(named: "Theme", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
		])

		let themes = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Theme ") }
		try #require(themes.count == 2, "\(graph.description)")
		// The value is reached first, and is on no cycle; its twin is. A step to the twin returns to the value's place, so
		// the value enters its slot and hands the places on.
		#expect(!graph.isOnCycle(themes[0]))
		#expect(NodeRecords.takesMockEnteredPlaces(themes[0], in: MockEnteredSlots(world: graph)))
		#expect(NodeRecords.takesMockEnteredPlaces(themes[1], in: MockEnteredSlots(world: graph)))
		#expect(NodeRecords.mockEnteredSlots(in: graph).map(\.name) == ["theme", "aBuilder", "midBuilder"])
		// One slot per type: the twin off the cycle is reached under the cycle's slot, so no type has a second one.
		#expect(NodeRecords.mockEnteredSlots(in: graph).map(\.nearestOfTypeSlotName) == [nil, nil, nil])
		#expect(NodeRecords.mockEnteredSlot(of: themes[0], in: MockEnteredSlots(world: graph)) == NodeRecords.mockEnteredSlot(of: themes[1], in: MockEnteredSlots(world: graph)))
		#expect(NodeRecords.mockEnteredSlot(of: themes[0], in: MockEnteredSlots(world: graph))?.name == "theme")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_givesTheRootNoSlot_whenTheRootsTypeIsBuiltAgainOnTheCycle() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let a: A"]),
			Self.type(named: "A", declarations: ["@Instantiated let rootBuilder: Instantiator<Root>"]),
		])

		let slots = MockEnteredSlots(world: graph)
		#expect(NodeRecords.mockEnteredSlot(of: 0, in: slots) == nil, "\(graph.description)")
		#expect(!slots.slots.contains { $0.name.isEmpty }, "\(slots.slots)")
		#expect(slots.slots.map(\.name).contains("rootBuilder"), "\(slots.slots)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_namesTheNearestOfOneTypeOnce_whenTypeIsReachedUnderTwoPropertiesOnTheCycle() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let homeBuilder: Instantiator<Home>"]),
			Self.type(named: "Home", declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]),
			Self.type(named: "Room", declarations: ["@Instantiated let homeBuilder: Instantiator<Home>", "@Instantiated let otherHomeBuilder: Instantiator<Home>"]),
		])

		let slots = NodeRecords.mockEnteredSlots(in: graph)
		#expect(slots.map(\.name) == ["homeBuilder", "roomBuilder", "otherHomeBuilder"])
		#expect(slots.map(\.nearestOfTypeSlotName) == ["__safeDI_nearest0", nil, "__safeDI_nearest0"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_namesSecondSlotOfOneLabelApart_whenTwoCyclesCloseOnOneLabelOfTwoTypes() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
			Self.type(named: "First", declarations: ["@Instantiated let homeBuilder: Instantiator<Home>"]),
			Self.type(named: "Second", declarations: ["@Instantiated let homeBuilder: Instantiator<Den>"]),
			Self.type(named: "Home", declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]),
			Self.type(named: "Room", declarations: ["@Instantiated let homeBuilder: Instantiator<Home>"]),
			Self.type(named: "Den", declarations: ["@Instantiated let caveBuilder: Instantiator<Cave>"]),
			Self.type(named: "Cave", declarations: ["@Instantiated let homeBuilder: Instantiator<Den>"]),
		])

		// Siblings may share a label: each cycle has its slot, and the second takes a reserved name.
		#expect(NodeRecords.mockEnteredSlots(in: graph) == [
			MockEnteredSlot(name: "homeBuilder", configurationType: .simple(name: "Home"), nearestOfTypeSlotName: nil),
			MockEnteredSlot(name: "roomBuilder", configurationType: .simple(name: "Room"), nearestOfTypeSlotName: nil),
			MockEnteredSlot(name: "__safeDI_slot2", configurationType: .simple(name: "Den"), nearestOfTypeSlotName: nil),
			MockEnteredSlot(name: "caveBuilder", configurationType: .simple(name: "Cave"), nearestOfTypeSlotName: nil),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_ordersSlotsAlongTheTree_whenTwentyMembersAreNamedInReverseOrder() async throws {
		// Each member's name and label sort before the one that builds it, so an order that followed names would reverse
		// the list.
		let names = (0..<20).map { "Member\(String(UnicodeScalar(UInt8(ascii: "t") - UInt8($0))))" }
		var types = [Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let \(Self.builderLabel(of: names[0])): Instantiator<\(names[0])>"])]
		for (index, name) in names.enumerated() {
			let next = names[(index + 1) % names.count]
			types.append(Self.type(named: name, declarations: ["@Instantiated let \(Self.builderLabel(of: next)): Instantiator<\(next)>"]))
		}
		let graph = try await mockWorld(of: types)

		#expect(NodeRecords.mockEnteredSlots(in: graph).map(\.name) == names.map(Self.builderLabel(of:)))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockNearestOfTypeEntered_namesTheNearestPlaceOffTheCycle_whenTypeAboveTheCycleIsBuiltOnIt() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let homeBuilder: Instantiator<Home>"]),
			Self.type(named: "Home", declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]),
			Self.type(named: "Room", declarations: ["@Instantiated let otherHomeBuilder: Instantiator<Home>"]),
		])

		let slots = MockEnteredSlots(world: graph)
		// `homeBuilder` is on no cycle; a new `otherHomeBuilder` place reads its configuration, so it enters the nearest
		// place of `Home` and hands the places on, with no slot of its own.
		#expect(slots.slots == [
			MockEnteredSlot(name: "roomBuilder", configurationType: .simple(name: "Room"), nearestOfTypeSlotName: nil),
			MockEnteredSlot(name: "otherHomeBuilder", configurationType: .simple(name: "Home"), nearestOfTypeSlotName: "__safeDI_nearest1"),
		])
		let homes = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Home ") }
		try #require(homes.count == 2, "\(graph.description)")
		#expect(NodeRecords.mockEnteredSlot(of: homes[0], in: slots) == nil)
		#expect(NodeRecords.mockNearestOfTypeEntered(by: homes[0], in: slots) == "__safeDI_nearest1")
		#expect(NodeRecords.takesMockEnteredPlaces(homes[0], in: slots))
		#expect(NodeRecords.mockNearestOfTypeEntered(by: homes[1], in: slots) == nil)
		#expect(!NodeRecords.takesMockEnteredPlaces(0, in: slots))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func takesMockEnteredPlaces_handsThePlacesOnOnlyToSlots_whenTypeIsBetweenNearestPlaceAndCycleBesideLeaves() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let homeBuilder: Instantiator<Home>", "@Instantiated let leaf: Leaf"]),
			Self.type(named: "Home", declarations: ["@Instantiated let hall: Hall", "@Instantiated let leaf: Leaf"]),
			Self.type(named: "Hall", declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]),
			Self.type(named: "Room", declarations: ["@Instantiated let otherHomeBuilder: Instantiator<Home>"]),
			Self.type(named: "Leaf", declarations: []),
		])

		let slots = MockEnteredSlots(world: graph)
		let halls = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Hall ") }
		let leaves = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Leaf ") }
		try #require(!halls.isEmpty && !leaves.isEmpty, "\(graph.description)")
		// `Hall` lies between the nearest `Home` and the cycle beneath it, and the cycle builds `Home` again, so `Hall` is on
		// the cycle and has a slot of its own; a leaf reaches no slot.
		#expect(halls.allSatisfy { NodeRecords.takesMockEnteredPlaces($0, in: slots) })
		#expect(halls.allSatisfy { NodeRecords.mockEnteredSlot(of: $0, in: slots)?.name == "hall" }, "\(slots.slots)")
		#expect(leaves.allSatisfy { !NodeRecords.takesMockEnteredPlaces($0, in: slots) })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockNearestOfTypeEntered_namesNoPlace_whenSecondEntryHasNoTypeAboveTheCycle() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let homeBuilder: Instantiator<Home>", "@Instantiated let roomBuilder: Instantiator<Room>"]),
			Self.type(named: "Home", declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"]),
			Self.type(named: "Room", declarations: ["@Instantiated let otherHomeBuilder: Instantiator<Home>"]),
		])

		let slots = MockEnteredSlots(world: graph)
		// The root's `roomBuilder` enters the cycle with no `Home` above it: a new `otherHomeBuilder` place there reads
		// the nearest name and finds it empty, while the root's `homeBuilder` enters that place on the other entry.
		#expect(slots.slots.map(\.name) == ["roomBuilder", "otherHomeBuilder"], "\(slots.slots)")
		#expect(slots.slots.map(\.nearestOfTypeSlotName) == [nil, "__safeDI_nearest1"])
		let homes = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Home ") }
		#expect(homes.compactMap { NodeRecords.mockNearestOfTypeEntered(by: $0, in: slots) } == ["__safeDI_nearest1"], "\(graph.description)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_walksEachEdgeAFixedNumberOfTimes_whenFortyEightTypesBeneathAChainAreEachBuiltAgainOnACycle() async throws {
		// A chain of forty-eight links, the last of which builds forty-eight homes, each built again on a cycle of its
		// own: forty-eight configurations have a nearest name. A walk up from each configuration’s slots would visit the
		// chain forty-eight times. The test reads the world, not the generated code, which takes the compiler over ten
		// minutes to check.
		let count = 48
		let graph = try await mockWorld(of: [Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let link0Builder: Instantiator<Link0>"])]
			+ (0..<count).map { index in
				let declarations = index + 1 < count
					? ["@Instantiated let link\(index + 1)Builder: Instantiator<Link\(index + 1)>"]
					: (0..<count).map { "@Instantiated let home\($0)Builder: Instantiator<Home\($0)>" }
				return Self.type(named: "Link\(index)", declarations: declarations)
			}
			+ (0..<count).flatMap { index in
				[
					Self.type(named: "Home\(index)", declarations: ["@Instantiated let room\(index)Builder: Instantiator<Room\(index)>"]),
					Self.type(named: "Room\(index)", declarations: ["@Instantiated let otherHome\(index)Builder: Instantiator<Home\(index)>"]),
				]
			}, skipCompileVerification: true)

		let slots = MockEnteredSlots(world: graph)
		let declarations = 0..<Int32(graph.declarationCount)
		try #require(declarations.filter { NodeRecords.mockNearestOfTypeEntered(by: $0, in: slots) != nil }.count == count, "\(graph.description)")
		let edgeCount = declarations.reduce(0) { $0 + graph.edges(from: $1).count }
		#expect(slots.walkStepCount <= 6 * (graph.declarationCount + edgeCount), "\(slots.walkStepCount) steps over \(graph.declarationCount) declarations and \(edgeCount) edges")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_walksEachEdgeAFixedNumberOfTimes_whenNinetySixLinksOfAChainEachBuildASendableCycle() async throws {
		// A chain of ninety-six links beneath a plain cycle, each link building a type on a cycle of `Sendable` builders of
		// its own: every link takes the places, is outside every `@Sendable` function and on no cycle, and builds a function
		// inside one that takes them, so each could start a group apart. A walk down from each would visit the rest of the
		// chain again; only the outermost walks, so the walks follow each edge at most once.
		let count = 96
		let top: [String] = [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let firstBuilder: Instantiator<Top>"]),
			Self.type(named: "Top", declarations: ["@Instantiated let topBuilder: Instantiator<Top>", "@Instantiated let link0Builder: Instantiator<Link0>"]),
		]
		var links = [String]()
		for index in 0..<count {
			let next: [String] = index + 1 < count ? ["@Instantiated let link\(index + 1)Builder: Instantiator<Link\(index + 1)>"] : []
			links.append(Self.type(named: "Link\(index)", declarations: next + ["@Instantiated let room\(index)Builder: SendableInstantiator<Room\(index)>"]))
			links.append(Self.type(named: "Room\(index)", declarations: ["@Instantiated let room\(index)Builder: SendableInstantiator<Room\(index)>"]))
		}
		let graph = try await mockWorld(of: top + links, skipCompileVerification: true)

		let slots = MockEnteredSlots(world: graph)
		let declarations = 0..<Int32(graph.declarationCount)
		let linksTakingPlaces = declarations.filter { declaration in
			slots.takesEnteredPlacesByDeclaration[Int(declaration)] && !graph.isOnCycle(declaration) && graph.scope(of: declaration).instantiable.concreteInstantiable.asSource.hasPrefix("Link")
		}
		try #require(linksTakingPlaces.count == count, "\(graph.description)")
		// Each link builds a room inside a `@Sendable` function that takes the places, handed the `Sendable` places beside
		// the links' plain ones, so every link is a function that could start a group apart.
		let roomsInside = declarations.filter { graph.description(ofNode: Int($0)).hasPrefix("Room") && slots.takesEnteredPlacesByDeclaration[Int($0)] }
		try #require(!slots.isHandedSendablePlacesBesidePlainByDeclaration.isEmpty, "\(graph.description)")
		#expect(roomsInside.count >= count && roomsInside.allSatisfy { slots.isHandedSendablePlacesBesidePlainByDeclaration[Int($0)] })
		#expect(!linksTakingPlaces.contains { slots.isHandedSendablePlacesBesidePlainByDeclaration[Int($0)] })
		let edgeCount = declarations.reduce(0) { $0 + graph.edges(from: $1).count }
		#expect(slots.walkStepCount <= 10 * (graph.declarationCount + edgeCount), "\(slots.walkStepCount) steps over \(graph.declarationCount) declarations and \(edgeCount) edges")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_partsEveryStartAlike_whenThreeStartsBeneathPlainCycleAreDeclaredInEachOrder() async throws {
		// Three functions beneath a plain cycle each build a type on a cycle of `Sendable` builders, and all three build one
		// leaf: each starts a group apart in every order of their declarations.
		let properties = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let badgeBuilder: Instantiator<Badge>", "@Instantiated let tileBuilder: Instantiator<Tile>"]
		let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
		for order in orders {
			let graph = try await mockWorld(of: [
				Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
				Self.type(named: "Screen", declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"] + order.map { properties[$0] }),
				Self.type(named: "Panel", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>", "@Instantiated let leaf: Leaf"]),
				Self.type(named: "Badge", declarations: ["@Instantiated let badgeBuilder: SendableInstantiator<Badge>", "@Instantiated let leaf: Leaf"]),
				Self.type(named: "Tile", declarations: ["@Instantiated let tileBuilder: SendableInstantiator<Tile>", "@Instantiated let leaf: Leaf"]),
				Self.type(named: "Leaf", declarations: []),
			], skipCompileVerification: true)

			let slots = MockEnteredSlots(world: graph)
			try #require(!slots.isHandedSendablePlacesBesidePlainByDeclaration.isEmpty, "\(order) \(graph.description)")
			for name in ["Panel", "Badge", "Tile"] {
				let starts = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("\(name) as \(Self.builderLabel(of: name)): Instantiator") }
				#expect(starts.count == 1 && starts.allSatisfy { slots.isHandedSendablePlacesBesidePlainByDeclaration[Int($0)] }, "\(order) \(name)")
			}
			let screens = (0..<Int32(graph.declarationCount)).filter { graph.description(ofNode: Int($0)).hasPrefix("Screen ") }
			#expect(!screens.contains { slots.isHandedSendablePlacesBesidePlainByDeclaration[Int($0)] }, "\(order)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_walksEachEdgeAFixedNumberOfTimes_whenFortyEightTypesBeneathAQuietLeafAreBuiltInsideAndOutsideSendableSelfBuilder() async throws {
		// `Leaf` is built both inside `Screen`’s `@Sendable` self-builder and outside it, and holds a chain of forty-eight
		// quiet links beneath it: whether its subtree is quiet is found once per declaration, each edge followed once, not
		// again for each link above it. The test reads the world, not the generated code.
		let count = 48
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let first: Screen", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let service: Service"]),
			Self.type(named: "Screen", declarations: ["@Instantiated let screenBuilder: SendableInstantiator<Screen>", "@Instantiated let leaf: Leaf", "@Received let service: Service"]),
			Self.type(named: "Leaf", declarations: ["@Instantiated let link0: Link0", "@Received let service: Service"]),
			Self.type(named: "Service", declarations: []),
		] + (0..<count).map { index in
			Self.type(named: "Link\(index)", declarations: index + 1 < count ? ["@Instantiated let link\(index + 1): Link\(index + 1)"] : [])
		}, skipCompileVerification: true)

		let slots = MockEnteredSlots(world: graph)
		let declarations = 0..<Int32(graph.declarationCount)
		let edgeCount = declarations.reduce(0) { $0 + graph.edges(from: $1).count }
		#expect(slots.walkStepCount <= 6 * (graph.declarationCount + edgeCount), "\(slots.walkStepCount) steps over \(graph.declarationCount) declarations and \(edgeCount) edges")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The facts graph of the mock world of the type `Root`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func mockWorld(of types: [String], skipCompileVerification: Bool = false) async throws -> TypeFactsGraph {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: skipCompileVerification)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == "Root" && report.forMockGeneration {
			reports.append(report)
		}
		// Where a root’s cycles are planned per type, the tree is built in pieces, each observed as a world of its own: the
		// last piece with the most places is the root’s whole world.
		var largest = try #require(reports.last)
		for report in reports.reversed() where report.nodes.count > largest.nodes.count {
			largest = report
		}
		return largest.graph
	}

	private func declaration(described prefix: String, in graph: TypeFactsGraph) throws -> DeclarationID {
		try #require((0..<Int32(graph.declarationCount)).first { graph.description(ofNode: Int($0)).hasPrefix(prefix) })
	}

	private static func builderLabel(of typeName: String) -> String {
		"\(typeName.prefix(1).lowercased())\(typeName.dropFirst())Builder"
	}

	/// A final class named `name` that declares `declarations`; the mock root generates its mock.
	private static func type(named name: String, isMockRoot: Bool = false, declarations: [String]) -> String {
		let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
		return isMockRoot ? type.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n") : type
	}
}
