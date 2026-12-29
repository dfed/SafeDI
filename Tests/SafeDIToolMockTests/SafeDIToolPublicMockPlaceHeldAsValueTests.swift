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

/// A public mock with a place that is built only if available, in a type that comes again by value in what the mock builds
/// for another module’s place. `Feature`’s `Room` opens `Kit`’s `Front` through a `SendableInstantiator` and `Kit`’s `Back`
/// through an `Instantiator`, whose places `Hallway` and `Porch` fill, each of which leads to a `Room` again. `mock()`’s
/// builder for `window` reaches the first `Room`, and no `Room` that a type of the loop holds as a value.
/// `Front` and `Back` have `internal` initializers, so `House`’s mock calls theirs.
struct SafeDIToolPublicMockPlaceHeldAsValueTests: ~Copyable {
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

	/// A type of the fill reads the builder, or a `Frame` that it builds beside its `Room` does. SafeDI 2.4.6 writes a mock here
	/// that Swift refuses.
	@Test(arguments: [["Porch", "Room"], ["Hallway", "Room"], ["Hallway", "Porch", "Room"], ["Frame", "Room"]], [false, true])
	mutating func generate_namesTheRoomAndEachHolder_whenATypeAroundOneReadsTheBuilder(windows: Set<String>, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Feature", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Hallway.swift"]):\(!windows.contains("Hallway") ? 9 : reversed ? 10 : 11):5: error: \(Self.error(heldBy: "Hallway"))
			\(fixtures["Feature"]!["Porch.swift"]):\(windows.isDisjoint(with: ["Frame", "Porch"]) ? 9 : reversed ? 10 : 11):5: error: \(Self.error(heldBy: "Porch"))
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(windowsOf: windows, reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same where `Porch` opens a `Nook` that holds the `Room`: the `Nook`’s property is one to change.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_namesTheRoomAndItsHolder_whenATypeFurtherOutReadsTheBuilder(isNookOpenedByBuilder: Bool, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Feature", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Hallway.swift"]):9:5: error: \(Self.error(heldBy: "Hallway"))
			\(fixtures["Feature"]!["Nook.swift"]):9:5: error: \(Self.error(heldBy: "Nook"))
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(windowsOf: ["Porch", "Room"], nook: isNookOpenedByBuilder ? "Instantiator<Nook>" : "Nook", reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// An erased `room` names the type that fulfills it, which only an `ErasedInstantiator` does beside it. `House` holds its
	/// `room` alike, since the mock builds the `Room` of a property that differs from the ones that lead back to it with every builder.
	@Test(arguments: [false, true])
	mutating func generate_advisesAnErasedInstantiator_whenTheHolderNamesTheFulfillingType(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Feature", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Hallway.swift"]):9:5: error: \(Self.error(heldBy: "Hallway", advising: "ErasedInstantiator<(), any Opening>"))
			\(fixtures["Feature"]!["Porch.swift"]):\(reversed ? 10 : 11):5: error: \(Self.error(heldBy: "Porch", advising: "ErasedInstantiator<(), any Opening>"))
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(windowsOf: ["Porch", "Room"], room: Self.erasedRoom("any Opening"), roomOfHouse: Self.erasedRoom("any Opening"), reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `windowOptionalBuilder` makes a `PlainPane`, and `windowOptionalSendableBuilder` a `Pane`. No window is `nil`.
	@Test(arguments: ["Instantiator<Room>", "ErasedInstantiator<(), any Opening>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoom_whenEachHolderOpensItAsTheErrorAdvises(roomType: String, reversed: Bool) async throws {
		let isErased = roomType.hasPrefix("Erased")
		try await expectReleasedValues(
			of: Self.modules(windowsOf: ["Porch", "Room"], room: isErased ? Self.erasedRoom(roomType) : "@Instantiated public let room: \(roomType)", roomOfHouse: isErased ? Self.erasedRoom("any Opening") : "@Instantiated public let room: Room", reversed: reversed),
			showing: Self.program(opening: isErased ? ".instantiate() as! Room" : ".instantiate()", passing: ["windowOptionalBuilder", "windowOptionalSendableBuilder"]),
			printed: """
			the first room’s window = PlainPane#1
			the window behind its back = PlainPane#2
			and of the room there = PlainPane#3
			and behind that room’s back = Pane#1
			the window of the room behind the front = Pane#2
			and behind its back = Pane#3
			and of the room there = Pane#4
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoom_whenAStubFulfillsItAsTheErrorAdvises(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(windowsOf: ["Porch", "Room"], fulfillingWindow: true, reversed: reversed),
			showing: Self.program(opening: "", passing: []),
			printed: Self.everyWindow,
			filesToDelete: &filesToDelete,
		)
	}

	/// Where no type around the `Room` reads the builder, SafeDI 2.4.6 builds the mock too.
	@Test(arguments: [["Room"], ["Porch"]], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenOnlyOneTypeOfTheLoopReadsTheBuilder(windows: [String], reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.modules(windowsOf: Set(windows), reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// N kinds of place in `Room`, each `nil` in a later round, beneath a chain of N types in the fill, and as many readers in a
	/// fill that leads to no `Room`. Each place is looked for in each type that leads to it, once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForEachPlaceOncePerTypeThatLeadsToIt_whenPlacesAndTypesDoubleTogether() async throws {
		var steps = [Int]()
		for count in [2, 4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.modules(windowsOf: ["Room"], reversed: false, chainCount: count, furtherWindowCount: count), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.filter { $0.step == .findingPlacesLostInFills }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(steps == [67, 141, 385, 1_257])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let everyWindow = """
	the first room’s window = Pane#1
	the window behind its back = Pane#2
	and of the room there = Pane#3
	and behind that room’s back = Pane#4
	the window of the room behind the front = Pane#5
	and behind its back = Pane#6
	and of the room there = Pane#7
	"""

	private static func erasedRoom(_ type: String) -> String {
		"@Instantiated(fulfilledByType: \"Room\") public let room: \(type)"
	}

	private static func error(heldBy holder: String, advising wrapper: String = "Instantiator<Room>") -> String {
		"SafeDI cannot hand every `Room` in `House`’s public mock the builder that `mock()` takes for `Window`: the `Room` that `\(holder)` holds as `room` would be built without it. To fix this, change the type of `\(holder)`’s `room` to `\(wrapper)`, or declare an @Instantiable type that fulfills `Window` in this module or a module it lists among its SafeDI dependencies."
	}

	/// - Parameter opening: What opens the `room` of a `Hallway` or a `Porch`.
	private static func program(opening: String, passing builders: [String]) -> String {
		"""
		func porch(of room: Room) -> Porch { room.back.instantiate().yard as! Porch }
		func roomBehindFront(of room: Room) -> Room { (room.front.instantiate().hall as! Hallway).room\(opening) }
		let room = House.mock(\(builders.map { "\($0): { \($0.contains("Sendable") ? "Pane" : "PlainPane")() }" }.joined(separator: ", "))).room as! Room
		walk.show("the first room’s window", room.window as Any)
		let porchBehind = porch(of: room)
		walk.show("the window behind its back", porchBehind.window as Any)
		let next = porchBehind.room\(opening)
		walk.show("and of the room there", next.window as Any)
		walk.show("and behind that room’s back", porch(of: next).window as Any)
		let inside = roomBehindFront(of: room)
		walk.show("the window of the room behind the front", inside.window as Any)
		let porchInside = porch(of: inside)
		walk.show("and behind its back", porchInside.window as Any)
		walk.show("and of the room there", (porchInside.room\(opening)).window as Any)
		"""
	}

	/// - Parameter windowsOf: The types with a `window`, a place that nothing in `Feature` provides. A `Frame` is `Porch`’s.
	/// - Parameter nook: The type of `Porch`’s `nook`, which holds the `Room` in `Porch`’s place.
	/// - Parameter room: How the types that lead back to `Room` declare it.
	/// - Parameter roomOfHouse: How `House` declares it.
	/// - Parameter chainCount: How many types stand between `Porch` and the `Room` it leads to, each held by the one before.
	/// - Parameter furtherWindowCount: How many kinds of place `Room` has beside `window`, each of which a type that `Kit`’s
	///   `Side` takes reads too.
	private static func modules(windowsOf types: Set<String>, nook: String? = nil, room: String = "@Instantiated public let room: Room", roomOfHouse: String = "@Instantiated public let room: Room", fulfillingWindow: Bool = false, reversed: Bool, chainCount: Int = 0, furtherWindowCount: Int = 0) -> [ModuleFixture] {
		func type(_ name: String, attribute: String = "", conformances: String = "", isInitializerPublic: Bool = true, _ declarations: [String]) -> String {
			let type = releasedValueType(named: name, attribute: attribute, conformances: conformances, declarations: reversed ? declarations.reversed() : declarations)
			return isInitializerPublic ? type : type.replacingOccurrences(of: "public init(", with: "init(")
		}
		func window(of name: String) -> [String] {
			types.contains(name) ? ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"] : []
		}
		let publicMock = "generateDependencyTree: true, generateMock: .public"
		let furtherWindows = (0..<furtherWindowCount).map { "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\($0))?" }
		let pane = type("Pane", attribute: "fulfillingAdditionalTypes: [(any Window).self]", conformances: ", Window", [])
		var porch = window(of: "Porch") + (types.contains("Frame") ? ["@Instantiated public let frame: Frame"] : [])
		var feature = ["Window.swift": (["public protocol Window: AnyObject {}", "public protocol Opening: AnyObject {}"] + (0..<furtherWindowCount).map { "public protocol Window\($0): AnyObject {}" }).joined(separator: "\n")]
		feature["Frame.swift"] = types.contains("Frame") ? type("Frame", window(of: "Frame")) : nil
		if let nook {
			porch.append("@Instantiated public let nook: \(nook)")
			feature["Nook.swift"] = type("Nook", [room])
		} else if chainCount > 0 {
			porch.append("@Instantiated public let step0: Step0")
			for step in 0..<chainCount {
				feature["Step\(step).swift"] = type("Step\(step)", [step == chainCount - 1 ? room : "@Instantiated public let step\(step + 1): Step\(step + 1)"])
			}
		} else {
			porch.append(room)
		}
		feature["Hallway.swift"] = type("Hallway", attribute: "fulfillingAdditionalTypes: [(any Hall).self]", conformances: ", Hall", window(of: "Hallway") + [room])
		feature["Porch.swift"] = type("Porch", attribute: "fulfillingAdditionalTypes: [(any Yard).self]", conformances: ", Yard", porch)
		feature["Room.swift"] = type("Room", conformances: ", Opening", window(of: "Room") + furtherWindows + ["@Instantiated public let back: Instantiator<Back>", "@Instantiated public let front: SendableInstantiator<Front>"])
		feature["House.swift"] = type("House", attribute: publicMock, [roomOfHouse] + (furtherWindowCount > 0 ? ["@Instantiated public let side: Side"] : []))
		feature["Shed.swift"] = furtherWindowCount > 0 ? type("Shed", attribute: "fulfillingAdditionalTypes: [(any Lot).self]", conformances: ", Lot", furtherWindows) : nil
		feature["Pane.swift"] = fulfillingWindow ? pane : nil
		return [
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContent: [
				"public protocol Hall: AnyObject {}",
				"public protocol Yard: AnyObject {}",
				"public protocol Lot: AnyObject {}",
				type("Front", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let hall: any Hall"]),
				type("Back", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let yard: any Yard"]),
				type("Side", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let lot: any Lot"]),
			]),
			ModuleFixture(name: "Feature", packageName: "FeaturePackage", swiftFileContentByFilePath: feature.mapValues { "import Kit\n\n\($0)" }, dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContent: [
				fulfillingWindow ? "import Feature" : "import Feature\n\n" + pane + "\n\n" + type("PlainPane", conformances: ", Window", []),
			], dependencies: ["Kit", "Feature"]),
		]
	}
}
