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

/// `Street` fills `House`’s place `lid` with `Box`, which has a place `label` of its own and takes a `key` only if available. `House`
/// opens two rooms with a shelf, and only `Bedroom` makes a `key`. `Street`’s signature says of `label` that it holds `Bedroom`’s
/// key, not that one way to it holds only what `Street`’s caller hands on. Where `Square` makes a key above, `Pen` would silently
/// get none of it in the study’s shelf. `Block` builds `House` both inside and outside a `@Sendable` function, so `Town` fills
/// `label` for two builders, and there SafeDI stops the app. The error and its tests can go once a signature tells of such a way.
struct SafeDIToolLibraryValueLostBeneathBothBuildersTests: ~Copyable {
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

	@Test(arguments: Label.allCases.filter { $0.typeWithPlace != nil }, [false, true])
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnums_whenOneRoomOfLibraryBeneathMakesValue(label: Label, reversed: Bool) async throws {
		try await throwsError(Self.app(filling: label, whereBoxTakesKey: true), label: label, reversed: reversed)
	}

	/// `Row`, a library type between `Street` and `Town`, passes the place up, and the message names the builder it passes first.
	@Test(arguments: [false, true])
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnums_whenLibraryBetweenPassesPlaceUp(reversed: Bool) async throws {
		try await throwsError(Self.app(filling: .holdsPlace, whereBoxTakesKey: true, isPassedUp: true), label: .holdsPlace, namingOnly: reversed ? "labelBuilder" : "labelSendableBuilder", reversed: reversed)
	}

