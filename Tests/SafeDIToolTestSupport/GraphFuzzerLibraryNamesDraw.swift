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

/// A draw of apps whose generated code must read the same whatever some of their types are called, judged by the text alone:
/// the shape of two faults where which function several calls share, or how it spells a type, followed the names.
///
/// - `Shape.twoSpellings`: `Screen`, in one library, spells its place `Detail` or `any Detail`, and `Home`, in a library
///   above, spells a place of the same type the same way or the other. Three roots of `App` hold `Screen`, `Home` or both.
///   The graph is drawn once for each order of the roots' names, and the declarations of its code must be the same but for
///   the names.
/// - `Shape.keptName`: a library keeps a type (`Desk`) to itself, which holds two places whose fills open two types of
///   another library, each of which opens `F` and `G` in an order of its own. The app declares a `Desk` too, or a library
///   between keeps another `Desk`, or both. The code must be the same as where the kept type has a name of its own
///   (`Shelf`), but for that name and for the hashes, which are made from the library's names.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, the types' properties as listed or reversed, and which place's name sorts first.
/// - Spellings: of `Detail`, with and without `any`, in each library apart.
/// - Which roots call which library type: drawn.
/// - A type under two parents: `Screen` beneath `Root`s and `Home`, `F` and `G` beneath each home.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Wrappers and only if available: the faults chose among calls of one place's level, which every form of a place shares.
/// - Values: `SafeDIToolSeamSharedLevelFunctionTests` builds the same shapes and compares their values.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
/// - Spellings of a place’s type: `GraphFuzzerSpellingDraw` draws them at a library’s place.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it.
///
/// Cost: the ordinary suite judges 120 seeds (`SafeDIToolGraphFuzzerLibraryNamesDrawTests`), with its other tests in
/// less than 150 s of processor time in a debug build.
enum GraphFuzzerLibraryNamesDraw {
	/// "LibNames" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C69624E616D6573

	/// Which of `Screen` and `Home` a root holds.
	enum Held: CaseIterable, Equatable {
		case screen
		case home
		case both
	}

	/// Who else has a type of the name that the library keeps to itself.
	enum Sharing: CaseIterable, Equatable {
		case app
		case libraryBetween
		case both
	}

	enum Shape: Equatable {
		case twoSpellings(screenSpellsAny: Bool, homeSpellsAny: Bool, held: [Held])
		case keptName(sharing: Sharing, firstPlaceSortsFirst: Bool)
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		let propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	/// The modules of a draw under one choice of names, with what makes its code comparable with the others'.
	struct Naming {
		let modules: [ModuleFixture]
		/// What each chosen name reads as in the text compared.
		let roles: [(name: String, role: String)]
		let hidesHashes: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let shape: Shape = random.percentChance(50)
			? .twoSpellings(screenSpellsAny: random.percentChance(50), homeSpellsAny: random.percentChance(50), held: (0..<3).map { _ in random.element(of: Held.allCases) })
			: .keptName(sharing: random.element(of: Sharing.allCases), firstPlaceSortsFirst: random.percentChance(50))
		return Draw(seed: seed, shape: shape, propertiesAreReversed: random.percentChance(50), integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin)
	}

	/// The graph of `draw` under each choice of names. The first stands for the others in `GraphFuzzerTemplateOracle`.
	static func namings(of draw: Draw) -> [Naming] {
		switch draw.shape {
		case let .twoSpellings(screenSpellsAny, homeSpellsAny, held):
			[["Ant", "Bee", "Cat"], ["Ant", "Cat", "Bee"], ["Bee", "Ant", "Cat"], ["Bee", "Cat", "Ant"], ["Cat", "Ant", "Bee"], ["Cat", "Bee", "Ant"]].map { names in
				Naming(
					modules: modulesOfTwoSpellings(screenSpellsAny: screenSpellsAny, homeSpellsAny: homeSpellsAny, held: held, names: names, isReversed: draw.propertiesAreReversed),
					roles: names.enumerated().map { ($1, "\($0)") },
					hidesHashes: false,
				)
			}
		case let .keptName(sharing, firstPlaceSortsFirst):
			["Shelf", "Desk"].map { name in
				Naming(
					modules: modulesOfKeptName(name, sharing: sharing, places: firstPlaceSortsFirst ? ["Alpha", "Beta"] : ["Beta", "Alpha"], isReversed: draw.propertiesAreReversed),
					roles: [(name, "Desk")],
					hidesHashes: true,
				)
			}
		}
	}

	/// The declarations that the tool writes for `App` under each choice of names, with every name as its role, sorted: a file
	/// declares its roots in the order of their names.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func declarations(of draw: Draw) async throws -> [[String]] {
		var declarations = [[String]]()
		for naming in namings(of: draw) {
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			let output = try await executeSafeDIToolMultiModuleTest(modules: naming.modules, integration: draw.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let files = (output.modules["App"]?.generatedFiles ?? [:]).sorted { $0.key < $1.key }.map { file in
				let code = naming.roles.reduce(file.value) { $0.replacing($1.name, with: $1.role) }
				return naming.hidesHashes ? code.replacing(#/_[0-9A-F]{16}/#, with: "_hash") : code
			}
			declarations.append(files.flatMap { $0.components(separatedBy: "\n\n") }.map { $0.trimmingCharacters(in: .newlines) }.sorted())
		}
		return declarations
	}

	private static func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, isReversed: Bool, isPublic: Bool = true, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
		GraphFuzzerDrawnType(name: name, role: role, fulfilled: fulfilled, properties: isReversed ? properties.reversed() : properties, isPublic: isPublic).source
	}

