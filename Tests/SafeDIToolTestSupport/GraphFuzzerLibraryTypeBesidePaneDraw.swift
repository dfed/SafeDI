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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that stands beside the type that fills a place and
/// calls the library whose tree holds the place: the shape of a fault where SafeDI left a place inside the fill `nil` for good
/// and with it handed the fill none of the values that it reads.
///
/// `Plans`’ seam `Block` builds a `Home`, which `Houses`’ seam `House` fulfills, whose `Den` `Rooms`’ seam `Room` fulfills.
/// `Streets`’ seam `Street` calls `Block` and sees both. `Hall`, a seam too, calls `Street` and stands in the module of
/// `Pane`, which fulfills the window of the `Room`. The `House` holds the `Lamp`. Every type’s name starts with `S<seed>_`, so
/// that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: with whose lamp the window is built; whether the place inside the pane is, and with whose lamp; and
/// the same of the window that a hall opened by the pane leads to. SafeDI refuses a graph whose window can’t be built.
///
/// The axes of the shape matrix the draw draws:
/// - In which form the `House` holds the lamp, and the `Room` and the `Pane` receive it: drawn (`FormOfLamp`), the `Room` also
///   not at all.
/// - Which module holds `Hall` and `Pane`: drawn, the app’s own or a library between.
/// - What the pane’s own call of a library leaves to the app: drawn (`Cabinet`), nothing, or a place inside the fill, whose
///   fill reads the lamp or nothing.
/// - Whether the pane holds a builder of `Hall`, which leads back to it: drawn.
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lamp that a `Room` or a `Pane` receives as `LazilyInstantiated` where the `House` holds the value: SafeDI refuses it, as
///   it does in one module.
/// - A required window: SafeDI refuses it where the `Room` can’t hand on what the pane reads, which
///   `SafeDIToolLibraryPlaceNothingCanFillTests` tests.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLibraryTypeBesidePaneDraw {
	/// "BesidePa" in ASCII.
	static let randomSeedMask: UInt64 = 0x4265736964655061

	/// In which form a type receives the lamp.
	enum FormOfLamp: CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case lazy
	}

	/// What the library type that the pane calls leaves to the app.
	enum Cabinet: CaseIterable, Equatable {
		case none
		/// A place whose fill reads nothing.
		case withPlainKnob
		/// A place whose fill receives the lamp as the pane does.
		case withKnobThatReadsLamp
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let houseHoldsLampLazily: Bool
		/// `nil` where the room doesn’t receive the lamp.
		let roomReadsLamp: FormOfLamp?
		let paneReadsLamp: FormOfLamp
		let hallStandsInLibrary: Bool
		let cabinet: Cabinet
		let paneBuildsHallAgain: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the window can be built. The app’s type for it gets the lamp from what the `Room` receives, so a room that
		/// receives it not at all, or in a form that doesn’t give the pane’s, can’t fill the window, and SafeDI refuses the app.
		/// Release 2.4.6 left the window `nil` without a word.
		var windowIsBuilt: Bool {
			switch (roomReadsLamp, paneReadsLamp) {
			case (.none, .value), (.none, .onlyIfAvailable), (.none, .lazy): false
			case (.value, .value), (.value, .onlyIfAvailable): true
			case (.value, .lazy): false
			case (.onlyIfAvailable, .onlyIfAvailable): true
			case (.onlyIfAvailable, .value), (.onlyIfAvailable, .lazy): false
			case (.lazy, .value), (.lazy, .onlyIfAvailable), (.lazy, .lazy): true
			}
		}

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let houseHoldsLampLazily = random.percentChance(60)
		let forms = FormOfLamp.allCases.filter { houseHoldsLampLazily || $0 != .lazy }
		return Draw(
			seed: seed,
			houseHoldsLampLazily: houseHoldsLampLazily,
			roomReadsLamp: random.percentChance(15) ? nil : random.element(of: forms),
			paneReadsLamp: random.element(of: forms),
			hallStandsInLibrary: random.percentChance(50),
			cabinet: random.element(of: Cabinet.allCases),
			paneBuildsHallAgain: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library type beside pane seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The error that SafeDI gives for `draw`’s graph, or `nil` for one that it builds.
	static func rejection(of draw: Draw) -> String? {
		guard !draw.windowIsBuilt else { return nil }
		let prefix = draw.typePrefix
		let rooms = modules(of: draw).first { $0.name == "Rooms" }?.swiftFileContentByFilePath["Rooms.swift"] ?? ""
		let line = rooms.prefix(upTo: rooms.range(of: " public let window")?.lowerBound ?? rooms.startIndex).count { $0 == "\n" } + 1
		// The pane that builds the hall again can only move with what the hall leads to.
		let moved = draw.paneBuildsHallAgain ? "`\(prefix)Hall`, `\(prefix)Pane`, and `\(prefix)Street`" : "`\(prefix)Pane`"
		return "Rooms.swift:\(line):5: error: SafeDI cannot build `window: (any \(prefix)Window)?` of `\(prefix)Room` everywhere: on some way to `\(prefix)Room` through a library type of another module, it would be `nil`, although `\(prefix)Pane` fulfills it. One way to fix this is to move \(moved) to module `Rooms`, so that the code of that module builds \(draw.paneBuildsHallAgain ? "them" : "it")."
	}

	/// The modules of `draw`, each above those before it.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func onlyIfAvailable(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: label, type: "(any \(prefix)\(type))?")
		}
		func declaration(of type: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling fulfilledType: String? = nil, members: [Member] = []) -> String {
			let arguments = (isRoot ? ["isRoot: true"] : [])
				+ (isLibraryType ? ["generateDependencyTree: true"] : [])
				+ (fulfilledType.map { ["fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]"] } ?? [])
			return Self.declaration(
				of: prefix + type,
				macro: "@Instantiable" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))"),
				conformances: fulfilledType.map { ", \(prefix)\($0)" } ?? "",
				members: draw.isReversed ? members.reversed() : members,
			)
		}
		let lamp = "\(prefix)Lamp"
		func receivedLamp(as form: FormOfLamp) -> Member {
			switch form {
			case .value: Member(attribute: "@Received", label: "lamp", type: lamp)
			case .onlyIfAvailable: Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(lamp)?")
			case .lazy: Member(attribute: "@Received", label: "lamp", type: "LazilyInstantiated<\(lamp)>")
			}
		}
		let hasCabinet = draw.cabinet != .none
		let plans = [
			"import SafeDI\n",
			(["Home", "Den", "Window"] + (hasCabinet ? ["Handle"] : [])).map { "public protocol \(prefix)\($0): Sendable {}\n" }.joined(),
			declaration(of: "Lamp"),
			declaration(of: "Block", isLibraryType: true, members: [Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)House\")", label: "home", type: "ErasedInstantiator<(), any \(prefix)Home>")]),
		] + (hasCabinet ? [declaration(of: "Cabinet", isLibraryType: true, members: [onlyIfAvailable("handle", "Handle")])] : [])
		let houses = [
			"import Plans\nimport SafeDI\n",
			declaration(of: "House", isLibraryType: true, fulfilling: "Home", members: [
				instantiated("lamp", draw.houseHoldsLampLazily ? "LazilyInstantiated<\(lamp)>" : lamp),
				instantiated("den", "any \(prefix)Den"),
			]),
		]
		let rooms = [
			"import Plans\nimport SafeDI\n",
			declaration(of: "Room", isLibraryType: true, fulfilling: "Den", members: (draw.roomReadsLamp.map { [receivedLamp(as: $0)] } ?? []) + [onlyIfAvailable("window", "Window")]),
		]
		let streets = [
			"import Houses\nimport Plans\nimport Rooms\nimport SafeDI\n",
			declaration(of: "Street", isLibraryType: true, members: [instantiated("block", "\(prefix)Block")]),
		]
		let hallAndPane = [
			declaration(of: "Pane", fulfilling: "Window", members: [receivedLamp(as: draw.paneReadsLamp)]
				+ (hasCabinet ? [instantiated("cabinet", "\(prefix)Cabinet")] : [])
				+ (draw.paneBuildsHallAgain ? [instantiated("hallBuilder", "Instantiator<\(prefix)Hall>")] : [])),
			declaration(of: "Hall", isLibraryType: true, members: [instantiated("street", "\(prefix)Street")]),
		] + (hasCabinet ? [declaration(of: "Knob", fulfilling: "Handle", members: draw.cabinet == .withKnobThatReadsLamp ? [receivedLamp(as: draw.paneReadsLamp)] : [])] : [])
		let root = declaration(of: "Root", isRoot: true, members: [instantiated("hall", "\(prefix)Hall")])
		let imports = "import Houses\nimport Plans\nimport Rooms\nimport SafeDI\nimport Streets\n"
		let libraries = ["Plans", "Houses", "Rooms", "Streets"]
		let modulesAboveStreets: [(name: String, declarations: [String], dependencies: [String])] = draw.hallStandsInLibrary
			? [("Halls", [imports] + hallAndPane, libraries), ("App", ["import Halls\n" + imports, root], libraries + ["Halls"])]
			: [("App", [imports] + hallAndPane + [root], libraries)]
		let allModules: [(name: String, declarations: [String], dependencies: [String])] = [
			("Plans", plans, []),
			("Houses", houses, ["Plans"]),
			("Rooms", rooms, ["Plans"]),
			("Streets", streets, ["Plans", "Houses", "Rooms"]),
		] + modulesAboveStreets
		return allModules.map { name, declarations, dependencies in
			ModuleFixture(
				name: name,
				packageName: "town",
				swiftFileContentByFilePath: ["\(name).swift": declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: with whose lamp the window is built, whether the place inside the pane is, and the window of
	/// the hall that the pane opens again.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let instanceOfLamp = draw.paneReadsLamp == .lazy ? ".instance" : ""
		/// What `reader` says of what `path` leads to from the house that `hall` leads to.
		func probe(_ name: String, from hall: String, opening path: String, expected: String, reader: String) -> GraphFuzzerTemplateDraw.ProbePath {
			let house = "\(hall).street.block.home.instantiate() as! \(prefix)House"
			let pane = "(house.den as! \(prefix)Room).window.map({ $0 as! \(prefix)Pane })"
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ let house = \(house); let lamp = house.lamp\(draw.houseHoldsLampLazily ? ".instance" : ""); guard let pane = \(pane) else { return \"no window\" }; _ = lamp; \(path); return \(reader) }()",
				expected: expected,
			)
		}
		let firstHall = "\(prefix)Root().hall"
		let readsLampOfPane = "pane.lamp\(instanceOfLamp) === lamp ? \"its house’s lamp\" : \"another lamp\""
		let window = probe("window", from: firstHall, opening: "_ = pane", expected: "its house’s lamp", reader: readsLampOfPane)
		let handle: [GraphFuzzerTemplateDraw.ProbePath] = switch draw.cabinet {
		case .none:
			[]
		case .withPlainKnob:
			[probe("handle", from: firstHall, opening: "_ = pane", expected: "a handle", reader: "pane.cabinet.handle == nil ? \"no handle\" : \"a handle\"")]
		case .withKnobThatReadsLamp:
			[probe("handle", from: firstHall, opening: "guard let knob = pane.cabinet.handle.map({ $0 as! \(prefix)Knob }) else { return \"no handle\" }", expected: "its house’s lamp", reader: "knob.lamp\(instanceOfLamp) === lamp ? \"its house’s lamp\" : \"another lamp\"")]
		}
		let windowOfNextHall = draw.paneBuildsHallAgain
			? [probe("window of the next hall", from: "((\(firstHall).street.block.home.instantiate() as! \(prefix)House).den as! \(prefix)Room).window.map { ($0 as! \(prefix)Pane).hallBuilder.instantiate() }!", opening: "_ = pane", expected: "its house’s lamp", reader: readsLampOfPane)]
			: []
		return [window] + handle + windowOfNextHall
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