	/// Nothing beneath `Sticker` could miss the key.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceForBothBuilders_whenFillHoldsNoPlace(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(filling: .plain, whereBoxTakesKey: true), reversed: reversed)
	}

	/// `Hall` makes the key that the study’s shelf reads, so `Street` needs none of its caller.
	@Test(arguments: [Label.holdsPlace, .holdsTypeWithPlace, .fillsPlaceWithTypeWithPlace], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceForBothBuilders_whenLibraryMakesValueThatOneRoomLacks(label: Label, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(filling: label, whereBoxTakesKey: false), reversed: reversed)
	}

	// MARK: Shapes

	/// What fills `Box`’s `label`, and where beneath it the place `ink` lies.
	enum Label: CaseIterable, Sendable {
		case holdsPlace
		case holdsTypeWithPlace
		case holdsLibraryWithPlace
		case isLibraryWithPlace
		case fillsPlaceWithTypeWithPlace
		case plain

		/// The type that declares `ink`, or `nil` where none does.
		var typeWithPlace: String? {
			switch self {
			case .holdsPlace: "Sticker"
			case .holdsTypeWithPlace: "Cap"
			case .holdsLibraryWithPlace, .isLibraryWithPlace: "Tray"
			case .fillsPlaceWithTypeWithPlace: "Hook"
			case .plain: nil
			}
		}

		var isPlaceInWare: Bool {
			typeWithPlace == "Tray"
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func throwsError(_ app: LibraryOwnTreeApp, label: Label, namingOnly builderLabel: String? = nil, reversed: Bool) async throws {
		let modules = app.modules(reversed: reversed)
		let builders = builderLabel.map { "the builder for `Box`’s `label: any Label` (`label` of `\($0)`)" }
			?? "the builders for `Box`’s `label: any Label` (`label` of `labelBuilder`) and `Box`’s `label: any Label` (`label` of `labelSendableBuilder`)"
		let typeWithPlace = try #require(label.typeWithPlace)
		let moduleWithPlace = label.isPlaceInWare ? "Ware" : "Town"
		let placeLine = Self.line(of: " let ink: ", in: moduleWithPlace, of: modules)

		await assertThrowsMultiModuleError(inModule: "Town", diagnostics: { fixtures in
			"""
			\(fixtures[moduleWithPlace]!.compilerPath(of: "\(moduleWithPlace).swift")):\(placeLine):2: error: SafeDI fills every place of \(builders) with one function, whose tree builds `\(typeWithPlace)`’s `ink: any Ink`, which no type that module `Town` can see fulfills. `Block` builds `Box` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Ink` in module `Town` or a module it lists among its SafeDI dependencies, or move the type that fulfills `Label`, and the types it instantiates, to module `Street` or a module that `Street` lists among its SafeDI dependencies.
			\(fixtures["Street"]!.compilerPath(of: "Street.swift")):\(Self.line(of: " let label: ", in: "Street", of: modules)):2: note: `Box` instantiates `label: any Label` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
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

	private static func line(of text: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let lines = modules.first { $0.name == moduleName }?.swiftFileContentByFilePath["\(moduleName).swift"]?.components(separatedBy: "\n") ?? []
		return (lines.firstIndex { $0.contains(text) } ?? -1) + 1
	}

	/// - Parameters:
	///   - boxTakesKey: Whether `Box` takes a key only if available; `Hall` makes one otherwise.
	///   - isPassedUp: Whether `Row`, a library type of a module between, builds `Block`.
	private static func app(filling label: Label, whereBoxTakesKey boxTakesKey: Bool, isPassedUp: Bool = false) -> LibraryOwnTreeApp {
		func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
		}
		let ink = "@Instantiated let ink: any Ink"
		let ware: String
		let town: String
		switch label {
		case .holdsPlace:
			ware = ""
			town = type("Sticker", [ink], fulfilling: "Label")
		case .holdsTypeWithPlace:
			ware = ""
			town = type("Sticker", ["@Instantiated let cap: Cap", "@Received(fulfilledByDependencyNamed: \"cap\", ofType: Cap.self) let cover: Cap"], fulfilling: "Label") + "\n" + type("Cap", [ink])
		case .holdsLibraryWithPlace:
			ware = type("Tray", [ink], isLibraryType: true)
			town = type("Sticker", ["@Instantiated let tray: Tray"], fulfilling: "Label")
		case .isLibraryWithPlace:
			ware = type("Tray", [ink], isLibraryType: true, fulfilling: "Label")
			town = ""
		case .fillsPlaceWithTypeWithPlace:
			ware = "public protocol Peg: AnyObject, Sendable {}\n" + type("Rack", ["@Instantiated let peg: any Peg"], isLibraryType: true)
			town = type("Sticker", ["@Instantiated let rack: Rack"], fulfilling: "Label") + "\n" + type("Hook", [ink], fulfilling: "Peg")
		case .plain:
			ware = ""
			town = type("Sticker", [], fulfilling: "Label")
		}
		return LibraryOwnTreeApp(
			name: "\(label)",
			text: """
			// module: Kit package: shop
			public protocol Lid: AnyObject, Sendable {}
			\(type("Key", []))
			\(type("Shelf", ["@Instantiated let lid: any Lid"]))
			\(type("Bedroom", ["@Instantiated let key: Key", "@Instantiated let shelf: Shelf"]))
			\(type("Study", ["@Instantiated let shelf: Shelf"]))
			\(type("House", ["@Instantiated let study: Study", "@Instantiated let bedroom: Bedroom"], isLibraryType: true))
			// module: Street package: shop
			import Kit
			public protocol Label: AnyObject, Sendable {}
			\(type("Box", (boxTakesKey ? ["@Received(onlyIfAvailable: true) let key: Key?"] : []) + ["@Instantiated let label: any Label"], fulfilling: "Lid"))
			\(type("Hall", (boxTakesKey ? [] : ["@Instantiated let key: Key"]) + ["@Instantiated let house: House"]))
			\(type("Block", ["@Instantiated let hallBuilder: SendableInstantiator<Hall>", "@Instantiated let plainHall: Hall"] + (boxTakesKey ? ["@Instantiated let house: House"] : []), isLibraryType: true))
			// module: Ware package: shop
			import Street
			public protocol Ink: AnyObject, Sendable {}
			\(ware)
			// module: Lane package: shop
			import Kit
			import Street
			\(isPassedUp ? type("Row", ["@Instantiated let block: Block"], isLibraryType: true) : "")
			// module: Town package: shop
			import Kit
			import Lane
			import Street
			import Ware
			\(town)
			\(type("Square", ["@Instantiated let key: Key", isPassedUp ? "@Instantiated let row: Row" : "@Instantiated let block: Block"]))
			\(type("Town", ["@Instantiated let square: Square"], isLibraryType: true))
			// module: App package: shop
			import Kit
			import Town
			import Ware
			\(type("Pen", ["@Received(onlyIfAvailable: true) let key: Key?"], fulfilling: "Ink"))
			\(type("Root", ["@Instantiated let town: Town"], isRoot: true))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}
}
