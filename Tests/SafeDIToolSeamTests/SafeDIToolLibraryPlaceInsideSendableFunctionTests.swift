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

/// The library type `Deck` builds itself again through a `Hatch` behind a `Sendable` builder, and the `Sailor` that fills its place
/// holds the next `Deck`. The `Flag` is built only if available, and only the module `App` has a type for it, so nothing can hand
/// it to the rounds inside a `@Sendable` function. SafeDI 2.4.6 generated code for `Ships` that doesn’t compile: a call there lacks
/// its argument for the parameter `up`.
struct SafeDIToolLibraryPlaceInsideSendableFunctionTests: ~Copyable {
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

	@Test(arguments: Voyage.allCases, [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenOnlyTheAppBuildsWhatALoopInsideSendableFunctionNeeds(voyage: Voyage, reversed: Bool) async {
		let modules = voyage.app(declaringPennantIn: .app).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Ships", diagnostics: { fixtures in
			"""
			\(fixtures["Ships"]!["Ships.swift"]):\(voyage.line(reversed: reversed)):2: error: SafeDI cannot hand every `\(voyage.typeOfPlace)` in `\(voyage.libraryType)`’s dependency tree what the caller of `\(voyage.libraryType)` builds for `flag: (any Flag)?`: the tree builds `\(voyage.typeOfPlace)` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Flag` in module `Ships` or a module it lists among its SafeDI dependencies, so `\(voyage.libraryType)`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Follows the advice of the error above.
	@Test(arguments: Voyage.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenTheLibrarysModuleDeclaresItsType(voyage: Voyage, reversed: Bool) async throws {
		let app = voyage.app(declaringPennantIn: .ships)
		let hasFlag = voyage.flagsOfThreeRounds.map { "\($0) != nil" }.joined(separator: ", ")
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			// The last value says that the library hands a `Flag` in every round, so `nil` on both sides doesn’t pass.
			probe: "([\(hasFlag)], true)",
			splitProbe: "([\(hasFlag)], [\(hasFlag)].allSatisfy(\\.self))",
			filesToDelete: &files,
		)
	}

	// MARK: Apps

	enum ModuleOfPennant {
		case ships
		case app
	}

	enum Voyage: String, CaseIterable, CustomTestStringConvertible {
		/// `Deck` declares the `Flag` itself, and a second type fills its other place.
		case flagOfTheDeck
		/// `Deck` forwards a value, and `Sailor` holds the next `Deck` in a `Sendable` builder that erases it.
		case sailorHoldsErasedDeck
		/// `Hatch` receives a value that only `Root` builds.
		case hatchReceivesChart
		/// `Sailor` holds the next `Deck` in a `Sendable` builder, and a second type fills the other place of `Deck`.
		case twoFills

		var testDescription: String {
			rawValue
		}

		/// The library type whose tree the error names.
		var libraryType: String {
			switch self {
			case .flagOfTheDeck: "Deck"
			case .sailorHoldsErasedDeck, .hatchReceivesChart, .twoFills: "Ship"
			}
		}

		/// The type that declares the `Flag`.
		var typeOfPlace: String {
			switch self {
			case .flagOfTheDeck: "Deck"
			case .sailorHoldsErasedDeck, .hatchReceivesChart, .twoFills: "Sailor"
			}
		}

		/// The line of the attribute the error points at.
		func line(reversed: Bool) -> Int {
			switch self {
			case .flagOfTheDeck: 5
			case .sailorHoldsErasedDeck, .hatchReceivesChart, .twoFills: reversed ? 10 : 11
			}
		}

		/// The `Flag` at each `Deck` of three rounds, by every way round.
		var flagsOfThreeRounds: [String] {
			let nextRound = { (deck: String) in waysRound.map { $0(deck) } }
			let second = nextRound(firstDeck)
			return ([firstDeck] + second + second.flatMap(nextRound)).map(flag(at:))
		}

		func app(declaringPennantIn module: ModuleOfPennant) -> LibraryOwnTreeApp {
			let pennant = Self.type("Pennant", "(fulfillingAdditionalTypes: [(any Flag).self])", conformances: ", Flag", [])
			let sections: (plans: [String], ships: [String]) = switch self {
			case .flagOfTheDeck: (
					[
						Self.type("Deck", "(generateDependencyTree: true)", [Self.hatchBuilder, Self.crew("SendableErasedInstantiator<(), any Crew>"), Self.guide("any Guide"), Self.flag]),
						Self.type("Hatch", "", [Self.deckBuilder]),
					],
					[
						Self.type("Ship", "(generateDependencyTree: true)", [Self.hatchBuilder]),
						Self.type("Sailor", Self.fulfillsCrew, conformances: ", Crew", ["@Instantiated public let hatchBuilder: Instantiator<Hatch>"]),
						Self.type("Pilot", Self.fulfillsGuide, conformances: ", Guide", [Self.deckBuilder]),
					],
				)
			case .sailorHoldsErasedDeck: (
					[
						Self.type("Deck", "(generateDependencyTree: true)", [Self.hatchBuilder, Self.crew("ErasedInstantiator<(), any Crew>"), "@Forwarded public let count: Int"]),
						Self.type("Hatch", "", [Self.deckBuilder]),
						"""
						public final class AnyDeck: @unchecked Sendable {
							public init(_ deck: Deck) { self.deck = deck }
							public let deck: Deck
						}
						""",
					],
					[
						Self.type("Ship", "(generateDependencyTree: true)", ["@Instantiated public let hatch: LazilyInstantiated<Hatch>"]),
						Self.type("Sailor", Self.fulfillsCrew, conformances: ", Crew", ["@Instantiated(fulfilledByType: \"Deck\", erasedToConcreteExistential: true) public let deckBuilder: SendableErasedInstantiator<Int, AnyDeck>", Self.flag]),
					],
				)
			case .hatchReceivesChart: (
					[
						"public struct Chart: Sendable { public init() {} }",
						Self.type("Deck", "(generateDependencyTree: true)", [Self.hatchBuilder, Self.crew("LazilyInstantiated<any Crew>")]),
						Self.type("Hatch", "", [Self.deckBuilder, "@Received(onlyIfAvailable: true) public let chart: Chart?"]),
					],
					[
						Self.type("Ship", "(generateDependencyTree: true)", ["@Instantiated public let deckBuilder: SendableInstantiator<Deck>"]),
						Self.type("Sailor", Self.fulfillsCrew, conformances: ", Crew", [Self.deckBuilder, Self.flag]),
					],
				)
			case .twoFills: (
					[
						Self.type("Deck", "(generateDependencyTree: true)", [Self.hatchBuilder, Self.crew("LazilyInstantiated<any Crew>"), Self.guide("ErasedInstantiator<(), any Guide>")]),
						Self.type("Hatch", "", [Self.deckBuilder]),
					],
					[
						Self.type("Ship", "(generateDependencyTree: true)", [Self.deckBuilder]),
						Self.type("Sailor", Self.fulfillsCrew, conformances: ", Crew", ["@Instantiated public let deckBuilder: SendableInstantiator<Deck>", Self.flag]),
						Self.type("Pilot", Self.fulfillsGuide, conformances: ", Guide", [Self.deckBuilder]),
					],
				)
			}
			let chart = """
			@Instantiable
			extension Chart: Instantiable {
				public static func instantiate() -> Chart { Chart() }
			}
			"""
			let app: [String] = switch self {
			case .flagOfTheDeck, .sailorHoldsErasedDeck, .twoFills: [Self.type("Root", "(isRoot: true)", ["@Instantiated public let ship: Ship"])]
			case .hatchReceivesChart: [chart, Self.type("Root", "(isRoot: true)", ["@Instantiated public let chart: Chart", "@Instantiated public let ship: Ship"])]
			}
			let (ofShips, ofApp): ([String], [String]) = switch module {
			case .ships: ([pennant], [])
			case .app: ([], [pennant])
			}
			let text = """
			// module: Plans package: Port
			public protocol Crew: Sendable {}
			public protocol Guide: Sendable {}
			public protocol Flag: Sendable {}
			\(sections.plans.joined(separator: "\n"))
			// module: Ships package: Port
			import Plans
			\((sections.ships + ofShips).joined(separator: "\n"))
			// module: App package: Port
			import Plans
			import Ships
			\((app + ofApp).joined(separator: "\n"))
			"""
			return LibraryOwnTreeApp(name: "place-inside-sendable-function-\(rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var firstDeck: String {
			switch self {
			case .flagOfTheDeck: "Root().ship.hatchBuilder.instantiate().deckBuilder.instantiate()"
			case .sailorHoldsErasedDeck: "Root().ship.hatch.instance.deckBuilder.instantiate(1)"
			case .hatchReceivesChart, .twoFills: "Root().ship.deckBuilder.instantiate()"
			}
		}

		/// Each way from a `Deck` to the next one.
		private var waysRound: [(String) -> String] {
			switch self {
			case .flagOfTheDeck: [
					{ "\($0).hatchBuilder.instantiate().deckBuilder.instantiate()" },
					{ "(\($0).crew.instantiate(()) as! Sailor).hatchBuilder.instantiate().deckBuilder.instantiate()" },
					{ "(\($0).guide as! Pilot).deckBuilder.instantiate()" },
				]
			case .sailorHoldsErasedDeck: [
					{ "\($0).hatchBuilder.instantiate().deckBuilder.instantiate(2)" },
					{ "(\($0).crew.instantiate(()) as! Sailor).deckBuilder.instantiate(3).deck" },
				]
			case .hatchReceivesChart: [
					{ "\($0).hatchBuilder.instantiate().deckBuilder.instantiate()" },
					{ "(\($0).crew.instance as! Sailor).deckBuilder.instantiate()" },
				]
			case .twoFills: [
					{ "\($0).hatchBuilder.instantiate().deckBuilder.instantiate()" },
					{ "(\($0).crew.instance as! Sailor).deckBuilder.instantiate()" },
					{ "(\($0).guide.instantiate(()) as! Pilot).deckBuilder.instantiate()" },
				]
			}
		}

		private func flag(at deck: String) -> String {
			switch self {
			case .flagOfTheDeck: "\(deck).flag"
			case .sailorHoldsErasedDeck: "(\(deck).crew.instantiate(()) as! Sailor).flag"
			case .hatchReceivesChart, .twoFills: "(\(deck).crew.instance as! Sailor).flag"
			}
		}

		private static let hatchBuilder = "@Instantiated public let hatchBuilder: SendableInstantiator<Hatch>"
		private static let deckBuilder = "@Instantiated public let deckBuilder: Instantiator<Deck>"
		private static let flag = "@Instantiated(onlyIfAvailable: true) public let flag: (any Flag)?"
		private static let fulfillsCrew = "(fulfillingAdditionalTypes: [(any Crew).self])"
		private static let fulfillsGuide = "(fulfillingAdditionalTypes: [(any Guide).self])"

		private static func crew(_ type: String) -> String {
			"@Instantiated(fulfilledByType: \"Sailor\") public let crew: \(type)"
		}

		private static func guide(_ type: String) -> String {
			"@Instantiated(fulfilledByType: \"Pilot\") public let guide: \(type)"
		}

		private static func type(_ name: String, _ arguments: String = "", conformances: String = "", _ declarations: [String]) -> String {
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments)
			public final class \(name): Instantiable\(conformances), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
