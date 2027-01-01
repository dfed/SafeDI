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

/// An error says to declare the receive of a lamp on a library type. With that alone the app builds with panes missing: a
/// library’s `House` makes a lamp of its own above the `Room` whose window the `Pane` is, and the `Room` hands that lamp to
/// nobody, so the place stays `nil`, as in SafeDI 2.4.6. So the error names every library type that has to receive a lamp too,
/// whether the place stays `nil` in the app’s own code or in a library’s, which built without an error before.
struct SafeDIToolLibraryAdviceLeavingPlaceNilTests: ~Copyable {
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

	@Test(arguments: Shape.allCases, MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesReceiveOfEachLibraryTypeWithPlace_whenAdviceAloneLeavesPlacesNil(shape: Shape, integration: MultiModuleIntegration) async throws {
		for reversed in [false, true] {
			let errors = try await errors(ofRunning: shape.app(followedAdvice: .none).modules(reversed: reversed), integration: integration)
			#expect(errors == shape.errors)
		}
	}

	/// `House1` makes its lamp outside the function that builds its `Room1` on any thread, so no receive on `Room1` is enough.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesErrorLeftAfterItsAdvice_whenNoReceiveFillsPlace(reversed: Bool) async throws {
		let errors = try await errors(ofRunning: Shape.libraryBeneath.app(followedAdvice: .none, housesWithSendableBuilder: [1]).modules(reversed: reversed), integration: .moduleInfo)
		#expect(errors == [Shape.errorOfFill(readBy: "Pane2", lamp: 1, callOfRoom: 3, by: "Town", in: "Towns") + " With only that receive, `window` of `Room1` stays `nil`. To fill it too, declare `@Received let lamp1: Lamp1` on `Room1`. Then this error is left: `Room1` receives `lamp1: Lamp1`, which `House1` declares outside the `@Sendable` function that builds `denBuilder: SendableErasedInstantiator<(), any Den1>`, and SafeDI hands the builder for `House1`’s `denBuilder: SendableErasedInstantiator<(), any Den1>` (`denBuilder` of `room1_Den1SendableBuilder`) only what that function binds. Instantiate `lamp1` outside `House1` and declare `@Received let lamp1: Lamp1` on `House1`, so the builder’s caller reads its own, or move `Room1` and the types it instantiates to module `Houses` or a module that `Houses` lists among its SafeDI dependencies."])
	}

	/// The app compiles, and every type of it holds what it holds when all types stand in one module.
	@Test(arguments: Shape.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSameValuesAsOneModule_whenEveryReceiveTheErrorNamesIsDeclared(shape: Shape, reversed: Bool) async throws {
		let app = shape.app(followedAdvice: .all)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: DifferentialValueLimits(traversalContextLength: 3), filesToDelete: &files)
	}

	@Test(arguments: Shape.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesNamedPlacesNil_whenOnlyFirstAdviceIsFollowed(shape: Shape) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: shape.app(followedAdvice: .first).withLibraryTypesForRoots.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		let code = output.modules.values.flatMap(\.generatedFiles.values)
		let placesLeftNil = Set(code.flatMap { $0.split(separator: "\n") }.compactMap { line in
			line.range(of: "// `window` of `").map { String(line[$0.upperBound...].prefix { $0 != "`" }) }
		})
		#expect(placesLeftNil == shape.roomsLeftNil)
	}

