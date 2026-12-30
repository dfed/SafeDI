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

/// A type reads a plain lazy value and builds, in a loop, a type that opens it again through a `SendableInstantiator`. That
/// builder's function can't capture the `LazilyInstantiated`, and takes its instance where the type has read it already.
struct SafeDIToolLazyValueReadBesideSendableLoopTests: ~Copyable {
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
	mutating func mock_handsInstanceToSendableBuilderAndMakesNoneEarlier_whenTypeThatOpensItReadsLazyValue(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.types(root: "generateMock: true", roomLabel: "lamp", reversed: reversed),
			showing: """
			let home = Home.mock()
			print("home is made")
			\(Self.walk(roomLabel: "lamp"))
			print("override:", Home.mock(safeDIOverrides: .init(lamp: { Lamp(name: "test's") })).room.hallBuilder.instantiate().roomBuilder.instantiate().lamp.name)
			""",
			printed: """
			made app's
			home is made
			room: true
			hall, room: true
			hall, room, hall, room: true
			porch, room: made app's
			false
			made test's
			override: test's
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func root_handsInstanceToSendableBuilderAndMakesNoneEarlier_whenTypeThatOpensItReadsLazyValue(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.types(root: "isRoot: true", roomLabel: "lamp", reversed: reversed),
			showing: """
			let home = Home()
			print("home is made")
			\(Self.walk(roomLabel: "lamp"))
			""",
			printed: """
			made app's
			home is made
			room: true
			hall, room: true
			hall, room, hall, room: true
			porch, room: made app's
			false
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsInstanceToSendableBuilderAndMakesNoneEarlier_whenTypeThatOpensItReadsLazyValueUnderAnotherName(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.types(root: "generateMock: true", roomLabel: "currentLamp", reversed: reversed),
			showing: """
			let home = Home.mock()
			print("home is made")
			\(Self.walk(roomLabel: "currentLamp"))
			print("override:", Home.mock(safeDIOverrides: .init(lamp: { Lamp(name: "test's") })).room.hallBuilder.instantiate().roomBuilder.instantiate().currentLamp.name)
			""",
			printed: """
			made app's
			home is made
			room: true
			hall, room: true
			hall, room, hall, room: true
			porch, room: made app's
			false
			made test's
			override: test's
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func root_handsInstanceToSendableBuilderAndMakesNoneEarlier_whenTypeThatOpensItReadsLazyValueUnderAnotherName(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.types(root: "isRoot: true", roomLabel: "currentLamp", reversed: reversed),
			showing: """
			let home = Home()
			print("home is made")
			\(Self.walk(roomLabel: "currentLamp"))
			""",
			printed: """
			made app's
			home is made
			room: true
			hall, room: true
			hall, room, hall, room: true
			porch, room: made app's
			false
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `Page` opens `Menu`, whose `SendableInstantiator` opens `Page` again. `Landing` above them receives the lamp as a
	/// `SendableLazilyInstantiated` too, which nothing provides, so its function reads the label twice and finds two different
	/// answers: `Menu` still gets the lamp of `Home`. `Porch` makes a lamp of its own for the pages it opens. SafeDI 2.4.6's
	/// code prints the same.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func root_handsInstanceToSendableBuilder_whenOneTypeReceivesLabelAsAnotherLazyWrapper(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: [
				Self.lamp,
				Self.type("Page", reversed: reversed, properties: [("@Instantiated", "menuBuilder", "Instantiator<Menu>"), ("@Instantiated", "porchBuilder", "Instantiator<Porch>")]),
				Self.type("Menu", reversed: reversed, properties: [("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"), ("@Received(onlyIfAvailable: true)", "lamp", "Lamp?")]),
				Self.type("Porch", reversed: reversed, properties: [("@Instantiated", "lamp", "SendableLazilyInstantiated<Lamp>"), ("@Instantiated", "pageBuilder", "SendableInstantiator<Page>")]),
				Self.type("Landing", reversed: reversed, properties: [("@Instantiated", "pageBuilder", "Instantiator<Page>"), ("@Instantiated", "firstPage", "Page"), ("@Received(onlyIfAvailable: true)", "lamp", "SendableLazilyInstantiated<Lamp>?")]),
				Self.type("Home", attribute: "isRoot: true", reversed: reversed, properties: [("@Instantiated", "landingBuilder", "Instantiator<Landing>"), ("@Instantiated", "lamp", "LazilyInstantiated<Lamp>")]),
			],
			showing: """
			let home = Home()
			print("home is made")
			let landing = home.landingBuilder.instantiate()
			print("landing:", landing.lamp == nil)
			let menu = landing.pageBuilder.instantiate().menuBuilder.instantiate()
			let lamp = home.lamp.instance
			print("menu:", menu.lamp === lamp)
			print("menu, page, menu:", menu.pageBuilder.instantiate().menuBuilder.instantiate().lamp === lamp)
			print("first page, menu:", landing.firstPage.menuBuilder.instantiate().lamp === lamp)
			let porch = landing.firstPage.porchBuilder.instantiate()
			print("first page, porch, page, menu:", porch.pageBuilder.instantiate().menuBuilder.instantiate().lamp === porch.lamp.instance)
			""",
			printed: """
			home is made
			landing: true
			made app's
			menu: true
			menu, page, menu: true
			first page, menu: true
			made app's
			first page, porch, page, menu: true
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func walk(roomLabel: String) -> String {
		"""
		let lamp = home.lamp.instance
		print("room:", home.room.\(roomLabel) === lamp)
		let room = home.room.hallBuilder.instantiate().roomBuilder.instantiate()
		print("hall, room:", room.\(roomLabel) === lamp)
		print("hall, room, hall, room:", room.hallBuilder.instantiate().roomBuilder.instantiate().\(roomLabel) === lamp)
		print("porch, room: ", terminator: "")
		print(room.porchBuilder.instantiate().roomBuilder.instantiate().\(roomLabel) === lamp)
		"""
	}

	private static let lamp = """
	@Instantiable
	public final class Lamp: Instantiable, Sendable {
	    public convenience init() { self.init(name: "app's") }
	    init(name: String) { self.name = name; print("made", name) }
	    let name: String
	}
	"""

	private static func type(_ name: String, attribute: String = "", reversed: Bool, properties: [(attribute: String, label: String, type: String)]) -> String {
		let properties = reversed ? properties.reversed() : properties
		return """
		@Instantiable\(attribute.isEmpty ? "" : "(\(attribute))")
		public final class \(name): Instantiable, @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	/// `Room` reads the lamp and opens `Hall`, which opens `Room` again. Its `Porch` makes a lamp of its own.
	/// `Room` holds the lamp as `roomLabel`.
	private static func types(root: String, roomLabel: String, reversed: Bool) -> [String] {
		func type(_ name: String, attribute: String = "", properties: [(attribute: String, label: String, type: String)]) -> String {
			Self.type(name, attribute: attribute, reversed: reversed, properties: properties)
		}
		return [
			lamp,
			type("Room", properties: [(roomLabel == "lamp" ? "@Received" : "@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self)", roomLabel, "Lamp"), ("@Instantiated", "hallBuilder", "Instantiator<Hall>"), ("@Instantiated", "porchBuilder", "Instantiator<Porch>")]),
			type("Hall", properties: [("@Instantiated", "roomBuilder", "SendableInstantiator<Room>")]),
			type("Porch", properties: [("@Instantiated", "lamp", "SendableLazilyInstantiated<Lamp>"), ("@Instantiated", "roomBuilder", "SendableInstantiator<Room>")]),
			type("Home", attribute: root, properties: [("@Instantiated", "lamp", "LazilyInstantiated<Lamp>"), ("@Instantiated", "room", "Room")]),
		]
	}
}
