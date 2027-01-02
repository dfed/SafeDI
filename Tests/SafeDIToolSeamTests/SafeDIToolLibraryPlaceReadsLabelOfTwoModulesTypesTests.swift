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

/// One label, `item`, for two types, `Lamp` and `Fan`, each from a module of its own. `Region` leads to the window of `Room` on
/// two ways, and hands the window’s builder on to its own caller on both: `Town`’s `House` makes a lamp and hands it on, while
/// `Yard`, or `Loft` above it, makes an `item` that nothing hands on. What the app’s `Pane` gets in each room must depend
/// neither on which way `Region` declares first nor on which type of `item` a way holds first.
struct SafeDIToolLibraryPlaceReadsLabelOfTwoModulesTypesTests: ~Copyable {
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
		Ways(yardMakes: .fan, paneReads: .lamp),
		Ways(yardMakes: .fan, paneReads: .lamp, window: .builtOnlyIfAvailable),
		Ways(yardMakes: .fan, paneReads: .lamp, yardIsLibraryType: true),
		Ways(yardMakes: .lamp, paneReads: .fan),
		Ways(yardMakes: .fan, loftMakes: .fan, paneReads: .lamp),
		Ways(yardMakes: .fan, loftMakes: .fan, paneReads: .lamp, window: .builtOnlyIfAvailable, yardIsLibraryType: true),
		Ways(yardMakes: .lamp, loftMakes: .lamp, paneReads: .fan),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneWhatOneModuleHandsIt_whenItsTypeIsMadeOnlyWhereItIsHandedOn(ways: Ways, reversed: Bool) async throws {
		try await compareWithOneModule(ways, reversed: reversed)
	}