	/// The panes read no lamp that a house makes, so the advice alone is enough.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_advisesReceiveOnBarnAlone_whenNoPlaceStaysNilWithIt(reversed: Bool) async throws {
		let errors = try await errors(ofRunning: Shape.oneTown.app(followedAdvice: .none, lampOfHouse: { $0 + 2 }).modules(reversed: reversed), integration: .moduleInfo)
		#expect(errors == [Shape.errorOnBarn("Barn1", lamp: 2, readBy: "Pane1")])
	}

	/// Each library’s signatures are worked out once a round and read by the libraries above it, as in a build, so a row of
	/// libraries that each call the one before costs the same for each library more.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsItsAdviceWithSameWorkForEachLibraryMore_whenLibrariesCallOneAnotherInRow() async throws {
		var work = [Int]()
		for count in [4, 8, 16] {
			let totals = GenerationWorkTotals()
			let modules = Shape.libraryBeneath.app(followedAdvice: .none, countOfHalls: count).modules(reversed: false)
			let errors = try await GenerationWork.$observer.withValue(totals.observer) {
				try await self.errors(ofRunning: modules, integration: .moduleInfo)
			}
			#expect(errors == Shape.libraryBeneath.errors)
			work.append(totals.recorded.reduce(0) { $1.step == .buildingTypeFactsGraphs ? $0 + $1.elementCount : $0 })
		}
		#expect(work[2] - work[1] == 2 * (work[1] - work[0]))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The errors `generate` fails with for `modules`, each without the place it points at; empty where it succeeds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func errors(ofRunning modules: [ModuleFixture], integration: MultiModuleIntegration) async throws -> [String] {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return []
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error.underlyingError)".split(separator: "\n").compactMap { line in
				line.range(of: "error: ").map { String(line[$0.lowerBound...]) }
			}
		}
	}

	/// Which of the declarations the error names the app has.
	enum FollowedAdvice {
		case none
		/// Those that the error named before it said which places stay `nil`.
		case first
		case all
	}

	/// How the library types of the app lead back to one another.
	enum Shape: CaseIterable {
		/// One `Town` calls both streets, and `Barn1` builds it again.
		case oneTown
		/// Three barns build the `Town` again, two of them with a `Shelf` that reads the lamp.
		case barnsWithShelves
		/// `Barn1` builds another town than the one it stands in.
		case twoTowns
		/// A library fills the window of `Room1` with a pane that builds `OtherTown`, whose windows the app fills: the first
		/// advice leaves `Room1`’s window `nil` in that library.
		case libraryBeneath
		/// As `libraryBeneath`, with two errors at once.
		case libraryBeneathTwoErrors
		/// As `libraryBeneath`, with a second type that reads the lamp, whose error names the same receive.
		case libraryBeneathTwoReaders

		var errors: [String] {
			switch self {
			case .oneTown:
				[Self.errorOnBarn("Barn1", lamp: 2, readBy: "Pane1") + " With only that receive, `window` of `Room1` and `window` of `Room2` stay `nil`. To fill them too, declare `@Received let lamp1: Lamp1` on `Room1` and `@Received let lamp2: Lamp2` on `Room2`."]
			case .barnsWithShelves:
				[Self.errorOnBarn("Barn3", lamp: 1, readBy: "Pane2") + " With only that receive, `window` of `Room1`, `window` of `Room2`, and `window` of `Room3` stay `nil`. To fill them too, declare `@Received let lamp1: Lamp1` on `Room1`, `@Received let lamp2: Lamp2` on `Room2`, and `@Received let lamp3: Lamp3` on `Room3`."]
			case .twoTowns:
				// `Room3`’s window stays `nil` only once `Room2`’s is filled.
				[Self.errorOnBarn("Barn1", lamp: 2, readBy: "Pane1") + " With only that receive, `window` of `Room2` stays `nil`. To fill it too, declare `@Received let lamp1: Lamp1` on `Room1`, `@Received let lamp2: Lamp2` on `Room2`, and `@Received let lamp3: Lamp3` on `Room3`."]
			case .libraryBeneath:
				[Self.errorOfFill(readBy: "Pane2", lamp: 1, callOfRoom: 3, by: "Town", in: "Towns") + " With only that receive, `window` of `Room1` stays `nil`. To fill it too, declare `@Received let lamp1: Lamp1` on `Room1` and `@Received let lamp1: Lamp1` on `Room2`."]
			case .libraryBeneathTwoErrors:
				[
					Self.errorOfFill(readBy: "Pane3", lamp: 1, callOfRoom: 2, by: "Town", in: "Towns"),
					Self.errorOfFill(readBy: "Town", lamp: 2, callOfRoom: 2, by: "Street2", in: "Streets") + " With only the receives that these errors name, `window` of `Room1` stays `nil`. To fill it too, declare `@Received let lamp1: Lamp1` on `Room1` and `@Received let lamp1: Lamp1` on `Room3`.",
				]
			case .libraryBeneathTwoReaders:
				[
					Self.errorOfFill(readBy: "Pane2", lamp: 1, callOfRoom: 3, by: "Town", in: "Towns"),
					Self.errorOfFill(readBy: "Plant", lamp: 1, callOfRoom: 3, by: "Town", in: "Towns") + " With only the receives that these errors name, `window` of `Room1` stays `nil`. To fill it too, declare `@Received let lamp1: Lamp1` on `Room1` and `@Received let lamp1: Lamp1` on `Room2`.",
				]
			}
		}

		/// The rooms whose window stays `nil` with the first advice alone.
		var roomsLeftNil: Set<String> {
			switch self {
			case .oneTown: ["Room1", "Room2"]
			case .barnsWithShelves: ["Room1", "Room2", "Room3"]
			case .twoTowns: ["Room2"]
			case .libraryBeneath, .libraryBeneathTwoErrors, .libraryBeneathTwoReaders: ["Room1"]
			}
		}

		/// The lamps that each room receives.
		private func lampsOfRooms(followedAdvice: FollowedAdvice) -> [Int: [Int]] {
			switch (self, followedAdvice) {
			case (_, .none), (.oneTown, .first), (.barnsWithShelves, .first), (.twoTowns, .first): [:]
			case (.oneTown, .all), (.barnsWithShelves, .all), (.twoTowns, .all): [1: [1], 2: [2], 3: [3]]
			case (.libraryBeneath, .first), (.libraryBeneathTwoReaders, .first): [3: [1]]
			case (.libraryBeneath, .all), (.libraryBeneathTwoReaders, .all): [1: [1], 2: [1], 3: [1]]
			case (.libraryBeneathTwoErrors, .first): [2: [1, 2]]
			case (.libraryBeneathTwoErrors, .all): [1: [1], 2: [1, 2], 3: [1]]
			}
		}

		/// The app, whose modules each depend only on the modules they import.
		func app(followedAdvice: FollowedAdvice, lampOfHouse: (_ house: Int) -> Int = { $0 }, housesWithSendableBuilder: Set<Int> = [], countOfHalls: Int = 0) -> LibraryOwnTreeApp {
			let isAdvisedFormOnBarn = switch followedAdvice {
			case .none: false
			case .first, .all: true
			}
			let hasPlant = self == .libraryBeneathTwoReaders
			let lampsOfRooms = lampsOfRooms(followedAdvice: followedAdvice)
			func lampOnBarn(_ number: Int) -> String {
				isAdvisedFormOnBarn ? Self.lamp(number) : "@Received(onlyIfAvailable: true) public let lamp\(number): Lamp\(number)?"
			}
			let (streets, typesOfLibrary, types): (Int, [String], [String]) = switch self {
			case .oneTown:
				(2, [], [
					Self.pane(1, [Self.barnBuilder(1), Self.lamp(2)]),
					Self.pane(2, [Self.lamp(1), Self.townBuilder]),
					Self.type("Town", isLibraryType: true, [Self.street(1), Self.street(2)]),
					Self.type("Barn1", isLibraryType: true, [lampOnBarn(2), Self.townBuilder]),
				])
			case .barnsWithShelves:
				(3, [], [
					Self.pane(1, [Self.barnBuilder(1)]),
					Self.pane(2, [Self.lamp(1), Self.barnBuilder(2)]),
					Self.pane(3, [Self.barnBuilder(3)]),
					Self.type("Town", isLibraryType: true, [Self.street(3), Self.street(2), Self.street(1)]),
					Self.type("Barn1", isLibraryType: true, [Self.townBuilder, "@Instantiated public let shelf: Shelf1"]),
					Self.type("Barn2", isLibraryType: true, [Self.townBuilder, "@Instantiated public let shelf: Shelf2"]),
					Self.type("Barn3", isLibraryType: true, [Self.townBuilder, lampOnBarn(1)]),
					Self.type("Shelf1", [Self.lamp(2)]),
					Self.type("Shelf2", [Self.lamp(3)]),
				])
			case .twoTowns:
				(3, [], [
					Self.pane(1, [Self.barnBuilder(1), Self.lamp(2)]),
					Self.pane(2, [Self.lamp(3), Self.townBuilder]),
					Self.pane(3, [Self.lamp(1), Self.townBuilder]),
					Self.type("OtherTown", isLibraryType: true, [Self.street(1), Self.street(2)]),
					Self.type("Town", isLibraryType: true, [Self.street(1), Self.street(3), Self.barnBuilder(1)]),
					Self.type("Barn1", isLibraryType: true, [lampOnBarn(2), Self.otherTownBuilder]),
				])
			case .libraryBeneath, .libraryBeneathTwoReaders:
				(3, [
					Self.pane(1, [Self.otherTownBuilder]),
					Self.type("Town", isLibraryType: true, [Self.street(1)]),
					Self.type("OtherTown", isLibraryType: true, [Self.street(2), Self.street(3)]),
				], [
					Self.pane(2, [Self.lamp(1)] + (hasPlant ? ["@Instantiated public let plant: Plant"] : [])),
					Self.pane(3, [Self.otherTownBuilder]),
				] + (hasPlant ? [Self.type("Plant", [Self.lamp(1)])] : []))
			case .libraryBeneathTwoErrors:
				(3, [
					Self.pane(1, [Self.lamp(2), Self.otherTownBuilder]),
					Self.type("Town", isLibraryType: true, [Self.street(1)]),
					Self.type("OtherTown", isLibraryType: true, [Self.street(2), Self.street(3)]),
				], [
					Self.pane(2, [Self.otherTownBuilder]),
					Self.pane(3, [Self.lamp(1), Self.townBuilder]),
				])
			}
			let numbers = 1...streets
			func ofEach(_ declaration: (_ number: Int) -> String) -> String {
				numbers.map(declaration).joined(separator: "\n")
			}
			let barnOfRoot = switch self {
			case .oneTown, .twoTowns, .libraryBeneath, .libraryBeneathTwoErrors, .libraryBeneathTwoReaders: [String]()
			case .barnsWithShelves: ["@Instantiated public let barn3: Barn3"]
			}
			let text = """
			// module: Plans package: Town
			import SafeDI
			\(ofEach { "public protocol Window\($0): Sendable {}\npublic protocol Home\($0): Sendable {}\npublic protocol Den\($0): Sendable {}" })
			\(Set(numbers).union(numbers.map(lampOfHouse)).sorted().map { Self.type("Lamp\($0)", []) }.joined(separator: "\n"))
			\(ofEach { Self.type("Block\($0)", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\($0)\") public let houseBuilder: ErasedInstantiator<(), any Home\($0)>"]) })
			// module: Houses package: Town
			import Plans
			import SafeDI
			\(ofEach { Self.type("House\($0)", isLibraryType: true, fulfilling: "Home\($0)", ["@Instantiated public let lamp\(lampOfHouse($0)): Lamp\(lampOfHouse($0))", housesWithSendableBuilder.contains($0) ? "@Instantiated(fulfilledByType: \"Room\($0)\") public let denBuilder: SendableErasedInstantiator<(), any Den\($0)>" : "@Instantiated public let den: any Den\($0)"]) })
			// module: Rooms package: Town
			import Plans
			import SafeDI
			\(ofEach { Self.type("Room\($0)", isLibraryType: true, fulfilling: "Den\($0)", lampsOfRooms[$0, default: []].map(Self.lamp) + ["@Instantiated(onlyIfAvailable: true) public let window: (any Window\($0))?"]) })
			// module: Streets package: Town
			import Houses
			import Plans
			import Rooms
			import SafeDI
			\(ofEach { Self.type("Street\($0)", isLibraryType: true, ["@Instantiated public let block: Block\($0)"]) })
			\(typesOfLibrary.isEmpty ? "" : """
			// module: Towns package: Town
			import Houses
			import Plans
			import Rooms
			import SafeDI
			import Streets
			\(typesOfLibrary.joined(separator: "\n"))
			""")
			\((0..<countOfHalls).map { number in
				"""
				// module: Halls\(number) package: Town
				import \(number == 0 ? "Towns" : "Halls\(number - 1)")
				import SafeDI
				\(Self.type("Hall\(number)", isLibraryType: true, [number == 0 ? "@Instantiated public let town: Town" : "@Instantiated public let hall\(number - 1): Hall\(number - 1)"]))
				"""
			}.joined(separator: "\n"))
			// module: App package: Town
			\((0..<countOfHalls).map { "import Halls\($0)" }.joined(separator: "\n"))
			import Houses
			import Plans
			import Rooms
			import SafeDI
			import Streets
			\(typesOfLibrary.isEmpty ? "" : "import Towns")
			\(types.joined(separator: "\n"))
			\(Self.type("Root", isRoot: true, numbers.map { "@Instantiated public let lamp\($0): Lamp\($0)" } + ["@Instantiated public let town: Town"] + barnOfRoot))
			"""
			var app = LibraryOwnTreeApp(name: "advice-leaving-place-nil-\(self)-\(followedAdvice)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			app.dependsOnlyOnImports = true
			return app
		}

		/// The error of a `barn` that receives a lamp only if available, which the pane `reader` beneath it requires.
		static func errorOnBarn(_ barn: String, lamp number: Int, readBy reader: String) -> String {
			"error: SafeDI cannot generate the dependency tree of `\(barn)`: its tree receives `lamp\(number)` as `lamp\(number): Lamp\(number)?` on `\(barn)` and `lamp\(number): Lamp\(number)` on `\(reader)`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `lamp\(number)` the same way in every type of the tree, or declare it on `\(barn)` as the form that provides the others: `@Received let lamp\(number): Lamp\(number)`."
		}

		/// The error of filling a room’s window, whose pane leads to `reader`: it reads the lamp of the house around the room.
		static func errorOfFill(readBy reader: String, lamp: Int, callOfRoom room: Int, by caller: String, in module: String) -> String {
			"error: `\(reader)` receives `lamp\(lamp): Lamp\(lamp)`, which `House\(lamp)` builds above `\(caller)`’s call of `Room\(room)`, but `\(caller)` passes the builder for `Room\(room)`’s `window: (any Window\(room))?` (`window` of `window\(room)OptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp\(lamp): Lamp\(lamp)` on `Room\(room)`, so SafeDI hands it to the builder, or move `Pane\(room)` and the types it instantiates to module `\(module)` or a module that `\(module)` lists among its SafeDI dependencies, so `\(caller)` fills the builder itself."
		}

		private static let otherTownBuilder = "@Instantiated public let townBuilder: Instantiator<OtherTown>"
		private static let townBuilder = "@Instantiated public let townBuilder: Instantiator<Town>"

		private static func barnBuilder(_ number: Int) -> String {
			"@Instantiated public let barn\(number)Builder: Instantiator<Barn\(number)>"
		}

		private static func lamp(_ number: Int) -> String {
			"@Received public let lamp\(number): Lamp\(number)"
		}

		private static func street(_ number: Int) -> String {
			"@Instantiated public let street\(number): Street\(number)"
		}

		private static func pane(_ number: Int, _ declarations: [String]) -> String {
			type("Pane\(number)", fulfilling: "Window\(number)", declarations)
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling type: String? = nil, _ declarations: [String]) -> String {
			let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [(any \($0)).self]"] } ?? [])
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(type.map { ", \($0)" } ?? ""), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}
}
