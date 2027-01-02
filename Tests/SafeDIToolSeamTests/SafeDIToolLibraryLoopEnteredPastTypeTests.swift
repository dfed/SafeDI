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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A loop that is entered past the type which opens it again: `House` opens a `Yard`, whose `Passage` leads through a `Door`, a
/// library type of its own, to a `Foyer` that opens a `Yard` again. `House` can open a `Foyer` too, by a builder. Only that
/// builder’s way holds the mat that the `Foyer` makes, so a `House` that opens its `Yard` first handed the loop a way without
/// it, and the app’s window stood there without the mat. Whether an app builds doesn’t depend on the order of the properties: it
/// builds where no order loses the mat.
struct SafeDIToolLibraryLoopEnteredPastTypeTests: ~Copyable {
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

	@Test(arguments: House.allLosingMat, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBetweenRoundsOfCycle_whenHouseCanOpenYardBeforeWayToFoyerIsAtHand(house: House, reversed: Bool) async {
		let modules = Self.app(house).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			house.typesOpeningYard.map { typeOpeningYard in
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let mat: Mat?", in: "App", of: modules)):2: error: `RealWindow` receives `mat: Mat?`, which `Foyer` declares between where `\(typeOpeningYard)` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI can hand the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the `mat` of an earlier level of that cycle. Move `RealWindow` to module `Homes` or a module that `Homes` lists among its SafeDI dependencies.
				\(fixtures["Homes"]!.compilerPath(of: "Homes.swift")):\(Self.line(of: "public let mat: Mat", in: "Homes", of: modules)):2: note: `Foyer` declares `mat: Mat` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: House.allHandingMat, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsWindowMatOfItsOwnRound_whenEveryOrderHasWayToFoyerAtHandBeforeYardOpens(house: House, reversed: Bool) async throws {
		let app = Self.app(house)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = "{ (foyer: Foyer) -> [Bool] in [(foyer.yard.passage.instantiate().window as! RealWindow).mat === foyer.mat, ({ (foyer: Foyer) -> Bool in (foyer.yard.passage.instantiate().window as! RealWindow).mat === foyer.mat })(foyer.yard.passage.instantiate().door.instantiate().hall as! Foyer)] }(Root().house.\(house == .openingCellarWithCorridor ? "cellar." : "")foyerBuilder.instantiate())"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// The steps that the loop’s other checks take grow with the ways round it, which an app without a yard beside the loop shows.
	/// Looking for what the ways made for the yard leave out adds to them in line with the loop’s length.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForWaysMadeWithoutValuesInLineWithLoop_whenLoopLeadsThroughManyTypes() async throws {
		var steps = [[Int]]()
		for gateCount in [8, 16, 32] {
			var stepsOfHouses = [Int]()
			for house in [House.openingFoyerOnly, .openingYard] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.app(house, gateCount: gateCount, isMatRead: false).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfHouses.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfHouses)
		}
		// The labels that a type on the way to a place binds are numbered once for each list of them, however many ways lead past it (2e845470a0).
		#expect(steps == [[2_692, 4_346], [5_380, 8_042], [13_060, 17_738]])
	}

	// MARK: Apps

	/// How `House` opens the loop.
	enum House: String, CustomTestStringConvertible {
		case openingYard
		/// By a corridor that opens the yard.
		case openingYardOfCorridor
		/// By a corridor that makes the foyer’s builder too.
		case openingCorridorWithFoyerBuilder
		/// With a lamp, which the way of the foyer’s builder takes where `House` makes it first.
		case makingLamp
		/// Beside a cellar that makes the foyer’s builder. The cellar has the whole way at hand, and `House` opens the yard without it.
		case openingYardBesideCellar
		/// By the foyer alone.
		case openingFoyerOnly
		/// By a corridor that receives the foyer’s builder, so that no order opens the yard first.
		case openingCorridorReceivingFoyerBuilder
		/// With another builder for the foyer beside that. In either order one of the two builders comes first and takes nothing.
		case makingTwoFoyerBuilders
		/// By a cellar, with a lamp beside it. The cellar makes the foyer’s builder and a corridor that receives it, so that no order opens
		/// a yard past the cellar.
		case openingCellarWithCorridor

		static let allLosingMat = [House.openingYard, .openingYardOfCorridor, .openingCorridorWithFoyerBuilder, .makingLamp, .openingYardBesideCellar]
		static let allHandingMat = [House.openingFoyerOnly, .openingCorridorReceivingFoyerBuilder, .makingTwoFoyerBuilders, .openingCellarWithCorridor]

		var testDescription: String {
			rawValue
		}

		/// The types at which the errors’ ways to the window open the first yard.
		fileprivate var typesOpeningYard: [String] {
			switch self {
			case .openingYard, .makingLamp, .openingYardBesideCellar: ["Foyer", "House"]
			case .openingYardOfCorridor, .openingCorridorWithFoyerBuilder: ["Corridor", "Foyer"]
			case .openingFoyerOnly, .openingCorridorReceivingFoyerBuilder, .makingTwoFoyerBuilders, .openingCellarWithCorridor: []
			}
		}

		fileprivate var properties: [String] {
			switch self {
			case .openingYard: ["yard: Yard", "foyerBuilder: Instantiator<Foyer>"]
			case .openingYardOfCorridor: ["corridor: Corridor", "foyerBuilder: Instantiator<Foyer>"]
			case .openingCorridorWithFoyerBuilder: ["corridor: Corridor"]
			case .makingLamp: ["lamp: Lamp", "foyerBuilder: Instantiator<Foyer>", "yard: Yard"]
			case .openingFoyerOnly: ["foyerBuilder: Instantiator<Foyer>"]
			case .openingCorridorReceivingFoyerBuilder: ["foyerBuilder: Instantiator<Foyer>", "corridor: Corridor"]
			case .makingTwoFoyerBuilders: ["foyerBuilder: Instantiator<Foyer>", "otherFoyerBuilder: Instantiator<Foyer>", "corridor: Corridor"]
			case .openingYardBesideCellar: ["yard: Yard", "cellar: Cellar"]
			case .openingCellarWithCorridor: ["lamp: Lamp", "cellar: Cellar"]
			}
		}

		fileprivate var propertiesOfCorridor: [String] {
			switch self {
			case .openingCorridorWithFoyerBuilder: ["foyerBuilder: Instantiator<Foyer>", "yard: Yard"]
			case .openingYard, .openingYardOfCorridor, .makingLamp, .openingYardBesideCellar, .openingFoyerOnly, .openingCorridorReceivingFoyerBuilder, .makingTwoFoyerBuilders, .openingCellarWithCorridor: ["yard: Yard"]
			}
		}

		fileprivate var propertiesReceivedByCorridor: [String] {
			switch self {
			case .openingCorridorReceivingFoyerBuilder, .makingTwoFoyerBuilders, .openingCellarWithCorridor: ["foyerBuilder: Instantiator<Foyer>"]
			case .openingYard, .openingYardOfCorridor, .openingCorridorWithFoyerBuilder, .makingLamp, .openingYardBesideCellar, .openingFoyerOnly: []
			}
		}

		fileprivate var propertiesOfCellar: [String] {
			switch self {
			case .openingCellarWithCorridor: ["foyerBuilder: Instantiator<Foyer>", "corridor: Corridor"]
			case .openingYard, .openingYardOfCorridor, .openingCorridorWithFoyerBuilder, .makingLamp, .openingYardBesideCellar, .openingFoyerOnly, .openingCorridorReceivingFoyerBuilder, .makingTwoFoyerBuilders: ["foyerBuilder: Instantiator<Foyer>"]
			}
		}
	}

	/// With `gateCount` types between the yard and its passage.
	private static func app(_ house: House, gateCount: Int = 0, isMatRead: Bool = true) -> LibraryOwnTreeApp {
		let passage = ["passage: Instantiator<Passage>"]
		let gates = (0..<gateCount).map { type("Gate\($0)", holding: $0 + 1 < gateCount ? ["gate\($0 + 1): Gate\($0 + 1)"] : passage) }
		let modules: [(name: String, declarations: [String])] = [
			("Doors", [
				"public protocol Hall: AnyObject {}",
				type("Door", "generateDependencyTree: true", holding: ["hall: any Hall"]),
			]),
			("Homes", [
				"public protocol Window: AnyObject {}",
				type("Mat", holding: []),
				type("Lamp", holding: []),
				type("Passage", holding: ["window: any Window", "door: Instantiator<Door>"]),
				type("Foyer", "fulfillingAdditionalTypes: [(any Hall).self]", conformingTo: "Hall", holding: ["mat: Mat", "yard: Yard"]),
				type("Yard", holding: gateCount > 0 ? ["gate0: Gate0"] : passage),
				type("Corridor", holding: house.propertiesOfCorridor, receiving: house.propertiesReceivedByCorridor),
				type("Cellar", holding: house.propertiesOfCellar),
				type("House", "generateDependencyTree: true", holding: house.properties),
			] + gates),
			("App", [
				"""
				@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
				public final class RealWindow: Instantiable, Window {
					public init(\(isMatRead ? "mat: Mat?" : "")) { \(isMatRead ? "self.mat = mat" : "") }
				\(isMatRead ? "\t@Received(onlyIfAvailable: true) public let mat: Mat?" : "")
				}
				""",
				type("Root", "isRoot: true", holding: ["house: House"]),
			]),
		]
		let text = modules.enumerated().flatMap { index, module in
			["// module: \(module.name) package: Town"] + modules.prefix(index).map { "import \($0.name)" } + module.declarations
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "loop-entered-past-type-\(house.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo protocols: String = "", holding properties: [String], receiving receivedProperties: [String] = []) -> String {
		let labels = (receivedProperties + properties).map { $0.prefix { $0 != ":" } }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(protocols.isEmpty ? "" : ", \(protocols)") {
			public init(\((receivedProperties + properties).joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
		\((receivedProperties.map { "\t@Received public let \($0)" } + properties.map { "\t@Instantiated public let \($0)" }).joined(separator: "\n"))
		}
		"""
	}

	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
