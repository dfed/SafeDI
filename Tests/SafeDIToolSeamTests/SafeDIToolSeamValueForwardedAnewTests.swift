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

/// `Room`, a library type, forwards `pass` and holds the place `guest` behind a `Sendable` form, which hands its fill no
/// value. The app's `LiveGuest` fills it, reads `pass` and builds `Door`, a library type that builds `Room` again with a new
/// `pass`. The library makes that call in code of its own and hands on the place as a function of the `pass` it forwards, so
/// the guest of each round holds the `pass` of its own.
struct SafeDIToolSeamValueForwardedAnewTests: ~Copyable {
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

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Loop.renaming)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillRenamesUnderItsLabelTheValueALibraryForwardsAnew(loop: Loop) async throws {
		try await Self.expectSeamBuildsInlineValues(loop.modules, probes: [Self.guestsOfTwoRounds(loop.place)], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenTypeBetweenFillAndLibraryCallDeclaresTheLabel(place: Loop.Place, isReversed: Bool) async throws {
		// `LiveGuest` reads the round's `pass` and builds `Desk`, which makes a `pass` of its own and builds `Door`.
		let loop = Loop(place: place, reader: .received, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed)
		let modules = [loop.feature, Self.module("App", [
			LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let desk: Desk", "@Received public let pass: Pass"]).source(reversed: isReversed, isInOneModule: false, isSendable: true),
			Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door"], isReversed: isReversed),
			Loop.root,
		], importing: ["Feature"])]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place, doorOfGuest: "desk.door", passOfDoor: "secondGuest.desk.pass")], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenNoTypeOfTheAppDeclaresTheValueTheLibraryForwardsAnew(place: Loop.Place, isReversed: Bool) async throws {
		let modules = Loop(place: place, reader: .received, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed).modules
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Loop.Place.plainLazy, .plainBuilder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibraryHandsTheValueItForwardsAnewAtItsPlace(place: Loop.Place, isReversed: Bool) async throws {
		let modules = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed).modules
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenAppItselfForwardsTheValueAnewBeneathTheRename(place: Loop.Place, isReversed: Bool) async throws {
		// `Door` is the app's, so the app's code makes the call that builds `Room` again.
		let loop = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed)
		let modules = [
			Self.module("Feature", Loop.values + [loop.room]),
			Self.module("App", [loop.guest, loop.door(isSeam: false), Loop.root], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenAppCallsTheLibraryTypeThatPassesThePlaceUp(place: Loop.Place, isReversed: Bool) async throws {
		// `Root` builds `Door`, which forwards nothing itself and forwards `pass` to the `Room` it builds.
		let loop = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed)
		let modules = [
			Self.module("Feature", Loop.values + [loop.room, Self.door]),
			Self.module("App", [loop.guest, Self.root(["@Instantiated let pass: Pass", "@Instantiated let door: Door"], isReversed: isReversed)], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place, first: "Root().door.roomBuilder", passOfDoor: nil)], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInThreeRounds_whenOnlyTheCallThatFillsThePlaceForwardsTheValueAnew(isReversed: Bool) async throws {
		// `Root` builds `Door`, which forwards `pass` to its `Room`. `Desk` makes a `pass` of its own and builds `Room` itself.
		let modules = [
			Self.module("Feature", Loop.values + [Self.roomWithLazyGuest(isReversed: isReversed), Self.door]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"], isReversed: isReversed),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let roomBuilder: Instantiator<Room>"], isReversed: isReversed),
				Self.root(["@Instantiated let pass: Pass", "@Instantiated let door: Door"], isReversed: isReversed),
			], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfThreeRooms(first: "Root().door.roomBuilder", next: "guest.desk.roomBuilder")], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInThreeRounds_whenLibraryForwardsTheValueAnewAboveAnotherPlaceBeneathTheFill(isReversed: Bool) async throws {
		// `LivePanel` builds `Door`, which forwards `pass` above `guest`, and `Desk`, which builds `Frame` again and with it
		// `LivePanel`.
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.roomWithLazyGuest(isReversed: isReversed),
				Self.type("Frame", isSeam: true, ["@Instantiated(fulfilledByType: \"LivePanel\") public let panelBuilder: SendableErasedInstantiator<(), any Panel>"]),
				Self.door,
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass"]),
				Self.fill("LivePanel", of: "Panel", ["@Instantiated public let desk: Desk", "@Instantiated public let door: Door"], isReversed: isReversed),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let frame: Frame"], isReversed: isReversed),
				Self.root(["@Instantiated let pass: Pass", "@Instantiated let frame: Frame"], isReversed: isReversed),
			], importing: ["Feature"]),
		]
		let probe = DifferentialValueProbe("""
		{ () -> [Bool] in
			var frame = Root().frame
			return (0..<3).map { _ in
				let panel = frame.panelBuilder.instantiate() as! LivePanel
				frame = panel.desk.frame
				let room = panel.door.roomBuilder.instantiate(Pass())
				return (room.guest.instance as! LiveGuest).pass === room.pass
			}
		}()
		""")
		try await Self.expectSeamBuildsInlineValues(modules, probes: [probe], filesToDelete: &filesToDelete)
	}

	/// `LeftDesk` and `RightDesk` build `Between`, which builds `Door`, and `LiveGuest` builds them in either order.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [["LeftDesk", "RightDesk"], ["LeftDesk"], ["RightDesk"]], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInThreeRounds_whenTypesShareTheOneThatBuildsTheLibrary(declaring: [String], isReversed: Bool) async throws {
		var app = [
			Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let left: LeftDesk", "@Instantiated public let right: RightDesk"], isReversed: isReversed),
			Self.type("Between", ["@Instantiated public let door: Door"]),
			Loop.root,
		]
		for desk in ["LeftDesk", "RightDesk"] {
			var members = ["@Instantiated public let between: Between"]
			if declaring.contains(desk) {
				members.insert("@Instantiated public let pass: Pass", at: 0)
			}
			app.append(Self.type(desk, members, isReversed: isReversed))
		}
		let modules = [
			Self.module("Feature", Loop.values + [Self.roomWithLazyGuest(isReversed: isReversed), Self.door]),
			Self.module("App", app, importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [
			Self.guestsOfThreeRooms(first: "Root().roomBuilder", next: "(round == 0 ? guest.left.between : guest.right.between).door.roomBuilder"),
			Self.guestsOfThreeRooms(first: "Root().roomBuilder", next: "(round == 0 ? guest.right.between : guest.left.between).door.roomBuilder"),
		], filesToDelete: &filesToDelete)
	}

	/// `Frame`, a library type beneath the app's fill, makes a `pass` around its own place `panel`, whose fill builds `Door`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [(type: "any Panel", opening: "panel"), (type: "SendableLazilyInstantiated<any Panel>", opening: "panel.instance")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInThreeRounds_whenLibraryTypeBeneathTheFillDeclaresTheLabel(panel: (type: String, opening: String), isReversed: Bool) async throws {
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.roomWithLazyGuest(isReversed: isReversed),
				Self.type("Frame", isSeam: true, ["@Instantiated public let pass: Pass", "@Instantiated public let panel: \(panel.type)"], isReversed: isReversed),
				Self.door,
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let frame: Frame"], isReversed: isReversed),
				Self.fill("LivePanel", of: "Panel", ["@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfThreeRooms(first: "Root().roomBuilder", next: "(guest.frame.\(panel.opening) as! LivePanel).door.roomBuilder")], filesToDelete: &filesToDelete)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInThreeRounds_whenLibraryTypeBeneathTheFillOnlyTakesTheValueFromTheApp(isReversed: Bool) async throws {
		// `Inner` receives `pass`, so `Frame` takes it from `LiveGuest` and declares none around `panel`.
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.roomWithLazyGuest(isReversed: isReversed),
				Self.type("Inner", ["@Received public let pass: Pass"]),
				Self.type("Frame", isSeam: true, ["@Instantiated public let inner: Inner", "@Instantiated public let panel: any Panel"], isReversed: isReversed),
				Self.door,
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let frame: Frame"], isReversed: isReversed),
				Self.fill("LivePanel", of: "Panel", ["@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfThreeRooms(first: "Root().roomBuilder", next: "(guest.frame.panel as! LivePanel).door.roomBuilder")], filesToDelete: &filesToDelete)
	}

	// MARK: Fixtures

	/// The library's loop with the app's type in it, each of the three types with its properties in either order.
	struct Loop: CustomTestStringConvertible {
		enum Place {
			case lazy
			case builder
			case plainLazy
			case plainBuilder

			var declaration: String {
				switch self {
				case .lazy:
					"@Instantiated public let guest: SendableLazilyInstantiated<any Guest>"
				case .builder:
					"@Instantiated(fulfilledByType: \"LiveGuest\") public let guestBuilder: SendableErasedInstantiator<(), any Guest>"
				case .plainLazy:
					"@Instantiated public let guest: LazilyInstantiated<any Guest>"
				case .plainBuilder:
					"@Instantiated(fulfilledByType: \"LiveGuest\") public let guestBuilder: ErasedInstantiator<(), any Guest>"
				}
			}

			/// The expression that opens the place of a `Room`.
			var opening: String {
				switch self {
				case .lazy, .plainLazy:
					"guest.instance"
				case .builder, .plainBuilder:
					"guestBuilder.instantiate()"
				}
			}
		}

		enum Reader {
			/// `LiveGuest` receives `pass` as `Room` forwards it.
			case received
			/// `LiveGuest` renames it under the same label, as the wrapper `AnyPass`, and `Door` receives that.
			case renamed
		}

		let place: Place
		let reader: Reader
		let isOnlyIfAvailable: Bool
		let reversesRoom: Bool
		let reversesDoor: Bool
		let reversesGuest: Bool

		static var renaming: [Loop] {
			[Place.lazy, .builder].flatMap { place in
				[false, true].flatMap { isOnlyIfAvailable in
					[false, true].map { isReversed in
						Loop(place: place, reader: .renamed, isOnlyIfAvailable: isOnlyIfAvailable, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed)
					}
				}
			}
		}

		var testDescription: String {
			"\(place), \(reader)\(isOnlyIfAvailable ? ", only if available" : "")\(reversesRoom ? ", Room reversed" : "")\(reversesDoor ? ", Door reversed" : "")\(reversesGuest ? ", LiveGuest reversed" : "")"
		}

		var modules: [ModuleFixture] {
			[feature, SafeDIToolSeamValueForwardedAnewTests.module("App", [guest, Loop.root], importing: ["Feature"])]
		}

		var feature: ModuleFixture {
			SafeDIToolSeamValueForwardedAnewTests.module("Feature", Loop.values + [room, door(isSeam: true)])
		}

		var room: String {
			SafeDIToolSeamValueForwardedAnewTests.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", place.declaration], isReversed: reversesRoom)
		}

		func door(isSeam: Bool) -> String {
			let type = reader == .renamed ? "AnyPass" : "Pass"
			return SafeDIToolSeamValueForwardedAnewTests.type("Door", isSeam: isSeam, [
				"@Instantiated public let roomBuilder: Instantiator<Room>",
				isOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let pass: \(type)?" : "@Received public let pass: \(type)",
			], isReversed: reversesDoor)
		}

		var guest: String {
			let pass = switch reader {
			case .received:
				isOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let pass: Pass?" : "@Received public let pass: Pass"
			case .renamed:
				"@Received(fulfilledByDependencyNamed: \"pass\", ofType: Pass.self, erasedToConcreteExistential: true\(isOnlyIfAvailable ? ", onlyIfAvailable: true" : "")) public let pass: AnyPass\(isOnlyIfAvailable ? "?" : "")"
			}
			return LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let door: Door", pass]).source(reversed: reversesGuest, isInOneModule: false, isSendable: true)
		}

		static let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable")

		static let values = [
			"public protocol Guest: AnyObject, Sendable {}",
			"""
			public final class AnyPass: @unchecked Sendable {
			    public init(_ value: Pass) {
			        self.value = value
			    }

			    public let value: Pass
			}
			""",
			SafeDIToolSeamValueForwardedAnewTests.type("Pass"),
		]
	}

	/// Whether the guests of two rounds of the loop hold the `pass` of their own round, and the second round's door
	/// `passOfDoor`, unless the door holds none. The builder `first` opens the first room, and `doorOfGuest` is a guest's door.
	private static func guestsOfTwoRounds(_ place: Loop.Place, first: String = "Root().roomBuilder", doorOfGuest: String = "door", passOfDoor: String? = "secondRoom.pass") -> DifferentialValueProbe {
		DifferentialValueProbe("""
		{ () -> [Bool] in
			let firstRoom = \(first).instantiate(Pass())
			let firstGuest = firstRoom.\(place.opening) as! LiveGuest
			let secondRoom = firstGuest.\(doorOfGuest).roomBuilder.instantiate(Pass())
			let secondGuest = secondRoom.\(place.opening) as! LiveGuest
			func instance(_ pass: Any) -> Pass? { (pass as? AnyPass)?.value ?? pass as? Pass }
			return [instance(firstGuest.pass) === firstRoom.pass, instance(secondGuest.pass) === secondRoom.pass\(passOfDoor.map { ", instance(secondGuest.\(doorOfGuest).pass) === \($0)" } ?? "")]
		}()
		""")
	}

	/// Whether the guests of three rooms hold the `pass` of their own: the room that the builder `first` opens, and twice the
	/// one that `next` opens from the `guest` before, in `round` 0 and 1.
	private static func guestsOfThreeRooms(first: String, next: String) -> DifferentialValueProbe {
		DifferentialValueProbe("""
		{ () -> [Bool] in
			var room = \(first).instantiate(Pass())
			return (0..<3).map { round in
				let guest = room.guest.instance as! LiveGuest
				let holdsItsOwn = guest.pass === room.pass
				room = \(next).instantiate(Pass())
				return holdsItsOwn
			}
		}()
		""")
	}

	private static let door = type("Door", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"])

	private static func roomWithLazyGuest(isReversed: Bool) -> String {
		type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed)
	}

	private static func fill(_ name: String, of place: String, _ declarations: [String], isReversed: Bool = false) -> String {
		LibraryAppType(name, .fulfilling(place), declarations).source(reversed: isReversed, isInOneModule: false, isSendable: true)
	}

	private static func root(_ declarations: [String], isReversed: Bool) -> String {
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", @unchecked Sendable")
	}

	private static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = [], isReversed: Bool = false) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", @unchecked Sendable")
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `modules` to generate and compile, and their build to construct the values that `probes` describe as the same
	/// modules do with no type of the library a seam.
	private static func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], probes: [DifferentialValueProbe], filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
