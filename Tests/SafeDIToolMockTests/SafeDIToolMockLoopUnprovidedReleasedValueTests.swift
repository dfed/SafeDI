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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Which types on a loop get the override that a mock takes of `lamp`, which types instantiate only if available and nothing
/// provides. Each test compiles a fixture and its generated mock with a program that prints what the types hold, and compares
/// the print with published SafeDI 2.4.6’s, in both orders of each type’s properties. Under `SAFEDI_SKIP_COMPILE_CHECK`
/// nothing is compiled and every test passes without judging.
struct SafeDIToolMockLoopUnprovidedReleasedValueTests: ~Copyable {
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

	/// `Screen` is on the loop, and `Hall` builds `Door` a second time in a thread-safe wrapper. The `Screen` that `Hall` builds
	/// gets the same on both ways.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToLaterRound_whenLoopBuildsMemberThroughBuilderAndThreadSafeWrapper(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Received", "lamp", "Lamp?"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "SendableLazilyInstantiated<Door>"),
					("@Instantiated", "screen", "Screen"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.doorBuilder.instantiate().hallBuilder.instantiate()
			print([screen.lamp, hall.screen.lamp, hall.door.instance.lamp, hall.door.instance.hallBuilder.instantiate().screen.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "set", "nil"]"#,
		)
	}

	/// `Screen` builds `Door` as `door`, as `Hall` does in a thread-safe wrapper, and in a builder of another label: `Hall` is one
	/// function’s for both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFirstTypeOnLoopOnly_whenAnotherLabelBuildsItToo(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
					("@Instantiated", "door", "LazilyInstantiated<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "door", "SendableLazilyInstantiated<Door>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let doors = [screen.gateBuilder.instantiate(), screen.door.instance]
			print([doors[0].lamp, doors[0].hallBuilder.instantiate().lamp, doors[0].hallBuilder.instantiate().door.instance.lamp, doors[1].lamp, doors[1].hallBuilder.instantiate().lamp, doors[1].hallBuilder.instantiate().door.instance.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "nil", "nil", "nil", "nil", "nil"]"#,
		)
	}

	/// `Door` builds itself in a thread-safe builder of the label that `Screen` gives its own thread-safe builder of `Door`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToPlainBuildersType_whenOnlyBuildersOfAnotherLabelAreThreadSafe(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "SendableInstantiator<Door>"),
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "SendableInstantiator<Door>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let door = screen.doorBuilder.instantiate(), gate = screen.gateBuilder.instantiate()
			print([door.lamp, door.doorBuilder.instantiate().lamp, gate.lamp, gate.doorBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["nil", "nil", "set", "nil"]"#,
		)
	}

	/// The mocked type declares the value itself, beside a loop that it isn’t on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeWrappersType_whenMockedTypeDeclaresItBesideLoop(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated", "door", "Door"),
					("@Instantiated", "leaf", "SendableLazilyInstantiated<Leaf>"),
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hall", "LazilyInstantiated<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "gateBuilder", "Instantiator<Door>"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			print([screen.lamp, screen.leaf.instance.lamp, screen.door.hall.instance.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set"]"#,
		)
	}

	/// `Door` requires the value that only the mocked type declares, in every round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToThreadSafeBuildersTypeInEveryRound_whenLoopRequiresIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Received", "lamp", "Lamp?"),
					("@Instantiated", "leafBuilder", "SendableInstantiator<Leaf>"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let door = screen.doorBuilder.instantiate()
			print([screen.lamp, door.lamp, door.leafBuilder.instantiate().lamp, door.doorBuilder.instantiate().leafBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "set", "set"]"#,
		)
	}

	/// `Hall` reads the value of the mocked type in the first round and that of the `Screen` which `Room` builds in later ones.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToThreadSafeWrappersType_whenLoopReadsValueOfTwoDeclarations(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "hall", "LazilyInstantiated<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "room", "LazilyInstantiated<Room>"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "leaf", "SendableLazilyInstantiated<Leaf>"),
					("@Instantiated", "screen", "LazilyInstantiated<Screen>"),
				]),
				FixtureType("Leaf", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let hall = screen.doorBuilder.instantiate().hall.instance
			let next = hall.room.instance.screen.instance
			print([screen.lamp, hall.lamp, hall.room.instance.leaf.instance.lamp, next.lamp, next.doorBuilder.instantiate().hall.instance.lamp].map { $0?.name ?? "nil" })
			""",
			printed: #"["set", "set", "nil", "set", "set"]"#,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// One type of a fixture: its name and its properties, each its macro, label and type.
	private struct FixtureType {
		init(_ name: String, properties: [(macro: String, label: String, type: String)]) {
			self.name = name
			self.properties = properties
		}

		let name: String
		let properties: [(macro: String, label: String, type: String)]

		func source(isMocked: Bool, reversesProperties: Bool) -> String {
			let properties = reversesProperties ? properties.reversed() : properties
			return """
			@Instantiable\(isMocked ? "(generateMock: true)" : "")
			public final class \(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }
			\(properties.map { "    \($0.macro) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
	}

	/// Generates the code of `types`, whose first one is mocked, compiles it with a `main.swift` that sets the override in
	/// `screen` and goes on with `program`, runs it, and expects it to print `expected`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(ofTypes types: [FixtureType], reversesProperties: Bool, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": """
		import SafeDI
		public final class Lamp: Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		""" + types.enumerated().map { $1.source(isMocked: $0 == 0, reversesProperties: reversesProperties) }.joined()]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
			running: """
			let screen = Screen.mock(safeDIOverrides: .init(lamp: Lamp("set")))
			\(program)
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