	private static func modulesOfTwoSpellings(screenSpellsAny: Bool, homeSpellsAny: Bool, held: [Held], names: [String], isReversed: Bool) -> [ModuleFixture] {
		let screen = GraphFuzzerDrawnType.Property.instantiated("screen", "Screen")
		let home = GraphFuzzerDrawnType.Property.instantiated("home", "Home")
		return [
			GraphFuzzerDrawnType.module("Library", [
				"public protocol Detail: AnyObject, Sendable {}\n",
				type("Screen", .library, isReversed: isReversed, [.instantiated("detail", screenSpellsAny ? "any Detail" : "Detail")]),
			]),
			GraphFuzzerDrawnType.module("Upper", [
				type("Home", .library, isReversed: isReversed, [.instantiated("other", homeSpellsAny ? "any Detail" : "Detail"), screen]),
			], dependencies: ["Library"]),
			GraphFuzzerDrawnType.module("App", [type("LiveDetail", fulfilling: "Detail", isReversed: isReversed)] + zip(names, held).map { name, held in
				let properties = switch held {
				case .screen:
					[screen]
				case .home:
					[home]
				case .both:
					[screen, home]
				}
				return type("Root\(name)", .root, isReversed: isReversed, properties)
			}, dependencies: ["Library", "Upper"]),
		]
	}

	private static func modulesOfKeptName(_ kept: String, sharing: Sharing, places: [String], isReversed: Bool) -> [ModuleFixture] {
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, isPublic: Bool = true, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			self.type(name, role, fulfilling: fulfilled, isReversed: isReversed, isPublic: isPublic, properties)
		}
		let f = GraphFuzzerDrawnType.Property.instantiated("f", "F")
		let g = GraphFuzzerDrawnType.Property.instantiated("g", "G")
		// A library's type that holds a type the library keeps can't show it.
		func keeping(_ name: String, holding kept: String) -> String {
			GraphFuzzerDrawnType(name: name, role: .library, properties: [.instantiated("kept", kept)]).source
				.replacingOccurrences(of: "public init(", with: "init(")
				.replacingOccurrences(of: "public let ", with: "let ")
		}
		let libraryBetweenShares = sharing != .app
		let outer = libraryBetweenShares
			? [GraphFuzzerDrawnType.module("Between", [type("Desk", isPublic: false, [.instantiated("outer", "Outer")]), keeping("Upper", holding: "Desk")], dependencies: ["LibraryOfF", "LibraryOfG", "Homes", "Keeping"])]
			: []
		let rootsProperties = [
			sharing == .libraryBetween ? nil : GraphFuzzerDrawnType.Property.instantiated("desk", "Desk"),
			libraryBetweenShares ? .instantiated("upper", "Upper") : .instantiated("outer", "Outer"),
		].compactMap(\.self)
		return [
			GraphFuzzerDrawnType.module("LibraryOfG", [
				"public protocol PlaceOfG: AnyObject, Sendable {}\n",
				type("Y"),
				type("G", .library, [.instantiated("y", "Y"), .instantiated("placeOfG", "any PlaceOfG")]),
			]),
			GraphFuzzerDrawnType.module("LibraryOfF", [
				"public protocol PlaceOfF: AnyObject, Sendable {}\n",
				type("X"),
				type("PartOfG", fulfilling: "PlaceOfG", [.instantiated("placeOfF", "any PlaceOfF")]),
				type("F", .library, [.instantiated("x", "X"), g]),
			], dependencies: ["LibraryOfG"]),
			GraphFuzzerDrawnType.module("Homes", [
				"public protocol PlaceOfHome: AnyObject, Sendable {}\n",
				type("PartOfF", fulfilling: "PlaceOfF", [.instantiated("placeOfHome", "any PlaceOfHome")]),
				type("HomeA", .library, [g, f]),
				type("HomeB", .library, [f, g]),
			], dependencies: ["LibraryOfF", "LibraryOfG"]),
			GraphFuzzerDrawnType.module("Keeping", [
				"public protocol PlaceAlpha: AnyObject, Sendable {}\n",
				"public protocol PlaceBeta: AnyObject, Sendable {}\n",
				type(kept, isPublic: false, [.instantiated("first", "any Place\(places[0])"), .instantiated("second", "any Place\(places[1])")]),
				keeping("Outer", holding: kept),
			]),
		] + outer + [
			GraphFuzzerDrawnType.module("App", [
				type("Fill", fulfilling: "PlaceOfHome", [.receivedOnlyIfAvailable("x", "X?"), .receivedOnlyIfAvailable("y", "Y?")]),
				type("FirstFill", fulfilling: "Place\(places[0])", [.instantiated("homeA", "HomeA")]),
				type("SecondFill", fulfilling: "Place\(places[1])", [.instantiated("homeB", "HomeB")]),
				sharing == .libraryBetween ? nil : type("Desk"),
				type("Root", .root, rootsProperties),
			].compactMap(\.self), dependencies: ["LibraryOfF", "LibraryOfG", "Homes", "Keeping"] + (libraryBetweenShares ? ["Between"] : [])),
		]
	}
}
