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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop that leads to one place on two ways, of which one makes a
/// value or each makes its own. What fills the place leads back, and a type of the app reads the nearest value. SafeDI once built the
/// app in some property orders and handed on the value of a round before, or the app’s own.
///
/// `Kit`’s seam `Room` opens a `Shelf`, itself and through a `Nook`. The shelf or the nook makes a `Lamp`, and the shelf has the place
/// `hat`. `Middle`’s `HatFill` fills it and opens a `Den`, which has the place `vent` and leads to a `Room` again. The seam `House`
/// leads to the first `Den`. `App`’s `VentFill` fills `vent` and reads the nearest `Lamp`. Every type’s name starts with `S<seed>_`,
/// so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether the `VentFill` of each of five rounds, entered by turns through the nook and past it, holds the lamp
/// that a walk from the root last met. Where the place is `HatFill`’s, that is the four rounds after the first.
///
/// The axes of the shape matrix the draw draws:
/// - What makes the lamp: drawn (`LampMaker`).
/// - Whether `Room` opens its `Nook` and its `Shelf` through a plain or a `Sendable` builder: drawn, more often alike than not.
/// - Whether `House` holds its `Den`, or a plain or a `Sendable` builder of it: drawn (`DenOfHouse`).
/// - Whether `HatFill` opens its `Den` through a plain or a `Sendable` builder: drawn.
/// - Whether `Den` holds its `Room`, or a plain or a `Sendable` builder of it: drawn (`RoomOfDen`),
///   the `Sendable` one in one seed of three.
/// - Which type has the place `vent`, `Den` or `HatFill`: drawn in one seed of three.
/// - Whether the places `hat` and `vent` are held or `Sendable` builders: drawn for each in one seed of three.
/// - Whether a shelf that makes no lamp requires one: drawn in one seed of three.
/// - Whether `VentFill` requires its lamp: drawn.
/// - Declaration order: drawn, which way to the shelf `Room` declares first. Whether SafeDI refuses the app
///   doesn’t follow it (`Draw.withWaysReversed`).
/// - Integrations: both are drawn.
/// - Trees: `Root()`.
///
/// Cells not drawn, each with its reason:
/// - No lamp in the loop: every round reads the app’s, so there is nothing to mix up.
/// - A `Sendable` builder of the shelf in `Nook`, or a third way to the shelf: two ways that differ already show a mix-up.
/// - A mock: the value is one that production code hands on.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceOnTwoWaysInLoopDraw {
	/// "NookLamp" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6F6F6B4C616D70

	/// What makes the lamp in each round.
	enum LampMaker: CaseIterable, Equatable {
		case shelf
		case nook
	}

	/// What `House` declares.
	enum DenOfHouse: CaseIterable, Equatable {
		case held
		case builder
		case sendableBuilder
	}

	/// How `Den` leads to the next `Room`.
	enum RoomOfDen: CaseIterable, Equatable {
		case held
		case builder
		case sendableBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let lampMaker: LampMaker
		let nookIsSendable: Bool
		let shelfIsSendable: Bool
		let denOfHouse: DenOfHouse
		let denOfHatFillIsSendable: Bool
		let roomOfDen: RoomOfDen
		let requiresLamp: Bool
		var declaresNookFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		let placeIsHatFills: Bool
		let hatIsSendableBuilder: Bool
		let ventIsSendableBuilder: Bool
		/// Whether the shelf receives the nook’s lamp only if it is available.
		let shelfReceivesLampOnlyIfAvailable: Bool

		/// Whether SafeDI refuses the graph, in either order of `Room`’s properties, or `nil` where only a run tells. It builds each
		/// round’s lamp into its `vent` only where `HatFill` opens its `Den` through a plain builder, `House` doesn’t, and no
		/// plain builder opens a nook that makes the lamp beside a shelf in a `Sendable` one. With any of the further kinds of
		/// place and builder it can refuse more.
		var isRefused: Bool? {
			guard roomOfDen != .sendableBuilder, !placeIsHatFills, !hatIsSendableBuilder, !ventIsSendableBuilder, !shelfReceivesLampOnlyIfAvailable else { return nil }
			return denOfHatFillIsSendable || denOfHouse == .builder || (lampMaker == .nook && shelfIsSendable && !nookIsSendable)
		}

		/// The draw with the two ways to the shelf declared the other way round.
		var withWaysReversed: Self {
			var draw = self
			draw.declaresNookFirst.toggle()
			return draw
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let nookIsSendable = random.percentChance(50)
		let lampMaker = random.element(of: LampMaker.allCases)
		// Two seeds in three keep to the kinds for which the draw tells whether SafeDI refuses them.
		let hasFurtherKinds = seed % 3 == 2
		return Draw(
			seed: seed,
			lampMaker: lampMaker,
			nookIsSendable: nookIsSendable,
			shelfIsSendable: random.percentChance(60) ? nookIsSendable : !nookIsSendable,
			denOfHouse: random.element(of: DenOfHouse.allCases),
			denOfHatFillIsSendable: random.percentChance(20),
			roomOfDen: random.percentChance(40) ? .builder : hasFurtherKinds && random.percentChance(50) ? .sendableBuilder : .held,
			requiresLamp: random.percentChance(50),
			declaresNookFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			placeIsHatFills: hasFurtherKinds && random.percentChance(40),
			hatIsSendableBuilder: hasFurtherKinds && random.percentChance(25),
			ventIsSendableBuilder: hasFurtherKinds && random.percentChance(25),
			shelfReceivesLampOnlyIfAvailable: hasFurtherKinds && lampMaker == .nook && random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "Place on two ways in loop seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit`, `Middle` above it and `App` above both, each in a package of its own.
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
		func builder(of type: String, isSendable: Bool) -> String {
			"\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(type)>"
		}
		let lamp = instantiated("lamp", "\(prefix)Lamp")
		func place(_ label: String, _ protocolName: String, isSendableBuilder: Bool) -> Member {
			isSendableBuilder
				? Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(protocolName)Fill\")", label: label, type: "SendableErasedInstantiator<(), any \(prefix)\(protocolName)>")
				: instantiated(label, "any \(prefix)\(protocolName)")
		}
		let hat = place("hat", "Hat", isSendableBuilder: draw.hatIsSendableBuilder)
		let vent = draw.ventIsSendableBuilder
			? place("vent", "Vent", isSendableBuilder: true)
			: Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "vent", type: "(any \(prefix)Vent)?")
		let receivedLamp = draw.shelfReceivesLampOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
			: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		let shelfOfNook = instantiated("shelf", builder(of: "Shelf", isSendable: false))
		let (nook, shelf) = switch draw.lampMaker {
		case .shelf: ([shelfOfNook], [lamp, hat])
		case .nook: ([lamp, shelfOfNook], [receivedLamp, hat])
		}
		let waysToShelf = [
			instantiated("nook", builder(of: "Nook", isSendable: draw.nookIsSendable)),
			instantiated("shelf", builder(of: "Shelf", isSendable: draw.shelfIsSendable)),
		]
		let denOfHouse = switch draw.denOfHouse {
		case .held: "\(prefix)Den"
		case .builder: builder(of: "Den", isSendable: false)
		case .sendableBuilder: builder(of: "Den", isSendable: true)
		}
		let roomOfDen = switch draw.roomOfDen {
		case .held: "\(prefix)Room"
		case .builder: builder(of: "Room", isSendable: false)
		case .sendableBuilder: builder(of: "Room", isSendable: true)
		}
		let kit = ["Hat", "Vent"].map { "public protocol \(prefix)\($0): Sendable {}\n" } + [
			declaration(of: "Lamp"),
			declaration(of: "Room", macro: library, draw.declaresNookFirst ? waysToShelf : waysToShelf.reversed()),
			declaration(of: "Nook", nook),
			declaration(of: "Shelf", shelf),
		]
		let middle = [
			declaration(of: "House", macro: library, [instantiated("den", denOfHouse)]),
			declaration(of: "Den", (draw.placeIsHatFills ? [] : [vent]) + [instantiated("room", roomOfDen)]),
			declaration(of: "HatFill", fulfilling: "Hat", (draw.placeIsHatFills ? [vent] : []) + [instantiated("den", builder(of: "Den", isSendable: draw.denOfHatFillIsSendable))]),
		]
		let app = [
			declaration(of: "VentFill", fulfilling: "Vent", [
				draw.requiresLamp
					? Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
					: Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?"),
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [lamp, instantiated("house", "\(prefix)House")]),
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

	/// The probe of `draw`’s graph: it goes through five rounds of the loop and counts those whose `VentFill` has the nearest lamp.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let vent = draw.ventIsSendableBuilder ? ".instantiate()" : ""
		func note(_ owner: String) -> String {
			"if (\(owner).vent\(vent) as! \(prefix)VentFill).lamp === lamp { right += 1 }"
		}
		let room = "den.room\(draw.roomOfDen == .held ? "" : ".instantiate()")"
		let enterHat = "let hat = shelf.hat\(draw.hatIsSendableBuilder ? ".instantiate()" : "") as! \(prefix)HatFill"
		let enterDen = "\(enterHat); \(draw.placeIsHatFills ? "\(note("hat")); " : "")den = hat.den.instantiate()"
		let nooksLamp = draw.lampMaker == .nook ? "let nook = \(room).nook.instantiate(); let shelf = nook.shelf.instantiate(); lamp = nook.lamp" : "let shelf = \(room).nook.instantiate().shelf.instantiate(); lamp = shelf.lamp"
		let throughNook = "do { \(nooksLamp); \(enterDen) }"
		let pastNook = switch draw.lampMaker {
		case .shelf: "do { let shelf = \(room).shelf.instantiate(); lamp = shelf.lamp; \(enterDen) }"
		// The shelf that the room opens itself makes no lamp, so the walk keeps the one it last met.
		case .nook: "do { let shelf = \(room).shelf.instantiate(); \(enterDen) }"
		}
		let statements = [
			"var right = 0",
			"var lamp = root.lamp",
			"var den = root.house.den\(draw.denOfHouse == .held ? "" : ".instantiate()")",
		] + (draw.placeIsHatFills ? [] : [note("den")])
			+ [throughNook, pastNook, throughNook, throughNook].flatMap { draw.placeIsHatFills ? [$0] : [$0, note("den")] }
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "lamps of the rounds",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")); return \"\\(right) right\" }(\(prefix)Root())",
				expected: draw.placeIsHatFills ? "4 right" : "5 right",
			),
		]
	}

	/// What starts the name of each of the graph’s types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
