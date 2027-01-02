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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a place inside a fill that two ways lead to, where the fill of
/// another place of the same call builds the library type again, itself, through another library type, or both: a
/// library’s list of places holds the place once, with what its second way tells of the label
/// (`SeamSignature.Hole.factsOfOtherWays`).
///
/// `Kit`’s seam `Hall` has the place `first` and builds the seam `Shelf`, which has the place `second`; the seam `Relay`
/// builds `Shelf` too. In `Middle`, `Cupboard` fills `first` and builds `Shelf` again, and `Drawer` fills `second` and leads
/// to the place `gadget` through its own `Holder` and through `Left`’s. `App`’s `LiveGadget` fills `gadget` and receives
/// `lamp`. Every type’s name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `LiveGadget` on one way from one `Shelf` holds the `lamp` nearest above it on that
/// way, or `nil` where that way has none.
///
/// The axes of the shape matrix the draw draws:
/// - How `Cupboard` builds `Shelf` again: drawn (`WayBack`), and whether it holds what it builds by value or through an
///   instantiator (`cupboardHoldsBuilders`).
/// - Whether one of the two ways binds the label: drawn (`leftBindsLamp`), and which way `Drawer` declares first.
/// - Which types above bind the label: drawn (`above`, `cupboardBindsLamp`).
/// - How the value is read: drawn, required or only if available, which some way may have none for.
/// - Declaration order: drawn, but for `Cupboard`’s.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `Cupboard` binding `lamp` after what it builds: SafeDI refuses it, as release 2.4.6 refuses either order, and
///   `SafeDIToolSeamReenteredFillTests` holds the error.
/// - A label that both ways bind, or forward: `GraphFuzzerPlaceOverSeveralWaysDraw` draws those.
/// - A loop, and a `Sendable` way back: `GraphFuzzerFillCallsLibraryItFillsDraw` draws them.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerFillBuildsLibraryAgainDraw {
	/// "FillAgai" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C41676169

	/// How `Cupboard` builds `Shelf` again.
	enum WayBack: CaseIterable, Equatable {
		case direct
		case throughRelay
		case both
	}

	/// Which type above `Hall` binds `lamp`.
	enum Above: CaseIterable, Equatable {
		case nothing
		case host
		case root
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let wayBack: WayBack
		let cupboardHoldsBuilders: Bool
		let leftBindsLamp: Bool
		let leftBindsLampFirst: Bool
		let drawerDeclaresLeftFirst: Bool
		/// Not `nothing` where the read is required: a way that binds no `lamp` itself reads this one.
		let above: Above
		let cupboardBindsLamp: Bool
		let readIsOnlyIfAvailable: Bool
		let hallDeclaresPlaceFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let readIsOnlyIfAvailable = random.percentChance(60)
		return Draw(
			seed: seed,
			wayBack: random.element(of: WayBack.allCases),
			cupboardHoldsBuilders: random.percentChance(50),
			leftBindsLamp: random.percentChance(70),
			leftBindsLampFirst: random.percentChance(50),
			drawerDeclaresLeftFirst: random.percentChance(50),
			above: random.element(of: readIsOnlyIfAvailable ? Above.allCases : [.host, .root]),
			cupboardBindsLamp: random.percentChance(50),
			readIsOnlyIfAvailable: readIsOnlyIfAvailable,
			hallDeclaresPlaceFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "fill builds library again seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit`, `Middle` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let library = isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
		let lamp = Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp")
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func fulfilling(_ type: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", _ members: [Member] = []) -> String {
			"""
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let first = instantiated("first", "any \(prefix)First")
		let shelf = instantiated("shelf", "\(prefix)Shelf")
		let kit = [
			"public protocol \(prefix)First {}\n",
			"public protocol \(prefix)Second {}\n",
			declaration(of: "Shelf", macro: library, [instantiated("second", "any \(prefix)Second")]),
			declaration(of: "Relay", macro: library, [shelf]),
			declaration(of: "Hall", macro: library, draw.hallDeclaresPlaceFirst ? [first, shelf] : [shelf, first]),
		]
		let builtAgain = waysBack(of: draw).map { label, type in
			draw.cupboardHoldsBuilders ? instantiated("\(label)Builder", "Instantiator<\(prefix)\(type)>") : instantiated(label, "\(prefix)\(type)")
		}
		let holder = instantiated("holder", "\(prefix)Holder")
		let left = instantiated("left", "\(prefix)Left")
		let lampOfLeft = draw.leftBindsLamp ? [lamp] : []
		let middle = [
			"public protocol \(prefix)Gadget {}\n",
			declaration(of: "Lamp"),
			declaration(of: "Holder", [instantiated("gadget", "any \(prefix)Gadget")]),
			declaration(of: "Left", draw.leftBindsLampFirst ? lampOfLeft + [holder] : [holder] + lampOfLeft),
			declaration(of: "Cupboard", macro: fulfilling("First"), conformances: ", \(prefix)First", (draw.cupboardBindsLamp ? [lamp] : []) + builtAgain),
			declaration(of: "Drawer", macro: fulfilling("Second"), conformances: ", \(prefix)Second", draw.drawerDeclaresLeftFirst ? [left, holder] : [holder, left]),
			declaration(of: "Host", macro: library, (draw.above == .host ? [lamp] : []) + [instantiated("hall", "\(prefix)Hall")]),
		]
		let app = [
			declaration(of: "LiveGadget", macro: fulfilling("Gadget"), conformances: ", \(prefix)Gadget", [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
					: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp"),
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", (draw.above == .root ? [lamp] : []) + [instantiated("host", "\(prefix)Host")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", kit + middle + app, dependencies: [])]
			: [
				module("Kit", kit, dependencies: []),
				module("Middle", middle, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Kit", "Middle"]),
			]
	}

	/// The probes of `draw`’s graph: one for each way to the place from each `Shelf`.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let lampAbove: String? = switch draw.above {
		case .nothing: nil
		case .host: "root.host.lamp"
		case .root: "root.lamp"
		}
		let shelvesOfCupboard = waysBack(of: draw).map { label, type in
			let built = "cupboard.\(label)\(draw.cupboardHoldsBuilders ? "Builder.instantiate()" : "")"
			return (name: "\(label) of the cupboard", expression: type == "Shelf" ? built : "\(built).shelf", lamp: draw.cupboardBindsLamp ? "cupboard.lamp" : lampAbove)
		}
		return ([(name: "shelf of the hall", expression: "root.host.hall.shelf", lamp: lampAbove)] + shelvesOfCupboard).flatMap { shelf in
			[("left.holder", draw.leftBindsLamp ? "drawer.left.lamp" : shelf.lamp), ("holder", shelf.lamp)].map { way, lamp in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(way) of the \(shelf.name)",
					expression: "{ (root: \(prefix)Root) -> String in let cupboard = root.host.hall.first as! \(prefix)Cupboard; _ = cupboard; let drawer = \(shelf.expression).second as! \(prefix)Drawer; let gadget = drawer.\(way).gadget as! \(prefix)LiveGadget; return \(lamp.map { "gadget.lamp === \($0)" } ?? "gadget.lamp == nil") ? \"its way’s lamp\" : \"another lamp\" }(\(prefix)Root())",
					expected: "its way’s lamp",
				)
			}
		}
	}

	/// The label and the type of what `Cupboard` builds to reach `Shelf` again.
	private static func waysBack(of draw: Draw) -> [(label: String, type: String)] {
		switch draw.wayBack {
		case .direct: [("shelf", "Shelf")]
		case .throughRelay: [("relay", "Relay")]
		case .both: [("shelf", "Shelf"), ("relay", "Relay")]
		}
	}

	/// What starts the name of each of the graph’s types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "T")\(draw.seed)_"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
