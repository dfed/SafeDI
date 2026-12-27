import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// `Shop` fills the place of `House`, a library type of another module, with a `Lantern`, and beneath it `Screen` builds the
/// `Room` that `House` builds again, now in `Shop`’s own functions. The loop closes on the function that builds the lantern,
/// which hands each round’s window the level of the first one.
struct SafeDIToolLibraryLoopBeneathFillTests: ~Copyable {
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

	@Test(arguments: Lamp.allCases, [false, true])
	mutating func generate_throwsUnfulfillable_whenPaneReadsLampThatLoopBeneathFillMakesAnew(lamp: Lamp, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: \(lamp.type)`, which `Screen` declares between where `Room` instantiates `light: any Light` and where `Room` instantiates it again. Inline, the `Lantern` built again receives `Screen`’s `lamp`, but SafeDI hands the builder for `Lantern`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare `\(lamp.read)` on `Lantern`, so each `Lantern` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Shops` or a module it lists among its SafeDI dependencies.
			\(fixtures["Shops"]!["Shops.swift"]):\(reversed ? 18 : 17):2: note: `Screen` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(pane: [lamp.read], lantern: [], shop: lamp.shop).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLanternOfLoopBeneathFillReceivesTheLamp(reversed: Bool) async throws {
		// The way out that the error names.
		let app = Self.app(pane: [Lamp.onlyIfAvailable.read], lantern: [Lamp.onlyIfAvailable.read], shop: [])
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

	// MARK: Lamp

	/// How the app’s `Pane` reads the lamp.
	enum Lamp: CaseIterable {
		case onlyIfAvailable
		case required

		var type: String {
			switch self {
			case .onlyIfAvailable: "Lamp?"
			case .required: "Lamp"
			}
		}

		var read: String {
			switch self {
			case .onlyIfAvailable: "@Received(onlyIfAvailable: true) let lamp: Lamp?"
			case .required: "@Received let lamp: Lamp"
			}
		}

		/// What `Shop` declares beside its house. A lamp that `Pane` requires needs one for the first round too, which every later
		/// round would then get in place of its own.
		var shop: [String] {
			switch self {
			case .onlyIfAvailable: []
			case .required: ["@Instantiated let lamp: Lamp"]
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app(pane: [String], lantern: [String], shop: [String]) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let text = """
		// module: Houses package: shop
		public protocol Light: Sendable {}
		\(type.type("Room", ["@Instantiated let light: any Light"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]))
		// module: Shops package: shop
		import Houses
		public protocol Window: Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Lantern", conformance: "Light", fulfilling: "Light", lantern + ["@Instantiated let window: any Window", "@Instantiated let screen: Instantiator<Screen>"]))
		\(type.type("Screen", ["@Instantiated let lamp: Lamp", "@Instantiated let back: Instantiator<Room>"]))
		\(type.type("Shop", isLibraryType: true, shop + ["@Instantiated let house: House"]))
		// module: App package: shop
		import Houses
		import Shops
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
		\(type.type("Root", isRoot: true, ["@Instantiated let shop: Shop"]))
		"""
		return LibraryOwnTreeApp(name: "loop-beneath-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
