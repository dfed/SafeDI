import Foundation
import Testing
@testable import SafeDICore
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
		try await compareWithOneModule(app, reversed: reversed)
	}

	@Test(arguments: App.allWithoutReaderBeneathThePlace, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheTypeAtThePlace_whenItsLevelCannotHoldTheBuilderAndOnlyAnotherTypeReadsIt(app: App, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
	}

	@Test(arguments: [App.behindSendableBuilder, .behindSendableBuilderAndPlainly], [false, true])
	mutating func generate_throwsError_whenAppsTypeReadsTheBuilderBehindSendableBuilder(app: App, reversed: Bool) async {
		var app = app
		app.paneReadsBuilder = true
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `hallBuilder: Instantiator<Hall>?`, which `Room` declares outside the `@Sendable` function that builds `wallBuilder: SendableErasedInstantiator<(), any Wall>`, and SafeDI hands the builder for `Brick`’s `window: any Window` (`window` of `windowSendableBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):16:2: note: `Room` declares `hallBuilder: Instantiator<Hall>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsError_whenRoomBuildsTheBuilderAfterAnotherBuilderWhoseTreeReadsIt(required: Bool) async {
		var app = App.builtAfterAnotherBuilder
		app.paneRequiresBuilder = required
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `hallBuilder: Instantiator<Hall>\(required ? "" : "?")`, which `Room` builds only after `House`’s tree calls the builder for `Brick`’s `window: any Window` (`window` of `windowBuilder`), so SafeDI does not hand it to that builder. Instantiate `hallBuilder` on a type above `House`, and receive it on `Room` in place of its @Instantiated declaration, so that the caller’s tree builds it; declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies; or declare `hallBuilder` before `porchBuilder` in `Room`.
			\(fixtures["Houses"]!["Houses.swift"]):17:2: note: `Room` declares `hallBuilder: Instantiator<Hall>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Root`’s mock calls the public mock of `House`, since no other module can call `Room`’s initializer, and is told the same
	/// as the app’s root above.
	@Test
	mutating func mock_throwsErrorOfProduction_whenRoomBuildsTheBuilderAfterAnotherBuilderWhoseTreeReadsIt() async {
		var app = App.builtAfterAnotherBuilder
		app.paneRequiresBuilder = true
		let text = app.text
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable(generateMock: .public)")
			.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(generateMock: true)")
			.replacingOccurrences(of: "public init(porchBuilder: Instantiator<Porch>, hallBuilder:", with: "init(porchBuilder: Instantiator<Porch>, hallBuilder:")
		let modules = LibraryOwnTreeApp(name: "builder-beneath-public-mock", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `hallBuilder: Instantiator<Hall>`, which `Room` builds only after `House`’s tree calls the builder for `Brick`’s `window: any Window` (`window` of `windowBuilder`), so SafeDI does not hand it to that builder. Instantiate `hallBuilder` on a type above `House`, and receive it on `Room` in place of its @Instantiated declaration, so that the caller’s tree builds it; declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies; or declare `hallBuilder` before `porchBuilder` in `Room`.
			\(fixtures["Houses"]!["Houses.swift"]):17:2: note: `Room` declares `hallBuilder: Instantiator<Hall>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheBuilder_whenRoomBuildsItBeforeAnotherBuilderWhoseTreeReadsIt() async throws {
		try await compareWithOneModule(App.builtAfterAnotherBuilder, reversed: true)
	}

	/// Where `Hall` asks for what fills its own places, `hallBuilder` is still being built.
	@Test
	mutating func generate_throwsError_whenAppsTypeRequiresTheBuilderThatItsOwnTreeCannotHandOn() async {
		var app = App.builtAfterAnotherBuilder
		app.paneRequiresBuilder = true
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: true)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `hallBuilder: Instantiator<Hall>`, which SafeDI hands the builder for `Brick`’s `window: any Window` (`window` of `windowBuilder`) only on some of the ways on which `House`’s tree builds `Brick`. Receive it on `Pane` with `@Received(onlyIfAvailable: true) let hallBuilder: Instantiator<Hall>?`, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: App.allBehindAnotherLibrarysSendableBuilder, [false, true])
	mutating func generate_throwsError_whenAppsTypeReadsTheBuilderAlsoBehindAnotherLibrarysSendableBuilder(app: App, required: Bool) async {
		var app = app
		app.paneReadsBuilder = true
		app.paneRequiresBuilder = required
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: true)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let findings = [
				"""
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `hallBuilder: Instantiator<Hall>\(required ? "" : "?")`, which `Room` declares outside the `@Sendable` function that builds `wallBuilder: SendableErasedInstantiator<(), any Wall>`, and SafeDI hands the builder for `Brick`’s \(app.windowOfBrick) only what that function binds. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
				\(fixtures["Houses"]!["Houses.swift"]):\(app.lineOfRoom):2: note: `Room` declares `hallBuilder: Instantiator<Hall>` here.
				""",
			]
			let findingsOfRoundsBuiltAgain = [
				"""
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `hallBuilder: Instantiator<Hall>\(required ? "" : "?")`, which `Room` declares between the builder for `Hall`’s `wall: any Wall` (`wall` of `wallBuilder`) and the call by which `Room` instantiates `Hall` again (`hallBuilder`), but that call passes the builder on as module `Houses` fills it, which cannot hand it `Room`’s values. \(required ? "Declare `@Received let hallBuilder: Instantiator<Hall>` on `Hall`, with `hallBuilder` declared above every `Hall`, so SafeDI hands it to the builder; receive it only if available on `Hall` and `Pane`, with `@Received(onlyIfAvailable: true) let hallBuilder: Instantiator<Hall>?`; or" : "Declare `@Received(onlyIfAvailable: true) let hallBuilder: Instantiator<Hall>?` on `Hall`, so SafeDI hands it to the builder, or") declare an @Instantiable type that fulfills `Wall` in module `Halls` or a module it lists among its SafeDI dependencies.
				\(fixtures["Houses"]!["Houses.swift"]):\(app.lineOfRoom):2: note: `Room` declares `hallBuilder: Instantiator<Hall>` here.
				""",
			]
			return (findings + (app.placeBuildsRoomAgain ? findingsOfRoundsBuiltAgain : [])).joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsError_whenLibrarysOwnTypeReadsTheBuilderOnlyIfAvailableBehindSendableBuilder() async {
		var app = App.behindAnotherLibrarysSendableBuilder
		app.types[0].declarations.insert(App.reads, at: 0)
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: true)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):6:2: error: @Received property `window: any Window` cannot be received inside a `@Sendable` function in chain: House -> Room -> Porch -> Brick. `Porch`’s tree builds `wallBuilder: SendableErasedInstantiator<(), any Wall>` on `Porch` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `hallBuilder: Instantiator<Hall>` on `Room`, because `Instantiator<Hall>` is not `Sendable`. Declare `hallBuilder` on `Room` as `SendableInstantiator<Hall>` to fix. `SendableInstantiator<Hall>` builds `Hall` in a `@Sendable` function, so what the tree of `Hall` receives from outside that function must be `Sendable` too.
			\(fixtures["Houses"]!["Houses.swift"]):17:2: note: `hallBuilder: Instantiator<Hall>` is declared here
			\(fixtures["Houses"]!["Houses.swift"]):7:2: error: @Received property `hallBuilder: Instantiator<Hall>?` cannot be received inside a `@Sendable` function in chain: House -> Room -> Porch -> Brick. `Porch`’s tree builds `wallBuilder: SendableErasedInstantiator<(), any Wall>` on `Porch` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `hallBuilder: Instantiator<Hall>` on `Room`, because `Instantiator<Hall>` is not `Sendable`. Declare `hallBuilder` on `Room`, and this property, as `SendableInstantiator<Hall>` to fix. `SendableInstantiator<Hall>` builds `Hall` in a `@Sendable` function, so what the tree of `Hall` receives from outside that function must be `Sendable` too.
			\(fixtures["Houses"]!["Houses.swift"]):17:2: note: `hallBuilder: Instantiator<Hall>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInProportionToTheCalls_whenManyLibraryTypesHoldThePlaceBehindSendableBuilders() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			var app = App.behindAnotherLibrarysSendableBuilder
			app.beforeBuilder = (0..<count).map { "@Instantiated let porch\($0): Porch" }
			let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: true)
			let workLog = GenerationWorkLog(of: [.answeringReadsFromAbove])
			try await GenerationWork.$observer.withValue(workLog.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(workLog.recorded.map(\.elementCount).reduce(0, +))
		}
		#expect(steps == [115, 155, 235])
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

	/// `Yard` hands its own builder to the place that `Path` fills, and `Brick`’s place takes it from there. No type of its module
	/// fills `Hall`’s `roof`, though, so `Tile` can’t get it.
	@Test(arguments: [false, true])
	mutating func generate_throwsError_whenLibraryTypeMakesTheLoopsBuilderAgainAndPassesThePlaceThatReadsItOn(reversed: Bool) async {
		let modules = LibraryOwnTreeApp(name: "builder-beneath-library", text: App.builderMadeByAnotherLibraryToo.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):11:2: error: `Tile` receives `hallBuilder: Instantiator<Hall>`, which `Yard` builds where it calls `Hall`, but `Yard` passes the builder for `Hall`’s `roof: any Roof` (`roof` of `roofBuilder`) on from its own caller, which cannot hand it `Yard`’s values. Declare `@Received let hallBuilder: Instantiator<Hall>` on `Hall`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Roof` in module `Halls` or a module it lists among its SafeDI dependencies, so `Yard` fills the builder itself.
			\(fixtures["Halls"]!["Halls.swift"]):\(reversed ? 20 : 19):2: note: `Yard` declares `hallBuilder: Instantiator<Hall>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Apps

	/// The types of `House`’s module, and how the app’s `Pane` reads the builder.
	struct App: CustomTestStringConvertible {
		var testDescription: String
		/// The places that `Hall`’s module declares protocols for.
		var places = ["wall"]
		/// The places of `Hall` itself, where another library of its module has some of the places alone.
		var hallPlaces: [String]?
		/// What `Hall` declares, where it isn’t each of its places by value.
		var hallDeclarations: [String]?
		/// Other library types of `Hall`’s module.
		var libraries = [(name: String, conformance: String?, declarations: [String])]()
		/// What `House`’s module declares: each type with the protocol of the place it fulfills.
		var types: [(name: String, conformance: String?, declarations: [String])]
		var builder = "Instantiator<Hall>"
		var paneRequiresBuilder = false
		var paneReadsBuilder = true
		/// What `House` declares beside `room`.
		var besideRoom = [String]()
		/// What `Room` declares before `hallBuilder`.
		var beforeBuilder = [String]()
		/// What an error says of `Brick`’s place, and
		/// the line of `Room`.
		var windowOfBrick = "`window: any Window` (`window` of `windowSendableBuilder`)"
		/// Whether the type at the loop’s place builds `Room` again, which declares the builder that `Pane` reads.
		var placeBuildsRoomAgain = false
		var lineOfRoom = 16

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

		/// `Yard`, a library type of `Hall`’s module, makes the builder again beside a place of its own.
		static let builderMadeByAnotherLibraryToo = App(
			testDescription: "another library type makes the builder too",
			places: ["wall", "roof", "gate"],
			hallPlaces: ["wall", "roof"],
			libraries: [
				(name: "Porch", conformance: nil, declarations: ["@Instantiated let wall: any Wall"]),
				(name: "Yard", conformance: nil, declarations: ["@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated let gate: any Gate"]),
			],
			types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires]), ("Path", "Gate", ["@Instantiated let porch: Porch"])],
			paneReadsBuilder: false,
			beforeBuilder: ["@Instantiated let yard: Yard"],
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
			App(
				testDescription: "a library type that receives the builder has a place whose type builds another library with the loop’s place",
				places: ["wall", "roof", "gate"],
				hallPlaces: ["wall", "roof"],
				libraries: [
					(name: "Porch", conformance: nil, declarations: ["@Instantiated let wall: any Wall"]),
					(name: "Yard", conformance: nil, declarations: [requires, "@Instantiated let gate: any Gate"]),
				],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires]), ("Path", "Gate", ["@Instantiated let porch: Porch"])],
				beforeBuilder: ["@Instantiated let yard: Yard"],
			),
		]

		static let wallBuilder = #"@Instantiated(fulfilledByType: "Brick") let wallBuilder: SendableErasedInstantiator<(), any Wall>"#
		/// `Hall` makes `Brick` in a `@Sendable` function, which cannot capture the plain builder that `Room` holds.
		static let behindSendableBuilder = App(
			testDescription: "the place is held by a Sendable builder",
			places: ["wall", "roof"],
			hallDeclarations: [wallBuilder, "@Instantiated let roof: any Roof"],
			types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
			paneReadsBuilder: false,
		)
		static let behindSendableBuilderAndPlainly = App(
			testDescription: "a Sendable builder and a value hold what one type fills",
			places: ["wall", "roof"],
			hallDeclarations: [wallBuilder, "@Instantiated let wall: any Wall", "@Instantiated let roof: any Roof"],
			types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
			paneReadsBuilder: false,
		)
		/// `Porch`’s `Brick` stands above `hallBuilder` and `Hall`’s beneath it, so only one of the two ways hands `Pane` the builder.
		static let builtAfterAnotherBuilder = App(
			testDescription: "Room builds the builder after another one whose tree reads it",
			places: ["wall", "roof"],
			libraries: [(name: "Porch", conformance: nil, declarations: ["@Instantiated let wall: any Wall"])],
			types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
			beforeBuilder: ["@Instantiated let porchBuilder: Instantiator<Porch>"],
		)
		/// `Porch` makes a `Brick` in a `@Sendable` function, beside the builder whose places the other `Brick`s fill.
		static let behindAnotherLibrarysSendableBuilder = App(
			testDescription: "the loop’s place is held by value, and another library’s by a Sendable builder",
			places: ["wall", "roof"],
			libraries: [(name: "Porch", conformance: nil, declarations: [wallBuilder])],
			types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
			paneReadsBuilder: false,
			beforeBuilder: ["@Instantiated let porch: Porch"],
		)
		static let allBehindAnotherLibrarysSendableBuilder = [
			behindAnotherLibrarysSendableBuilder,
			behindAnotherLibrarysSendableBuilder.changed("the place is built only if available") { app in
				app.types[0].declarations = ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]
				app.windowOfBrick = "`window: (any Window)?` (`window` of `windowOptionalSendableBuilder`)"
			},
			behindAnotherLibrarysSendableBuilder.changed("the type at the loop’s place builds the round’s type again") { app in
				app.types[0].declarations.append("@Instantiated let roomBuilder: Instantiator<Room>")
				app.placeBuildsRoomAgain = true
				app.lineOfRoom = 17
			},
			behindAnotherLibrarysSendableBuilder.changed("the library above holds a builder of the same label") { app in
				app.besideRoom = ["@Instantiated let hallBuilder: Instantiator<Hall>"]
			},
			behindAnotherLibrarysSendableBuilder.changed("a builder makes the second library") { app in
				app.beforeBuilder = ["@Instantiated let porchBuilder: Instantiator<Porch>"]
			},
		]
		static let allWithoutReaderBeneathThePlace = [
			twoTypesOfOneLabel,
			behindAnotherLibrarysSendableBuilder,
			App(
				testDescription: "both libraries hold the place in builders, and a builder makes the second library",
				places: ["wall", "roof"],
				hallDeclarations: [#"@Instantiated(fulfilledByType: "Brick") let wallBuilder: ErasedInstantiator<(), any Wall>"#, "@Instantiated let roof: any Roof"],
				libraries: [(name: "Porch", conformance: nil, declarations: [wallBuilder])],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
				paneReadsBuilder: false,
				beforeBuilder: ["@Instantiated let porchBuilder: Instantiator<Porch>"],
			),
			behindSendableBuilder,
			behindSendableBuilderAndPlainly,
			App(
				testDescription: "the place is held by a Sendable builder and its type is built outside the loop too",
				places: ["wall", "roof"],
				hallDeclarations: [wallBuilder, "@Instantiated let roof: any Roof"],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
				paneReadsBuilder: false,
				besideRoom: ["@Instantiated let brick: Brick"],
			),
			App(
				testDescription: "a Sendable builder beside the loop’s makes the type at the loop’s place",
				places: ["wall", "roof"],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
				paneReadsBuilder: false,
				beforeBuilder: ["@Instantiated let brickBuilder: SendableInstantiator<Brick>"],
			),
			App(
				testDescription: "the place stands on another library type behind a Sendable builder",
				places: ["wall", "roof"],
				hallDeclarations: ["@Instantiated let atticBuilder: SendableInstantiator<Attic>", "@Instantiated let roof: any Roof"],
				libraries: [(name: "Attic", conformance: nil, declarations: ["@Instantiated let wall: any Wall"])],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires])],
				paneReadsBuilder: false,
			),
			App(
				testDescription: "a library type that receives the builder has a place whose type builds the Sendable builder’s library",
				places: ["wall", "roof", "gate"],
				hallPlaces: ["wall", "roof"],
				libraries: [
					(name: "Porch", conformance: nil, declarations: [wallBuilder]),
					(name: "Yard", conformance: nil, declarations: [requires, "@Instantiated let gate: any Gate"]),
				],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires]), ("Path", "Gate", ["@Instantiated let porch: Porch"])],
				paneReadsBuilder: false,
				beforeBuilder: ["@Instantiated let yard: Yard"],
			),
			App(
				testDescription: "a library type that receives the builder has a place whose type builds the Sendable builder’s library and the type at its place",
				places: ["wall", "roof", "gate"],
				hallPlaces: ["wall", "roof"],
				libraries: [
					(name: "Porch", conformance: nil, declarations: [wallBuilder]),
					(name: "Yard", conformance: nil, declarations: [requires, "@Instantiated let gate: any Gate"]),
				],
				types: [("Brick", "Wall", [window]), ("Tile", "Roof", [requires]), ("Path", "Gate", ["@Instantiated let porch: Porch", "@Instantiated let brick: Brick"])],
				paneReadsBuilder: false,
				beforeBuilder: ["@Instantiated let yard: Yard"],
			),
		]

		var text: String {
			let protocols = places.map(\.localizedCapitalized) + (libraries.isEmpty ? [] : ["Post"])
			return """
			// module: Halls package: shop
			\(protocols.map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"))
			\(Self.type("Hall", isLibraryType: true, hallDeclarations ?? (hallPlaces ?? places).map { "@Instantiated let \($0): any \($0.localizedCapitalized)" }))
			\(libraries.map { Self.type($0.name, isLibraryType: true, conformance: $0.conformance, $0.declarations) }.joined(separator: "\n"))
			// module: Houses package: shop
			import Halls
			public protocol Window: Sendable {}
			\(types.map { Self.type($0.name, conformance: $0.conformance, $0.declarations) }.joined(separator: "\n"))
			\(Self.type("Room", beforeBuilder + ["@Instantiated let hallBuilder: \(builder)"]))
			\(Self.type("House", isLibraryType: true, ["@Instantiated let room: Room"] + besideRoom))
			// module: App package: shop
			import Halls
			import Houses
			\(Self.type("Pane", conformance: "Window", !paneReadsBuilder ? [] : [paneRequiresBuilder ? "@Received let hallBuilder: \(builder)" : "@Received(onlyIfAvailable: true) let hallBuilder: \(builder)?"]))
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		private func changed(_ testDescription: String, by change: (inout App) -> Void) -> App {
			var app = self
			app.testDescription = testDescription
			change(&app)
			return app
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: conformance, declarations)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: App, reversed: Bool) async throws {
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
}
