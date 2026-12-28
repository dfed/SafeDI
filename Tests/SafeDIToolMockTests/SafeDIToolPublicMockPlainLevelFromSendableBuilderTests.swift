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

/// A public mock whose loop leads back to its first type through a plain builder and a `Sendable` one. `Feature`’s `Room`
/// opens `Kit`’s `Front` through a `SendableInstantiator` and `Kit`’s `Back` through an `Instantiator`, whose places
/// `Hallway` and `Porch` fill with a `Room` again. `Porch` has the place `window`, which nothing in `Feature` provides.
/// Where a `Room` is opened by a builder, `mock()` takes one builder for `window`, a `@Sendable` one, which `House`’s own
/// `Room` reads outside any `@Sendable` function too. Where it is held by value, `mock()` takes a plain one as well.
/// `Front` and `Back` have `internal` initializers, so `House`’s mock calls theirs.
struct SafeDIToolPublicMockPlainLevelFromSendableBuilderTests: ~Copyable {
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

	/// What SafeDI 2.4.6 builds too.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoundWithSendableBuilder_whenRoomIsOpenedByBuilder(isWindowRequired: Bool, reversed: Bool) async throws {
		try await expectWindowOfEveryRound(isWindowRequired: isWindowRequired, isRoomOpenedByBuilder: true, reversed: reversed, passing: [isWindowRequired ? "windowSendableBuilder" : "windowOptionalSendableBuilder"])
	}

	/// The code that SafeDI 2.4.6 writes for this mock doesn’t compile.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoundWithSendableBuilder_whenRoomIsHeldByValue(isWindowRequired: Bool, reversed: Bool) async throws {
		try await expectWindowOfEveryRound(isWindowRequired: isWindowRequired, isRoomOpenedByBuilder: false, reversed: reversed, passing: isWindowRequired ? ["windowBuilder", "windowSendableBuilder"] : ["windowOptionalBuilder", "windowOptionalSendableBuilder"])
	}

	/// Each of `House`’s N rooms is handed a level whose members it makes one by one, one for each of the N plain builders of
	/// `Room` beside `back`, as each is written out for it. The count is 7N²/2 + 89N/2 + 231, so it grows with
	/// the text and no faster. SafeDI 2.4.6 writes the whole tree of a `Room` for each of the rooms.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksAtEachMemberOncePerRoom_whenBuildersAndRoomsDoubleTogether() async throws {
		var steps = [Int]()
		for count in [2, 4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.modules(isWindowRequired: false, isRoomOpenedByBuilder: true, reversed: false, nookCount: count, roomCount: count), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.filter { $0.step == .answeringReadsFromAbove }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(steps == [334, 465, 811, 1_839])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectWindowOfEveryRound(isWindowRequired: Bool, isRoomOpenedByBuilder: Bool, reversed: Bool, passing builders: [String], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: isWindowRequired, isRoomOpenedByBuilder: isRoomOpenedByBuilder, reversed: reversed),
			showing: """
			func opened(_ room: Room) -> Room { room }
			func opened(_ builder: Instantiator<Room>) -> Room { builder.instantiate() }
			func porch(of room: Room) -> Porch { room.back.instantiate().yard as! Porch }
			func roomBehindFront(of room: Room) -> Room { opened((room.front.instantiate().hall as! Hallway).room) }
			let room = House.mock(\(builders.map { "\($0): { Pane() }" }.joined(separator: ", "))).room
			walk.show("the window behind the room’s back", porch(of: room).window as Any)
			walk.show("and behind that room’s", porch(of: opened(porch(of: room).room)).window as Any)
			walk.show("behind the back of the room behind its front", porch(of: roomBehindFront(of: room)).window as Any)
			walk.show("and of the room behind that one’s front", porch(of: roomBehindFront(of: roomBehindFront(of: room))).window as Any)
			walk.show("behind the back of a room behind back and front", porch(of: roomBehindFront(of: opened(porch(of: room).room))).window as Any)
			""",
			printed: """
			the window behind the room’s back = Pane#1
			and behind that room’s = Pane#2
			behind the back of the room behind its front = Pane#3
			and of the room behind that one’s front = Pane#4
			behind the back of a room behind back and front = Pane#5
			""",
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// - Parameter nookCount: How many types with a `window` of their own `Room` opens through plain builders beside `Back`.
	private static func modules(isWindowRequired: Bool, isRoomOpenedByBuilder: Bool, reversed: Bool, nookCount: Int = 0, roomCount: Int = 1) -> [ModuleFixture] {
		func type(_ name: String, attribute: String = "", conformances: String = "", isInitializerPublic: Bool = true, _ declarations: [String]) -> String {
			let type = releasedValueType(named: name, attribute: attribute, conformances: conformances, declarations: reversed ? declarations.reversed() : declarations)
			return isInitializerPublic ? type : type.replacingOccurrences(of: "public init(", with: "init(")
		}
		let publicMock = "generateDependencyTree: true, generateMock: .public"
		let room = "@Instantiated public let room: \(isRoomOpenedByBuilder ? "Instantiator<Room>" : "Room")"
		let window = isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
		let nookBuilders = (0..<nookCount).map { "@Instantiated public let nook\($0): Instantiator<Nook\($0)>" }
		let laterRooms = (1..<roomCount).map { "@Instantiated public let room\($0): Room" }
		let feature = [
			"public protocol Window: AnyObject {}",
			type("Hallway", attribute: "fulfillingAdditionalTypes: [(any Hall).self]", conformances: ", Hall", [room]),
			type("Porch", attribute: "fulfillingAdditionalTypes: [(any Yard).self]", conformances: ", Yard", [window, room]),
			type("Room", ["@Instantiated public let back: Instantiator<Back>", "@Instantiated public let front: SendableInstantiator<Front>"] + nookBuilders),
			type("House", attribute: publicMock, ["@Instantiated public let room: Room"] + laterRooms),
		] + (0..<nookCount).map { type("Nook\($0)", [window]) }
		return [
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContent: [
				"public protocol Hall: AnyObject {}",
				"public protocol Yard: AnyObject {}",
				type("Front", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let hall: any Hall"]),
				type("Back", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let yard: any Yard"]),
			]),
			ModuleFixture(name: "Feature", packageName: "FeaturePackage", swiftFileContent: feature.map { "import Kit\n\n\($0)" }, dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContent: [
				"import Feature\n\n" + type("Pane", attribute: "fulfillingAdditionalTypes: [(any Window).self]", conformances: ", Window", []),
			], dependencies: ["Kit", "Feature"]),
		]
	}
}
