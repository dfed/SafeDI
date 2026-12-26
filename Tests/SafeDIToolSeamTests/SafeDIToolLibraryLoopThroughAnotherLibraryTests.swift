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
/// `Window` of a `Room`, which only the app builds, reads a `Lamp`. No level that the app hands `House` leads to the window of
/// the second round, so a `Room` hands on its own, unless the lamp in it is the one of the round before.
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

	@Test(arguments: Loop.handingLevelOn, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenNothingOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		let rounds = loop.lampOfEachWindow
		try await compareWithOneModule(loop, reversed: reversed, probe: rounds, splitProbe: rounds)
	}

	@Test(arguments: Loop.makingLampAnew, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNilFromTheSecondRoundOn_whenTypeOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		// The caller of `House` is never asked for these windows, as in SafeDI 2.4.6. The lamp of the first round would be wrong.
		try await compareWithOneModule(loop, reversed: reversed, probe: "[0, nil, nil, nil] as [Int?]", splitProbe: loop.lampOfEachWindow)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenTypeOnTheWayRoundMakesTheValueOfRequiredPlaceAnew(reversed: Bool) async {
		let modules = Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true).app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 13):2: error: SafeDI cannot hand every `Room` in `House`’s dependency tree what the caller of `House` builds for `window: any Window`: the tree builds `Room` again through another library type, and what is built for it there would be handed a value from before that, instead of the one built anew on the way. To fix this, declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenRequiredPlaceIsInFillOfLibraryTypeThatLoopBuildsBeside(reversed: Bool) async {
		// `Porch` fills the place of `Gate`, which each `Room` builds. The `Lamp` is the one that `Door` forwards.
		let modules = Loop(entry: .room, makerOfLamp: .door, isWindowRequired: true, isWindowInPorch: true).app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):17:2: error: SafeDI cannot hand every `Porch` in `House`’s dependency tree what the caller of `House` builds for `window: any Window`: the tree builds `Porch` again through another library type, and what is built for it there would be handed a value from before that, instead of the one built anew on the way. To fix this, declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Badge` takes a `tag` only if a caller has one, and beneath `House` each round of the loop hands it the one that `Screen` is
	/// forwarded. Nothing reads the initializer's, so no wrapper is bound for it: Swift warns of a constant nothing reads.
	@Test
	mutating func generate_bindsNoWrapperForInitializersParameter_whenEveryRoundOfTheLoopHandsAValueOfItsOwn() async throws {
		let app = LibraryOwnTreeApp(name: "parameter-nothing-reads", text: """
		// module: Screens package: Shop
		public protocol Hall: AnyObject, Sendable {}
		public protocol Side: AnyObject, Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(tag: String, hole: any Hall, other: SendableErasedInstantiator<(), any Side>) {
		        self.tag = tag
		        self.hole = hole
		        self.other = other
		    }
		    @Forwarded public let tag: String
		    @Instantiated(fulfilledByType: "Passage") public let hole: any Hall
		    @Instantiated(fulfilledByType: "Badge") public let other: SendableErasedInstantiator<(), any Side>
		}
		// module: Frames package: Shop
		import Screens
		@Instantiable(generateDependencyTree: true)
		public final class Frame: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }
		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}
		// module: Houses package: Shop
		import Screens
		import Frames
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    public init(passageBuilder: Instantiator<Passage>) {
		        self.passageBuilder = passageBuilder
		    }
		    @Instantiated public let passageBuilder: Instantiator<Passage>
		}
		@Instantiable
		public final class Passage: Instantiable, @unchecked Sendable, Hall {
		    public init(frame: Frame) {
		        self.frame = frame
		    }
		    @Instantiated public let frame: Frame
		}
		@Instantiable
		public final class Badge: Instantiable, @unchecked Sendable, Side {
		    public init(tag: String?) {
		        self.tag = tag
		    }
		    @Received(onlyIfAvailable: true) public let tag: String?
		}
		// module: App package: Shop
		import Screens
		import Frames
		import Houses
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(top: House) {
		        self.top = top
		    }
		    @Instantiated public let top: House
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Houses"]?.generatedFiles["Houses.swift"] == generatedFileHeader + """
		#if canImport(Frames)
		import Frames
		#endif
		#if canImport(Screens)
		import Screens
		#endif

		extension House {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag: @autoclosure @escaping @Sendable () -> String?) {
		        @inline(never) func __safeDI_passageBuilder() -> Passage {
		            let frame: Frame = __safeDI_frame()
		            return Passage(frame: frame)
		        }
		        @inline(never) func __safeDI_frame() -> Frame {
		            _ = Frame.__safeDI_Frame_757BB0C4A2780643.self // If this line does not compile, compile the code SafeDI generates for module Frames into Frames: under Bazel, add Frames’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Frame(__safeDI_badge_SideSendableBuilder: __safeDI_badge_SideSendableBuilder(), __safeDI_passage_HallBuilder: __safeDI_passage_HallBuilder())
		        }
		        @inline(never) func __safeDI_passage_HallBuilder() -> Frame.__safeDI_Passage_HallCarrier<any Hall> {
		            .init(screenBuilder: __safeDI_screenBuilder())
		        }
		        @inline(never) func __safeDI_screenBuilder() -> Screen.__safeDI_Passage_HallCarrier<any Hall> {
		            .init(hole: { values_tag in __safeDI_passageBuilder() })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_badge_SideSendableBuilder() -> Frame.__safeDI_Badge_SideSendableCarrier<any Side> {
		            .init(screenBuilder_Sendable: { values_tag in __safeDI_screenBuilder_Sendable(tag: values_tag) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_screenBuilder_Sendable(tag: String?) -> Screen.__safeDI_Badge_SideSendableCarrier<any Side> {
		            .init(other: { { _ in __safeDI_other(tag: tag) } })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_other(tag: String?) -> Badge {
		            Badge(tag: tag)
		        }
		        let passageBuilder = Instantiator<Passage>(__safeDI_passageBuilder)
		        self.init(passageBuilder: passageBuilder)
		    }
		}

		extension House {
		    public enum __safeDI_House_F62847E63896288C {}
		}
		""")
	}

	// MARK: Growth

	/// Each type on the way round is asked for what it binds, few values beside those the level holds, and nothing is asked twice.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypesAndLabels_whenWayRoundIsLong() async throws {
		var steps = [[Int]]()
		for lamps in [4, 8, 16] {
			var stepsOfLamps = [Int]()
			for cellars in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false, lamps: lamps, cellars: cellars).app.modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfLamps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfLamps)
		}
		#expect(steps == [[41, 61, 101], [45, 65, 105], [53, 73, 113]])
	}

	// MARK: Apps

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		/// The type that `House` builds, at which the loop begins.
		enum Entry: String {
			case room
			case passage
		}

		/// The type besides `House` that makes a `Lamp`.
		enum MakerOfLamp: String {
			case nobody
			case room
			case passage
			case cellar
			/// `Door` forwards one.
			case door
		}

		/// The loops in which each `Room`’s level can go to the next.
		static let handingLevelOn = [
			Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false),
			Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: true),
			Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .nobody, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: true),
			Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false, isWindowInPorch: true),
		]
		/// The loops in which the level holds the lamp of the round before.
		static let makingLampAnew = [
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false),
			Loop(entry: .room, makerOfLamp: .cellar, isWindowRequired: false),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: false),
		]

		let entry: Entry
		let makerOfLamp: MakerOfLamp
		let isWindowRequired: Bool
		/// How many values a `Room`’s window is handed, and how many types stand between `Passage` and `Room`.
		var lamps = 1
		var cellars: Int?
		/// Whether the window is one of `Porch`, which fills the place of `Gate`, a library type that each `Room` builds beside
		/// its `Door`.
		var isWindowInPorch = false

		var testDescription: String {
			"from \(entry.rawValue), lamp made by \(makerOfLamp.rawValue), window \(isWindowRequired ? "required" : "only if available")\(isWindowInPorch ? " in a type that fills another library's place" : "")"
		}

		/// Which lamp the window of each of the first four rounds reads, numbered in the order they are met.
		var lampOfEachWindow: String {
			let room = numberOfCellars == 0 ? "" : ".cellar0"
			let window = isWindowInPorch ? "(room.gateBuilder.instantiate().side as! Porch).window" : "room.window"
			return """
			{
				var room = Root().house.\(entry == .room ? "room" : "passage\(room).room")
				var lamps = [Lamp]()
				var numbers = [Int?]()
				for _ in 0..<4 {
					let lamp = \(isWindowRequired ? "Optional(\(window).lamp0)" : "\(window)?.lamp0")
					numbers.append(lamp.map { lamp in
						if !lamps.contains(where: { $0 === lamp }) { lamps.append(lamp) }
						return lamps.firstIndex { $0 === lamp }!
					})
					room = (room.doorBuilder.instantiate(\(makerOfLamp == .door ? "Lamp()" : "")).hall as! Passage)\(room).room
				}
				return numbers
			}()
			"""
		}

		var app: LibraryOwnTreeApp {
			let lampDeclarations = (0..<lamps).map { "@Instantiated public let lamp\($0): Lamp" }
			func made(by maker: MakerOfLamp) -> [String] {
				makerOfLamp == maker ? lampDeclarations : []
			}
			let window = isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
			let cellars = (0..<numberOfCellars).map { index in
				Self.type("Cellar\(index)", made(by: .cellar) + [index + 1 == numberOfCellars ? "@Instantiated public let room: Room" : "@Instantiated public let cellar\(index + 1): Cellar\(index + 1)"])
			}
			let text = """
			// module: Doors package: Shop
			public protocol Hall: AnyObject {}
			\(Self.type("Lamp", []))
			\(Self.type("Door", isLibraryType: true, (makerOfLamp == .door ? ["@Forwarded public let lamp0: Lamp"] : []) + ["@Instantiated public let hall: any Hall"]))
			\(isWindowInPorch ? "public protocol Side: AnyObject {}\n" + Self.type("Gate", isLibraryType: true, ["@Instantiated public let side: any Side"]) : "")
			// module: Houses package: Shop
			import Doors
			public protocol Window: AnyObject { \((0..<lamps).map { "var lamp\($0): Lamp { get }" }.joined(separator: "; ")) }
			\(Self.type("Passage", conformances: ", Hall", fulfilling: "Hall", made(by: .passage) + [numberOfCellars == 0 ? "@Instantiated public let room: Room" : "@Instantiated public let cellar0: Cellar0"]))
			\(Self.type("Room", made(by: .room) + ["@Instantiated public let doorBuilder: Instantiator<Door>", isWindowInPorch ? "@Instantiated public let gateBuilder: Instantiator<Gate>" : window]))
			\(isWindowInPorch ? Self.type("Porch", conformances: ", Side", fulfilling: "Side", [window]) : "")
			\(Self.type("House", isLibraryType: true, lampDeclarations + ["@Instantiated public let \(entry.rawValue): \(entry == .room ? "Room" : "Passage")"]))
			\(cellars.joined(separator: "\n"))
			// module: App package: Shop
			import Doors
			import Houses
			\(Self.type("Pane", conformances: ", Window", fulfilling: "Window", (0..<lamps).map { "@Received public let lamp\($0): Lamp" }))
			\(Self.type("Root", isRoot: true, ["@Instantiated public let house: House"]))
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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ loop: Loop, reversed: Bool, probe: String, splitProbe: String) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, splitProbe: splitProbe, filesToDelete: &files)
	}
}
