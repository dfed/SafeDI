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
@testable import SafeDIToolTestSupport

/// An entry of a called public mock's `SafeDIOverrides` that sets nothing, however a test writes it, acts as one it leaves
/// out, and so does one that only writes out a default, as in SafeDI 2.4.6. Each app is compiled in Swift 6 mode with its generated code and a program that prints the flag of the boat a crew
/// was handed. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes without judging.
struct SafeDIToolPublicMockEntrySettingNothingTests: ~Copyable {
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

	/// The boat that the fleet's own entry sets arrives, and an entry that sets a value comes before it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueOfCallersOwnEntry_whenEntryOfCalledMockSetsNothing(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(of: .crewReceivingBoatBuilder, order: order, printed: Self.flagsOfBoats + Self.flagsWithOtherDefaults)
	}

	/// The initializer that Swift picks where a test names no `note` tells that none is set, since the default a test leaves
	/// out is a `String?` as one it writes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueOfCallersOwnEntry_whenEntryOfCalledMockSetsNothingBesideOptionalDefault(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(of: .crewReceivingItsOwnBuilder, order: order, printed: Self.flagsOfBoats + """

		note: white windy
		""")
	}

	/// A thread-safe configuration holds its defaults as closures, which are not called to learn whether a test set one.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueOfCallersOwnEntry_whenEntryOfCalledMockSetsNothingInThreadSafeLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(of: .crewReceivingThreadSafeBoatBuilder, order: order, printed: Self.flagsOfBoats + Self.flagsWithOtherDefaults)
	}

	// MARK: Private

	private static let flagsOfBoats = """
	left out: red
	nothing written: red
	empty entry: red
	entry that holds an empty one: red
	no builder: red
	default written out: red
	flag: blue
	"""

	/// No mock runs the `==` of a type that the project declares.
	private static let flagsWithOtherDefaults = """

	number of another type written out: red
	number of another type: white
	default that isn’t compared: white
	"""

	private var filesToDelete: [URL]

	/// Expects `application`, with each type's properties in `order`, to print `expected`.
	private mutating func expectPrint(of application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = application.moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: application.program(order: order),
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}

/// Apps whose `Fleet` hands a crew the boats it builds itself, where the crew's own mock can build them too.
extension MockLibraryTypesApplication {
	/// A crew receives the builder of boats, which receive the builder of crews.
	static let crewReceivingBoatBuilder = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Motor: Instantiable {
			    public init(name: String = "diesel") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable
			public final class Boat: Instantiable {
			    public init(motor: Motor, crewBuilder: Instantiator<Crew>, flag: String = "white", berth: Int64 = 5, pennant: Pennant = "calm") {
			        self.motor = motor
			        self.crewBuilder = crewBuilder
			        self.flag = flag
			        self.berth = berth
			        self.pennant = pennant
			    }
			    @Instantiated let motor: Motor
			    @Received let crewBuilder: Instantiator<Crew>
			    public let flag: String
			    public let berth: Int64
			    public let pennant: Pennant
			}

			/// A type that takes a string literal too, whose `==` no mock may call.
			public struct Pennant: Equatable, ExpressibleByStringLiteral, Sendable {
			    public init(stringLiteral _: String) {}
			    public static func == (_: Pennant, _: Pennant) -> Bool { fatalError("No mock compares it") }
			}

			/// Its initializer isn't public, so a mock of another module calls its mock.
			@Instantiable(generateMock: .public)
			public final class Crew: Instantiable {
			    init(boatBuilder: Instantiator<Boat>) {
			        self.boatBuilder = boatBuilder
			    }
			    @Received public let boatBuilder: Instantiator<Boat>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Fleet: Instantiable {
			    public init(boatBuilder: Instantiator<Boat>, crewBuilder: Instantiator<Crew>) {
			        self.boatBuilder = boatBuilder
			        self.crewBuilder = crewBuilder
			    }
			    @Instantiated let boatBuilder: Instantiator<Boat>
			    @Instantiated public let crewBuilder: Instantiator<Crew>
			}
			"""#),
		],
		program: { order in entriesOfCalledMock(order: order, opening: ".init(", closing: ")", setsOtherDefaults: true) },
	)

	/// A crew receives its own builder too, and a boat has a default for a `String?`.
	static let crewReceivingItsOwnBuilder = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Motor: Instantiable {
			    public init(name: String = "diesel") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable
			public final class Boat: Instantiable {
			    public init(motor: Motor, crewBuilder: Instantiator<Crew>, flag: String = "white", note: String? = "calm") {
			        self.motor = motor
			        self.crewBuilder = crewBuilder
			        self.flag = flag
			        self.note = note
			    }
			    @Instantiated let motor: Motor
			    @Instantiated let crewBuilder: Instantiator<Crew>
			    public let flag: String
			    public let note: String?
			}

			/// Its initializer isn't public, so a mock of another module calls its mock.
			@Instantiable(generateMock: .public)
			public final class Crew: Instantiable {
			    init(crewBuilder: Instantiator<Crew>, boatBuilder: Instantiator<Boat>) {
			        self.crewBuilder = crewBuilder
			        self.boatBuilder = boatBuilder
			    }
			    @Received let crewBuilder: Instantiator<Crew>
			    @Received public let boatBuilder: Instantiator<Boat>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Fleet: Instantiable {
			    public init(boatBuilder: Instantiator<Boat>, crewBuilder: Instantiator<Crew>) {
			        self.boatBuilder = boatBuilder
			        self.crewBuilder = crewBuilder
			    }
			    @Instantiated let boatBuilder: Instantiator<Boat>
			    @Instantiated public let crewBuilder: Instantiator<Crew>
			}
			"""#),
		],
		// A boat never waits for the crew here, so the fleet makes the builder of boats first in both orders.
		program: { _ in entriesOfCalledMock(order: .declared, opening: ".init(", closing: ")", setsNote: true) },
	)

	/// As `crewReceivingBoatBuilder`, with thread-safe builders.
	static let crewReceivingThreadSafeBoatBuilder = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Motor: Instantiable {
			    public init(name: String = "diesel") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable
			public final class Boat: Instantiable {
			    public init(motor: Motor, crewBuilder: SendableInstantiator<Crew>, flag: String = "white", berth: Int64 = 5, pennant: Pennant = "calm") {
			        self.motor = motor
			        self.crewBuilder = crewBuilder
			        self.flag = flag
			        self.berth = berth
			        self.pennant = pennant
			    }
			    @Instantiated let motor: Motor
			    @Received let crewBuilder: SendableInstantiator<Crew>
			    public let flag: String
			    public let berth: Int64
			    public let pennant: Pennant
			}

			/// A type that takes a string literal too, whose `==` no mock may call.
			public struct Pennant: Equatable, ExpressibleByStringLiteral, Sendable {
			    public init(stringLiteral _: String) {}
			    public static func == (_: Pennant, _: Pennant) -> Bool { fatalError("No mock compares it") }
			}

			/// Its initializer isn't public, so a mock of another module calls its mock.
			@Instantiable(generateMock: .public)
			public final class Crew: Instantiable {
			    init(boatBuilder: SendableInstantiator<Boat>) {
			        self.boatBuilder = boatBuilder
			    }
			    @Received public let boatBuilder: SendableInstantiator<Boat>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Fleet: Instantiable {
			    public init(boatBuilder: SendableInstantiator<Boat>, crewBuilder: SendableInstantiator<Crew>) {
			        self.boatBuilder = boatBuilder
			        self.crewBuilder = crewBuilder
			    }
			    @Instantiated let boatBuilder: SendableInstantiator<Boat>
			    @Instantiated public let crewBuilder: SendableInstantiator<Crew>
			}
			"""#),
		],
		program: { order in entriesOfCalledMock(order: order, opening: "{ .init(", closing: ") }", setsOtherDefaults: true) },
	)

	/// A program that prints the flag of a crew's boat for each way to write the entry of the crew's own mock, which stands
	/// between `opening` and `closing`, beside the entry of the fleet's own boats.
	@Sendable
	private static func entriesOfCalledMock(order: PropertyOrder, opening: String, closing: String, setsNote: Bool = false, setsOtherDefaults: Bool = false) -> String {
		func line(_ name: String, crew: String?, printing value: String = "boat.flag") -> String {
			let boatEntry = #"boatBuilder: .init(flag: "red")"#
			let entries = crew.map { order.arranged(boatEntry, "crewBuilder: \(opening)\($0)\(closing)") } ?? boatEntry
			return """
			do {
			    let boat = Fleet.mock(safeDIOverrides: .init(\(entries))).crewBuilder.instantiate().boatBuilder.instantiate()
			    print("\(name): \\(\(value))")
			}
			"""
		}
		return ([
			line("left out", crew: nil),
			line("nothing written", crew: ""),
			line("empty entry", crew: "boatBuilder: .init()"),
			line("entry that holds an empty one", crew: "boatBuilder: .init(motor: .init())"),
			line("no builder", crew: "boatBuilder: .init(nil)"),
			line("default written out", crew: #"boatBuilder: .init(flag: "white")"#),
			line("flag", crew: #"boatBuilder: .init(flag: "blue")"#),
		] + (setsNote ? [line("note", crew: #"boatBuilder: .init(note: "windy")"#, printing: #"boat.flag + " " + (boat.note ?? "none")"#)] : [])
			+ (setsOtherDefaults ? [
				line("number of another type written out", crew: "boatBuilder: .init(berth: 5)"),
				line("number of another type", crew: "boatBuilder: .init(berth: 6)"),
				line("default that isn’t compared", crew: #"boatBuilder: .init(pennant: "calm")"#),
			] : []))
			.joined(separator: "\n")
	}
}
