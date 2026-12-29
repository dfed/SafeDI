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
@testable import SafeDIToolTestSupport

/// `House` holds a builder of `Room` and then a `Pole`, which makes a cup and opens rooms too. The app's `Pane` in a `Room`
/// reads the cup of the `Pole` around it. A room that `House` opens leads to a `Pole` again, through what fills the place of a
/// gate, and `House` declares that `Pole` after the builder. So `House`'s plain level can't be read for it yet, and one made
/// of what is there already leaves the cup out. Where a `Sendable` builder leads to the `Pole` too, `House`'s `Sendable` level
/// returns it whole, and SafeDI reads that. Where `House` makes what `Pane` reads before both, every level of its own that leads
/// to a room takes that value, and SafeDI makes the `Pole`'s level of the one that `House` hands the builder of `Room`.
struct SafeDIToolLibraryLevelReadBeforeSiblingTests: ~Copyable {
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

	@Test(arguments: LoopOpenedBeforeSibling.allCases.filter { $0 != .cupOfPole }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneItsCup_whenHouseDeclaresPoleAfterTheBuilderOfRoom(loop: LoopOpenedBeforeSibling, reversed: Bool) async throws {
		let app = loop.app
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &filesToDelete,
		)
	}

	/// Every builder is plain and the `Pole` makes the cup. Where `House` declares the builder of `Room` first, no level holds the
	/// cup when it builds that builder. Whether an app builds must not depend on the order of properties, so SafeDI refuses the
	/// order with the `Pole` first too.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenOnlyOneOrderOfHouseHasTheCupThatPoleMakesAtHandForTheBuilderOfRoom(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `Pane` receives `cup: Cup?`, which `Pole` declares between where `House` instantiates `room: Instantiator<Room>` and where `\(reversed ? "Pole" : "Shed")` instantiates it again. Inline, the `Room` built again receives `Pole`’s `cup`, but SafeDI hands the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 25 : 24):2: note: `Pole` declares `cup: Cup` here.
			\(fixtures["App"]!["App.swift"]):7:2: error: `Pane` receives `cup: Cup?`, which `Pole` declares between where `Pole` instantiates `room: Instantiator<Room>` and where `Pole` instantiates it again. Inline, the `Room` built again receives `Pole`’s `cup`, but SafeDI hands the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 25 : 24):2: note: `Pole` declares `cup: Cup` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: LoopOpenedBeforeSibling.cupOfPole.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}

/// Which of the builders on the loop is `Sendable`, beside plain ones, or what `House` makes for `Pane` where none is.
enum LoopOpenedBeforeSibling: String, CaseIterable, CustomTestStringConvertible {
	case gate0
	case gate1
	/// `gate0` too, beside a `Gate1` that `Room` holds itself.
	case gate0BesideGateHeldItself
	case pole
	/// Every builder is plain, and `House` makes the cup.
	case cupOfHouse
	/// Every builder is plain, and `Pane` reads a title that `House` makes, while the `Pole` makes a cup that nothing reads.
	case titleOfHouse
	/// Every builder is plain, and the `Pole` makes the cup.
	case cupOfPole

	var testDescription: String {
		rawValue
	}

	var app: LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let gate1 = switch self {
		case .gate0, .pole, .cupOfHouse, .titleOfHouse, .cupOfPole: "Instantiator<Gate1>"
		case .gate1: "SendableInstantiator<Gate1>"
		case .gate0BesideGateHeldItself: "Gate1"
		}
		let gate0 = switch self {
		case .gate0, .gate0BesideGateHeldItself: "SendableInstantiator<Gate0>"
		case .gate1, .pole, .cupOfHouse, .titleOfHouse, .cupOfPole: "Instantiator<Gate0>"
		}
		let cup = "@Instantiated let cup: Cup"
		let madeByHouse = switch self {
		case .gate0, .gate1, .gate0BesideGateHeldItself, .pole, .cupOfPole: [String]()
		case .cupOfHouse: [cup]
		case .titleOfHouse: ["@Instantiated let title: Title"]
		}
		let text = """
		// module: Porches package: shop
		import SafeDI
		public protocol Post: Sendable {}
		\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
		\(type.type("Gate0", isLibraryType: true, ["@Instantiated let shed: Instantiator<Shed>"]))
		\(type.type("Gate1", isLibraryType: true, ["@Instantiated let shed: Instantiator<Shed>"]))
		// module: Houses package: shop
		import Porches
		import SafeDI
		public protocol Window: Sendable {}
		\(type.type("Cup", []))
		\(type.type("Title", []))
		\(type.type("Room", ["@Instantiated let window: any Window", "@Instantiated let gate1: \(gate1)", "@Instantiated let gate0: \(gate0)"]))
		\(type.type("Pole", conformance: "Post", fulfilling: "Post", (self == .cupOfHouse ? [] : [cup]) + ["@Instantiated let room: Instantiator<Room>"]))
		\(type.type("House", isLibraryType: true, madeByHouse + ["@Instantiated let room: Instantiator<Room>", "@Instantiated let pole: \(self == .pole ? "SendableInstantiator<Pole>" : "Pole")"]))
		// module: App package: shop
		import Houses
		import Porches
		import SafeDI
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", [self == .titleOfHouse ? "@Received(onlyIfAvailable: true) let title: Title?" : "@Received(onlyIfAvailable: true) let cup: Cup?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))

		"""
		return LibraryOwnTreeApp(name: rawValue, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
