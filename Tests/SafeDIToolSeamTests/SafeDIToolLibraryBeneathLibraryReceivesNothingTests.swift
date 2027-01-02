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

/// The library type `House` opens the library type `Room`, whose `Desk` receives a `penBuilder` only if available. `Room` hands it
/// to what fills the place behind its `nook`, and the app’s `Visitor` there builds a `Desk` of its own in a `@Sendable` function,
/// which can’t capture a plain builder. What `Room` is handed is what the app hands `House`, unless a type of `House`’s tree
/// declares the label on the way.
struct SafeDIToolLibraryBeneathLibraryReceivesNothingTests: ~Copyable {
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

	@Test(arguments: HouseholdShape.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesValueNilInSendableFunction_whenNothingHandsItToTheLibraryBeneathTheCalledOne(shape: HouseholdShape, reversed: Bool) async throws {
		let household = Household(shape: shape, reversed: reversed)
		let probe = """
		{ () -> [Bool] in
			let street = Root().street
			let rooms = [street.\(shape == .twoLibrariesBetween ? "manor.houseBuilder.instantiate()" : "house").\(shape == .typeOfLibraryBetween ? "hall." : "")roomBuilder.instantiate()]\(shape == .calledInSendableFunctionToo ? " + [street.secondHouseBuilder.instantiate().roomBuilder.instantiate()]" : "")
			return rooms.flatMap { room -> [Bool] in
				let visitor = room.nook.door.next.instance as! Visitor
				return [room.study.desk.penBuilder == nil, visitor.study.instance.desk.penBuilder == nil, visitor.study.instance === visitor.study.instance]
			}
		}()
		"""
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "library-beneath-library-receives-nothing-\(shape)",
			modules: household.modules,
			oneModule: household.oneModule,
			probe: probe,
			filesToDelete: &files,
		)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsNonSendableCapture_whenTheCalledLibraryDeclaresWhatTheLibraryBeneathReceives(reversed: Bool) async {
		await expectError(in: Household(shape: .direct, makingPenIn: .house, reversed: reversed), chain: "Root -> Street -> House -> Visitor -> Study -> Desk")
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsNonSendableCapture_whenTypeOfTheCalledLibraryDeclaresWhatTheLibraryBeneathReceives(reversed: Bool) async {
		await expectError(in: Household(shape: .typeOfLibraryBetween, makingPenIn: .hall, reversed: reversed), chain: "Root -> Street -> House -> Visitor -> Study -> Desk")
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsNonSendableCapture_whenLibraryBetweenDeclaresWhatTheLibraryBeneathReceives(reversed: Bool) async {
		await expectError(in: Household(shape: .twoLibrariesBetween, makingPenIn: .house, reversed: reversed), chain: "Root -> Street -> Manor -> Visitor -> Study -> Desk")
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsNonSendableCapture_whenOneOfTwoCallsOfTheCalledLibraryHandsTheValue(reversed: Bool) async {
		await expectError(in: Household(shape: .direct, makingPenIn: .secondStreet, reversed: reversed), chain: "Root -> \(reversed ? "SecondStreet" : "Street") -> House -> Visitor -> Study -> Desk")
	}

	/// `House` is forwarded the value and hands it to a place of its own, so nothing that the caller leaves out makes it `nil`.
	@Test(arguments: [false, true])
	mutating func generate_throwsNonSendableCapture_whenTheCalledLibraryIsForwardedWhatItsPlaceReceives(reversed: Bool) async {
		await expectError(in: Household(shape: .direct, makingPenIn: .callerOfHouse, reversed: reversed), capturing: "House", builtOn: "Bell", chain: "Root -> Street -> House -> Bell -> Study -> Desk")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func expectError(in household: Household, capturing capturingType: String = "Desk", builtOn readingType: String = "Visitor", chain: String) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let deskPath = fixtures["HouseKit"]!["Desk.swift"]
			// Of the two properties of `House`, the second stands a line further down.
			let line = capturingType == "House" ? household.reversed ? 9 : 8 : 7
			return """
			\(deskPath):7:5: error: @Received property `penBuilder: Instantiator<Pen>?` cannot be received inside a `@Sendable` function in chain: \(chain). SafeDI builds `study: SendableLazilyInstantiated<Study>` on `\(readingType)` in a `@Sendable` function, which cannot capture `penBuilder: Instantiator<Pen>?` on `\(capturingType)`, because `Instantiator<Pen>` is not `Sendable`. Declare `penBuilder` on `\(capturingType)`, and this property, as `SendableInstantiator<Pen>` to fix. `SendableInstantiator<Pen>` builds `Pen` in a `@Sendable` function, so what the tree of `Pen` receives from outside that function must be `Sendable` too.
			\(fixtures["HouseKit"]!["\(capturingType).swift"]):\(line):5: note: `penBuilder: Instantiator<Pen>?` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: household.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}
}

/// What stands between the app’s call and `Room`.
enum HouseholdShape: CaseIterable {
	case direct
	/// `House` receives the value only if available too, and hands it to a place of its own.
	case libraryReceivesItToo
	case typeOfLibraryBetween
	case twoLibrariesBetween
	case libraryInModuleOfItsOwn
	/// The app calls `House` both in a `@Sendable` function and outside one.
	case calledInSendableFunctionToo
}

/// The app of `SafeDIToolLibraryBeneathLibraryReceivesNothingTests`.
private struct Household {
	/// A type that makes the `penBuilder`.
	enum Maker {
		case house
		case hall
		case secondStreet
		/// The code that calls the builder of `House`, which forwards the value.
		case callerOfHouse
	}

	let shape: HouseholdShape
	var makingPenIn: Maker?
	let reversed: Bool

	var modules: [ModuleFixture] {
		shape == .libraryInModuleOfItsOwn
			? [
				ModuleFixture(name: "RoomKit", packageName: "Town", swiftFileContent: room),
				ModuleFixture(name: "HouseKit", packageName: "Town", swiftFileContent: house.map { "import RoomKit\n\n" + $0 }, dependencies: ["RoomKit"]),
				ModuleFixture(name: "App", packageName: "Town", swiftFileContent: app.map { "import HouseKit\nimport RoomKit\n\n" + $0 }, dependencies: ["RoomKit", "HouseKit"]),
			]
			: [
				ModuleFixture(name: "HouseKit", packageName: "Town", swiftFileContent: room + house),
				ModuleFixture(name: "App", packageName: "Town", swiftFileContent: app.map { "import HouseKit\n\n" + $0 }, dependencies: ["HouseKit"]),
			]
	}

	var oneModule: [ModuleFixture] {
		[ModuleFixture(name: "App", packageName: "Town", swiftFileContent: inlineFixture(room + house + app))]
	}

	private var room: [String] {
		[
			"public protocol Visiting: AnyObject, Sendable {}",
			type("Pen"),
			type("Desk", declaring: [Self.receivedPen]),
			type("Study", declaring: ["@Instantiated public let desk: Desk"]),
			type("Room", isLibrary: true, declaring: ["@Instantiated public let study: Study", "@Instantiated public let nook: Nook"]),
			type("Nook", declaring: ["@Instantiated public let door: Door"]),
			type("Door", isLibrary: true, declaring: ["@Instantiated public let next: LazilyInstantiated<any Visiting>"]),
		]
	}

	private var house: [String] {
		let opensRoom = "@Instantiated public let roomBuilder: Instantiator<Room>"
		let pen = makingPenIn == .house ? [Self.madePen] : []
		let ringing = "public protocol Ringing: AnyObject, Sendable {}"
		let bell = "@Instantiated public let bell: any Ringing"
		guard makingPenIn != .callerOfHouse else {
			return [ringing, type("House", isLibrary: true, declaring: ["@Forwarded public let penBuilder: Instantiator<Pen>?", bell])]
		}
		return switch shape {
		case .direct, .libraryInModuleOfItsOwn, .calledInSendableFunctionToo:
			[type("House", isLibrary: true, declaring: pen + [opensRoom])]
		case .libraryReceivesItToo:
			[ringing, type("House", isLibrary: true, declaring: [Self.receivedPen, opensRoom, bell])]
		case .typeOfLibraryBetween:
			[type("House", isLibrary: true, declaring: pen + ["@Instantiated public let hall: Hall"]), type("Hall", declaring: (makingPenIn == .hall ? [Self.madePen] : []) + [opensRoom])]
		case .twoLibrariesBetween:
			[type("House", isLibrary: true, declaring: pen + [opensRoom]), type("Manor", isLibrary: true, declaring: ["@Instantiated public let houseBuilder: Instantiator<House>"])]
		}
	}

	private var app: [String] {
		let opensHouse = "@Instantiated public let house: \(makingPenIn == .callerOfHouse ? "Instantiator<House>" : "House")"
		let opensHouseAgain = shape == .calledInSendableFunctionToo ? ["@Instantiated public let secondHouseBuilder: SendableInstantiator<House>"] : []
		var types = [
			type("Root", isRoot: true, declaring: ["@Instantiated public let street: Street"] + (makingPenIn == .secondStreet ? ["@Instantiated public let second: SecondStreet"] : [])),
			type("Street", declaring: [shape == .twoLibrariesBetween ? "@Instantiated public let manor: Manor" : opensHouse] + opensHouseAgain),
			type("Visitor", fulfilling: "Visiting", declaring: ["@Instantiated public let study: SendableLazilyInstantiated<Study>"]),
		]
		if makingPenIn == .secondStreet {
			types.append(type("SecondStreet", declaring: [Self.madePen, opensHouse]))
		}
		if shape == .libraryReceivesItToo || makingPenIn == .callerOfHouse {
			types.append(type("Bell", fulfilling: "Ringing", declaring: ["@Instantiated public let study: \(makingPenIn == .callerOfHouse ? "SendableLazilyInstantiated<Study>" : "Study")"]))
		}
		return types
	}

	private static let receivedPen = "@Received(onlyIfAvailable: true) public let penBuilder: Instantiator<Pen>?"
	private static let madePen = "@Instantiated public let penBuilder: Instantiator<Pen>"

	private func type(_ name: String, isLibrary: Bool = false, isRoot: Bool = false, fulfilling role: String? = nil, declaring declarations: [String] = []) -> String {
		let source = seamFixtureType(named: name, isSeam: isLibrary, isRoot: isRoot, isFinalClass: true, declarations: reversed ? declarations.reversed() : declarations, conformances: (role.map { ", \($0)" } ?? "") + ", @unchecked Sendable")
		return role.map { source.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \($0)).self])\n") } ?? source
	}
}
