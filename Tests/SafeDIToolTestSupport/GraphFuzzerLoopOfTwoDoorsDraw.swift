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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library whose loop leads back to its first type in two ways,
/// one through a plain builder and one through a `Sendable` one, where the app fills a place on the plain way. That place
/// is then built by plain code and by `@Sendable` code, so the library’s initializer takes both of its builders. SafeDI
/// once took the plain one alone where the plain way was declared first, and refused the app. Where `Hallway` and `Porch` open
/// their `Room` through an instantiator, SafeDI also once gave a later round’s place the level of the thread-safe way, which
/// left a place built only if available silently `nil`. `House`’s public mock takes the `Sendable` builder alone for some of
/// these graphs, and was refused, since plain code reads the place there too.
///
/// `Kit`’s seams `Front` and `Back` have the places `hall` and `yard`. `Feature`’s `Room` opens `Front` through a `Sendable`
/// builder and `Back` through a plain one. `Hallway` fills `hall`, `Porch` fills `yard`, and each holds a `Room` again.
/// `Porch`, or the `Frame` it builds, has the place `window`, which `App` fills with `Pane`, a reader of a value of `Root`’s.
/// The seam `House` builds the first `Room`. Every type’s name starts with `S<seed>_`, so that the comparator compiles many
/// seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Porch` of each of three rounds has a `Pane` of its own that holds `Root`’s value, each
/// round reached through one of the two doors.
///
/// The axes of the shape matrix the draw draws:
/// - Which door `Room` declares first: drawn.
/// - Whether `Porch` declares its place before its `Room`: drawn.
/// - Which type holds the place: drawn, `Porch` or a `Frame` that it builds.
/// - Whether `window` is built only if available: drawn.
/// - How `Hallway` and `Porch` hold their `Room`: drawn, by value and through an instantiator.
/// - Integrations: both are drawn.
/// - Two parents: always. `House`, `Hallway` and `Porch` build `Room`.
/// - A second place of `window`’s type, which `Room` itself declares: in a tree of its own (`Tree.mockWithPlaceOfRoom`). Where the
///   types hold their `Room` by value, `House`’s public mock can’t hand that `Room` the builder that it hands `Porch`, and SafeDI
///   says so (`expectedError(of:)`). Where the place is built only if available, it once built the mock with `nil` there.
/// - Trees: `Root()`, and `Root.mock()` (`Tree.mock`), which calls the public mock of `House`, and that those of `Front` and
///   `Back`, whose initializers are `internal`.
///
/// Cells not drawn, each with its reason:
/// - A place on the way through the `Sendable` builder, such as a `window` of `Hallway`’s: only `@Sendable` code builds it, so
///   its initializer takes one builder. `SafeDIToolPublicMockPlainLevelFromSendableBuilderTests` reads one in a mock.
/// - Two ways that are both plain or both `Sendable`: one builder again.
/// - A value that a round binds: `GraphFuzzerLaterRoundValueDraw` and `GraphFuzzerValueHandedOnDraw` draw those.
/// - A public mock that a test calls itself: `SafeDIToolPublicMockPlainLevelFromSendableBuilderTests` does.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopOfTwoDoorsDraw {
	/// "TwoDoors" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F446F6F7273

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let declaresPlainDoorFirst: Bool
		let declaresPlaceFirst: Bool
		/// Whether a `Frame` that `Porch` builds holds the place, rather than `Porch` itself.
		let hasFrame: Bool
		let windowIsOnlyIfAvailable: Bool
		/// Whether `Hallway` and `Porch` hold their `Room` through an instantiator, rather than by value.
		let opensRoom: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	/// What a graph of a draw declares and its probes build.
	enum Tree {
		/// `Root()`, where three modules declare the types.
		case production
		/// `Root.mock()`, where three modules declare the types and each library type has a public mock.
		case mock
		/// `mock`, where `Room` has a `window` of its own too.
		case mockWithPlaceOfRoom
		/// `Root()`, where one module declares all of the types, none of them a library’s.
		case oneModule
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			declaresPlainDoorFirst: random.percentChance(50),
			declaresPlaceFirst: random.percentChance(50),
			hasFrame: random.percentChance(50),
			windowIsOnlyIfAvailable: random.percentChance(50),
			opensRoom: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, as tree: Tree = .production) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "loop of two doors seed \(draw.seed)\(nameSuffix(of: tree))",
			modules: modules(of: draw, as: tree),
			integration: draw.integration,
			probePaths: probePaths(of: draw, as: tree),
		)
	}

	/// The first error that SafeDI reports for `draw`’s graph as `mockWithPlaceOfRoom`: where the types hold their `Room` by
	/// value, one for each of them, or one for the mock where `window` is required; `nil` where SafeDI builds the mock.
	static func expectedError(of draw: Draw) -> String? {
		guard !draw.opensRoom else { return nil }
		let prefix = typePrefix(of: draw, as: .mockWithPlaceOfRoom)
		let (cause, remedy) = draw.windowIsOnlyIfAvailable
			? (
				"the `\(prefix)Room` that `\(prefix)Hallway` holds as `room` would be built without it",
				"change the type of `\(prefix)Hallway`’s `room` to `Instantiator<\(prefix)Room>`",
			)
			: (
				"the mock builds `\(prefix)Room` again inside a `@Sendable` function, which cannot read it",
				"use `generateMock: true` on `\(prefix)House`, whose mock then takes no builder",
			)
		return "SafeDI cannot hand every `\(prefix)Room` in `\(prefix)House`’s public mock the builder that `mock()` takes for `\(prefix)Window`: \(cause). To fix this, \(remedy), or declare an @Instantiable type that fulfills `\(prefix)Window` in this module or a module it lists among its SafeDI dependencies."
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, as tree: Tree = .production) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, as: tree)
		let library = switch tree {
		case .production: "@Instantiable(generateDependencyTree: true)"
		case .mock, .mockWithPlaceOfRoom: "@Instantiable(generateDependencyTree: true, generateMock: .public)"
		case .oneModule: "@Instantiable"
		}
		let isMock = switch tree {
		case .mock, .mockWithPlaceOfRoom: true
		case .production, .oneModule: false
		}
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let initializerAccess = macro == library && isMock ? "" : "public "
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(place.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    \(initializerAccess)init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let room = instantiated("room", draw.opensRoom ? "Instantiator<\(prefix)Room>" : "\(prefix)Room")
		let window = draw.windowIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: instantiated("window", "any \(prefix)Window")
		let placeOfPorch = draw.hasFrame ? instantiated("frame", "\(prefix)Frame") : window
		let doors = [
			instantiated("front", "SendableInstantiator<\(prefix)Front>"),
			instantiated("back", "Instantiator<\(prefix)Back>"),
		]
		let kit = [
			"public protocol \(prefix)Hall: Sendable {}\n",
			"public protocol \(prefix)Yard: Sendable {}\n",
			declaration(of: "Front", macro: library, [instantiated("hall", "any \(prefix)Hall")]),
			declaration(of: "Back", macro: library, [instantiated("yard", "any \(prefix)Yard")]),
		]
		let feature = [
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "Hallway", fulfilling: "Hall", [room]),
			declaration(of: "Porch", fulfilling: "Yard", draw.declaresPlaceFirst ? [placeOfPorch, room] : [room, placeOfPorch]),
			declaration(of: "Room", (tree == .mockWithPlaceOfRoom ? [window] : []) + (draw.declaresPlainDoorFirst ? doors.reversed() : doors)),
			declaration(of: "House", macro: library, [instantiated("room", "\(prefix)Room")]),
		] + (draw.hasFrame ? [declaration(of: "Frame", [window])] : [])
		let app = [
			declaration(of: "Value"),
			declaration(of: "Pane", fulfilling: "Window", [Member(attribute: "@Received", label: "value", type: "\(prefix)Value")]),
			declaration(of: "Root", macro: isMock ? "@Instantiable(isRoot: true, generateMock: true)" : "@Instantiable(isRoot: true)", [
				instantiated("value", "\(prefix)Value"),
				instantiated("house", "\(prefix)House"),
			]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return tree == .oneModule
			? [module("App", kit + feature + app, dependencies: [])]
			: [
				module("Kit", kit, dependencies: []),
				module("Feature", feature, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Feature", "Kit"]),
			]
	}

	/// The probes of `draw`'s graph: one whose rounds go on through each door.
	static func probePaths(of draw: Draw, as tree: Tree = .production) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, as: tree)
		let room = draw.opensRoom ? "room.instantiate()" : "room"
		let call = switch tree {
		case .mock, .mockWithPlaceOfRoom: ".mock"
		case .production, .oneModule: ""
		}
		let pane = "\(draw.hasFrame ? "frame." : "")window"
		return [
			(name: "Sendable", next: "(room.front.instantiate().hall as! \(prefix)Hallway).\(room)"),
			(name: "plain", next: "porch.\(room)"),
		].map { door in
			let statements = [
				"var panes = [\(prefix)Pane]()",
				"var room = root.house.room",
				"for _ in 0..<3 { let porch = room.back.instantiate().yard as! \(prefix)Porch; if let pane = (porch.\(pane) as Any) as? \(prefix)Pane, pane.value === root.value, !panes.contains(where: { $0 === pane }) { panes.append(pane) }; room = \(door.next) }",
				"return \"\\(panes.count) of 3\"",
			]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "windows of three rounds through the \(door.name) door",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root\(call)())",
				expected: "3 of 3",
			)
		}
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, as tree: Tree) -> String {
		switch tree {
		case .production: "S\(draw.seed)_"
		case .mock: "K\(draw.seed)_"
		case .mockWithPlaceOfRoom: "R\(draw.seed)_"
		case .oneModule: "M\(draw.seed)_"
		}
	}

	/// What a graph’s name says of its tree.
	private static func nameSuffix(of tree: Tree) -> String {
		switch tree {
		case .production: ""
		case .mock: " as a mock"
		case .mockWithPlaceOfRoom: " as a mock with a place of its room"
		case .oneModule: " in one module"
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
