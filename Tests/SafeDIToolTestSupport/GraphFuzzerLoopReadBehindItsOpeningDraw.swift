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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop that the library opens at one type and that a fill
/// opens at another in a `@Sendable` function, where the types of the loop have places for the app to fill. SafeDI once refused
/// the library where the step back to the type that it opens is a plain builder and that type, or one between the two, has a
/// place: no type of the loop had a level for that place in the function.
///
/// `Kit`’s seam `Porch` has the place `post`. `Feature`’s `Room`, `Attic` and, in half of the seeds, `Hall` open each other in a
/// ring, and one of them opens `Porch` through a `Sendable` builder. `Pole` fills `post` and opens one of the ring’s types
/// through a `Sendable` builder. The seam `House` opens the ring at one of its types. The ring’s types have the place `window`,
/// which `App` fills with `Pane`, a reader of a value of `Root`’s. Every type’s name starts with `S<seed>_`, so that the
/// comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether each `window` on the way has a `Pane` of its own that holds `Root`’s value, over three rounds
/// of the ring, and over three ways back through `Pole`.
///
/// The axes of the shape matrix the draw draws:
/// - How many types the ring has, which of them have the place, which one `House` opens, which one `Pole` opens and which one
///   opens `Porch`: drawn.
/// - How each type holds the next: drawn, through an instantiator or, but for the last, lazily.
/// - Declaration order: drawn, whether each type declares its place before the next type.
/// - Two parents: drawn, `Window` beneath two types of the ring (`Attic` and `Room`: seeds 1, 3 and 5), and a type of the ring
///   beneath the one before it and `House` or `Pole` (`Room`: seeds 5, 7 and 14).
/// - Whether `window` is built only if available: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A ring held lazily all around: SafeDI refuses it, in one module too.
/// - A plain builder in `Pole`: no function of the loop is `@Sendable`.
/// - A value that a round binds: `GraphFuzzerLaterRoundValueDraw` and `GraphFuzzerValueHandedOnDraw` draw those.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopReadBehindItsOpeningDraw {
	/// "RingOpen" in ASCII.
	static let randomSeedMask: UInt64 = 0x52696E674F70656E

	/// One type of the ring.
	struct RingType: Equatable {
		let name: String
		let hasPlace: Bool
		let declaresPlaceFirst: Bool
		let holdsNextLazily: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The ring’s types, each of which opens the next one, and the last the first.
		let ring: [RingType]
		/// The positions in the ring of the type that `House` opens, of the one that `Pole` opens and of the one with the `Porch`.
		let opened: Int
		let openedByPole: Int
		let withPorch: Int
		let windowIsOnlyIfAvailable: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let names = random.percentChance(50) ? ["Room", "Attic", "Hall"] : ["Room", "Attic"]
		let positions = Array(names.indices)
		let alwaysWithPlace = random.element(of: positions)
		return Draw(
			seed: seed,
			ring: positions.map { position in
				RingType(
					name: names[position],
					hasPlace: random.percentChance(65) || position == alwaysWithPlace,
					declaresPlaceFirst: random.percentChance(50),
					holdsNextLazily: random.percentChance(30) && position != names.count - 1,
				)
			},
			opened: random.element(of: positions),
			openedByPole: random.element(of: positions),
			withPorch: random.element(of: positions),
			windowIsOnlyIfAvailable: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "loop read behind its opening seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let library = isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(place.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let window = draw.windowIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: instantiated("window", "any \(prefix)Window")
		let kit = [
			"public protocol \(prefix)Post: Sendable {}\n",
			declaration(of: "Porch", macro: library, [instantiated("post", "any \(prefix)Post")]),
		]
		let ring = draw.ring.enumerated().map { position, type in
			let next = instantiated("next", "\(type.holdsNextLazily ? "LazilyInstantiated" : "Instantiator")<\(prefix)\(draw.ring[(position + 1) % draw.ring.count].name)>")
			let place = type.hasPlace ? [window] : []
			let porch = position == draw.withPorch ? [instantiated("porch", "SendableInstantiator<\(prefix)Porch>")] : []
			return declaration(of: type.name, (type.declaresPlaceFirst ? place + [next] : [next] + place) + porch)
		}
		let feature = ["public protocol \(prefix)Window: Sendable {}\n"] + ring + [
			declaration(of: "Pole", fulfilling: "Post", [instantiated("back", "SendableInstantiator<\(prefix)\(draw.ring[draw.openedByPole].name)>")]),
			declaration(of: "House", macro: library, [instantiated("first", "Instantiator<\(prefix)\(draw.ring[draw.opened].name)>")]),
		]
		let app = [
			declaration(of: "Value"),
			declaration(of: "Pane", fulfilling: "Window", [Member(attribute: "@Received", label: "value", type: "\(prefix)Value")]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [
				instantiated("value", "\(prefix)Value"),
				instantiated("house", "\(prefix)House"),
			]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", kit + feature + app, dependencies: [])]
			: [
				module("Kit", kit, dependencies: []),
				module("Feature", feature, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Feature", "Kit"]),
			]
	}

	/// The probes of `draw`'s graph: one that goes round the ring, and one that comes back through `Pole` each time.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		return [("round the ring", false), ("back through Pole", true)].map { name, leadsThroughPole in
			var statements = [
				"var panes = [\(prefix)Pane]()",
				"func note(_ window: Any) { if let pane = window as? \(prefix)Pane, pane.value === root.value, !panes.contains(where: { $0 === pane }) { panes.append(pane) } }",
			]
			var position = draw.opened
			var visit = "root.house.first.instantiate()"
			var windowCount = 0
			var waysThroughPole = 0
			for step in 0..<12 where waysThroughPole < 4 {
				statements.append("let type\(step) = \(visit)")
				if draw.ring[position].hasPlace {
					statements.append("note(type\(step).window as Any)")
					windowCount += 1
				}
				if leadsThroughPole, position == draw.withPorch {
					visit = "(type\(step).porch.instantiate().post as! \(prefix)Pole).back.instantiate()"
					position = draw.openedByPole
					waysThroughPole += 1
				} else {
					visit = "type\(step).next.\(draw.ring[position].holdsNextLazily ? "instance" : "instantiate()")"
					position = (position + 1) % draw.ring.count
				}
			}
			statements.append("_ = \(visit)")
			statements.append("return \"\\(panes.count) windows\"")
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "windows \(name)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: "\(windowCount) windows",
			)
		}
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
