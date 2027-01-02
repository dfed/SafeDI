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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app and a library that each declare a library type of one name:
/// `LoopValueWalk` tells the two apart by the module whose code calls them, never by name.
///
/// `Base` declares `Banner`. `Yard` declares the seam `Tower`, which has a place for a `Banner`, or builds a `Loft` that has
/// it. `Porches` declares `Porch`, which opens that `Tower`, and `Shop` the seam `Mall`, which builds `Porch`. `App` imports
/// `Base` and `Shop`, so that it never sees `Yard`’s `Tower`, and declares a `Tower` of its own. Every type’s name starts with
/// `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: the type of the banner in `Yard`’s tower.
///
/// The axes of the shape matrix the draw draws:
/// - Who fills the place: drawn, `Shop`, `Yard` itself, or `App`. SafeDI takes the two towers for one where the app fills it
///   (`isRefused`), and stops with an error that says to rename one.
/// - Where the place lies: drawn, in `Tower` or in a type that it builds.
/// - How `Porch` holds `Tower`: drawn, as an instance or by either builder.
/// - Whether the place is required: drawn.
/// - Whether `Porch` is a library type too: drawn.
/// - What the app’s `Tower` is: drawn, the root, or a library type that the root holds as an instance or opens; and whether
///   it leads to `Mall` or stands beside it.
/// - Declaration order: drawn, for all types at once.
///
/// Cells not drawn, each with its reason:
/// - The other integrations: the SwiftPM plugin reads the files of both modules for the app, and SafeDI says that two
///   modules declare the type (`SafeDIToolDuplicateTypeNameTests`). A Tuist project lists both modules for a root as well.
/// - An app that fills the place in another way than `isRefused` says: SafeDI stops it with errors of its own about the two
///   types, or Swift refuses what it generates, as it refuses release 2.4.6’s.
/// - One module: it cannot declare two types of one name.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and no walk follows its values.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLibraryTypeNameOfAppDraw {
	/// "TwoTower" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F546F776572

	/// The module that declares what fills the place.
	enum Filler: CaseIterable, Equatable {
		case shop
		case yard
		case app
	}

	/// How a type holds a tower.
	enum Holding: CaseIterable, Equatable {
		case instance
		case builder
		case sendableBuilder
	}

	/// What the app’s own tower is.
	enum OwnTower: CaseIterable, Equatable {
		case root
		case heldByRoot
		case openedByRoot
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let filler: Filler
		let isPlaceBeneathTower: Bool
		let holding: Holding
		let isPlaceRequired: Bool
		let isPorchLibraryType: Bool
		let ownTower: OwnTower
		/// Whether the app’s own tower builds `Mall`, in place of the root.
		let ownTowerLeadsToMall: Bool
		let isReversed: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// Whether SafeDI stops the app: it takes the two towers for one while it fills the app’s own, and the code that it
		/// would write hands `nil` to `Yard`’s.
		var isRefused: Bool {
			switch filler {
			case .shop, .yard: false
			case .app: true
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// The app fills the place in one graph of ten.
		let filler: Filler = random.percentChance(10) ? .app : random.element(of: [.shop, .yard])
		let isPlaceBeneathTower = random.percentChance(50)
		let holding = random.element(of: Holding.allCases)
		let isPlaceRequired = random.percentChance(50)
		let isPorchLibraryType = random.percentChance(50)
		let ownTower = random.element(of: OwnTower.allCases)
		let ownTowerLeadsToMall = random.percentChance(50)
		return Draw(
			seed: seed,
			filler: filler,
			isPlaceBeneathTower: isPlaceBeneathTower && filler != .app,
			holding: filler == .app ? .sendableBuilder : holding,
			isPlaceRequired: isPlaceRequired && filler != .app,
			isPorchLibraryType: isPorchLibraryType,
			ownTower: ownTower,
			ownTowerLeadsToMall: ownTowerLeadsToMall || ownTower == .root || filler == .app,
			isReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle, as the Bazel rule runs the tool: a module’s run is told of every module
	/// beneath it, and of which of them it imports.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "library type name of app seed \(draw.seed)",
			modules: modules(of: draw),
			isToldOfModulesBeneath: true,
			probePaths: [probePath(of: draw)],
		)
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let library = "@Instantiable(generateDependencyTree: true)"
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String = "", _ members: [(attribute: String, label: String, type: String)]) -> String {
			let members = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String) -> (attribute: String, label: String, type: String) {
			(attribute: "@Instantiated", label: label, type: "\(prefix)\(type)")
		}
		let place = draw.isPlaceRequired
			? (attribute: "@Instantiated", label: "banner", type: "any \(prefix)Banner")
			: (attribute: "@Instantiated(onlyIfAvailable: true)", label: "banner", type: "(any \(prefix)Banner)?")
		func filling(_ module: Filler) -> [String] {
			draw.filler == module
				? [declaration(of: "SaleBanner", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Banner).self])", conformance: ", \(prefix)Banner", [])]
				: []
		}
		let tower = switch draw.holding {
		case .instance: (attribute: "@Instantiated", label: "tower", type: "\(prefix)Tower")
		case .builder: (attribute: "@Instantiated", label: "tower", type: "Instantiator<\(prefix)Tower>")
		case .sendableBuilder: (attribute: "@Instantiated", label: "tower", type: "SendableInstantiator<\(prefix)Tower>")
		}
		let yard = draw.isPlaceBeneathTower
			? [declaration(of: "Loft", [place]), declaration(of: "Tower", macro: library, [instantiated("loft", "Loft")])]
			: [declaration(of: "Tower", macro: library, [place])]
		let mall = [instantiated("mall", "Mall")]
		let session = [instantiated("session", "Session")]
		let root = "@Instantiable(isRoot: true)"
		let app = switch draw.ownTower {
		case .root:
			[declaration(of: "Tower", macro: root, session + mall)]
		case .heldByRoot, .openedByRoot:
			[
				declaration(of: "Tower", macro: library, session + (draw.ownTowerLeadsToMall ? mall : [])),
				declaration(of: "Root", macro: root, [draw.ownTower == .heldByRoot
						? instantiated("own", "Tower")
						: (attribute: "@Instantiated", label: "own", type: "Instantiator<\(prefix)Tower>")] + (draw.ownTowerLeadsToMall ? [] : mall)),
			]
		}
		func module(_ name: String, imports: [String], _ content: [String]) -> ModuleFixture {
			ModuleFixture(
				name: name,
				packageName: "shop",
				swiftFileContent: [((imports + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined() + "\n") + content.joined(separator: "\n")],
				dependencies: imports,
			)
		}
		return [
			module("Base", imports: [], ["public protocol \(prefix)Banner: AnyObject, Sendable {}\n"]),
			module("Yard", imports: ["Base"], yard + filling(.yard)),
			module("Porches", imports: ["Yard"], [declaration(of: "Porch", macro: draw.isPorchLibraryType ? library : "@Instantiable", [tower])]),
			module("Shop", imports: ["Base", "Porches"], [declaration(of: "Mall", macro: library, [instantiated("porch", "Porch")])] + filling(.shop)),
			module("App", imports: ["Base", "Shop"], [declaration(of: "Session", [])] + app + filling(.app)),
		]
	}

	/// The probe of `draw`’s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let own = switch draw.ownTower {
		case .root: "\(prefix)Tower()"
		case .heldByRoot: "\(prefix)Root()\(draw.ownTowerLeadsToMall ? ".own" : "")"
		case .openedByRoot: "\(prefix)Root()\(draw.ownTowerLeadsToMall ? ".own.instantiate()" : "")"
		}
		let tower = switch draw.holding {
		case .instance: "tower"
		case .builder, .sendableBuilder: "tower.instantiate()"
		}
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "the banner of the yard’s tower",
			expression: "((\(own).mall.porch.\(tower)\(draw.isPlaceBeneathTower ? ".loft" : "").banner as (any \(prefix)Banner)?).map { String(describing: type(of: $0)) } ?? \"none\")",
			expected: "\(prefix)SaleBanner",
		)
	}
}
