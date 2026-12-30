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

/// `Hall`, a library type, leaves several gates open, and another library fills them. Behind each gate stands a `Room` whose window
/// the app fills, and what fills one of the gates opens the `Hall` again.
struct SafeDIToolLibraryAdviceOnSiblingPlacesTests: ~Copyable {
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

	/// `Turnstile` makes a lamp and opens the `Hall` again, which hides that lamp from the windows behind both other gates. To fill
	/// just one of them where `Hall` is declared leaves the other refused.
	@Test(arguments: [false, true])
	mutating func generate_namesEveryGateToMove_whenFillOfOneGateOpensTheHallAgain(declaresInReverse: Bool) async {
		func ordered(_ declarations: [String]) -> [String] {
			declaresInReverse ? declarations.reversed() : declarations
		}
		let room = "@Instantiated let room: Room"
		let modules = [
			ModuleFixture(name: "Gates", packageName: "Shop", swiftFileContent: [
				"public protocol NorthGate: AnyObject, Sendable {}\npublic protocol EastGate: AnyObject, Sendable {}\npublic protocol SouthGate: AnyObject, Sendable {}\npublic protocol Window: AnyObject, Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: []),
			]),
			ModuleFixture(name: "Halls", packageName: "Shop", swiftFileContent: [
				"import Gates\n\n" + seamFixtureType(named: "Hall", isSeam: true, isFinalClass: true, declarations: ordered(["@Instantiated let north: any NorthGate", "@Instantiated let east: any EastGate", "@Instantiated let south: any SouthGate"])),
			], dependencies: ["Gates"]),
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
				"import Gates\n\n" + seamFixtureType(named: "Room", isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
			], dependencies: ["Gates"]),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: [
				LibraryAppType("Arch", .fulfilling("NorthGate"), [room]),
				LibraryAppType("Turnstile", .fulfilling("EastGate"), ordered(["@Instantiated let lamp: Lamp", "@Instantiated let hallBuilder: SendableInstantiator<Hall>", room])),
				LibraryAppType("Door", .fulfilling("SouthGate"), [room]),
			].map { "import Gates\nimport Halls\nimport Rooms\n\n" + $0.source(reversed: false, isInOneModule: false, isSendable: true) } + [
				"import Halls\n\n" + seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let hall: Hall"]),
			], dependencies: ["Gates", "Halls", "Rooms"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"import Gates\n\n" + LibraryAppType("Pane", .fulfilling("Window"), ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]).source(reversed: false, isInOneModule: false, isSendable: true),
				"import Houses\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let house: House"]),
			], dependencies: ["Gates", "Halls", "Rooms", "Houses"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Pane.swift"]):9:5: error: `Pane` receives `lamp: Lamp?`, which `Turnstile` declares between the builder for `Hall`’s `east: any EastGate` (`east` of `eastGateBuilder`) and the call by which `Turnstile` instantiates `Hall` again (`hallBuilder`), but that call passes the builder on as module `Houses` fills it, which cannot hand it `Turnstile`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Hall`, so SafeDI hands it to the builder, or move the types that fulfill `NorthGate` and `SouthGate`, and the types they instantiate, to module `Halls` or a module that `Halls` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Turnstile.swift"]):\(declaresInReverse ? 15 : 13):5: note: `Turnstile` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Of four gates, `Turnstile` fills one, makes a lamp and opens the `Hall` again. What fills the other three opens its rooms in
	/// other forms and orders, and each leads to windows that miss the lamp, so all three have to move.
	@Test(arguments: [false, true])
	mutating func generate_namesTheThreeOtherGatesToMove_whenFillOfOneOfFourGatesOpensTheHallAgain(declaresInReverse: Bool) async {
		func ordered(_ declarations: [String]) -> [String] {
			declaresInReverse ? declarations.reversed() : declarations
		}
		let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
		let modules = [
			ModuleFixture(name: "Gates", packageName: "Shop", swiftFileContent: [
				(["NorthGate", "EastGate", "SouthGate", "WestGate", "Window"].map { "public protocol \($0): AnyObject, Sendable {}" }).joined(separator: "\n"),
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: []),
			]),
			ModuleFixture(name: "Halls", packageName: "Shop", swiftFileContent: [
				"import Gates\n\n" + seamFixtureType(named: "Hall", isSeam: true, isFinalClass: true, declarations: ordered(["@Instantiated let east: any EastGate", "@Instantiated let west: any WestGate", "@Instantiated let north: any NorthGate", "@Instantiated let south: any SouthGate"])),
			], dependencies: ["Gates"]),
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
				"import Gates\n\n" + seamFixtureType(named: "Room", isFinalClass: true, declarations: ordered([window, "@Instantiated let cellar: LazilyInstantiated<Cellar>"])),
				"import Gates\n\n" + seamFixtureType(named: "Cellar", isFinalClass: true, declarations: [window]),
			], dependencies: ["Gates"]),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: [
				LibraryAppType("Arch", .fulfilling("NorthGate"), ordered(["@Instantiated let cellar: SendableLazilyInstantiated<Cellar>", "@Instantiated let room: SendableInstantiator<Room>"])),
				LibraryAppType("Door", .fulfilling("EastGate"), ordered(["@Instantiated let cellar: SendableLazilyInstantiated<Cellar>", "@Instantiated let room: SendableLazilyInstantiated<Room>"])),
				LibraryAppType("Turnstile", .fulfilling("SouthGate"), ordered(["@Instantiated let lamp: Lamp", "@Instantiated let hallBuilder: SendableInstantiator<Hall>", "@Instantiated let room: Room"])),
				LibraryAppType("Bridge", .fulfilling("WestGate"), ordered(["@Instantiated let room: SendableInstantiator<Room>", "@Instantiated let cellar: SendableLazilyInstantiated<Cellar>"])),
			].map { "import Gates\nimport Halls\nimport Rooms\n\n" + $0.source(reversed: false, isInOneModule: false, isSendable: true) } + [
				"import Halls\n\n" + seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let hall: Hall"]),
			], dependencies: ["Gates", "Halls", "Rooms"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"import Gates\n\n" + LibraryAppType("Pane", .fulfilling("Window"), ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]).source(reversed: false, isInOneModule: false, isSendable: true),
				"import Houses\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let house: House"]),
			], dependencies: ["Gates", "Halls", "Rooms", "Houses"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Pane.swift"]):9:5: error: `Pane` receives `lamp: Lamp?`, which `Turnstile` declares between the builder for `Hall`’s `south: any SouthGate` (`south` of `southGateBuilder`) and the call by which `Turnstile` instantiates `Hall` again (`hallBuilder`), but that call passes the builder on as module `Houses` fills it, which cannot hand it `Turnstile`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Hall`, so SafeDI hands it to the builder, or move the types that fulfill `EastGate`, `NorthGate`, and `WestGate`, and the types they instantiate, to module `Halls` or a module that `Halls` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Turnstile.swift"]):\(declaresInReverse ? 15 : 13):5: note: `Turnstile` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
