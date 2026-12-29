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

/// A public mock builds a type again inside what fills another public mock’s place, on one way that isn’t `@Sendable` and on
/// one that is. The type’s open place is reached on both, whichever way the type declares first.
struct SafeDIToolPublicMockTypeBuiltInFillsTests: ~Copyable {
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

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBothBuildersAndFillsEveryWindow_whenFillsHoldTypeThatIsBuiltAgain(reversed: Bool) async throws {
		// What is built outside every `@Sendable` function comes from the plain builder, each later round from the `Sendable` one.
		// SafeDI 2.4.6 takes the same two builders, and its code doesn’t compile.
		try await expectReleasedValues(
			of: Self.modules(holdingRoomAs: "Room", reversed: reversed),
			showing: Self.program(
				arguments: "windowOptionalBuilder: { TestWindow(name: \"plain\") }, windowOptionalSendableBuilder: { TestWindow(name: \"sendable\") }",
				heldRoom: "room",
			),
			printed: """
			back: plain
			back.back: sendable
			back.back.back: sendable
			back.front.back: sendable
			front.back: sendable
			front.back.back: sendable
			front.front.back: sendable
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilderAloneAndFillsEveryWindow_whenFillsHoldBuilderOfTypeThatIsBuiltAgain(reversed: Bool) async throws {
		// The mock of SafeDI 2.4.6 takes this one builder too, and fills the same windows.
		try await expectReleasedValues(
			of: Self.modules(holdingRoomAs: "Instantiator<Room>", reversed: reversed),
			showing: Self.program(
				arguments: "windowOptionalSendableBuilder: { TestWindow(name: \"sendable\") }",
				heldRoom: "room.instantiate()",
			),
			printed: """
			back: sendable
			back.back: sendable
			back.back.back: sendable
			back.front.back: sendable
			front.back: sendable
			front.back.back: sendable
			front.front.back: sendable
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsSendableFillsInStepsGrowingWithTheLoops_whenEachMockBuildsTypeAgainInItsFills() async throws {
		// Each loop is a `House` with a mock of its own, and the types and public mocks beneath it.
		var work = [Int]()
		for loopCount in [4, 8, 16] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: Self.modules(holdingRoomAs: "Instantiator<Room>", loopCount: loopCount),
					integration: .moduleInfo,
					// Only the counted work is checked.
					compileVerification: .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			work.append(workTotals.recorded.filter { $0.step == .foldingFillSendability }.map(\.elementCount).reduce(0, +))
		}

		#expect(work == [3_700, 7_400, 14_800])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The same modules with `loopCount` of everything they declare, each numbered.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func modules(holdingRoomAs roomType: String, loopCount: Int) -> [ModuleFixture] {
		modules(holdingRoomAs: roomType, reversed: false).map { module in
			ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: module.swiftFileContentByFilePath.flatMap { _, content in
					(0..<loopCount).map { loop in
						("Loop\(loop).swift", content.replacing(/\b(?:Hall|Yard|Front|Back|Window|Hallway|Porch|Room|House)\b/) { "\($0.output)\(loop)" })
					}
				}),
				dependencies: module.dependencies,
			)
		}
	}

	/// Shows the window of every `Porch` that `House`’s mock leads to in three rounds.
	private static func program(arguments: String, heldRoom: String) -> String {
		"""
		final class TestWindow: Window {
			init(name: String) { self.name = name }
			let name: String
		}
		func showWindows(of room: Room, way: String, rounds: Int) {
			guard rounds > 0 else { return }
			let porch = room.back.instantiate().yard as! Porch
			print("\\(way)back: \\((porch.window as? TestWindow)?.name ?? "none")")
			showWindows(of: porch.\(heldRoom), way: "\\(way)back.", rounds: rounds - 1)
			let hallway = room.front.instantiate().hall as! Hallway
			showWindows(of: hallway.\(heldRoom), way: "\\(way)front.", rounds: rounds - 1)
		}
		showWindows(of: House.mock(\(arguments)).\(heldRoom), way: "", rounds: 3)
		"""
	}

	/// `House` builds a `Room`, whose `back` and `front` call public mocks of another module, whose own initializers that module
	/// keeps to itself: a mock builds a type with a public one itself. What fills the place of each
	/// holds `roomType`, and the back one’s `Porch` the open place.
	private static func modules(holdingRoomAs roomType: String, reversed: Bool) -> [ModuleFixture] {
		func type(_ name: String, attribute: String, conformance: String = "", initializerAccess: String = "public ", properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = reversed ? properties.reversed() : properties
			return """
			@Instantiable\(attribute.isEmpty ? "" : "(\(attribute))")
			public final class \(name): \(conformance)Instantiable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContentByFilePath: ["Kit.swift": [
				"public protocol Hall: AnyObject {}\npublic protocol Yard: AnyObject {}",
				type("Front", attribute: "generateDependencyTree: true, generateMock: .public", initializerAccess: "", properties: [("@Instantiated", "hall", "any Hall")]),
				type("Back", attribute: "generateDependencyTree: true, generateMock: .public", initializerAccess: "", properties: [("@Instantiated", "yard", "any Yard")]),
			].joined(separator: "\n\n")]),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContentByFilePath: ["Feature.swift": [
				"import Kit\n\npublic protocol Window: AnyObject {}",
				type("Hallway", attribute: "fulfillingAdditionalTypes: [(any Hall).self]", conformance: "Hall, ", properties: [("@Instantiated", "room", roomType)]),
				type("Porch", attribute: "fulfillingAdditionalTypes: [(any Yard).self]", conformance: "Yard, ", properties: [
					("@Instantiated(onlyIfAvailable: true)", "window", "(any Window)?"),
					("@Instantiated", "room", roomType),
				]),
				type("Room", attribute: "", properties: [("@Instantiated", "back", "Instantiator<Back>"), ("@Instantiated", "front", "SendableInstantiator<Front>")]),
				type("House", attribute: "generateDependencyTree: true, generateMock: .public", properties: [("@Instantiated", "room", roomType)]),
			].joined(separator: "\n\n")], dependencies: ["Kit"]),
		]
	}
}
