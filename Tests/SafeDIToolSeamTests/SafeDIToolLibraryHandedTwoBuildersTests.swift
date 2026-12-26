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

/// Which of two builders a library type’s place is built with, when a caller passes its initializer a plain builder and
/// another `Sendable` one. Only code that is `@Sendable` calls the `Sendable` one, in whichever order the library declares
/// its properties.
struct SafeDIToolLibraryHandedTwoBuildersTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_buildsPlaceWithPlainBuilderOutsideSendableFunctions_whenLoopIsEnteredAtTwoTypes(lampComesFirst: Bool) async throws {
		let hallBuilder = "@Instantiated public let hallBuilder: SendableInstantiator<Hall>"
		let lampBuilder = "@Instantiated public let lampBuilder: Instantiator<Lamp>"
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)",
			"public protocol Shading: AnyObject {}",
			seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Instantiated public let shade: any Shading"]),
			seamFixtureType(named: "Room", isFinalClass: true, declarations: lampComesFirst ? [lampBuilder, hallBuilder] : [hallBuilder, lampBuilder]),
			seamFixtureType(named: "Hall", isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
			seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let entryRoom: Room", "@Instantiated public let entryHallBuilder: Instantiator<Hall>"]),
		])]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		final class Shade: Shading {
		    let name: String
		    init(name: String) { self.name = name }
		}

		func shade(in room: Room) -> String {
		    (room.lampBuilder.instantiate().shade as? Shade)?.name ?? "none"
		}

		func walk() {
		    let house = House(shadingBuilder: { Shade(name: "plain") }, shadingSendableBuilder: { Shade(name: "sendable") })
		    let roomBeyondHall = house.entryHallBuilder.instantiate().roomBuilder.instantiate()
		    print("entry room: \\(shade(in: house.entryRoom))")
		    print("room beyond hall: \\(shade(in: roomBeyondHall))")
		    print("room behind Sendable builder: \\(shade(in: roomBeyondHall.hallBuilder.instantiate().roomBuilder.instantiate()))")
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "entry room: plain\nroom beyond hall: plain\nroom behind Sendable builder: sendable\n")
		}
	}

	@Test(arguments: EntriesIntoLoop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_buildsPlaceWithSendableBuilderBehindSendableEntry_whenLoopIsAlsoEnteredPlainly(entries: EntriesIntoLoop, reversed: Bool) async throws {
		func ordered(_ declarations: String...) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)",
			"public protocol Shading: AnyObject {}",
			seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Instantiated public let shade: any Shading"]),
			seamFixtureType(named: "Room", isFinalClass: true, declarations: ordered("@Instantiated public let lampBuilder: Instantiator<Lamp>", "@Instantiated public let hallBuilder: SendableInstantiator<Hall>")),
			seamFixtureType(named: "Hall", isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
			seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: reversed ? entries.declarations.reversed() : entries.declarations),
		])]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		final class Shade: Shading {
		    let name: String
		    init(name: String) { self.name = name }
		}

		func shade(in room: Room) -> String {
		    (room.lampBuilder.instantiate().shade as? Shade)?.name ?? "none"
		}

		func walk() {
		    let house = House(shadingBuilder: { Shade(name: "plain") }, shadingSendableBuilder: { Shade(name: "sendable") })
		    for room in [\(entries.rooms.joined(separator: ", "))] {
		        print("\\(shade(in: room)), then \\(shade(in: room.hallBuilder.instantiate().roomBuilder.instantiate()))")
		    }
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == entries.printed)
		}
	}

	/// How a library type enters a loop that a `SendableInstantiator` is part of, a room and a hall that open each other.
	enum EntriesIntoLoop: CaseIterable {
		case byValueAndSendableBuilder
		case byValueAndEveryBuilder

		var declarations: [String] {
			switch self {
			case .byValueAndSendableBuilder:
				["@Instantiated public let entryRoom: Room", "@Instantiated public let entryHallBuilder: SendableInstantiator<Hall>"]
			case .byValueAndEveryBuilder:
				[
					"@Instantiated public let entryRoom: Room",
					"@Instantiated public let plainRoomBuilder: Instantiator<Room>",
					"@Instantiated public let entryHallBuilder: SendableInstantiator<Hall>",
					"@Instantiated public let sendableRoomBuilder: SendableInstantiator<Room>",
				]
			}
		}

		/// The room beyond each entry, as code beside a `house` reads it.
		var rooms: [String] {
			switch self {
			case .byValueAndSendableBuilder:
				["house.entryRoom", "house.entryHallBuilder.instantiate().roomBuilder.instantiate()"]
			case .byValueAndEveryBuilder:
				["house.entryRoom", "house.plainRoomBuilder.instantiate()", "house.entryHallBuilder.instantiate().roomBuilder.instantiate()", "house.sendableRoomBuilder.instantiate()"]
			}
		}

		/// The builder that made each room’s shade, and that of the room beyond its hall.
		var printed: String {
			switch self {
			case .byValueAndSendableBuilder:
				"plain, then sendable\nsendable, then sendable\n"
			case .byValueAndEveryBuilder:
				"plain, then sendable\nplain, then sendable\nsendable, then sendable\nsendable, then sendable\n"
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
