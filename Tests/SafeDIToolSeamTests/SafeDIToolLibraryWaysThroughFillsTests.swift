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
@testable import SafeDIToolTestSupport

/// Many ways lead from `House`, a library type, to one place, through what fills the places of the libraries beneath it. A way
/// tells `House`’s module info file only of the values that it brings otherwise than a way before, so that the file, and the
/// modules above that read it, lose nothing that only a later way brings.
struct SafeDIToolLibraryWaysThroughFillsTests: ~Copyable {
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

	/// Both fills of `Shed` open `Room`, so a label reaches `Hall` alike through each, but what a fill hides of it differs.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfAValueOnEachWay_whenOnlyWhatTheFillsHideOfItDiffers() async throws {
		let porches = Self.module("Porches", [
			Self.placeProtocol("Post"),
			Self.placeProtocol("Rail"),
			Self.library("Shed", ["@Instantiated let post: any Post", "@Instantiated let rail: any Rail"]),
			Self.library("Gate", ["@Instantiated let shed: Shed"]),
		])
		let houses = Self.module("Houses", [
			Self.placeProtocol("Window"),
			Self.finalClass("Room", ["@Instantiated let gate: Instantiator<Gate>"]),
			Self.finalClass("Attic", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let nook: Nook"]),
			Self.finalClass("Hall", ["@Instantiated let window: any Window"]),
			Self.finalClass("Nook", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
			Self.fill("Pole", of: "Post", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let attic: Instantiator<Attic>"]),
			Self.fill("Beam", of: "Rail", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let room: Instantiator<Room>"]),
			Self.library("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let attic: Instantiator<Attic>"]),
		], importing: ["Porches"])
		let values = try await valuesToldOnLaterWays(porches, houses)
		#expect(values == ["Hall.window: attic, gate, nook", "Hall.window: attic, attic, attic, gate, nook, nook, nook, nook", "Nook.window: attic, hall"])
	}

	/// `Room` opens `Gate`, whose fill leads back to it, and so does `House`’s `hall`. Only once every call is met is it known
	/// that the second way to `Nook` lacks the `shed` that the first holds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfAValueOnEachWay_whenOnlyWhatTheCallsInsideTheFillsHoldOfItDiffers() async throws {
		let porches = Self.module("Porches", [
			Self.placeProtocol("Post"),
			Self.library("Shed", ["@Instantiated let post: any Post"]),
			Self.library("Gate", ["@Instantiated let shed: Shed"]),
			Self.library("Door", ["@Instantiated let post: any Post"]),
		])
		let houses = Self.module("Houses", [
			Self.placeProtocol("Window"),
			Self.finalClass("Room", ["@Instantiated let gate: Gate", "@Instantiated let nook: Instantiator<Nook>"]),
			Self.finalClass("Hall", ["@Instantiated let door: Instantiator<Door>"]),
			Self.finalClass("Nook", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
			Self.fill("Pole", of: "Post", ["@Instantiated let room: Instantiator<Room>"]),
			Self.library("House", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let room: Instantiator<Room>"]),
		], importing: ["Porches"])
		let values = try await valuesToldOnLaterWays(porches, houses)
		#expect(values == ["Nook.window: door, hall, post, post, room, shed"])
	}

	/// The loop through `Gate` ends beneath `Room` on one way and beneath `Hall` on another, so a `room` that `House` builds holds
	/// other places than one that `Hall` builds, though both ways bring the label alike.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_tellsOfAValueOnEachWay_whenOnlyThePlacesBeneathItDiffer() async throws {
		let porches = Self.module("Porches", [
			Self.placeProtocol("Post"),
			Self.library("Gate", ["@Instantiated let post: any Post"]),
		])
		let houses = Self.module("Houses", [
			Self.placeProtocol("Window"),
			Self.finalClass("Room", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let window: any Window"]),
			Self.finalClass("Hall", ["@Instantiated let nook: Nook", "@Instantiated let room: Instantiator<Room>"]),
			Self.finalClass("Nook", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
			Self.fill("Pole", of: "Post", ["@Instantiated let hall: Instantiator<Hall>"]),
			Self.library("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let hall: Instantiator<Hall>"]),
		], importing: ["Porches"])
		let values = try await valuesToldOnLaterWays(porches, houses)
		#expect(values == ["Room.window: hall, nook, room", "Nook.window: gate, hall, room"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// By place of `House` that several ways lead to, the values that ways after the first tell of, one for each way.
	private mutating func valuesToldOnLaterWays(_ porches: ModuleFixture, _ houses: ModuleFixture) async throws -> [String] {
		let streets = Self.module("Streets", [
			Self.fill("Pane", of: "Window", []),
			seamFixtureType(named: "Street", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let house: House"]),
		], importing: ["Porches", "Houses"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: [porches, houses, streets], integration: .moduleInfo, filesToDelete: &filesToDelete)
		let signature = try #require(output.modules["Houses"]?.unobservedGenerateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
		return signature.holes.filter { !$0.factsOfOtherWays.isEmpty }.map { hole in
			"\(hole.ownerType.asSource).\(hole.property.label): \(hole.factsOfOtherWays.map(\.label).sorted().joined(separator: ", "))"
		}
	}

	private static func placeProtocol(_ name: String) -> String {
		"public protocol \(name): AnyObject {}"
	}

	private static func finalClass(_ name: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
	}

	private static func library(_ name: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: declarations)
	}

	private static func fill(_ name: String, of fulfilled: String, _ declarations: [String]) -> String {
		LibraryAppType(name, .fulfilling(fulfilled), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}
}
