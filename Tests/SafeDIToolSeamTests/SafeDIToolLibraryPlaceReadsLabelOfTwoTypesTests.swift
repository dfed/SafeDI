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

/// `House`, a library type, binds `item` to a `Fan` above a window of `Room`, another library type. The app’s `Pane` fills that
/// window and reads `item` as a `Lamp?`, only if available. A `Fan` was never going to be that `item`, so what matters is
/// whether a `Lamp` is in reach, not that the window’s library type can’t hand on `item`.
struct SafeDIToolLibraryPlaceReadsLabelOfTwoTypesTests: ~Copyable {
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

	/// One module builds every window, with `item` empty.
	@Test(arguments: Libraries.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWindowWithoutItem_whenOnlyAnotherTypeIsBoundToItsLabel(libraries: Libraries, reversed: Bool) async throws {
		let app = libraries.app(makerOfLamp: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// `House` builds the window’s own builder under the label by which `Pane` asks for a builder of lamps, so that builder is
	/// what the library’s tree is building where it calls it. It gives no lamps, and `Pane` gets none, as in one module.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWindowWithoutBuilder_whenBuilderOfTheWindowItselfHasItsLabel(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let app = LibraryOwnTreeApp(name: "builder-of-two-types", text: """
		// module: Shapes package: shop
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		// module: Houses package: shop
		import Shapes
		\(type.type("House", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Pane\") let itemBuilder: ErasedInstantiator<(), any Window>"]))
		// module: Streets package: shop
		import Shapes
		import Houses
		\(type.type("Street", isLibraryType: true, ["@Instantiated let house: House"]))
		// module: App package: shop
		import Shapes
		import Houses
		import Streets
		\(type.type("Pane", conformance: "Window", ["@Received(onlyIfAvailable: true) let itemBuilder: Instantiator<Lamp>?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// The `Fan` of `House` hides the `Lamp` from `Pane`, which one module refuses with the same words.
	@Test(arguments: MakerOfLamp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenError_whenTypeAboveMakesValueOfTheTypeThatPaneReads(makerOfLamp: MakerOfLamp, reversed: Bool) async throws {
		for libraries in [Libraries.window, .windowsInLoop] {
			let app = libraries.app(makerOfLamp: makerOfLamp)
			// The error names the first way to a `Pane`, in the order the types declare what they build.
			let wayToPane = libraries == .windowsInLoop && reversed ? "any Den -> SendableInstantiator<Nook> -> Pane" : "any Den -> Pane"
			for modules in [app.modules(reversed: reversed), app.oneModule(reversed: reversed)] {
				var files = [URL]()
				defer { filesToDelete += files }
				let error = await #expect(throws: SafeDIToolMultiModuleTestError.self) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				let messages = try "\(#require(error).underlyingError)".split(separator: "\n").map { line in
					["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
				}
				#expect(messages == [
					"error: @Received property `item: Lamp?` is hidden in chain: Root -> Street -> any Home -> \(wayToPane). `House` declares `item: Fan` with the same label, so the types below `House` receive `item: Fan` instead. Give `item: Fan` on `House` a different label to fix.",
					"note: `item: Fan` is declared here",
				])
			}
		}
	}

	/// `Region` opens the room in `Town`, whose `House` hands its own lamp on, and in `Yard`, whose fan nothing hands on. The
	/// pane in the town’s room gets the lamp and the one in the yard’s room gets none, whichever `Region` lists first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheItemOfItsOwnWay_whenOneWayHandsItOnAndAnotherBindsAnotherType(reversed: Bool) async throws {
		let app = Self.app(openingRoomIn: "Yard", of: ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let item: Fan"])
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// `Yard` makes a lamp that nothing hands on, beneath a fan of `Loft` or a lamp that `Loft` hands on. The pane in the yard’s room
	/// would silently get `nil`, or the loft’s lamp in place of the yard’s, whichever `Region` lists first.
	@Test(arguments: ["Fan", "Lamp"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorNamingItemThatNothingHandsOn_whenAnotherTypeHasItsLabelAboveIt(typeOfItemAbove: String, reversed: Bool) async throws {
		let app = Self.app(
			openingRoomIn: "Loft", of: ["@Instantiated let yardBuilder: Instantiator<Yard>", "@Instantiated let item: \(typeOfItemAbove)"],
			besides: SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Yard", ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let item: Lamp"]),
		)
		try await expectErrorNamingItemOfYard(in: app, reversed: reversed)
	}

	/// `Region` opens the room in `Shed`, beneath a lamp that `Loft` hands on, and in `Yard`, whose lamp nothing hands on. The pane in
	/// the yard’s room would silently get `nil`, so the loft’s lamp must not stand for both, whichever `Region` lists first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorNamingItemThatNothingHandsOn_whenAnotherWayHandsItOn(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let app = Self.app(
			openingRoomIn: "Loft", of: ["@Instantiated let item: Lamp", "@Instantiated let shedBuilder: Instantiator<Shed>"],
			andIn: "Yard",
			besides: """
			\(type.type("Shed", ["@Instantiated let room: LazilyInstantiated<Room>"]))
			\(type.type("Yard", ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let item: Lamp"]))
			""",
		)
		try await expectErrorNamingItemOfYard(in: app, reversed: reversed)
	}

	/// `Street` hands on neither value. The `Lamp` that `Pane` reads in one module is `House`’s, though `Block`, further out,
	/// binds the label too, to a builder that gives no `Lamp`: the place must not take that builder for all there is and hand
	/// `Pane` `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorNamingFittingValue_whenTypeAboveItsMakerBindsLabelToAnotherType(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let text = """
		// module: Shapes package: shop
		public protocol Home: AnyObject, Sendable {}
		public protocol Den: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		// module: Plans package: shop
		import Shapes
		\(type.type("Block", isLibraryType: true, ["@Instantiated let item: Instantiator<Lamp>", "@Instantiated let home: any Home"]))
		// module: Houses package: shop
		import Shapes
		\(type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", ["@Instantiated let den: any Den", "@Instantiated let item: Lamp"]))
		// module: Rooms package: shop
		import Shapes
		\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated let hall: SendableInstantiator<Hall>"]))
		\(type.type("Hall", ["@Instantiated let window: any Window"]))
		// module: Streets package: shop
		import Shapes
		import Plans
		import Houses
		import Rooms
		\(type.type("Street", isLibraryType: true, ["@Instantiated let block: Block"]))
		// module: App package: shop
		import Shapes
		import Plans
		import Houses
		import Rooms
		import Streets
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let item: Lamp?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
		"""
		let app = LibraryOwnTreeApp(name: "label-bound-twice", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		let error = await #expect(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		let message = try "\(#require(error).underlyingError)"
		#expect(try message[#require(message.range(of: "error: ")).lowerBound...].components(separatedBy: "\n").first == "error: `Pane` receives `item: Lamp?`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Hall`’s `window: any Window` (`window` of `windowSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `item` outside `Street` and declare `@Received let item: Lamp` on `Street`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.")
	}

	/// `House` binds `item` to a `Lamp`, and `Room`, which each round makes anew, to a `Rug`. Where the round has just begun, the
	/// `Lamp` is nearest to the place in `Passage`, and in each later one a `Rug`, so the app’s type can only ask for one of the
	/// two if available.
	@Test(arguments: ["Rug?", "LazilyInstantiated<Lamp>?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfOneModule_whenLoopBindsOneLabelForTwoTypes(readAs form: String, reversed: Bool) async throws {
		func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: conformance, declarations)
		}
		let text = """
		// module: Houses package: shop
		public protocol Window: Sendable {}
		\(type("Lamp", []))
		\(type("Rug", []))
		\(type("Passage", ["@Instantiated let room: Instantiator<Room>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
		\(type("Room", ["@Instantiated let hall: Hall", "@Instantiated let item: Rug"]))
		\(type("Hall", ["@Instantiated let passage: Passage"]))
		\(type("House", isLibraryType: true, ["@Instantiated let passage: Passage", "@Instantiated let item: Lamp", "@Instantiated let hall: Hall"]))
		// module: App package: shop
		import Houses
		\(type("Pane", conformance: "Window", ["@Received(onlyIfAvailable: true) let item: \(form)"]))
		\(type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""
		let app = LibraryOwnTreeApp(name: "one-label-for-two-types", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// Three library types, each in a module of its own, open one another without an end. The first binds `third` to a value and
	/// the second to a builder, so the window’s place is told of `third` twice. SafeDI works such types out in turn, in the
	/// order of their names, until none tells anything new.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLoopOfThreeModules_whateverItsTypesAreNamed(reversed: Bool) async throws {
		let orders = [["A", "B", "C"], ["A", "C", "B"], ["B", "A", "C"], ["B", "C", "A"], ["C", "A", "B"], ["C", "B", "A"]]
		var refused = [String]()
		for screens in orders {
			for openings in orders {
				let app = Self.loopOfThreeModules(screens: screens, openings: openings)
				var files = [URL]()
				defer { filesToDelete += files }
				do {
					_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				} catch {
					refused.append("\(screens.joined()) \(openings.joined()): \(error)")
				}
			}
		}
		#expect(refused == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLoopOfThreeModulesTheValuesOfOneModule_whenOneLabelIsValueAndBuilder(reversed: Bool) async throws {
		let app = Self.loopOfThreeModules(screens: ["C", "B", "A"], openings: ["A", "B", "C"])
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// The same three library types. The app fills the window’s place, in one case with a type that reads `third` of the screen
	/// that holds it, so every round of the loop hands the builder of the window on.
	@Test(arguments: [(isThirdReadByPane: false, reversed: false), (isThirdReadByPane: false, reversed: true), (isThirdReadByPane: true, reversed: true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLoopOfThreeModulesItsWindows_whenOneLabelIsValueAndBuilder(app parameters: (isThirdReadByPane: Bool, reversed: Bool)) async throws {
		let app = Self.loopOfThreeModules(
			screens: ["C", "B", "A"],
			openings: ["A", "B", "C"],
			pane: parameters.isThirdReadByPane ? ["@Received(onlyIfAvailable: true) let third: ErasedInstantiator<(), any COpening>?"] : [],
		)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: parameters.reversed),
			oneModule: app.oneModule(reversed: parameters.reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	// MARK: Libraries

	/// - Parameter screens: What the names of the three library types begin with, in the order of their modules.
	/// - Parameter openings: What the names of the protocols they fulfill begin with.
	/// - Parameter pane: What the app’s type that fills the window’s place declares; without it the place stays open.
	private static func loopOfThreeModules(screens: [String], openings: [String], pane: [String]? = nil) -> LibraryOwnTreeApp {
		func screen(_ index: Int, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type("\(screens[index])Screen", isLibraryType: true, conformance: "\(openings[index])Opening", fulfilling: "\(openings[index])Opening", declarations)
		}
		func builder(_ label: String, of index: Int) -> String {
			"@Instantiated(fulfilledByType: \"\(screens[index])Screen\") let \(label): ErasedInstantiator<(), any \(openings[index])Opening>"
		}
		return LibraryOwnTreeApp(name: "three-modules-\((screens + openings).joined())", text: """
		// module: Shapes package: shop
		public protocol AOpening: AnyObject, Sendable {}
		public protocol BOpening: AnyObject, Sendable {}
		public protocol COpening: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		// module: Feature1 package: shop
		import Shapes
		\(screen(0, [builder("second", of: 1), "@Instantiated let third: any \(openings[2])Opening"]))
		// module: Feature2 package: shop
		import Shapes
		import Feature1
		\(screen(1, ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", builder("third", of: 2)]))
		// module: Feature3 package: shop
		import Shapes
		import Feature1
		import Feature2
		\(screen(2, [builder("first", of: 0)]))
		// module: App package: shop
		import Shapes
		import Feature1
		import Feature2
		import Feature3
		\(pane.map { SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Pane", conformance: "Window", fulfilling: "Window", $0) } ?? "")
		\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, [builder("first", of: 0)]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	enum MakerOfLamp: String, CaseIterable {
		case root = "Root"
		case street = "Street"
	}

	enum Libraries: String, CaseIterable, CustomTestStringConvertible {
		/// `Room` holds the window alone.
		case window
		/// `Room` opens a loop of `Hall` and `Nook`, each of which holds a window of its own.
		case windowsInLoop
		/// `House` itself opens the loop, so the place knows the `Fan` as a value that a level leaves out.
		case loopOfHouse
		/// `House` opens a loop whose windows stand behind a `Sendable` builder, so the place can't read the `Fan` made outside it.
		case sendableLoopOfHouse

		var testDescription: String {
			rawValue
		}

		func app(makerOfLamp: MakerOfLamp?) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			let loop = [
				type.type("Hall", ["@Instantiated let next: SendableInstantiator<Nook>", window]),
				type.type("Nook", ["@Instantiated let next: SendableInstantiator<Hall>", window]),
			].joined(separator: "\n")
			let openings = ["@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let nook: SendableInstantiator<Nook>"]
			let house = "@Instantiated let item: Fan"
			let lamp = "@Instantiated let item: Lamp"
			let houses = switch self {
			case .window, .windowsInLoop:
				type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", [house, "@Instantiated let den: any Den"])
			case .loopOfHouse:
				type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", [house] + openings) + "\n" + loop
			case .sendableLoopOfHouse:
				[
					type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", [house, "@Instantiated let next: Instantiator<Hall>"]),
					type.type("Hall", ["@Instantiated let next: SendableInstantiator<Nook>", window]),
					type.type("Nook", ["@Instantiated let next: Instantiator<Hall>", window]),
				].joined(separator: "\n")
			}
			let rooms = switch self {
			case .window, .loopOfHouse, .sendableLoopOfHouse:
				type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", [window])
			case .windowsInLoop:
				type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", [window] + openings) + "\n" + loop
			}
			let text = """
			// module: Shapes package: shop
			public protocol Home: AnyObject, Sendable {}
			public protocol Den: AnyObject, Sendable {}
			public protocol Window: AnyObject, Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Fan", []))
			// module: Houses package: shop
			import Shapes
			\(houses)
			// module: Rooms package: shop
			import Shapes
			\(rooms)
			// module: Streets package: shop
			import Shapes
			\(type.type("Street", isLibraryType: true, (makerOfLamp == .street ? [lamp] : []) + ["@Instantiated let home: any Home"]))
			// module: App package: shop
			import Shapes
			import Houses
			import Rooms
			import Streets
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let item: Lamp?"]))
			\(type.type("Root", isRoot: true, (makerOfLamp == .root ? [lamp] : []) + ["@Instantiated let street: Street"]))
			"""
			return LibraryOwnTreeApp(name: "label-of-two-types-\(rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects the error for a lamp that `Yard` makes and nothing hands to the app’s `Pane`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectErrorNamingItemOfYard(in app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let error = await #expect(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		let messages = try "\(#require(error).underlyingError)".split(separator: "\n").map { line in
			["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
		}
		#expect(messages == [
			"error: `Pane` receives `item: Lamp?`, which `Yard` builds above `Region`’s call of `Room`, but `Region` passes the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let item: Lamp?` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Regions` or a module it lists among its SafeDI dependencies, so `Region` fills the builder itself.",
			"note: `Yard` declares `item: Lamp` here.",
		])
	}

	/// `Region`, a library type, opens the room in `Town`, whose `House` hands its lamp on, in the type `opener`, and in `otherOpener`.
	private static func app(openingRoomIn opener: String, of declarations: [String], andIn otherOpener: String? = nil, besides otherType: String = "") -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(name: "item-on-two-ways-\(opener)", text: """
		// module: Shapes package: shop
		public protocol Den: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		public protocol Wall: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Fan", []))
		\(type.type("House", isLibraryType: true, ["@Instantiated let den: any Den", "@Instantiated let item: Lamp"]))
		\(type.type("Hall", isLibraryType: true, ["@Instantiated let wall: any Wall"]))
		// module: Rooms package: shop
		import Shapes
		\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated let window: any Window"]))
		// module: Towns package: shop
		import Shapes
		import Rooms
		\(type.type("Town", isLibraryType: true, ["@Instantiated let house: House", "@Instantiated let hallBuilder: SendableInstantiator<Hall>"]))
		// module: Regions package: shop
		import Shapes
		import Rooms
		import Towns
		\(otherType)
		\(type.type(opener, declarations))
		\(type.type("Region", isLibraryType: true, ["@Instantiated let townBuilder: SendableInstantiator<Town>", "@Instantiated let openerBuilder: Instantiator<\(opener)>"] + (otherOpener.map { ["@Instantiated let otherOpenerBuilder: Instantiator<\($0)>"] } ?? [])))
		// module: App package: shop
		import Shapes
		import Rooms
		import Towns
		import Regions
		\(type.type("Pane", conformance: "Wall", fulfilling: "Wall", ["@Received(onlyIfAvailable: true) let item: Lamp?"]))
		\(type.type("View", conformance: "Window", fulfilling: "Window", ["@Instantiated let hallBuilder: SendableInstantiator<Hall>"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let region: Region"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
