import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// `Room` builds a `Hall`, a library type of another module, through a builder, and a type beneath a place of `Hall` reads
/// that builder. Inline, the builder’s function makes it again for each `Hall`, so what the app builds beneath gets it too.
struct SafeDIToolLibraryBuilderBeneathCalledLibraryTests: ~Copyable {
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

	@Test(arguments: App.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheBuilder_whenTypeBeneathCalledLibraryTypeReadsIt(app: App, reversed: Bool) async throws {
		let ownTree = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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

	@Test(arguments: [false, true])
	mutating func generate_throwsError_whenAppsTypeReadsLabelThatTwoLoopsBindToBuildersOfTwoTypes(reversed: Bool) async {
		var app = App.twoTypesOfOneLabel
		app.paneReadsBuilder = true
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):21:2: error: SafeDI fills every place of the builder for `Brick`’s `window: any Window` (`window` of `windowBuilder`) with one function, which reads `hallBuilder`, but the types above those places declare it in forms one value cannot carry: `hallBuilder: Instantiator<Shed>` (`Yard`) and `hallBuilder: Instantiator<Hall>` (`Room`). Declare `hallBuilder: Instantiator<Shed>` on each, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):26:2: note: `Room` declares `hallBuilder: Instantiator<Hall>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Apps

	/// The types of `House`’s module, and how the app’s `Pane` reads the builder.
	struct App: CustomTestStringConvertible {
		let testDescription: String
		/// The places that `Hall`’s module declares protocols for.
		var places = ["wall"]
		/// The places of `Hall` itself, where another library of its module has some of the places alone.
		var hallPlaces: [String]?
		/// Other library types of `Hall`’s module.
		var libraries = [(name: String, conformance: String?, declarations: [String])]()
		/// What `House`’s module declares: each type with the protocol of the place it fulfills.
		let types: [(name: String, conformance: String?, declarations: [String])]
		var builder = "Instantiator<Hall>"
		var paneRequiresBuilder = false
		var paneReadsBuilder = true
		/// What `House` declares beside `room`.
		var besideRoom = [String]()

		static let reads = "@Received(onlyIfAvailable: true) let hallBuilder: Instantiator<Hall>?"
		static let window = "@Instantiated let window: any Window"

		static let requires = "@Received let hallBuilder: Instantiator<Hall>"
		static let shed = (name: "Shed", conformance: String?.none, declarations: ["@Instantiated let wall: any Wall"])
		static let yard = (name: "Yard", conformance: String?.none, declarations: ["@Instantiated let hallBuilder: Instantiator<Shed>"])
		/// `Room` and `Yard` each make a builder of one label again, for two types, and one type fills the places of both.
		static let twoTypesOfOneLabel = App(
			testDescription: "two loops bind the label to builders of two types",
			places: ["wall", "roof", "floor"],
			hallPlaces: ["wall", "roof"],
			libraries: [(name: "Shed", conformance: nil, declarations: ["@Instantiated let wall: any Wall", "@Instantiated let floor: any Floor"])],
			types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires]), ("Slab", "Floor", ["@Received let hallBuilder: Instantiator<Shed>"]), yard],
			paneReadsBuilder: false,
			besideRoom: ["@Instantiated let yard: Yard"],
		)

		static let all = [
			App(
				testDescription: "the type at the place reads it",
				types: [("Brick", "Wall", [reads, window])],
			),
			App(
				testDescription: "the type at the place and the app’s type require it",
				types: [("Brick", "Wall", [requires, window])],
				paneRequiresBuilder: true,
			),
			App(
				testDescription: "the app’s type alone requires it",
				types: [("Brick", "Wall", [reads, window])],
				paneRequiresBuilder: true,
			),
			App(
				testDescription: "a Sendable builder",
				types: [("Brick", "Wall", ["@Received(onlyIfAvailable: true) let hallBuilder: SendableInstantiator<Hall>?", window])],
				builder: "SendableInstantiator<Hall>",
			),
			App(
				testDescription: "a type further down reads it",
				types: [("Brick", "Wall", ["@Instantiated let beam: Beam"]), ("Beam", nil, [reads, window])],
			),
			App(
				testDescription: "a loop beneath the place",
				types: [("Brick", "Wall", [reads, "@Instantiated let beamBuilder: Instantiator<Beam>", window]), ("Beam", nil, ["@Instantiated let brickBuilder: Instantiator<Brick>", window])],
			),
			App(
				testDescription: "a type further down and the app’s type require it",
				types: [("Brick", "Wall", ["@Instantiated let beam: Beam"]), ("Beam", nil, [requires, window])],
				paneRequiresBuilder: true,
			),
			App(
				testDescription: "a second place whose type doesn’t read it",
				places: ["wall", "roof"],
				types: [("Brick", "Wall", [reads, window]), ("Tile", "Roof", [window])],
			),
			App(
				testDescription: "a second library beneath the first",
				libraries: [("Porch", nil, ["@Instantiated let post: any Post"])],
				types: [("Brick", "Wall", ["@Instantiated let porch: Porch"]), ("Pole", "Post", [reads, window])],
			),
			App(
				testDescription: "a library type at the place",
				libraries: [("Porch", "Wall", ["@Instantiated let post: any Post"])],
				types: [("Pole", "Post", [reads, window])],
			),
			App(
				testDescription: "the type at the place is built outside the loop too",
				places: ["wall", "roof"],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
				besideRoom: ["@Instantiated let brick: Brick"],
			),
			App(
				testDescription: "the type at the place fills a library outside the loop too",
				places: ["wall", "roof"],
				libraries: [shed],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
				besideRoom: ["@Instantiated let shed: Shed"],
			),
			twoTypesOfOneLabel,
		]

		var text: String {
			let protocols = places.map(\.localizedCapitalized) + (libraries.isEmpty ? [] : ["Post"])
			return """
			// module: Halls package: shop
			\(protocols.map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"))
			\(Self.type("Hall", isLibraryType: true, (hallPlaces ?? places).map { "@Instantiated let \($0): any \($0.localizedCapitalized)" }))
			\(libraries.map { Self.type($0.name, isLibraryType: true, conformance: $0.conformance, $0.declarations) }.joined(separator: "\n"))
			// module: Houses package: shop
			import Halls
			public protocol Window: Sendable {}
			\(types.map { Self.type($0.name, conformance: $0.conformance, $0.declarations) }.joined(separator: "\n"))
			\(Self.type("Room", ["@Instantiated let hallBuilder: \(builder)"]))
			\(Self.type("House", isLibraryType: true, ["@Instantiated let room: Room"] + besideRoom))
			// module: App package: shop
			import Halls
			import Houses
			\(Self.type("Pane", conformance: "Window", !paneReadsBuilder ? [] : [paneRequiresBuilder ? "@Received let hallBuilder: \(builder)" : "@Received(onlyIfAvailable: true) let hallBuilder: \(builder)?"]))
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
