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

/// The library type `House` holds `doorBuilder`, a builder of `Door`, a library type of another module, whose place
/// `Passage` of `House`’s module fills. `Passage` receives `doorBuilder`, which closes a loop of builders, and leaves its
/// `window` to the app, whose `Pane` receives `doorBuilder` too. `Door` has no level among `House`’s own, so `Passage`’s
/// hands the builder on.
struct SafeDIToolLibraryLoopBuilderInsideFillTests: ~Copyable {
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

	@Test(arguments: Loop.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheLoopsBuilder_whenFillOfTheLibraryItBuildsReceivesIt(loop: Loop, reversed: Bool) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: loop.doorBuildersRead,
			filesToDelete: &files,
		)
	}

	/// A mock of `Street` builds the public mock of `House`, whose `window` the app’s `Pane` fills.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheLoopsBuilder_whenPublicMockOfTheLibraryIsBuilt(reversed: Bool) async throws {
		let app = Loop(hasPublicMocks: true).app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "public-mock-of-the-loop",
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: Loop(hasPublicMocks: true).doorBuildersRead,
			filesToDelete: &files,
		)
	}

	/// `Cellar` makes a `Key` of its own and opens `Door` again, which hands the key on to what fills its place: the window of
	/// each round reads the key of its own round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillItsOwnRoundsValue_whenTypeOnTheWayRoundForwardsAnother(reversed: Bool) async throws {
		let view = "public var view: (any Window)? { window }"
		let app = LibraryOwnTreeApp(name: "value-round-the-loop", text: """
		// module: Doors package: Shop
		public protocol Window: AnyObject {}
		public protocol Hall: AnyObject { var view: (any Window)? { get } }
		\(Loop.type("Key", []))
		\(Loop.type("Door", arguments: ["generateDependencyTree: true"], ["@Received public let key: Key", "@Instantiated public let hall: any Hall"]))
		// module: Houses package: Shop
		import Doors
		\(Loop.type("Passage", conformances: ", Hall", arguments: ["fulfillingAdditionalTypes: [Hall.self]"], ["@Received public let key: Key", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", "@Instantiated public let cellarBuilder: Instantiator<Cellar>"], body: view))
		\(Loop.type("Cellar", ["@Forwarded public let key: Key", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
		\(Loop.type("House", arguments: ["generateDependencyTree: true"], ["@Instantiated public let key: Key", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
		// module: App package: Shop
		import Doors
		import Houses
		\(Loop.type("Pane", conformances: ", Window", arguments: ["fulfillingAdditionalTypes: [Window.self]"], ["@Received public let key: Key"]))
		\(Loop.type("Root", arguments: ["isRoot: true"], ["@Instantiated public let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: """
			{
				let house = Root().house
				var key = house.key
				var door = house.doorBuilder.instantiate()
				var readsOwnKey = [Bool]()
				for _ in 0..<4 {
					let passage = door.hall as! Passage
					readsOwnKey.append((passage.window as! Pane).key === key)
					key = Key()
					door = passage.cellarBuilder.instantiate(key).doorBuilder.instantiate()
				}
				return readsOwnKey
			}()
			""",
			filesToDelete: &files,
		)
	}

	/// `Passage`’s level holds the builder, which `Passage`’s function hands to it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesBuilderOfTheLoopIntoLevelOfTheFill_whenLibraryTypeOfAnotherModuleIsBuiltAgain() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Loop().app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Houses"]?.generatedFiles["Houses.swift"] == generatedFileHeader + """
		#if canImport(Doors)
		import Doors
		#endif

		extension House {
		    nonisolated public enum SafeDIScope_WindowOptional {
		        nonisolated public struct doorBuilder_hallBuilder_Values {}

		        nonisolated public enum Passage_Scope {
		            nonisolated public struct window_Values {
		                public let doorBuilder: Instantiator<Door>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let window: (window_Values) -> __safeDI_Built

		                public init(window: @escaping (window_Values) -> __safeDI_Built) {
		                    self.window = window
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let doorBuilder_hallBuilder: (doorBuilder_hallBuilder_Values) -> Door.__safeDI_HallCarrier<SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(doorBuilder_hallBuilder: @escaping (doorBuilder_hallBuilder_Values) -> Door.__safeDI_HallCarrier<SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.doorBuilder_hallBuilder = doorBuilder_hallBuilder
		            }
		        }
		    }

		    // SafeDI counts `Window` as `public`: no module it reads declares it narrower. If `Window` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowOptionalBuilder: SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?>) {
		        @inline(never) func __safeDI_hallBuilder(doorBuilder: Instantiator<Door>, up: Door.__safeDI_HallCarrier<SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<(any Window)?>>) -> Door.__safeDI_HallCarrier<any Hall> {
		            .init(hall: { __safeDI_hall(doorBuilder: doorBuilder, up: up.hall()) })
		        }
		        @inline(never) func __safeDI_hall(doorBuilder: Instantiator<Door>, up: SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<(any Window)?>) -> Passage {
		            let window: (any Window)? = up.window(SafeDIScope_WindowOptional.Passage_Scope.window_Values(doorBuilder: doorBuilder))
		            return Passage(doorBuilder: doorBuilder, window: window)
		        }
		        @inline(never) func __safeDI_doorBuilder(doorBuilder: Instantiator<Door>, up: Door.__safeDI_HallCarrier<SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<(any Window)?>>) -> Door {
		            _ = Door.__safeDI_Door_0613EF5960FBC423.self // If this line does not compile, compile the code SafeDI generates for module Doors into Doors: under Bazel, add Doors’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Door(__safeDI_hallBuilder: __safeDI_hallBuilder(doorBuilder: doorBuilder, up: up))
		        }
		        @inline(never) func __safeDI_make_doorBuilder() -> Instantiator<Door> {
		            Instantiator<Door> {
		                __safeDI_doorBuilder(doorBuilder: __safeDI_make_doorBuilder(), up: __safeDI_windowOptionalBuilder.doorBuilder_hallBuilder(SafeDIScope_WindowOptional.doorBuilder_hallBuilder_Values()))
		            }
		        }
		        let doorBuilder = __safeDI_make_doorBuilder()
		        self.init(doorBuilder: doorBuilder)
		    }
		}

		extension House {
		    public enum __safeDI_House_708E073D327E24DC {}
		}
		""")
	}

	/// `House` holds many builders of `Door`, whose place the library type `Passage` fills, with many places of its own.
	/// The tree has a call for each builder with all of its fills, and each walk of it reads each of those once, so the steps
	/// grow as the builders times the places, no faster.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFillsOfEachCallOnce_whenManyBuildersOfTheLoopLeadToOneLibraryType(passageHasOwnModule: Bool) async throws {
		var stepsByDoors = [[Int]]()
		for doors in [2, 4, 8] {
			var steps = [Int]()
			for floors in [2, 4, 8] {
				let work = GenerationWorkTotals()
				let modules = Self.house(doors: doors, floors: floors, passageHasOwnModule: passageHasOwnModule).modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
				steps.append(work.recorded.reduce(0) { $1.step == .walkingTreeForBuilders ? $0 + $1.elementCount : $0 })
			}
			stepsByDoors.append(steps)
		}
		#expect(stepsByDoors == (passageHasOwnModule
				? [[160, 228, 364], [240, 324, 492], [400, 516, 748]]
				: [[158, 262, 470], [266, 458, 842], [482, 850, 1_586]]))
	}

	// MARK: Apps

	private static func house(doors: Int, floors: Int, passageHasOwnModule: Bool) -> LibraryOwnTreeApp {
		let builders = (0..<doors).map { "public let door\($0)Builder: Instantiator<Door>" }
		let text = """
		// module: Doors package: Shop
		public protocol Window: AnyObject {}
		public protocol Hall: AnyObject {}
		\((0..<floors).map { "public protocol Floor\($0): AnyObject {}" }.joined(separator: "\n"))
		\(Loop.type("Door", arguments: ["generateDependencyTree: true"], ["@Instantiated public let hall: any Hall"]))
		\(passageHasOwnModule ? "// module: Passages package: Shop\nimport Doors" : "")
		\(Loop.type("Passage", conformances: ", Hall", arguments: ["generateDependencyTree: true", "fulfillingAdditionalTypes: [Hall.self]"], (0..<floors).map { "@Instantiated public let floor\($0): any Floor\($0)" }))
		// module: Houses package: Shop
		import Doors
		\(passageHasOwnModule ? "import Passages" : "")
		\((0..<floors).map { Loop.type("Carpet\($0)", conformances: ", Floor\($0)", arguments: ["fulfillingAdditionalTypes: [Floor\($0).self]"], builders.map { "@Received \($0)" } + ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]) }.joined(separator: "\n"))
		\(Loop.type("House", arguments: ["generateDependencyTree: true"], builders.map { "@Instantiated \($0)" }))
		"""
		return LibraryOwnTreeApp(name: "many-builders-of-one-loop", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		static let all = [
			Loop(),
			Loop(isRequiredByPane: true),
			Loop(isRequiredByPassage: false),
			Loop(builder: "SendableInstantiator"),
			Loop(forwardsLamp: true),
			Loop(hasCellar: true),
			Loop(passageIsLibraryType: true),
			Loop(passageIsLibraryType: true, passageHasOwnModule: true),
			Loop(isRequiredByPane: true, forwardsLamp: true, hasCellar: true, passageIsLibraryType: true),
			Loop(isRequiredByPane: true, forwardsLamp: true, hasCellar: true, passageIsLibraryType: true, passageHasOwnModule: true),
		]

		/// Whether `Pane` requires the builder, or receives it only if available.
		var isRequiredByPane = false
		/// Whether what holds the place requires the builder, or receives it only if available.
		var isRequiredByPassage = true
		var builder = "Instantiator"
		/// Whether `Door` forwards a `Lamp`, which `Pane` reads.
		var forwardsLamp = false
		/// Whether a type stands between the type that receives the builder and the place.
		var hasCellar = false
		/// Whether `Passage` is a library type too, whose own place the type that receives the builder fills.
		var passageIsLibraryType = false
		/// Whether that library type stands in a module of its own, so that `House`’s tree and not `Door`’s fills the place with it.
		var passageHasOwnModule = false
		/// Whether the app builds the library type in a mock, with the public mock of its module.
		var hasPublicMocks = false

		var testDescription: String {
			([
				"\(isRequiredByPane ? "required" : "only if available") by Pane",
				"\(isRequiredByPassage ? "required" : "only if available") inside the fill",
				builder,
				forwardsLamp ? "Door forwards a lamp" : nil,
				hasCellar ? "place in a type beneath" : nil,
				passageIsLibraryType ? "Passage is a library type\(passageHasOwnModule ? " of its own module" : "")" : nil,
			] as [String?]).compactMap(\.self).joined(separator: ", ")
		}

		/// For each of the first four doors, each built with the builder that the window of the one before reads, whether its
		/// window has a builder and reads the door’s own lamp.
		var doorBuildersRead: String {
			let lamp = forwardsLamp ? "Lamp()" : ""
			return """
			{
				var door = \(hasPublicMocks ? "Street.mock()" : "Root()").house.doorBuilder.instantiate(\(lamp))
				var reads = [String]()
				for _ in 0..<4 {
					let pane = door.hall.view as! Pane
					reads.append(\(forwardsLamp ? #"pane.lamp === door.lamp ? "own lamp" : "another lamp""# : #""no lamp""#))
					guard let doorBuilder = Optional(pane.doorBuilder) as? \(builder)<Door> else { return reads + ["no builder"] }
					door = doorBuilder.instantiate(\(lamp))
				}
				return reads
			}()
			"""
		}

		var app: LibraryOwnTreeApp {
			let place = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
			let received = isRequiredByPassage ? "@Received public let doorBuilder: \(builder)<Door>" : "@Received(onlyIfAvailable: true) public let doorBuilder: \(builder)<Door>?"
			let view = "public var view: (any Window)? { \(hasCellar ? "cellar.window" : "window") }"
			let holder = [received, hasCellar ? "@Instantiated public let cellar: Cellar" : place]
			let publicMock = hasPublicMocks ? ["generateMock: .public"] : []
			let passage = passageIsLibraryType
				? """
				\(passageHasOwnModule ? "// module: Passages package: Shop\nimport Doors\n" : "")\(Self.type("Passage", conformances: ", Hall", arguments: ["generateDependencyTree: true", "fulfillingAdditionalTypes: [Hall.self]"], ["@Instantiated public let floor: any Floor"], body: "public var view: (any Window)? { floor.view }"))
				// module: Houses package: Shop
				import Doors
				\(passageHasOwnModule ? "import Passages" : "")
				\(Self.type("Carpet", conformances: ", Floor", arguments: ["fulfillingAdditionalTypes: [Floor.self]"], holder, body: view))
				"""
				: """
				// module: Houses package: Shop
				import Doors
				\(Self.type("Passage", conformances: ", Hall", arguments: ["fulfillingAdditionalTypes: [Hall.self]"] + publicMock, holder, body: view))
				"""
			let text = """
			// module: Doors package: Shop
			public protocol Window: AnyObject {}
			public protocol Hall: AnyObject { var view: (any Window)? { get } }
			public protocol Floor: AnyObject { var view: (any Window)? { get } }
			\(Self.type("Lamp", []))
			\(Self.type("Door", arguments: ["generateDependencyTree: true"] + publicMock, (forwardsLamp ? ["@Forwarded public let lamp: Lamp"] : []) + ["@Instantiated public let hall: any Hall"]))
			\(passage)
			\(hasCellar ? Self.type("Cellar", [place]) : "")
			\(Self.type("House", arguments: ["generateDependencyTree: true"] + publicMock, ["@Instantiated public let doorBuilder: \(builder)<Door>"]))
			// module: App package: Shop
			import Doors
			import Houses
			\(passageHasOwnModule ? "import Passages" : "")
			\(Self.type("Pane", conformances: ", Window", arguments: ["fulfillingAdditionalTypes: [Window.self]"], [isRequiredByPane ? "@Received public let doorBuilder: \(builder)<Door>" : "@Received(onlyIfAvailable: true) public let doorBuilder: \(builder)<Door>?"] + (forwardsLamp ? ["@Received public let lamp: Lamp"] : [])))
			\(Self.type("Root", arguments: ["isRoot: true"], ["@Instantiated public let house: House"]))
			\(hasPublicMocks ? Self.type("Street", arguments: ["generateMock: true"], ["@Instantiated public let house: House"]) : "")
			"""
			return LibraryOwnTreeApp(name: "loop-builder-inside-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		fileprivate static func type(_ name: String, conformances: String = "", arguments: [String] = [], _ declarations: [String], body: String = "") -> String {
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformances), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			\(body.isEmpty ? "" : "\t\(body)")
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
