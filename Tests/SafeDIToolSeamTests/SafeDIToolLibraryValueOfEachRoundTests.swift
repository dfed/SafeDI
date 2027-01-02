import Foundation
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Loops in a library type's own tree that a type of another library type's place leads back into, where each round makes a
/// value that the types of the next one read.
struct SafeDIToolLibraryValueOfEachRoundTests: ~Copyable {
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

	/// `Hall` makes `lamp`, or forwards it, and builds `next`, whose place `window` the app fills with a type that reads `lamp`.
	/// `Pole`, at the place of the library type `Porch`, holds a builder of `Hall`, which is on the loop too.
	@Test(arguments: App.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenFillOfAnotherLibraryTypeLeadsBackIntoTheLoop(app: App, reversed: Bool) async throws {
		let ownTree = LibraryOwnTreeApp(name: "value-of-each-round", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: ownTree.name,
			modules: ownTree.modules(reversed: reversed),
			oneModule: ownTree.oneModule(reversed: reversed),
			probe: ownTree.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// Types built in line between `Room` and `Attic` lengthen the loop. Each call of the library's tree is read once, so twice the
	/// types take twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachCallOnceForWhatEachRoundBuilds_whenLoopGrows() async throws {
		var counts = [Int]()
		for ledges in [8, 16, 32] {
			let app = App(testDescription: "\(ledges) ledges", ledges: ledges)
			let ownTree = LibraryOwnTreeApp(name: "long-loop-with-value-of-each-round", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			counts.append(work.recorded.reduce(0) { $1.step == .findingVariantsBuiltInEachRound ? $0 + $1.elementCount : $0 })
		}
		#expect(counts == [94, 142, 238])
	}

	// MARK: Apps

	struct App: CustomTestStringConvertible {
		var testDescription: String
		var builderInAttic = "SendableInstantiator<Hall>"
		var builderInPole = "SendableInstantiator<Hall>"
		var roomInHall = "Room"
		var lampInHall = "@Instantiated let lamp: Lamp"
		var houseMakesLamp = false
		/// How many types stand between `Room` and `Attic`, each built in line.
		var ledges = 0

		static let all = [
			App(testDescription: "both builders are `Sendable`"),
			App(testDescription: "both builders are `Sendable`, and the library type makes a value too", houseMakesLamp: true),
			App(testDescription: "the place's type holds a plain builder", builderInPole: "Instantiator<Hall>"),
			App(testDescription: "each round builds the next with a plain builder", roomInHall: "Instantiator<Room>"),
			App(testDescription: "each round forwards the value, and builds the next with a plain builder", roomInHall: "Instantiator<Room>", lampInHall: "@Forwarded let lamp: Lamp"),
		]

		var text: String {
			"""
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(Self.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(Self.type("Lamp", []))
			\((0..<ledges).map { Self.type("Ledge\($0)", ["@Instantiated let next: \($0 + 1 < ledges ? "Ledge\($0 + 1)" : "Attic")"]) }.joined(separator: "\n"))
			\(Self.type("Room", ["@Instantiated let attic: \(ledges > 0 ? "Ledge0" : "Attic")", "@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
			\(Self.type("Attic", ["@Instantiated let next: \(builderInAttic)"]))
			\(Self.type("Hall", ["@Instantiated let next: \(roomInHall)", "@Instantiated let porch: Porch", lampInHall]))
			\(Self.type("Pole", conformance: "Post", ["@Instantiated let back: \(builderInPole)"]))
			\(Self.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"] + (houseMakesLamp ? ["@Instantiated let lamp: Lamp"] : [])))
			// module: App package: shop
			import Porches
			import Houses
			\(Self.type("Pane", conformance: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: conformance, declarations)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
