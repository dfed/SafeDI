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

/// `Room`, whose window leaves its pane to the app, opens itself again through `Gate`, `Passage` and `Gallery`, each in a module of
/// its own. `Gate` makes a lamp for every `Room` further in, but the calls of the way back get no level of their own, so a pane that
/// receives a lamp would get the one made outside in each of those rooms.
struct SafeDIToolLibraryWayBackWithoutLevelTests: ~Copyable {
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

	@Test(arguments: RoomApp.LampRead.allCases, [false, true])
	mutating func generate_throwsUnfulfillable_whenTheWayBackToTheRoomMakesTheLampAnew(lampRead: RoomApp.LampRead, propertiesReversed: Bool) async {
		let modules = RoomApp(lampRead: lampRead).app.modules(reversed: propertiesReversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LivePane` receives `\(lampRead == .onlyIfAvailable ? "lamp: Lamp?" : "lamp: Lamp")`, which `Gate` declares between where `Gallery` instantiates `roomBuilder: ErasedInstantiator<(), any Entry>` and where `Gallery` instantiates it again. Inline, the `Room` built again receives `Gate`’s `lamp`, but SafeDI can hand the builder for `ShopWindow`’s `pane: any Pane` (`pane` of `paneBuilder`) the `lamp` of an earlier level of that cycle. Move `LivePane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies.
			\(fixtures["Rooms"]!["Rooms.swift"]):\(propertiesReversed ? 6 : 5):2: note: `Gate` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The error’s advice, a `Street` that opens the `Room` itself, whose way back gets levels, and a `Gate` without a lamp.
	@Test(arguments: [RoomApp(isPaneInStreets: true), RoomApp(isRoomInHouse: false), RoomApp(gateMakesLamp: false)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsThePaneTheNearestLamp_whenEachRoundHandsItOnOrNoneMakesIt(roomApp: RoomApp, propertiesReversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = roomApp.app
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: propertiesReversed), oneModule: app.oneModule(reversed: propertiesReversed), probe: app.probe, filesToDelete: &files)
	}

	/// Each way back tells its lamp once, so twice the ways are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesOfLaterRoundsInProportionToTheWays_whenManyWaysLeadBackToTheRoom() async throws {
		var counts = [Int]()
		for gateCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = RoomApp(lampRead: nil, gateCount: gateCount).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .tellingValuesOfWaysWithoutLevel }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11)
	}

	/// An app whose `Street` leads through `House` to a `Room`.
	struct RoomApp {
		enum LampRead: String, CaseIterable {
			case required = "@Received public let lamp: Lamp"
			case onlyIfAvailable = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
			case renamed = #"@Received(fulfilledByDependencyNamed: "lamp", ofType: Lamp.self) public let light: Lamp"#
		}

		/// How the pane receives a lamp, or `nil` where it receives none.
		var lampRead: LampRead? = .required
		var isPaneInStreets = false
		/// Whether a `House` stands between `Street` and `Room`.
		var isRoomInHouse = true
		var gateMakesLamp = true
		/// How many types like `Gate`, each with a lamp of its own, lead back to the `Room`.
		var gateCount = 1

		var app: LibraryOwnTreeApp {
			func builder(_ label: String, of type: String, opening opened: String) -> String {
				#"@Instantiated(fulfilledByType: "\#(type)") public let \#(label)Builder: \#(opened)"#
			}
			let gates = ["Gate"] + (1..<gateCount).map { "Gate\($0)" }
			let pane = type("LivePane", "fulfillingAdditionalTypes: [Pane.self]", conformance: "Pane", lampRead.map { [$0.rawValue] } ?? [])
			let opensRoom = builder("room", of: "Room", opening: "ErasedInstantiator<(), any Entry>")
			return LibraryOwnTreeApp(name: "way-back-without-level", text: """
			// module: Kit package: Port
			public protocol Entry: AnyObject, Sendable {}
			\(gates.map { "public protocol \($0)Opening: AnyObject, Sendable {}" }.joined(separator: "\n"))
			public protocol Walking: AnyObject, Sendable {}
			public protocol Showing: AnyObject, Sendable {}
			public protocol Window: AnyObject, Sendable {}
			public protocol Pane: AnyObject, Sendable {}
			\(type("Lamp", "", []))
			// module: Galleries package: Port
			import Kit
			\(type("Gallery", "generateDependencyTree: true, fulfillingAdditionalTypes: [Showing.self]", conformance: "Showing", [opensRoom]))
			// module: Passages package: Port
			import Kit
			\(type("Passage", "generateDependencyTree: true, fulfillingAdditionalTypes: [Walking.self]", conformance: "Walking", ["@Instantiated public let gallery: any Showing"]))
			// module: Rooms package: Port
			import Kit
			\(gates.map { gate in
				type(gate, "generateDependencyTree: true, fulfillingAdditionalTypes: [\(gate)Opening.self]", conformance: "\(gate)Opening", (gateMakesLamp ? ["@Instantiated public let lamp: Lamp"] : []) + [builder("passage", of: "Passage", opening: "ErasedInstantiator<(), any Walking>")])
			}.joined(separator: "\n"))
			\(type("Room", "fulfillingAdditionalTypes: [Entry.self]", conformance: "Entry", ["@Instantiated public let window: any Window"] + gates.map { builder($0.lowercased(), of: $0, opening: "SendableErasedInstantiator<(), any \($0)Opening>") }))
			// module: Streets package: Port
			import Galleries
			import Kit
			import Passages
			import Rooms
			\(type("ShopWindow", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Instantiated public let pane: any Pane"]))
			\(isPaneInStreets ? pane : "")
			\(isRoomInHouse ? type("House", "", [opensRoom]) : "")
			\(type("Street", "generateDependencyTree: true", [isRoomInHouse ? "@Instantiated public let house: House" : "@Instantiated public let room: Room"]))
			// module: App package: Port
			import Galleries
			import Kit
			import Passages
			import Rooms
			import Streets
			\(isPaneInStreets ? "" : pane)
			\(type("Root", "isRoot: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let street: Street"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, _ arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
