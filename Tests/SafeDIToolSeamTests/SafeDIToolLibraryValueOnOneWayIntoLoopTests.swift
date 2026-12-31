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

/// `House`, a library type, enters the loop of `East`, `Lane` and `West` at two of its types, and `West` makes a `Yard`. So the first
/// `Lane` has a yard on one of the ways only, and `Room`, a library type of another module that each `Lane` holds, has a place that the
/// app fills. `House`’s signature says that nothing hands the yard on to that place, so an app is stopped where it fills the place with a
/// type that receives one. SafeDI once stopped `House` itself, whatever fills the place.
struct SafeDIToolLibraryValueOnOneWayIntoLoopTests: ~Copyable {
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
		"@Instantiated let window: any Window",
		"@Instantiated(onlyIfAvailable: true) let window: (any Window)?",
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachLaneTheYardOfItsWay_whenPaneReceivesNone(window: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(room: [window]), reversed: reversed)
	}

	/// The way out that the error below names.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachPaneTheYardOfItsWay_whenRoomReceivesItToo(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(room: ["@Instantiated let window: any Window", Self.receivedYard], pane: [Self.receivedYard]), reversed: reversed)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnfulfillable_whenPaneReceivesTheYard() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `yard: Yard?`, which `Lane`’s builder function takes as a parameter above `House`’s call of `Room`, because a cycle inside `Lane`’s tree passes it, but `House` passes the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let yard: Yard?` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies, so `House` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):12:2: note: `Lane` receives `yard: Yard?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(room: ["@Instantiated let window: any Window"], pane: [Self.receivedYard]).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private static let receivedYard = "@Received(onlyIfAvailable: true) let yard: Yard?"

	private var filesToDelete: [URL]

	private static func app(room: [String], pane: [String] = []) -> LibraryOwnTreeApp {
		func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
		}
		return LibraryOwnTreeApp(
			name: "value on one way into a loop",
			text: """
			// module: Rooms package: town
			public protocol Window: AnyObject, Sendable {}
			\(type("Yard", []))
			\(type("Room", room, isLibraryType: true))
			// module: Houses package: town
			import Rooms
			\(type("East", ["@Instantiated let lane: Instantiator<Lane>"]))
			\(type("Lane", ["@Instantiated let west: Instantiator<West>", "@Instantiated let room: Room", receivedYard]))
			\(type("West", ["@Instantiated let yard: Yard", "@Instantiated let east: SendableInstantiator<East>"]))
			\(type("House", ["@Instantiated let east: Instantiator<East>", "@Instantiated let west: Instantiator<West>"], isLibraryType: true))
			// module: App package: town
			import Rooms
			import Houses
			\(type("Pane", pane, fulfilling: "Window"))
			\(type("Root", ["@Instantiated let house: House"], isRoot: true))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
}
