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

/// `Room`, in the tree of the library type `House`, builds a `Door`, a library type of another module, whose place `Passage`
/// of `House`’s module fills. `Passage` builds a `Room` again, with a `Cellar` between them where the app has one. The
/// `Window` of a `Room`, which only the app builds, may read a `Lamp`. No level that the app hands `House` leads to the window
/// of the second round, so a `Room` hands on its own. A window that reads a lamp made on the way round would be handed the one
/// of the first round.
struct SafeDIToolLibraryLoopThroughAnotherLibraryTests: ~Copyable {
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

	@Test(arguments: [
		Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: true),
		Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false, holderOfWindow: .nook),
		Loop(entry: .passage, makerOfLamp: .nobody, isWindowRequired: false),
		Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: false),
		Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenNothingOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	@Test(arguments: [
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, paneReads: .nothing),
		Loop(entry: .room, makerOfLamp: .cellar, isWindowRequired: true, paneReads: .nothing),
		Loop(entry: .room, makerOfLamp: .door, isWindowRequired: true, paneReads: .nothing),
		Loop(entry: .room, makerOfLamp: .doorItself, isWindowRequired: true, paneReads: .nothing),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, paneReads: .nothing, holderOfWindow: .attic),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsRequiredPlace_whenTheFillDoesNotReadTheValueThatTheWayRoundMakesAnew(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	/// The second `Room` is built under a label of its own, so the app fills its window apart from the first one’s, with the
	/// `Passage`’s lamp at hand.
	@Test(arguments: [
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, labelOfNextRoom: "chamber"),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false, ownerOfLamp: .nobody, paneReads: .lampIfAvailable, labelOfNextRoom: "chamber"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnValue_whenLaterRoundsAreBuiltUnderAnotherLabel(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	@Test(arguments: [
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false, ownerOfLamp: .root),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false, ownerOfLamp: .nobody, paneReads: .lampIfAvailable),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false, holderOfWindow: .nook),
		Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false, paneReads: .nothing, holderOfWindow: .attic),
		Loop(entry: .room, makerOfLamp: .cellar, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .door, isWindowRequired: false),
		Loop(entry: .room, makerOfLamp: .doorItself, isWindowRequired: false, ownerOfLamp: .root),
		Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: false),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNilFromTheSecondRoundOn_whenTypeOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		// The caller of `House` is never asked for these windows, as in SafeDI 2.4.6. The lamp of the first round would be wrong.
		try await compareWithOneModule(loop, reversed: reversed, expecting: [loop.windowsInOneModule[0], "nil", "nil", "nil"])
	}

	@Test(arguments: Loop.readingLampOfRequiredWindow, [false, true])
	mutating func generate_throwsUnfulfillable_whenFillOfRequiredPlaceReadsTheValueThatTheWayRoundMakesAnew(loop: Loop, reversed: Bool) async {
		let modules = loop.app.modules(reversed: reversed)
		let maker = loop.makerOfLamp == .passage ? "Passage" : "Door"
		// The loop comes back to the first of its types that `House` builds.
		let (label, type) = loop.entry == .room ? ("room", "Room") : ("passage", "Passage")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp0: \(loop.paneReads == .lampIfAvailable ? "Lamp?" : "Lamp")`, which `\(maker)` declares between where `House` instantiates `\(label): \(type)` and where `Door` instantiates it again. Inline, the `\(type)` built again receives `\(maker)`’s `lamp0`, but SafeDI hands the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(maker == "Passage" ? fixtures["Houses"]!["Houses.swift"] : fixtures["Doors"]!["Doors.swift"]):\((maker == "Passage" ? 6 : 10) + (reversed ? 1 : 0)):2: note: `\(maker)` declares `lamp0: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` passes the place of the library type `Attic` up to the app. The error names one of the two places where a `Room`
	/// that calls `Attic` is instantiated, the one that the tree of `House` reaches first.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenPlacePassedUpFromAnotherLibraryReadsTheValueThatTheWayRoundMakesAnew(reversed: Bool) async {
		let loop = Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, holderOfWindow: .attic)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp0: Lamp`, which `Passage` declares between where `\(reversed ? "House" : "Passage")` instantiates `room: Room` and where `Door` instantiates it again. Inline, the `Room` built again receives `Passage`’s `lamp0`, but SafeDI hands the builder for `Attic`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Doors` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 7 : 6):2: note: `Passage` declares `lamp0: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the errors of the two tests above advise.
	@Test(arguments: Loop.readingLampOfRequiredWindow + [Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, holderOfWindow: .attic)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnValue_whenTheModuleOfTheLibraryTypeFulfillsThePlace(loop: Loop, reversed: Bool) async throws {
		var loop = loop
		loop.isPaneBesideWindow = true
		try await compareWithOneModule(loop, reversed: reversed, expecting: loop.windowsInOneModule)
	}

	// MARK: Growth

	/// Each type on the way round is asked for each value it binds, and nothing is asked twice.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypesTimesLabels_whenWayRoundIsLong(isWindowRequired: Bool) async throws {
		var steps = [[Int]]()
		for lamps in [4, 8, 16] {
			var stepsOfLamps = [Int]()
			for cellars in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: isWindowRequired, lamps: lamps, cellars: cellars).app.modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfLamps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfLamps)
		}
		#expect(steps == (isWindowRequired ? [[122, 166, 254], [138, 182, 270], [170, 214, 302]] : [[67, 115, 211], [87, 151, 279], [127, 223, 415]]))
	}

	// MARK: Apps

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		/// The type that `House` builds, at which the loop begins.
		enum Entry: String {
			case room
			case passage
		}

		/// The type on the way round that makes a `Lamp`.
		enum MakerOfLamp: String {
			case nobody
			case room
			case passage
			case cellar
			/// `Door` forwards one.
			case door
			/// `Door` instantiates one beside its place.
			case doorItself
		}

		/// The type above the loop that makes a `Lamp`.
		enum OwnerOfLamp: String {
			case house
			case root
			case nobody
		}

		/// The type whose property the window is.
		enum HolderOfWindow: String {
			case room
			/// A type that each `Room` builds.
			case nook
			/// A library type of another module that each `Room` builds, whose place `House` passes up to the app.
			case attic
		}

		/// How the app’s fill of `Window` reads the lamp.
		enum PaneReads: String {
			case lamp
			case lampIfAvailable
			case nothing
		}

		/// The loops with a required window that reads a lamp made anew on the way round.
		static let readingLampOfRequiredWindow = [
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, ownerOfLamp: .root),
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true, ownerOfLamp: .nobody, paneReads: .lampIfAvailable),
			Loop(entry: .room, makerOfLamp: .doorItself, isWindowRequired: true),
			Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: true),
		]

		let entry: Entry
		let makerOfLamp: MakerOfLamp
		let isWindowRequired: Bool
		var ownerOfLamp = OwnerOfLamp.house
		var paneReads = PaneReads.lamp
		var labelOfNextRoom = "room"
		var holderOfWindow = HolderOfWindow.room
		/// Whether the module of `Window` fulfills it, not the app.
		var isPaneBesideWindow = false
		/// How many values a `Room`’s window is handed, and how many types stand between `Passage` and `Room`.
		var lamps = 1
		var cellars: Int?

		var testDescription: String {
			"from \(entry.rawValue), lamp made by \(ownerOfLamp.rawValue) and \(makerOfLamp.rawValue), window \(isWindowRequired ? "required" : "only if available") reads \(paneReads.rawValue), next room \(labelOfNextRoom)\(holderOfWindow == .room ? "" : ", in a \(holderOfWindow.rawValue)")"
		}

		/// What the windows of the first four rounds read in one module: each a lamp, numbered in the order they are met.
		var windowsInOneModule: [String] {
			let isMadeAnew = switch makerOfLamp {
			case .nobody: false
			case .room, .passage, .cellar, .door, .doorItself: true
			}
			// The first window stands beneath what `Room` makes, and beneath what `Passage` does where `House` builds one.
			let isMadeInFirstRound = makerOfLamp == .room || (makerOfLamp == .passage && entry == .passage)
			let hasFirstLamp = ownerOfLamp != .nobody || isMadeInFirstRound
			return (0..<4).map { round in
				if paneReads == .nothing || (!hasFirstLamp && (round == 0 || !isMadeAnew)) {
					"no lamp"
				} else {
					"lamp \(isMadeAnew ? round - (hasFirstLamp ? 0 : 1) : 0)"
				}
			}
		}

		/// What the window of each of the first four rounds reads, or `nil` where a round has none.
		var windows: String {
			let nextRoom = (numberOfCellars == 0 ? "" : ".cellar0") + ".\(labelOfNextRoom)"
			let lamp = paneReads == .nothing ? "nil as Lamp?" : "window.lamp0 as Lamp?"
			return """
			{
				var room = Root().house\(entry == .room ? ".room" : ".passage\(nextRoom)")
				var lamps = [Lamp]()
				var windows = [String]()
				for _ in 0..<4 {
					windows.append((room\(holderOfWindow == .room ? "" : ".\(holderOfWindow.rawValue)").window as (any Window)?).map { window in
						guard let lamp = \(lamp) else { return "no lamp" }
						if !lamps.contains(where: { $0 === lamp }) { lamps.append(lamp) }
						return "lamp \\(lamps.firstIndex { $0 === lamp }!)"
					} ?? "nil")
					room = (room.doorBuilder.instantiate(\(makerOfLamp == .door ? "Lamp()" : "")).hall as! Passage)\(nextRoom)
				}
				return windows
			}()
			"""
		}

		var app: LibraryOwnTreeApp {
			let lampDeclarations = (0..<lamps).map { "@Instantiated public let lamp\($0): Lamp" }
			func made(by maker: MakerOfLamp) -> [String] {
				makerOfLamp == maker ? lampDeclarations : []
			}
			let window = isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
			let nextRoom = "@Instantiated public let \(labelOfNextRoom): Room"
			let cellars = (0..<numberOfCellars).map { index in
				Self.type("Cellar\(index)", made(by: .cellar) + [index + 1 == numberOfCellars ? nextRoom : "@Instantiated public let cellar\(index + 1): Cellar\(index + 1)"])
			}
			let (requirements, reads) = switch paneReads {
			case .lamp:
				((0..<lamps).map { "var lamp\($0): Lamp { get }" }, (0..<lamps).map { "@Received public let lamp\($0): Lamp" })
			case .lampIfAvailable:
				((0..<lamps).map { "var lamp\($0): Lamp? { get }" }, (0..<lamps).map { "@Received(onlyIfAvailable: true) public let lamp\($0): Lamp?" })
			case .nothing:
				([String](), [String]())
			}
			let pane = Self.type("Pane", conformances: ", Window", fulfilling: "Window", reads)
			let windowDeclarations = "public protocol Window: AnyObject { \(requirements.joined(separator: "; ")) }" + (isPaneBesideWindow ? "\n\(pane)" : "")
			let propertyOfRoom = switch holderOfWindow {
			case .room: window
			case .nook: "@Instantiated public let nook: Nook"
			case .attic: "@Instantiated public let attic: Attic"
			}
			let text = """
			// module: Doors package: Shop
			public protocol Hall: AnyObject {}
			\(Self.type("Lamp", []))
			\(Self.type("Door", isLibraryType: true, (makerOfLamp == .door ? ["@Forwarded public let lamp0: Lamp"] : []) + made(by: .doorItself) + ["@Instantiated public let hall: any Hall"]))
			\(holderOfWindow == .attic ? "\(windowDeclarations)\n\(Self.type("Attic", isLibraryType: true, [window]))" : "")
			// module: Houses package: Shop
			import Doors
			\(holderOfWindow == .attic ? "" : windowDeclarations)
			\(Self.type("Passage", conformances: ", Hall", fulfilling: "Hall", made(by: .passage) + [numberOfCellars == 0 ? nextRoom : "@Instantiated public let cellar0: Cellar0"]))
			\(holderOfWindow == .nook ? Self.type("Nook", [window]) : "")
			\(Self.type("Room", made(by: .room) + ["@Instantiated public let doorBuilder: Instantiator<Door>", propertyOfRoom]))
			\(Self.type("House", isLibraryType: true, (ownerOfLamp == .house ? lampDeclarations : []) + ["@Instantiated public let \(entry.rawValue): \(entry == .room ? "Room" : "Passage")"]))
			\(cellars.joined(separator: "\n"))
			// module: App package: Shop
			import Doors
			import Houses
			\(isPaneBesideWindow ? "" : pane)
			\(Self.type("Root", isRoot: true, (ownerOfLamp == .root ? lampDeclarations : []) + ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-through-another-library", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var numberOfCellars: Int {
			cellars ?? (makerOfLamp == .cellar ? 1 : 0)
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformances: String = "", fulfilling type: String? = nil, _ declarations: [String]) -> String {
			let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [\($0).self]"] } ?? [])
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformances) {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `loop`’s app in its three modules and in one. The windows have to be `windows` in the first and
	/// `loop.windowsInOneModule` in the second.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ loop: Loop, reversed: Bool, expecting windows: [String]) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "{ let windows = \(loop.windows); return windows == \(loop.windowsInOneModule) ? \(windows) : windows }()",
			splitProbe: loop.windows,
			filesToDelete: &files,
		)
	}
}
