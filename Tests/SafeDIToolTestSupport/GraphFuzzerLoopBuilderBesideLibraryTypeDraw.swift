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

/// A draw of a library whose `Room` holds a plain builder of a `Hall`, a library type of another module, beside a second library
/// type, `Porch`, with a place that the same type fills. SafeDI once refused each of these apps where a `Sendable` builder made
/// the type at a place, though nothing beneath it read `Room`’s builder. It also once wrote code that didn’t compile where the
/// app’s type required that builder while `Room` was still building it. Where `House` builds the type outside the loop
/// too, the places inside it once lost the builder without a word.
///
/// `Halls` has the library types `Hall`, with the places `wall` and `roof`, and `Porch`, with the place `wall`. In `Houses`,
/// `Tile` fills `roof` and receives `hallBuilder`, which closes the loop, and `Brick` fills `wall`, holds a `Shade` and leaves
/// the place `window` open. The library type `House` builds the `Room`. `App` fills `window` with `Pane`. Every type’s name
/// starts with `B<seed>_`, or with `C<seed>_` where the properties are in reverse and `O<seed>_` in one module, so that the
/// comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Pane` and the `Shade` beneath the `Porch`, and beneath the `Hall` of two rounds, each hold
/// a builder that builds a `Hall`, and whether those beneath a `Brick` outside the loop hold none.
///
/// The axes of the shape matrix the draw draws:
/// - What `Room` holds of `Porch`: drawn, nothing, the type by value and a builder of it.
/// - Which of `Porch` and `hallBuilder` the `Room` declares first: drawn, and each graph is read in both property orders.
/// - How `Porch` and `Hall` make the type at `wall`: drawn, by value, through a plain builder and through a `Sendable` one.
/// - How `Pane` reads `hallBuilder`: drawn, not at all, only if available and required.
/// - Whether the library’s own `Shade` receives it only if available, beside the app’s type: drawn.
/// - Whether `window` is built only if available: drawn.
/// - Whether `House` builds a `Brick` of its own beside the `Room`, where no `hallBuilder` is in reach: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `hallBuilder` as a `SendableInstantiator`: a `Sendable` function may read it, so none of these apps is refused for that.
/// - A mock: `SafeDIToolLibraryBuilderBeneathCalledLibraryTests` compares its error with the root’s.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLoopBuilderBesideLibraryTypeDraw {
	/// "BuildrBy" in ASCII.
	static let randomSeedMask: UInt64 = 0x4275696C64724279

	/// What `Room` holds of the second library type.
	enum HeldPorch: CaseIterable, Equatable {
		case byValue
		case throughBuilder
	}

	/// How a library type makes the type at its place.
	enum MadeAtPlace: CaseIterable, Equatable {
		case byValue
		case byPlainBuilder
		case bySendableBuilder
	}

	/// How `Pane` reads the builder of `Room`.
	enum Read: CaseIterable, Equatable {
		case none
		case onlyIfAvailable
		case required
	}

	/// How a graph’s types are spelled.
	enum Form: CaseIterable, Equatable {
		case libraries
		/// Each type declares its properties in reverse.
		case librariesReversed
		/// One module declares all of the types, none of them a library’s.
		case oneModule
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `nil` where `Room` holds the builder of `Hall` alone.
		let porch: HeldPorch?
		let declaresPorchFirst: Bool
		let wallOfPorch: MadeAtPlace
		let wallOfHall: MadeAtPlace
		let read: Read
		let shadeReadsOnlyIfAvailable: Bool
		let windowIsOnlyIfAvailable: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		let houseBuildsBrick: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			porch: random.percentChance(80) ? random.element(of: HeldPorch.allCases) : nil,
			declaresPorchFirst: random.percentChance(50),
			wallOfPorch: random.element(of: MadeAtPlace.allCases),
			wallOfHall: random.percentChance(25) ? .bySendableBuilder : random.percentChance(50) ? .byPlainBuilder : .byValue,
			read: random.element(of: Read.allCases),
			shadeReadsOnlyIfAvailable: random.percentChance(40),
			windowIsOnlyIfAvailable: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			houseBuildsBrick: random.percentChance(40),
		)
	}

	/// Whether SafeDI builds the app of `draw`, by what can be handed on:
	/// - A `Sendable` function can’t read the plain builder, so nothing may read it at a place that such a function makes.
	/// - What `Porch` builds finds the builder only where `Room` makes it first. A type of the library that reads it moves it
	///   to the front. The app’s type isn’t known when the library is generated, so there the declared order counts.
	/// - A `Hall` made beneath a function that is still being built has no builder yet, so no way hands one to a type that
	///   requires it once `Porch` stands beside the loop. The `Brick` of the `House` has none either.
	static func isBuilt(_ draw: Draw, isReversed: Bool) -> Bool {
		if draw.wallOfHall == .bySendableBuilder || (draw.porch != nil && draw.wallOfPorch == .bySendableBuilder) {
			draw.read == .none && !draw.shadeReadsOnlyIfAvailable
		} else {
			switch draw.read {
			case .none:
				true
			case .onlyIfAvailable:
				draw.porch == nil || draw.shadeReadsOnlyIfAvailable || draw.declaresPorchFirst == isReversed
			case .required:
				draw.porch == nil && !draw.houseBuildsBrick
			}
		}
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, form: Form) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "loop builder beside a library type seed \(draw.seed) \(form)",
			modules: modules(of: draw, form: form),
			integration: draw.integration,
			probePaths: probePaths(of: draw, form: form),
		)
	}

	/// The modules of `draw`: `Halls`, `Houses` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, form: Form) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, form: form)
		let library = switch form {
		case .libraries, .librariesReversed:
			"@Instantiable(generateDependencyTree: true)"
		case .oneModule:
			"@Instantiable"
		}
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			let members = form == .librariesReversed ? members.reversed() : members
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
		func wall(_ made: MadeAtPlace) -> Member {
			switch made {
			case .byValue:
				instantiated("wall", "any \(prefix)Wall")
			case .byPlainBuilder:
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Brick\")", label: "wallBuilder", type: "ErasedInstantiator<(), any \(prefix)Wall>")
			case .bySendableBuilder:
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Brick\")", label: "wallBuilder", type: "SendableErasedInstantiator<(), any \(prefix)Wall>")
			}
		}
		let hallBuilder = "Instantiator<\(prefix)Hall>"
		let received = Member(attribute: "@Received", label: "hallBuilder", type: hallBuilder)
		let receivedOnlyIfAvailable = Member(attribute: "@Received(onlyIfAvailable: true)", label: "hallBuilder", type: "\(hallBuilder)?")
		let porch: [Member] = switch draw.porch {
		case .none:
			[]
		case .byValue:
			[instantiated("porch", "\(prefix)Porch")]
		case .throughBuilder:
			[instantiated("porchBuilder", "Instantiator<\(prefix)Porch>")]
		}
		let builder = [instantiated("hallBuilder", hallBuilder)]
		let window = draw.windowIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: instantiated("window", "any \(prefix)Window")
		let readByPane: [Member] = switch draw.read {
		case .none:
			[]
		case .onlyIfAvailable:
			[receivedOnlyIfAvailable]
		case .required:
			[received]
		}
		let halls = [
			"public protocol \(prefix)Wall: Sendable {}\n",
			"public protocol \(prefix)Roof: Sendable {}\n",
			declaration(of: "Hall", macro: library, [wall(draw.wallOfHall), instantiated("roof", "any \(prefix)Roof")]),
		] + (draw.porch == nil ? [] : [declaration(of: "Porch", macro: library, [wall(draw.wallOfPorch)])])
		let houses = [
			"public protocol \(prefix)Window: Sendable {}\n",
			declaration(of: "Shade", draw.shadeReadsOnlyIfAvailable ? [receivedOnlyIfAvailable] : []),
			declaration(of: "Brick", fulfilling: "Wall", [window, instantiated("shade", "\(prefix)Shade")]),
			declaration(of: "Tile", fulfilling: "Roof", [received]),
			declaration(of: "Room", draw.declaresPorchFirst ? porch + builder : builder + porch),
			declaration(of: "House", macro: library, [instantiated("room", "\(prefix)Room")] + (draw.houseBuildsBrick ? [instantiated("brick", "\(prefix)Brick")] : [])),
		]
		let app = [
			declaration(of: "Pane", fulfilling: "Window", readByPane),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [instantiated("house", "\(prefix)House")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return switch form {
		case .libraries, .librariesReversed:
			[
				module("Halls", halls, dependencies: []),
				module("Houses", houses, dependencies: ["Halls"]),
				module("App", app, dependencies: ["Halls", "Houses"]),
			]
		case .oneModule:
			[module("App", halls + houses + app, dependencies: [])]
		}
	}

	/// The probes of `draw`’s graph: one for each `Brick` that `Room` leads to, and one for that of the `House`.
	static func probePaths(of draw: Draw, form: Form) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, form: form)
		func brick(_ owner: String, _ made: MadeAtPlace) -> String {
			switch made {
			case .byValue:
				"\(owner).wall as! \(prefix)Brick"
			case .byPlainBuilder, .bySendableBuilder:
				"\(owner).wallBuilder.instantiate() as! \(prefix)Brick"
			}
		}
		func reads(_ label: String, of owner: String) -> String {
			"((\(owner).\(label) as Any) as? Instantiator<\(prefix)Hall>)?.instantiate().roof is \(prefix)Tile"
		}
		let room = "\(prefix)Root().house.room"
		let nextHall = "((\(room).hallBuilder.instantiate().roof as! \(prefix)Tile).hallBuilder.instantiate())"
		let porch: [(name: String, brick: String)] = switch draw.porch {
		case .none:
			[]
		case .byValue:
			[("the porch", brick("\(room).porch", draw.wallOfPorch))]
		case .throughBuilder:
			[("the porch", brick("\(room).porchBuilder.instantiate()", draw.wallOfPorch))]
		}
		let bricksOfRoom = (porch + [
			("the first hall", brick("\(room).hallBuilder.instantiate()", draw.wallOfHall)),
			("the next hall", brick(nextHall, draw.wallOfHall)),
		]).map { place in
			let statements = [
				"guard let pane = (brick.window as Any) as? \(prefix)Pane else { return \"no pane\" }",
				"_ = pane",
			]
				+ (draw.read == .none ? [] : ["guard \(reads("hallBuilder", of: "pane")) else { return \"no builder for the pane\" }"])
				+ (draw.shadeReadsOnlyIfAvailable ? ["guard \(reads("hallBuilder", of: "brick.shade")) else { return \"no builder for the shade\" }"] : [])
				+ ["return \"all there\""]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "what the brick of \(place.name) holds",
				expression: "{ (brick: \(prefix)Brick) -> String in \(statements.joined(separator: "; ")) }(\(place.brick))",
				expected: "all there",
			)
		}
		let bricksOutsideTheLoop = draw.houseBuildsBrick ? ["\(prefix)Root().house.brick"] : []
		return bricksOfRoom + bricksOutsideTheLoop.map { brick in
			let statements = ["guard (brick.window as Any) is \(prefix)Pane else { return \"no pane\" }"]
				+ (draw.read == .none ? [] : ["guard (brick.window as! \(prefix)Pane).hallBuilder == nil else { return \"a builder for the pane\" }"])
				+ (draw.shadeReadsOnlyIfAvailable ? ["guard brick.shade.hallBuilder == nil else { return \"a builder for the shade\" }"] : [])
				+ ["return \"no builder\""]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "what the brick of the house holds",
				expression: "{ (brick: \(prefix)Brick) -> String in \(statements.joined(separator: "; ")) }(\(brick))",
				expected: "no builder",
			)
		}
	}

	/// What starts the name of each of the graph’s types.
	private static func typePrefix(of draw: Draw, form: Form) -> String {
		switch form {
		case .libraries:
			"B\(draw.seed)_"
		case .librariesReversed:
			"C\(draw.seed)_"
		case .oneModule:
			"O\(draw.seed)_"
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
