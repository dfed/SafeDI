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
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// A library type that hands the badge it takes from its own caller on to `Shelf`, whose place it fills. `Service`, which fills
/// that place, opens `Shelf` again through `Relay`, so what `Relay` hands on is what a later round’s `Shelf` receives. The
/// app’s `Label` reads the badge inside a `@Sendable` function, whose place is handed only what that function binds.
struct SafeDIToolLibraryValueOfLaterRoundTests: ~Copyable {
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

	/// The first round’s label could read the app’s badge from its own scope. A later round’s would read that same one, where one
	/// module hands it the badge of the round’s `Relay`.
	@Test(arguments: [
		LoopThroughShelf(badgeOfRelay: .made),
		LoopThroughShelf(badgeOfRelay: .made, isBadgeRequired: true),
		LoopThroughShelf(badgeOfRelay: .forwarded),
		LoopThroughShelf(badgeOfRelay: .made, typeOpenedByRelay: .plainHall),
		LoopThroughShelf(badgeOfRelay: .made, isShelfInsidePorch: true),
		LoopThroughShelf(badgeOfRelay: .made, isShelfInsidePorch: true, typeOpenedByRelay: .porch),
		LoopThroughShelf(badgeOfRelay: .made, typeOpenedByRelay: .gate),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsOutsideSendableFunction_whenLoopHandsLibraryTypeAnotherBadgeInItsLaterRounds(loop: LoopThroughShelf, reversed: Bool) async {
		let modules = loop.app.modules(reversed: reversed)
		func line(ofBadgeIn type: String, module: String) -> Int {
			let lines = modules.first { $0.name == module }!.swiftFileContentByFilePath["\(module).swift"]!.components(separatedBy: "\n")
			let start = lines.firstIndex { $0.hasPrefix("public final class \(type):") }!
			return lines[start...].firstIndex { $0.contains(" let badge: ") }! + 1
		}
		let badge = "badge: \(loop.typeOfReceivedBadge)"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(line(ofBadgeIn: "Label", module: "App")):5: error: `Label` receives `\(badge)`, which `Shelf` declares outside the `@Sendable` function that builds `helper: SendableInstantiator<Helper>`, and SafeDI hands the builder for `Helper`’s `label: any Labeling` (`label` of `labelingSendableBuilder`) only what that function binds. Declare `@Forwarded let \(badge)` on `Helper`, so that function binds it, or declare an @Instantiable type that fulfills `Labeling` in module `Middle` or a module it lists among its SafeDI dependencies.
			\(fixtures["Library"]!["Library.swift"]):\(line(ofBadgeIn: "Shelf", module: "Library")):5: note: `Shelf` declares `\(badge)` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A loop that binds no badge hands every round’s `Shelf` the app’s, and so does a loop that comes back to no type above the
	/// label’s place but the app’s own.
	@Test(arguments: [
		LoopThroughShelf(badgeOfRelay: .absent),
		LoopThroughShelf(badgeOfRelay: .absent, isBadgeRequired: true),
		LoopThroughShelf(badgeOfRelay: .receivedOnlyIfAvailable),
		LoopThroughShelf(badgeOfRelay: .absent, isShelfInsidePorch: true, typeOpenedByRelay: .porch),
		LoopThroughShelf(badgeOfRelay: .absent, typeOpenedByRelay: .gate),
		LoopThroughShelf(badgeOfRelay: .made, isRelayOpenedByLabel: true),
		LoopThroughShelf(badgeOfRelay: .made, isBadgeRequired: true, isRelayOpenedByLabel: true),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundsLabelTheBadgeOfOneModule_whenNoLoopOfTheLibraryBindsAnother(loop: LoopThroughShelf, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: loop.app.name, modules: loop.app.modules(reversed: reversed), oneModule: loop.app.oneModule(reversed: reversed), probe: loop.app.probe, filesToDelete: &files)
	}

	/// The search for loops that bind the badge again visits each type on the way down to the type that hands it on, once for each
	/// place: twice as many types between `Screen` and `Shelf` take twice the steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_visitsEachTypeAboveTheValueOnce_whenMoreTypesLeadToTheLibraryTypeThatTakesIt() async throws {
		var steps = [Int]()
		for floorCount in [8, 16, 32] {
			let modules = LoopThroughShelf(badgeOfRelay: .absent, floorCount: floorCount).app.modules(reversed: false)
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.filter { $0.step == .findingValuesOfLaterRounds }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(steps[1] > steps[0])
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	struct LoopThroughShelf: CustomTestStringConvertible {
		enum Badge: String {
			case absent
			case receivedOnlyIfAvailable = "@Received(onlyIfAvailable: true) public let badge: Badge?"
			case forwarded = "@Forwarded public let badge: Badge"
			case made = "@Instantiated public let badge: Badge"
		}

		enum TypeOpenedByRelay: String {
			case shelf = "Shelf"
			case porch = "Porch"
			/// A plain type that builds `Shelf`.
			case plainHall = "Hall"
			/// A library type of its own around `Shelf`, whose place `Keeper` fills, which builds `Shelf`.
			case gate = "Gate"
		}

		let badgeOfRelay: Badge
		var isBadgeRequired = false
		/// Whether `Screen` builds `Shelf` through a second library type, which receives the badge too.
		var isShelfInsidePorch = false
		var typeOpenedByRelay = TypeOpenedByRelay.shelf
		/// Whether the loop is the app’s: its `Label` opens `Relay`, which builds `Screen`.
		var isRelayOpenedByLabel = false
		/// How many plain types lie between `Screen` and the library type it opens.
		var floorCount = 0

		var typeOfReceivedBadge: String {
			isBadgeRequired ? "Badge" : "Badge?"
		}

		var testDescription: String {
			"relay’s badge \(badgeOfRelay), opens \(isRelayOpenedByLabel ? "Screen from the app" : typeOpenedByRelay.rawValue)\(isShelfInsidePorch ? ", inside Porch" : "")\(isBadgeRequired ? ", required" : "")"
		}

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "value-of-later-round", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var text: String {
			func type(_ name: String, attribute: String = "", conformance: String = "", _ declarations: [String]) -> String {
				let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
				return """
				@Instantiable\(attribute)
				public final class \(name): Instantiable\(conformance), @unchecked Sendable {
				    public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) {
				        \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; "))
				    }

				\(declarations.map { "    \($0)" }.joined(separator: "\n"))
				}
				"""
			}
			let library = "(generateDependencyTree: true)"
			let receivedBadge = isBadgeRequired ? "@Received public let badge: Badge" : Badge.receivedOnlyIfAvailable.rawValue
			let relay = type("Relay", (badgeOfRelay == .absent ? [] : [badgeOfRelay.rawValue]) + ["@Instantiated public let next: \(isRelayOpenedByLabel ? "Screen" : typeOpenedByRelay.rawValue)"])
			let relayBuilder = "@Instantiated public let relayBuilder: Instantiator<Relay>"
			let isGateAround = typeOpenedByRelay == .gate
			let first = isGateAround ? "Gate" : isShelfInsidePorch ? "Porch" : "Shelf"
			let floors = (0..<floorCount).map { type("Floor\($0)", ["@Instantiated public let first: \($0 + 1 == floorCount ? first : "Floor\($0 + 1)")"]) }
			return """
			// module: Library package: Shop

			public protocol Serving: AnyObject, Sendable {}
			public protocol Labeling: AnyObject, Sendable {}
			public protocol Keeping: AnyObject, Sendable {}

			\(type("Badge", []))

			\(type("Row", ["@Instantiated public let service: any Serving"]))

			\(type("Shelf", attribute: library, [receivedBadge, "@Instantiated public let row: Row"]))

			\(type("Porch", attribute: library, [receivedBadge, "@Instantiated public let shelf: Shelf"]))

			\(type("Gate", attribute: library, ["@Instantiated public let keeper: any Keeping"]))

			// module: Middle package: Shop
			import Library

			\(type("Helper", ["@Instantiated public let label: any Labeling"]))

			\(isRelayOpenedByLabel ? "" : relay)

			\(type("Hall", ["@Instantiated public let shelf: Shelf"]))

			\(type("Service", attribute: "(fulfillingAdditionalTypes: [(any Serving).self])", conformance: ", Serving", ["@Instantiated public let helper: SendableInstantiator<Helper>"] + (isRelayOpenedByLabel || isGateAround ? [] : [relayBuilder])))

			\(isGateAround ? type("Keeper", attribute: "(fulfillingAdditionalTypes: [(any Keeping).self])", conformance: ", Keeping", ["@Instantiated public let shelf: Shelf", relayBuilder]) : "")

			\(floors.joined(separator: "\n"))
			\(type("Screen", attribute: library, ["@Instantiated public let first: \(floorCount == 0 ? first : "Floor0")"]))

			// module: App package: Shop
			import Library
			import Middle

			\(isRelayOpenedByLabel ? relay : "")

			\(type("Label", attribute: "(fulfillingAdditionalTypes: [(any Labeling).self])", conformance: ", Labeling", [receivedBadge] + (isRelayOpenedByLabel ? [relayBuilder] : [])))

			\(type("Root", attribute: "(isRoot: true)", (isBadgeRequired ? ["@Instantiated public let badge: Badge"] : []) + ["@Instantiated public let screen: Screen"]))
			"""
		}
	}
}
