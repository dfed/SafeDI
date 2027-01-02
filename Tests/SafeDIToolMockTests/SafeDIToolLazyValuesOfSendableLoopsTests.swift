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
@testable import SafeDIToolTestSupport

/// A `Shelf` reads the `Kettle` and opens a `Drawer` with a `SendableInstantiator`, and a `Drawer` opens a `Shelf` again, so a
/// `@Sendable` function captures the `Kettle` that a type above them holds in a `LazilyInstantiated`.
struct SafeDIToolLazyValuesOfSendableLoopsTests: ~Copyable {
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

	/// The `Home` also holds the `Lamp` that its `Room` reads and that a `Porch` beneath makes again, so the functions of the
	/// rooms take the `Lamp` itself, while those of the shelves take what creates the `Kettle`. Each is made once, when first read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func root_makesEachLazyValueOnce_whenOneLoopTakesItsInstanceAndAnotherWhatCreatesIt(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.typesOfTwoLoops(attributeOfHome: "isRoot: true", reversed: reversed),
			showing: """
			let home = Home()
			\(Self.walkOfTwoLoops)
			""",
			printed: Self.printedOfTwoLoops,
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesEachLazyValueOnce_whenOneLoopTakesItsInstanceAndAnotherWhatCreatesIt(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.typesOfTwoLoops(attributeOfHome: "generateMock: true", reversed: reversed),
			showing: """
			let home = Home.mock()
			\(Self.walkOfTwoLoops)
			""",
			printed: Self.printedOfTwoLoops,
			filesToDelete: &filesToDelete,
		)
	}

	/// The mock of the `Home` calls the `Wall`’s, whose module keeps its `Bracket` to itself, and fills the `Wall`’s `panel` with a
	/// `Kitchen`. No test can override how a fill’s `Kettle` is made, so what creates it can be captured.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesLazyValueOnce_whenFillOfAnotherModulesMockMakesItForALoop(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(name: "Walls", packageName: "Shop", swiftFileContent: [
					"""
					public protocol Panel: AnyObject, Sendable {}
					""",
					"""
					@Instantiable
					final class Bracket: Instantiable, Sendable {
					    init() {}
					}
					""",
					"""
					@Instantiable(generateMock: .public)
					public final class Wall: Instantiable, @unchecked Sendable {
					    init(\(reversed ? "bracket: Bracket, panel: any Panel" : "panel: any Panel, bracket: Bracket")) { self.panel = panel; self.bracket = bracket }
					    \(reversed ? "@Instantiated let bracket: Bracket" : "@Instantiated public let panel: any Panel")
					    \(reversed ? "@Instantiated public let panel: any Panel" : "@Instantiated let bracket: Bracket")
					}
					""",
				], activeCompilationConditions: ["DEBUG"]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: Self.typesOfKettle(reversed: reversed) + [
					"import Walls\n\n" + Self.type("Kitchen", attribute: "fulfillingAdditionalTypes: [(any Panel).self]", conformances: ", Panel", reversed: reversed, properties: [("@Instantiated", "kettle", "LazilyInstantiated<Kettle>"), ("@Instantiated", "shelfBuilder", "Instantiator<Shelf>")]),
					"import Walls\n\n" + Self.type("Home", attribute: "generateMock: true", reversed: reversed, properties: [("@Instantiated", "wall", "Wall")]),
				], dependencies: ["Walls"], activeCompilationConditions: ["DEBUG"]),
			],
			showing: """
			let kitchen = Home.mock().wall.panel as! Kitchen
			print("kitchen is made")
			let shelf = kitchen.shelfBuilder.instantiate()
			print("shelf is made")
			let kettle = kitchen.kettle.instance
			print("shelf:", shelf.kettle === kettle)
			var next = shelf
			for round in 2...8 {
			    next = next.drawerBuilder.instantiate().shelfBuilder.instantiate()
			    print("shelf \\(round):", next.kettle === kettle)
			}
			""",
			printed: """
			kitchen is made
			made kettle
			shelf is made
			shelf: true
			shelf 2: true
			shelf 3: true
			shelf 4: true
			shelf 5: true
			shelf 6: true
			shelf 7: true
			shelf 8: true
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let walkOfTwoLoops = """
	print("home is made")
	let shelf = home.kitchen.shelfBuilder.instantiate()
	print("shelf is made")
	let kettle = home.kettle.instance
	var nextShelf = shelf
	var nextRoom = home.room
	for round in 1...7 {
	    print("round \\(round):", nextShelf.kettle === kettle, nextRoom.lamp === home.lamp.instance)
	    nextShelf = nextShelf.drawerBuilder.instantiate().shelfBuilder.instantiate()
	    nextRoom = nextRoom.hallBuilder.instantiate().roomBuilder.instantiate()
	}
	let porch = nextRoom.porchBuilder.instantiate()
	print("porch is made")
	let room = porch.roomBuilder.instantiate()
	print("room of porch:", room.lamp === porch.lamp.instance, room.lamp === home.lamp.instance)
	"""

	private static let printedOfTwoLoops = """
	made lamp
	home is made
	made kettle
	shelf is made
	round 1: true true
	round 2: true true
	round 3: true true
	round 4: true true
	round 5: true true
	round 6: true true
	round 7: true true
	porch is made
	made lamp
	room of porch: true false
	"""

	private static func typesOfTwoLoops(attributeOfHome: String, reversed: Bool) -> [String] {
		typesOfKettle(reversed: reversed) + [
			madeValue("Lamp"),
			type("Kitchen", reversed: reversed, properties: [("@Instantiated", "shelfBuilder", "Instantiator<Shelf>")]),
			type("Room", reversed: reversed, properties: [("@Received", "lamp", "Lamp"), ("@Instantiated", "hallBuilder", "Instantiator<Hall>"), ("@Instantiated", "porchBuilder", "Instantiator<Porch>")]),
			type("Hall", reversed: reversed, properties: [("@Instantiated", "roomBuilder", "SendableInstantiator<Room>")]),
			type("Porch", reversed: reversed, properties: [("@Instantiated", "lamp", "SendableLazilyInstantiated<Lamp>"), ("@Instantiated", "roomBuilder", "SendableInstantiator<Room>")]),
			type("Home", attribute: attributeOfHome, reversed: reversed, properties: [("@Instantiated", "lamp", "LazilyInstantiated<Lamp>"), ("@Instantiated", "room", "Room"), ("@Instantiated", "kettle", "LazilyInstantiated<Kettle>"), ("@Instantiated", "kitchen", "Kitchen")]),
		]
	}

	private static func typesOfKettle(reversed: Bool) -> [String] {
		[
			madeValue("Kettle"),
			type("Shelf", reversed: reversed, properties: [("@Received", "kettle", "Kettle"), ("@Instantiated", "drawerBuilder", "SendableInstantiator<Drawer>")]),
			type("Drawer", reversed: reversed, properties: [("@Instantiated", "shelfBuilder", "Instantiator<Shelf>")]),
		]
	}

	/// A type that prints that it is made.
	private static func madeValue(_ name: String) -> String {
		"""
		@Instantiable
		public final class \(name): Instantiable, Sendable {
		    public init() { print("made \(name.lowercased())") }
		}
		"""
	}

	private static func type(_ name: String, attribute: String = "", conformances: String = "", reversed: Bool, properties: [(attribute: String, label: String, type: String)]) -> String {
		let properties = reversed ? properties.reversed() : properties
		return """
		@Instantiable\(attribute.isEmpty ? "" : "(\(attribute))")
		public final class \(name): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}
}
