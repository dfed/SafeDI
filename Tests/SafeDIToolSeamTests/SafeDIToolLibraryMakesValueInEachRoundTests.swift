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

/// `Hall`, a library type, makes a lamp and leads to a place that `OakDoor` fills, which opens the `Hall` again inside a
/// `@Sendable` function. `House` fills the place both for `Wing`’s `Hall` and, without a `Hall` around it, for `Porch`. The
/// app’s `Handle` in the door reads the lamp. `Rooms` lists only the module it imports, so it leaves the place to `Houses`.
struct SafeDIToolLibraryMakesValueInEachRoundTests: ~Copyable {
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

	/// The function that opens the `Hall` holds no lamp, but the `Hall` makes one there and hands it to its door.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsHandleTheLampOfItsRound_whenSendableFunctionOpensTypeThatMakesTheLamp(isRequired: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(HallApp(isRequired: isRequired).app, reversed: reversed)
	}

	/// `Hall` leads to the door past its lamp too, where the `Handle` would read the lamp around the function.
	@Test(arguments: [false, true])
	mutating func generate_throwsFieldOfReenteringPlace_whenOneWayFromTheOpenedTypeMakesNoLamp(reversed: Bool) async {
		let modules = HallApp(lampMaker: .oneRoom).app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `BrassHandle` receives `lamp: Lamp`, which the builder for `Nook`’s `door: any Door` (`door` of `\(reversed ? "doorBuilder_nook_" : "doorBuilder_study_nook")`) carries from `Study`, and that builder’s fill instantiates `Hall` again (`hallBuilder`). Inline, `BrassHandle` would read `Study`’s `lamp` inside that `Hall`, but the call passes the builder on as module `Houses` fills it, whose scope there does not carry `lamp`, so `BrassHandle` would get another value. Declare `@Received let lamp: Lamp` on `Hall`, so SafeDI hands it to the builder, or move the type that fulfills `Door`, and the types it instantiates, to module `Halls` or a module that `Halls` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the `Hall` makes on its ways to the door is read once for the fill, so twice the ways are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLampsInProportionToTheWays_whenManyRoomsOfTheOpenedTypeMakeOne() async throws {
		var counts = [Int]()
		for studyCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = HallApp(studyCount: studyCount).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.reduce(0) { $1.step == .listingFieldsOfEveryWay ? $0 + $1.elementCount : $0 })
		}
		#expect(counts == [447, 847, 1_647])
	}

	// MARK: Private

	/// The app of `Hall` and `House`.
	private struct HallApp {
		enum LampMaker {
			/// `Hall` itself, around every door.
			case hall
			/// `Study`, one of the two rooms of `Hall` that have a door.
			case oneRoom
		}

		var isRequired = true
		var lampMaker = LampMaker.hall
		/// How many rooms of `Hall` with a lamp of their own have a door too, where `Hall` makes a lamp itself.
		var studyCount = 0

		var app: LibraryOwnTreeApp {
			let nook = "@Instantiated public let nook: Nook"
			let lamp = "@Instantiated public let lamp: Lamp"
			let rooms = switch lampMaker {
			case .hall:
				[lamp, nook] + (0..<studyCount).map { "@Instantiated public let study\($0): Study\($0)" }
			case .oneRoom:
				["@Instantiated public let study: Study", nook]
			}
			return LibraryOwnTreeApp(name: "lamp-of-each-round", text: """
			// module: Halls package: Port
			public protocol Door: AnyObject, Sendable {}
			\(type("Lamp", "", []))
			\(type("Nook", "", ["@Instantiated public let door: any Door"]))
			\(type("Study", "", [lamp, nook]))
			\((0..<studyCount).map { type("Study\($0)", "", [lamp, nook]) }.joined(separator: "\n"))
			\(type("Hall", "generateDependencyTree: true", rooms))
			// module: Doors package: Port
			import Halls
			public protocol Handle: AnyObject, Sendable {}
			\(type("OakDoor", "fulfillingAdditionalTypes: [Door.self]", conformance: "Door", ["@Instantiated public let handle: any Handle", "@Instantiated public let hallBuilder: SendableInstantiator<Hall>"]))
			// module: Rooms package: Port
			import Halls
			\(type("Porch", "generateDependencyTree: true", [nook]))
			\(type("Wing", "generateDependencyTree: true", [nook, "@Instantiated public let hall: Hall"]))
			// module: Houses package: Port
			import Doors
			import Halls
			import Rooms
			\(type("House", "generateDependencyTree: true", ["@Instantiated public let porch: Porch", "@Instantiated public let wing: Wing"]))
			// module: App package: Port
			import Doors
			import Halls
			import Houses
			import Rooms
			\(type("BrassHandle", "fulfillingAdditionalTypes: [Handle.self]", conformance: "Handle", [isRequired ? "@Received public let lamp: Lamp" : "@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
			\(type("Root", "isRoot: true", [lamp, "@Instantiated public let house: House"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
		}
	}

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}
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