	@Test(arguments: [
		Ways(yardMakes: .fan, paneReads: .lamp, window: .unfilled),
		Ways(yardMakes: .lamp, paneReads: .lamp, window: .unfilled),
		Ways(yardMakes: .lamp, loftMakes: .fan, paneReads: .lamp, window: .unfilled),
		Ways(yardMakes: .fan, loftMakes: .lamp, paneReads: .lamp, window: .unfilled, yardIsLibraryType: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesWindowOut_whenNothingFillsItBeneathEitherType(ways: Ways, reversed: Bool) async throws {
		try await compareWithOneModule(ways, reversed: reversed)
	}

	/// One module hands the pane the lamp or fan of `Yard`. Here no builder can, and the pane would silently get `nil`.
	@Test(arguments: [
		Ways(yardMakes: .lamp, paneReads: .lamp),
		Ways(yardMakes: .fan, paneReads: .fan, window: .builtOnlyIfAvailable),
		Ways(yardMakes: .lamp, loftMakes: .fan, paneReads: .lamp),
		Ways(yardMakes: .lamp, loftMakes: .fan, paneReads: .lamp, window: .builtOnlyIfAvailable),
		Ways(yardMakes: .fan, loftMakes: .lamp, paneReads: .fan),
		Ways(yardMakes: .lamp, loftMakes: .fan, paneReads: .lamp, yardIsLibraryType: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorNamingItemOfYard_whenNothingHandsItOnAndPaneReadsItsType(ways: Ways, reversed: Bool) async throws {
		let item = ways.paneReads.rawValue
		let window = ways.window == .required ? "any Window" : "(any Window)?"
		let builder = ways.window == .required ? "windowBuilder" : "windowOptionalBuilder"
		// A library type hands the builder on itself. Otherwise the type above it does.
		let (caller, owner, values) = ways.yardIsLibraryType ? ("Yard", "builds where it calls `Room`", "`Yard`’s values") : ("Region", "builds above `Region`’s call of `Room`", "that value")
		#expect(try await messages(ofRunning: ways.app.modules(reversed: reversed)) == [
			"error: `Pane` receives `item: \(item)?`, which `Yard` \(owner), but `\(caller)` passes the builder for `Room`’s `window: \(window)` (`window` of `\(builder)`) on from its own caller, which cannot hand it \(values). Declare `@Received(onlyIfAvailable: true) let item: \(item)?` on `Room`, so SafeDI hands it to the builder, or move `View` and the types it instantiates to module `\(caller)s` or a module that `\(caller)s` lists among its SafeDI dependencies, so `\(caller)` fills the builder itself.",
			"note: `Yard` declares `item: \(item)` here.",
		])
	}

	/// `Yard` makes an `item` of the other type beneath the one of `Loft` that `Pane` reads, which one module refuses as well.
	@Test(arguments: [
		Ways(yardMakes: .fan, loftMakes: .lamp, paneReads: .lamp),
		Ways(yardMakes: .lamp, loftMakes: .fan, paneReads: .fan, window: .builtOnlyIfAvailable),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenError_whenYardMakesTheOtherTypeBeneathTheItemThatPaneReads(ways: Ways, reversed: Bool) async throws {
		let (read, made) = (ways.paneReads.rawValue, ways.yardMakes.rawValue)
		for modules in [ways.app.modules(reversed: reversed), ways.app.oneModule(reversed: reversed)] {
			#expect(try await messages(ofRunning: modules) == [
				"error: @Received property `item: \(read)?` is hidden in chain: Root -> Region -> Instantiator<Loft> -> Instantiator<Yard> -> Room -> \(ways.window == .required ? "any Window" : "(any Window)?") -> SendableInstantiator<Hall> -> Pane. `Yard` declares `item: \(made)` with the same label, so the types below `Yard` receive `item: \(made)` instead. Give `item: \(made)` on `Yard` a different label to fix.",
				"note: `item: \(made)` is declared here",
			])
		}
	}

	/// The two ways that `Region` leads to the window on, and who makes and reads `item` there.
	struct Ways: CustomTestStringConvertible, Sendable {
		var yardMakes: Item
		/// What `Loft`, which builds `Yard`, makes, or `nil` where `Region` builds `Yard` itself, side by side with `Town`.
		var loftMakes: Item?
		var paneReads: Item
		var window = Window.required
		var yardIsLibraryType = false

		var testDescription: String {
			"\(yardIsLibraryType ? "the library type " : "")Yard makes a \(yardMakes)\(loftMakes.map { " beneath the \($0) of Loft" } ?? ""), Pane reads a \(paneReads), window \(window)"
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let imports = ["Shapes", "Lamps", "Fans", "Houses", "Rooms", "Towns", "Yards", "Regions"].map { "import \($0)\n" }
			let window = window == .required ? "@Instantiated let window: any Window" : "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			let loft = loftMakes.map { type.type("Loft", ["@Instantiated let yardBuilder: Instantiator<Yard>", "@Instantiated let item: \($0.rawValue)"]) } ?? ""
			let view = self.window == .unfilled ? "" : type.type("View", conformance: "Window", fulfilling: "Window", ["@Instantiated let hallBuilder: SendableInstantiator<Hall>"])
			return LibraryOwnTreeApp(name: "item-of-two-modules-types", text: """
			// module: Shapes package: shop
			public protocol Den: AnyObject, Sendable {}
			public protocol Window: AnyObject, Sendable {}
			public protocol Wall: AnyObject, Sendable {}
			// module: Lamps package: shop
			\(type.type("Lamp", []))
			// module: Fans package: shop
			\(type.type("Fan", []))
			// module: Houses package: shop
			\(imports[..<3].joined())
			\(type.type("House", isLibraryType: true, ["@Instantiated let den: any Den", "@Instantiated let item: Lamp"]))
			\(type.type("Hall", isLibraryType: true, ["@Instantiated let wall: any Wall"]))
			// module: Rooms package: shop
			\(imports[..<4].joined())
			\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", [window]))
			// module: Towns package: shop
			\(imports[..<5].joined())
			\(type.type("Town", isLibraryType: true, ["@Instantiated let house: House", "@Instantiated let hallBuilder: SendableInstantiator<Hall>"]))
			// module: Yards package: shop
			\(imports[..<6].joined())
			\(type.type("Yard", isLibraryType: yardIsLibraryType, ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let item: \(yardMakes.rawValue)"]))
			// module: Regions package: shop
			\(imports[..<7].joined())
			\(loft)
			\(type.type("Region", isLibraryType: true, ["@Instantiated let townBuilder: SendableInstantiator<Town>", "@Instantiated let openerBuilder: Instantiator<\(loftMakes == nil ? "Yard" : "Loft")>"]))
			// module: App package: shop
			\(imports.joined())
			\(type.type("Pane", conformance: "Wall", fulfilling: "Wall", ["@Received(onlyIfAvailable: true) let item: \(paneReads.rawValue)?"]))
			\(view)
			\(type.type("Root", isRoot: true, ["@Instantiated let region: Region"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		enum Item: String {
			case lamp = "Lamp"
			case fan = "Fan"
		}

		enum Window {
			case required
			case builtOnlyIfAvailable
			/// Built only if available, and no type fulfills it.
			case unfilled
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ ways: Ways, reversed: Bool) async throws {
		let app = ways.app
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

	/// The messages `generate` fails with for `modules`, each without the place it points at.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func messages(ofRunning modules: [ModuleFixture]) async throws -> [String] {
		var files = [URL]()
		defer { filesToDelete += files }
		let error = await #expect(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return try "\(#require(error).underlyingError)".split(separator: "\n").map { line in
			["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
		}
	}
}
