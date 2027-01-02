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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library that hands a value of the app back to the app, where the app’s
/// class has the name of the library’s protocol it conforms to, or of the library’s class it inherits from: `den: Den` is then two
/// types, and one object is both.
///
/// `Plans` declares `Den` and `House`, whose tree has a place for a `Badge`. `Shops` declares `Shop`, which receives the `den` as the
/// library’s type and leads to `House` on the drawn way. `App` declares its own `Den`, and `Sticker`, which fills the place and
/// receives the app’s class. `Root` makes the `den` and `Shop`. Every type’s name starts with `T<seed>_`, so that the comparator
/// compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether `Shop`, and the sticker of each `House` that it reaches, holds the root’s `den`.
///
/// The axes of the shape matrix the draw draws:
/// - What the library’s type is, and how the library spells it: drawn, a protocol without `any`, a protocol with it, or a class.
/// - The way from `Shop` to `House`: drawn, straight; or through `Home`, which receives the `den` too and opens `House` itself and
///   through the `Shelf` of `Shops`; or through a loop, where `Home` holds `House` and opens itself through that `Shelf`.
/// - Who makes another `den`: drawn, nobody, or a library type of either module at a random depth. Above the sticker it is the
///   nearest one, which the app’s class can’t be, so SafeDI has to stop the app. Beneath the sticker it is nobody’s but its own.
/// - Where the place lies: drawn, in `House` or in one of the rooms that it builds in one another; and who fills it, the sticker
///   itself or a `Cap` of `Shops` whose own place the sticker fills.
/// - How `Shop` or `Home`, and `Shelf`, hold what they lead to: drawn, each as an instance, lazily or by a builder. The loop’s
///   `Shelf` goes on by a builder.
/// - Whether the sticker, and the library type nearest above `House` that receives the `den`, take it only if available: drawn, for
///   both at once.
/// - Declaration order: drawn, for the library’s types and for `Root`.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A sticker that requires a `den` that the library takes only if available: SafeDI stops it with an error of its own.
/// - A library that receives no `den`: the app alone hands it to the sticker then, as where no name is shared. Where such a library
///   makes one, Swift can refuse what SafeDI generates, as it refuses release 2.4.6’s.
/// - An app’s type of the name that isn’t the library’s: Swift refuses the app, as it refuses SafeDI 2.4.6’s.
/// - One module: it cannot declare two types of one name.
/// - A mock: `mock()` takes a library type’s places as its own parameters.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerAppClassHandedBackByLibraryDraw {
	/// "HandBack" in ASCII.
	static let randomSeedMask: UInt64 = 0x48616E644261636B

	typealias LibraryType = GraphFuzzerAppClassOfLibraryTypeNameDraw.LibraryType
	typealias Holding = GraphFuzzerAppClassOfLibraryTypeNameDraw.Holding
	typealias Member = GraphFuzzerAppClassOfLibraryTypeNameDraw.Member

	/// The way from `Shop` to `House`.
	enum Way: CaseIterable, Equatable {
		case straight
		case inTwoWays
		case throughLoop
	}

	/// The library type that makes a `den` of its own.
	enum Maker: Equatable {
		case nobody
		case shelf
		case home
		case house
		/// The room at this depth, where `House` builds the first one.
		case room(Int)
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let libraryType: LibraryType
		let way: Way
		let maker: Maker
		let roomCount: Int
		/// The depth of the type that has the place, where `House` is at none.
		let depthOfPlace: Int
		/// Whether a type of `Shops` fills the place, and the sticker that type’s own.
		let isStickerInsideFill: Bool
		let holding: Holding
		let shelfHolding: Holding
		let isReadOnlyIfAvailable: Bool
		let isLibraryReversed: Bool
		let isRootReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// Whether the library makes a `den` above a sticker, which takes the nearest one.
		var isStickerBeneathMaker: Bool {
			switch maker {
			case .nobody: false
			case .shelf, .home, .house: true
			case let .room(depth): depth <= depthOfPlace
			}
		}

		/// Whether SafeDI stops the app. Where no library makes the `den`, it’s right to build it.
		var isRefused: Bool {
			isStickerBeneathMaker || (!GraphFuzzerAppClassOfLibraryTypeNameDraw.takesAppClass && (way != .straight || isStickerInsideFill))
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let way = random.element(of: Way.allCases)
		let roomCount = random.integer(in: 0...2)
		let rooms = (0..<roomCount).map { Maker.room($0 + 1) }
		let makers: [Maker] = switch way {
		case .straight: [.house]
		case .inTwoWays, .throughLoop: [.shelf, .home, .house]
		}
		// A room counts as much as all the others, since only one can lie beneath the sticker.
		let maker = random.element(of: rooms.isEmpty || random.percentChance(50) ? makers : rooms)
		return Draw(
			seed: seed,
			libraryType: random.element(of: LibraryType.allCases),
			way: way,
			maker: random.percentChance(40) ? maker : .nobody,
			roomCount: roomCount,
			// Half of them at the end, where a way of more rooms leads to the place.
			depthOfPlace: random.percentChance(50) ? roomCount : random.integer(in: 0...roomCount),
			isStickerInsideFill: random.percentChance(50),
			holding: random.element(of: Holding.allCases),
			shelfHolding: way == .throughLoop ? .builder : random.element(of: Holding.allCases),
			isReadOnlyIfAvailable: random.percentChance(35),
			isLibraryReversed: random.percentChance(50),
			isRootReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "app class handed back by library seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		typealias Shared = GraphFuzzerAppClassOfLibraryTypeNameDraw
		let prefix = draw.typePrefix
		let spelling = Shared.Spelling(of: draw.libraryType, typePrefix: prefix)
		let libraryTree = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func declaration(of type: String, macro: String = "@Instantiable", isReversed: Bool, _ members: [Member]) -> String {
			Shared.declaration(of: "\(prefix)\(type)", macro: macro, isReversed ? members.reversed() : members)
		}
		func fill(_ type: String, of place: String, _ members: [Member]) -> String {
			Shared.declaration(of: "\(prefix)\(type)", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(place)).self])", conformance: ", \(prefix)\(place)", members)
		}
		func madeDen(by maker: Maker) -> [Member] {
			draw.maker == maker ? [Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pit\")", label: "den", type: spelling.libraryDen)] : []
		}
		/// What the type at `depth` holds: its place, and the next room.
		func house(at depth: Int) -> [Member] {
			(depth == draw.depthOfPlace ? [draw.isStickerInsideFill ? instantiated("lid", "any \(prefix)Lid") : instantiated("badge", "any \(prefix)Badge")] : [])
				+ (depth < draw.roomCount ? [instantiated("room", "\(prefix)Room\(depth + 1)")] : [])
		}
		let receivedDen = spelling.receivedByLibrary(onlyIfAvailable: draw.isReadOnlyIfAvailable)
		let (home, shelf, held): ([Member], [Member], Member) = switch draw.way {
		case .straight:
			([], [], draw.holding.member("house", "\(prefix)House"))
		case .inTwoWays:
			(
				(draw.maker == .home ? madeDen(by: .home) : [receivedDen])
					+ [draw.holding.member("house", "\(prefix)House"), Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "row", type: "(any \(prefix)Row)?")],
				madeDen(by: .shelf) + [draw.shelfHolding.member("house", "\(prefix)House")],
				instantiated("home", "\(prefix)Home"),
			)
		case .throughLoop:
			(
				madeDen(by: .home)
					+ [instantiated("house", "\(prefix)House"), Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Shelf\")", label: "rowBuilder", type: "ErasedInstantiator<(), any \(prefix)Row>")],
				madeDen(by: .shelf) + [draw.shelfHolding.member("home", "\(prefix)Home")],
				draw.holding.member("home", "\(prefix)Home"),
			)
		}
		let places = ["Badge", "Lid", "Row"].map { "public protocol \(prefix)\($0) {}\n" }.joined()
		let pit: [String] = draw.maker == .nobody ? [] : [spelling.libraryClass(named: "Pit")]
		let rooms: [String] = (0..<draw.roomCount).map { index in
			declaration(of: "Room\(index + 1)", isReversed: draw.isLibraryReversed, madeDen(by: .room(index + 1)) + house(at: index + 1))
		}
		let houseDeclaration = declaration(of: "House", macro: libraryTree, isReversed: draw.isLibraryReversed, madeDen(by: .house) + house(at: 0))
		let homeDeclaration: [String] = home.isEmpty ? [] : [declaration(of: "Home", macro: libraryTree, isReversed: draw.isLibraryReversed, home)]
		let plans: [[String]] = [["import SafeDI\n", spelling.libraryDeclaration, places], pit, rooms, [houseDeclaration], homeDeclaration]
		let shopDen = spelling.receivedByLibrary(onlyIfAvailable: draw.isReadOnlyIfAvailable && draw.way != .inTwoWays)
		let cap: [String] = draw.isStickerInsideFill ? [fill("Cap", of: "Lid", [instantiated("badge", "any \(prefix)Badge")])] : []
		let shelfDeclaration: [String] = shelf.isEmpty ? [] : [fill("Shelf", of: "Row", shelf)]
		let shopDeclaration = declaration(of: "Shop", macro: libraryTree, isReversed: draw.isLibraryReversed, [shopDen, held])
		let shops: [[String]] = [["import Plans\nimport SafeDI\n"], cap, shelfDeclaration, [shopDeclaration]]
		let app = [
			"import Plans\nimport SafeDI\nimport Shops\n",
			spelling.appDeclaration,
			fill("Sticker", of: "Badge", [spelling.receivedByApp(onlyIfAvailable: draw.isReadOnlyIfAvailable)]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", isReversed: draw.isRootReversed, [instantiated("den", "\(prefix)Den"), instantiated("shop", "\(prefix)Shop")]),
		]
		return [
			ModuleFixture(name: "Plans", packageName: "shop", swiftFileContentByFilePath: ["Plans.swift": plans.joined().joined(separator: "\n")]),
			ModuleFixture(name: "Shops", packageName: "shop", swiftFileContentByFilePath: ["Shops.swift": shops.joined().joined(separator: "\n")], dependencies: ["Plans"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Plans", "Shops"]),
		]
	}

	/// The probe of `draw`’s graph, which follows a loop for three rounds.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let houses: [String] = switch draw.way {
		case .straight:
			["root.shop.\(draw.holding.step(to: "house"))"]
		case .inTwoWays:
			["root.shop.home.\(draw.holding.step(to: "house"))", "(root.shop.home.row as! \(prefix)Shelf).\(draw.shelfHolding.step(to: "house"))"]
		case .throughLoop:
			(1...2).reduce(into: ["root.shop.\(draw.holding.step(to: "home"))"]) { homes, _ in
				homes.append("(\(homes[homes.count - 1]).rowBuilder.instantiate() as! \(prefix)Shelf).\(draw.shelfHolding.step(to: "home"))")
			}.map { "\($0).house" }
		}
		let holder = "house\(String(repeating: ".room", count: draw.depthOfPlace))"
		let badge = draw.isStickerInsideFill ? "(\(holder).lid as! \(prefix)Cap).badge" : "\(holder).badge"
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "dens",
			expression: """
			{ () -> String in
			    let root = \(prefix)Root()
			    func holdsTheRoots(_ den: Any?) -> String { den.map { $0 as AnyObject === root.den ? "the root’s" : "another" } ?? "none" }
			    func read(_ house: \(prefix)House) -> String { holdsTheRoots((\(badge) as! \(prefix)Sticker).den) }
			    return ([holdsTheRoots(root.shop.den)] + [\(houses.map { "read(\($0))" }.joined(separator: ", "))]).joined(separator: ", ")
			}()
			""",
			expected: Array(repeating: "the root’s", count: houses.count + 1).joined(separator: ", "),
		)
	}
}
