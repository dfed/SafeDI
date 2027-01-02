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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop in which one place’s fill makes a value and leads back,
/// and the place beside it is filled by a type whose own place reads the value. Where that second place is a `Sendable` builder or a
/// `SendableLazilyInstantiated`, its function reads nothing bound outside it. SafeDI once took the value for handed over there too:
/// it built the app, and left the value out in every later round.
///
/// `Kit`’s seam `Room` has the places `hat`, itself or in a `Den`, and `cap`. `Feature`’s `CapFill` fills `cap`, makes a `Rope` and
/// opens a `Room` again, both itself or in a `Hall`. Its `HatFill` fills `hat` and has the place `vent`, which `App`’s `VentFill`
/// fills, a reader of the nearest `Rope`. The seam `House` builds the first `Room`. Every type’s name starts with `S<seed>_`, so that
/// the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether the `VentFill` of each of four rounds holds the rope that a walk from the root last met.
///
/// The axes of the shape matrix the draw draws:
/// - What `hat` is: drawn (`HatForm`). SafeDI refuses the app where it is a `Sendable` one (`Draw.isRefused`).
/// - Whether `Room` has `hat`, or a `Den` that it holds or opens through a `Sendable` builder: drawn (`HatHolder`).
/// - Whether a `Hall` beneath `CapFill` makes the rope: drawn.
/// - Whether the maker of the rope holds its `Room` or a plain builder of it: drawn.
/// - Whether `House` holds its `Room`, or a plain or a `Sendable` builder of it: drawn (`RoomOfHouse`). Plain builders in both
///   places are what SafeDI once built with a `Sendable` `hat`, so most seeds have them.
/// - Whether `cap` is a plain or a `Sendable` builder: drawn.
/// - Whether `VentFill` requires its rope: drawn. `Root` makes one then, and in half of the other seeds.
/// - Declaration order: drawn, which place `Room` declares first. The rope stands before the `Room` that its maker opens.
/// - Integrations: both are drawn.
/// - Trees: `Root()`.
///
/// Cells not drawn, each with its reason:
/// - `cap` as a held value: the loop would never end.
/// - A `Room` that a `Sendable` builder opens again: SafeDI refuses it whatever `hat` is, since that builder takes no rope along.
/// - A `Hall` with its rope after its `Room`: a `Room` that it holds is built before the rope then.
/// - A mock: the value is one that production code hands on.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerSendablePlaceInLoopDraw {
	/// "HatInRm!" in ASCII.
	static let randomSeedMask: UInt64 = 0x486174496E526D21

	/// What the place `hat` is.
	enum HatForm: CaseIterable, Equatable {
		case held
		case builder
		case sendableBuilder
		case sendableLazy
	}

	/// What has the place `hat`.
	enum HatHolder: CaseIterable, Equatable {
		case room
		case den
		case builtDen
	}

	/// What `House` declares.
	enum RoomOfHouse: CaseIterable, Equatable {
		case held
		case builder
		case sendableBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let hatForm: HatForm
		let hatHolder: HatHolder
		let hallMakesRope: Bool
		let opensRoomAgainWithBuilder: Bool
		let roomOfHouse: RoomOfHouse
		let capIsSendable: Bool
		let requiresRope: Bool
		let rootMakesRope: Bool
		let declaresCapFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether SafeDI refuses the graph. No value from outside reaches what a `Sendable` place builds. Where `cap` alone is
		/// `Sendable` and plain builders open each `Room`, no `@Sendable` function around `hat` captures the rope either.
		var isRefused: Bool {
			switch hatForm {
			case .held, .builder: capIsSendable && opensRoomAgainWithBuilder && roomOfHouse == .builder && hatHolder != .builtDen
			case .sendableBuilder, .sendableLazy: true
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let requiresRope = random.percentChance(50)
		return Draw(
			seed: seed,
			hatForm: random.element(of: HatForm.allCases),
			hatHolder: random.element(of: HatHolder.allCases),
			hallMakesRope: random.percentChance(50),
			opensRoomAgainWithBuilder: random.percentChance(70),
			roomOfHouse: random.percentChance(50) ? .builder : random.element(of: RoomOfHouse.allCases),
			capIsSendable: random.percentChance(50),
			requiresRope: requiresRope,
			rootMakesRope: random.percentChance(50) || requiresRope,
			declaresCapFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "Sendable place in loop seed \(draw.seed)\(isOneModule ? " in one module" : "")",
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
		let hatType = switch draw.hatForm {
		case .held: "any \(prefix)Hat"
		case .builder: "ErasedInstantiator<(), any \(prefix)Hat>"
		case .sendableBuilder: "SendableErasedInstantiator<(), any \(prefix)Hat>"
		case .sendableLazy: "SendableLazilyInstantiated<any \(prefix)Hat>"
		}
		let hat = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)HatFill\")", label: "hat", type: hatType)
		let cap = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)CapFill\")", label: "cap", type: "\(draw.capIsSendable ? "Sendable" : "")ErasedInstantiator<(), any \(prefix)Cap>")
		let holder: (member: Member, declarations: [String]) = switch draw.hatHolder {
		case .room: (hat, [])
		case .den: (instantiated("den", "\(prefix)Den"), [declaration(of: "Den", [hat])])
		case .builtDen: (instantiated("den", "SendableInstantiator<\(prefix)Den>"), [declaration(of: "Den", [hat])])
		}
		let rope = instantiated("rope", "\(prefix)Rope")
		let ropeAndRoom = [rope, instantiated("room", draw.opensRoomAgainWithBuilder ? "Instantiator<\(prefix)Room>" : "\(prefix)Room")]
		let roomOfHouse = switch draw.roomOfHouse {
		case .held: "\(prefix)Room"
		case .builder: "Instantiator<\(prefix)Room>"
		case .sendableBuilder: "SendableInstantiator<\(prefix)Room>"
		}
		let kit = ["Cap", "Hat", "Vent"].map { "public protocol \(prefix)\($0): Sendable {}\n" } + [
			declaration(of: "Rope"),
			declaration(of: "Room", macro: library, draw.declaresCapFirst ? [cap, holder.member] : [holder.member, cap]),
		] + holder.declarations
		let feature = [
			declaration(of: "House", macro: library, [instantiated("room", roomOfHouse)]),
			declaration(of: "HatFill", fulfilling: "Hat", [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "vent", type: "(any \(prefix)Vent)?")]),
		] + (draw.hallMakesRope
			? [
				declaration(of: "CapFill", fulfilling: "Cap", [instantiated("hall", "Instantiator<\(prefix)Hall>")]),
				declaration(of: "Hall", ropeAndRoom),
			]
			: [declaration(of: "CapFill", fulfilling: "Cap", ropeAndRoom)])
		let app = [
			declaration(of: "VentFill", fulfilling: "Vent", [
				draw.requiresRope
					? Member(attribute: "@Received", label: "rope", type: "\(prefix)Rope")
					: Member(attribute: "@Received(onlyIfAvailable: true)", label: "rope", type: "\(prefix)Rope?"),
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", (draw.rootMakesRope ? [rope] : []) + [instantiated("house", "\(prefix)House")]),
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
				module("App", app, dependencies: ["Kit", "Feature"]),
			]
	}

	/// The probe of `draw`’s graph: it goes through four rounds of the loop and counts those whose `VentFill` has the nearest rope.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let holder = switch draw.hatHolder {
		case .room: "room"
		case .den: "room.den"
		case .builtDen: "room.den.instantiate()"
		}
		let hat = switch draw.hatForm {
		case .held: "hat"
		case .builder, .sendableBuilder: "hat.instantiate()"
		case .sendableLazy: "hat.instance"
		}
		let note = "if ((\(holder).\(hat) as! \(prefix)HatFill).vent as! \(prefix)VentFill).rope === rope { right += 1 }"
		let maker = "(room.cap.instantiate() as! \(prefix)CapFill)\(draw.hallMakesRope ? ".hall.instantiate()" : "")"
		let nextRound = "do { let maker = \(maker); rope = maker.rope; room = maker.room\(draw.opensRoomAgainWithBuilder ? ".instantiate()" : "") }"
		let statements = [
			"var right = 0",
			"var rope: \(prefix)Rope? = \(draw.rootMakesRope ? "root.rope" : "nil")",
			"var room = root.house.room\(draw.roomOfHouse == .held ? "" : ".instantiate()")",
			note,
		] + (0..<3).flatMap { _ in [nextRound, note] }
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "ropes of the rounds",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")); return \"\\(right) right\" }(\(prefix)Root())",
				expected: "4 right",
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
