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
		let graph = try await mockWorld(of: [Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let link0: Link0"])]
			+ (0..<count).map { index in
				let declarations = index + 1 < count
					? ["@Instantiated let link\(index + 1): Link\(index + 1)"]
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
	mutating func mockEnteredSlots_numbersEachSlotAlikeInEveryWorld_whenTwoMockRootsEnterOneCycleAtDifferentMembers() async throws {
		// A ring of twenty-four instantiators, one member of which also builds a leaf. `Root` enters it at its first member,
		// `Other` at its thirteenth, so each world's own walk reaches the slots in another order.
		let count = 24
		let worlds = try await mockWorlds(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let ring0Builder: Instantiator<Ring0>"]),
			Self.type(named: "Other", isMockRoot: true, declarations: ["@Instantiated let ring12Builder: Instantiator<Ring12>"]),
			Self.type(named: "Leaf", declarations: []),
		] + (0..<count).map { index in
			Self.type(named: "Ring\(index)", declarations: ["@Instantiated let ring\((index + 1) % count)Builder: Instantiator<Ring\((index + 1) % count)>"] + (index == 5 ? ["@Instantiated let leaf: Leaf"] : []))
		}, roots: ["Root", "Other"])

		let root = MockEnteredSlots(world: try #require(worlds["Root"]))
		let other = MockEnteredSlots(world: try #require(worlds["Other"]))
		try #require(root.slots.count == count && other.slots.count == count, "\(root.slots) \(other.slots)")
		#expect(root.slots.map(\.name) != other.slots.map(\.name))
		let rootNumbers = Dictionary(uniqueKeysWithValues: zip(root.slots.map(\.name), root.slotNumbers))
		let otherNumbers = Dictionary(uniqueKeysWithValues: zip(other.slots.map(\.name), other.slotNumbers))
		#expect(rootNumbers == otherNumbers)
		#expect(Set(root.slotNumbers) == Set(0..<Int32(count)))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_numbersTheCycleInTheOrderOfItsOwnWalk_whenEveryMemberOfTheCycleHasOneShape() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let ringBuilder: Instantiator<Ring>"]),
			Self.type(named: "Ring", declarations: ["@Instantiated let ballBuilder: Instantiator<Ball>"]),
			Self.type(named: "Ball", declarations: ["@Instantiated let ringBuilder: Instantiator<Ring>"]),
		])

		let slots = MockEnteredSlots(world: graph)
		var stepCount = 0
		#expect(MockSlotNumbering.numbers(slotCount: slots.slots.count, slotIndexByDeclaration: slots.slotIndexByDeclaration, in: graph, stepCount: &stepCount) == [0, 1], "\(graph.description)")
		#expect(slots.slotNumbers == [0, 1], "\(slots.slots)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_numbersOtherCyclesAlikeInEveryWorld_whenOneWorldAlsoReachesACycleWhoseMembersHaveOneShape() async throws {
		// `Other` reaches the ring of `Ring` and `Ball`, whose two members have one shape, before the cycle of `A` and `B`,
		// which `Root` reaches alone.
		let worlds = try await mockWorlds(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			Self.type(named: "Other", isMockRoot: true, declarations: ["@Instantiated let ringBuilder: Instantiator<Ring>", "@Instantiated let aBuilder: Instantiator<A>"]),
			Self.type(named: "A", declarations: ["@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let leaf: Leaf"]),
			Self.type(named: "B", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			Self.type(named: "Ring", declarations: ["@Instantiated let ballBuilder: Instantiator<Ball>"]),
			Self.type(named: "Ball", declarations: ["@Instantiated let ringBuilder: Instantiator<Ring>"]),
			Self.type(named: "Leaf", declarations: []),
		], roots: ["Root", "Other"])

		let root = MockEnteredSlots(world: try #require(worlds["Root"]))
		let other = MockEnteredSlots(world: try #require(worlds["Other"]))
		try #require(root.slots.map(\.name) == ["aBuilder", "bBuilder"] && other.slots.map(\.name) == ["ringBuilder", "ballBuilder", "aBuilder", "bBuilder"], "\(root.slots) \(other.slots)")
		#expect(Array(other.slotNumbers[2...]) == root.slotNumbers, "\(root.slotNumbers) \(other.slotNumbers)")
		#expect(Array(other.slotNumbers[..<2]) == [0, 1], "\(other.slotNumbers)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_keepsTheNumbersOfItsOwnWalk_whenValueTwinOffTheCycleHoldsTheSlotOfItsLazyTwin() async throws {
		let graph = try await mockWorld(of: [
			Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let theme: Theme", "@Instantiated let aBuilder: Instantiator<A>"]),
			Self.type(named: "A", declarations: ["@Instantiated let midBuilder: Instantiator<Mid>"]),
			Self.type(named: "Mid", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let leaf: Leaf"]),
			Self.type(named: "Theme", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			Self.type(named: "Leaf", declarations: []),
		])

		let slots = MockEnteredSlots(world: graph)
		var stepCount = 0
		#expect(MockSlotNumbering.numbers(slotCount: slots.slots.count, slotIndexByDeclaration: slots.slotIndexByDeclaration, in: graph, stepCount: &stepCount) == nil, "\(graph.description)")
		#expect(slots.slotNumbers == [0, 1, 2], "\(slots.slots)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_numbersEverySlotBeyondTheCyclesItReaches_whenCyclesNest() async throws {
		// The nested cycles of `shape_nested_cycles` in `Scripts/generate-time-check.py`: level l's `Xl` and `Yl` build
		// each other, `Xl` builds `X(l+1)` and `X(l-1)`, and `Yl` builds `Y(l+1)` through a `SendableInstantiator`. Every
		// level is one component, whose deepest `Y`, building one type, is its only member of that shape.
		let depth = 6
		var types = [Self.type(named: "Root", isMockRoot: true, declarations: ["@Instantiated let x0Builder: Instantiator<X0>"])]
		for level in 0..<depth {
			var x = ["@Instantiated let y\(level)Builder: Instantiator<Y\(level)>"]
			var y = ["@Instantiated let x\(level)Builder: Instantiator<X\(level)>"]
			if level + 1 < depth {
				x.append("@Instantiated let x\(level + 1)Builder: Instantiator<X\(level + 1)>")
				y.append("@Instantiated let y\(level + 1)Builder: SendableInstantiator<Y\(level + 1)>")
			}
			if level > 0 {
				x.append("@Instantiated let x\(level - 1)Builder: Instantiator<X\(level - 1)>")
			}
			types.append(Self.type(named: "X\(level)", declarations: x))
			types.append(Self.type(named: "Y\(level)", declarations: y))
		}
		let graph = try await mockWorld(of: types, skipCompileVerification: true)

		let slots = MockEnteredSlots(world: graph)
		var stepCount = 0
		let numbers = MockSlotNumbering.numbers(slotCount: slots.slots.count, slotIndexByDeclaration: slots.slotIndexByDeclaration, in: graph, stepCount: &stepCount)
		#expect(numbers == slots.slotNumbers, "\(graph.description)")
		#expect(Set(slots.slotNumbers).count == slots.slots.count, "\(slots.slotNumbers)")
		let edgeCount = (0..<Int32(graph.declarationCount)).reduce(0) { $0 + graph.edges(from: $1).count }
		#expect(stepCount <= 4 * MockSlotNumbering.refinementRoundLimit * (graph.declarationCount + edgeCount), "\(stepCount) steps over \(graph.declarationCount) declarations and \(edgeCount) edges")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockEnteredSlots_numbersEachSlotAlikeInEveryWorld_whenEveryTypeOfNestedCyclesIsMocked() async throws {
		// The nested cycles of `shape_nested_cycles` with every type mocked, as `Scripts/generate-time-check.py` draws them:
		// each mock root is on a cycle of its own world, and each world reaches the levels beneath its root's.
		let depth = 4
		var types = [String]()
		for level in 0..<depth {
			var x = ["@Instantiated let y\(level)Builder: Instantiator<Y\(level)>"]
			var y = ["@Instantiated let x\(level)Builder: Instantiator<X\(level)>"]
			if level + 1 < depth {
				x.append("@Instantiated let x\(level + 1)Builder: Instantiator<X\(level + 1)>")
				y.append("@Instantiated let y\(level + 1)Builder: SendableInstantiator<Y\(level + 1)>")
			}
			if level > 0 {
				x.append("@Instantiated let x\(level - 1)Builder: Instantiator<X\(level - 1)>")
			}
			types.append(Self.type(named: "X\(level)", isMockRoot: true, declarations: x))
			types.append(Self.type(named: "Y\(level)", isMockRoot: true, declarations: y))
		}
		let roots = (0..<depth).flatMap { ["X\($0)", "Y\($0)"] }
		let worlds = try await mockWorlds(of: types, roots: roots, skipCompileVerification: true)

		try #require(worlds.count == roots.count, "\(worlds.keys.sorted())")
		// A slot is named by the properties that hold it, never by its name, which is the first such label a world's walk
		// reaches: a plain and a `@Sendable` builder of one label are two slots, which each world reaches in its own order.
		var numbersBySlot = [String: Set<Int32>]()
		for root in roots {
			let world = try #require(worlds[root])
			let slots = MockEnteredSlots(world: world)
			var propertiesBySlot = [Set<String>](repeating: [], count: slots.slots.count)
			for declaration in 0..<Int32(world.declarationCount) where slots.slotIndexByDeclaration[Int(declaration)] >= 0 {
				if let property = world.property(of: declaration) {
					propertiesBySlot[Int(slots.slotIndexByDeclaration[Int(declaration)])].insert("\(property.label): \(property.typeDescription.asSource)")
				}
			}
			for (properties, number) in zip(propertiesBySlot, slots.slotNumbers) {
				numbersBySlot[properties.sorted().joined(separator: ", "), default: []].insert(number)
			}
		}
		#expect(numbersBySlot.filter { $0.value.count > 1 }.isEmpty, "\(numbersBySlot.sorted { $0.key < $1.key })")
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

	/// The facts graph of the mock world of each type of `roots`, as `mockWorld(of:skipCompileVerification:)` finds it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func mockWorlds(of types: [String], roots: [String], skipCompileVerification: Bool = false) async throws -> [String: TypeFactsGraph] {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: skipCompileVerification)
		}
		continuation.finish()
		var largestByRoot = [String: TypeFactsReport]()
		for await report in stream where roots.contains(report.root) && report.forMockGeneration {
			if let largest = largestByRoot[report.root], largest.nodes.count > report.nodes.count {
				continue
			}
			largestByRoot[report.root] = report
		}
		return largestByRoot.mapValues(\.graph)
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
