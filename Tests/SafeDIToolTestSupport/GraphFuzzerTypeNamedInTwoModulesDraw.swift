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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a value whose type’s name another module that the app imports has too.
/// `Room` makes the `Lamp` and opens a library's `Door`, and what the app builds in the door's place reads the lamp. The app's
/// generated file hands the lamp on through functions of its own, where the bare name is ambiguous.
///
/// Every type's name starts with `T<seed>_`, so that the comparator compiles many seeds' graphs into one batch, in Swift 6.
///
/// What each probe reads: whether the reader holds the lamp of the room that opened its door, or none where no lamp was made.
///
/// The axes of the shape matrix the draw draws:
/// - Where the lamp's type stands: drawn, by itself in `Social`, or in an extension that `Social` writes of `Paint`’s `Palette`.
///   What `Shades` has a type of the name of is the lamp, or the palette.
/// - What the lamp is, and what the rooms are (an actor, a class): drawn, each evenly.
/// - Who opens the door: drawn, the room itself or a library type of `Social` that the room holds, an actor or a class.
/// - How a room holds the lamp and what opens the door: drawn, each as an instance, lazily or by a builder.
/// - Who reads the lamp: drawn, what fills the door's place or a type that it builds.
/// - Whether the lamp is read only if available: drawn, evenly.
/// - A second room: drawn, none, one that makes a lamp of its own, or one that makes none, where the lamp is read only if
///   available.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - Whether `Shades` has a type of the name: in three of four graphs where a room holds an instance.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lamp held lazily or by a builder where `Shades` has a type of the name: the wrapper names the lamp's type where it is
///   made, so Swift refuses the app, as it refuses SafeDI 2.4.6's.
/// - A mock: it hands the value on, and calls no function that takes it.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerTypeNamedInTwoModulesDraw {
	/// "Name" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E616D65

	/// Where the type of the lamp stands.
	enum Standing: CaseIterable, Equatable {
		/// `Social` declares it by itself.
		case byItself
		/// `Social` declares it in an extension of `Paint`’s type.
		case inExtension
	}

	/// How a room holds its lamp or its door.
	enum Holding: CaseIterable, Equatable {
		case value
		case lazy
		case builder
	}

	/// What opens the door for a room.
	enum Opener: CaseIterable, Equatable {
		case room
		/// A class whose tree `Social` generates.
		case libraryClass
		/// An actor whose tree `Social` generates, whose initializer takes closures that capture the lamp.
		case libraryActor
	}

	/// The room beside the first one.
	enum SecondRoom: CaseIterable, Equatable {
		case none
		case withLamp
		case withoutLamp
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let standing: Standing
		let isLampActor: Bool
		let areRoomsActors: Bool
		let lampHolding: Holding
		let opener: Opener
		/// How a room holds the door, or what opens it.
		let doorHolding: Holding
		/// Whether a type that the place's fill builds reads the lamp, in place of the fill.
		let isReadBeneathFill: Bool
		let isReadOnlyIfAvailable: Bool
		/// Whether `Shades` has a type of the name of the lamp, or of what encloses it.
		let hasNamesake: Bool
		let secondRoom: SecondRoom
		/// Whether the rooms, the fill and the root, in this order, declare their properties in reverse.
		let isReversed: [Bool]
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// The type of the lamp, as each module spells it.
		var lampType: String {
			switch standing {
			case .byItself: "\(typePrefix)Lamp"
			case .inExtension: "\(typePrefix)Palette.Lamp"
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isReadOnlyIfAvailable = random.percentChance(50)
		let lampHolding = random.element(of: Holding.allCases)
		return Draw(
			seed: seed,
			standing: random.element(of: Standing.allCases),
			isLampActor: random.percentChance(50),
			areRoomsActors: random.percentChance(50),
			lampHolding: lampHolding,
			opener: random.element(of: Opener.allCases),
			doorHolding: random.element(of: Holding.allCases),
			isReadBeneathFill: random.percentChance(50),
			isReadOnlyIfAvailable: isReadOnlyIfAvailable,
			hasNamesake: lampHolding == .value && random.percentChance(75),
			secondRoom: random.element(of: isReadOnlyIfAvailable ? SecondRoom.allCases : [.none, .withLamp]),
			isReversed: (0..<3).map { _ in random.percentChance(50) },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "type named in two modules seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(_ declared: String, macro: String = "@Instantiable", isolation: String = "", isReversed: Bool = false, members: [(attribute: String, label: String, type: String)]) -> String {
			let members = isReversed ? members.reversed() : members
			return """
			\(macro)
			public \(declared) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) \(isolation)public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func type(_ type: String, heldAs holding: Holding, isSendable: Bool) -> String {
			switch holding {
			case .value: type
			case .lazy: "\(isSendable ? "Sendable" : "")LazilyInstantiated<\(type)>"
			case .builder: "\(isSendable ? "Sendable" : "")Instantiator<\(type)>"
			}
		}
		// An actor's properties can be read from outside only where they are `Sendable`, and a room shares its lamp with the actor
		// that opens its door.
		let lampType = type(draw.lampType, heldAs: draw.lampHolding, isSendable: draw.areRoomsActors || draw.opener == .libraryActor)
		let doors = """
		import SafeDI

		public protocol \(prefix)Hall: Sendable {}


		""" + declaration(
			"final class \(prefix)Door: Instantiable, Sendable",
			macro: "@Instantiable(generateDependencyTree: true)",
			members: [(attribute: "@Instantiated", label: "hall", type: "any \(prefix)Hall")],
		)
		let lamp = """
		@Instantiable
		public \(draw.isLampActor ? "actor" : "final class") \(draw.standing == .byItself ? prefix : "")Lamp: Instantiable\(draw.isLampActor ? "" : ", Sendable") {
		    public init() {}

		    nonisolated public let module = "Social"
		}

		"""
		let reads = draw.isReadOnlyIfAvailable
			? (attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(lampType)?")
			: (attribute: "@Received", label: "lamp", type: lampType)
		let clock = (attribute: "@Instantiated", label: "clock", type: "\(prefix)Clock")
		func room(_ name: String, makesLamp: Bool) -> String {
			declaration(
				"\(draw.areRoomsActors ? "actor" : "final class") \(prefix)\(name): Instantiable",
				isolation: draw.areRoomsActors ? "nonisolated " : "",
				isReversed: draw.isReversed[0],
				members: (makesLamp ? [(attribute: "@Instantiated", label: "lamp", type: lampType)] : []) + [draw.opener == .room
					? (attribute: "@Instantiated", label: "door", type: type("\(prefix)Door", heldAs: draw.doorHolding, isSendable: draw.areRoomsActors))
					: (attribute: "@Instantiated", label: "vault", type: type("\(prefix)Vault", heldAs: draw.doorHolding, isSendable: draw.areRoomsActors))],
			)
		}
		let social = [
			"import Doors\n\(draw.standing == .inExtension ? "import Paint\n" : "")import SafeDI\n",
			draw.standing == .inExtension ? "extension \(prefix)Palette {\n\(lamp)}\n" : lamp,
			declaration("final class \(prefix)Clock: Instantiable, Sendable", members: []),
			draw.isReadBeneathFill ? declaration("final class \(prefix)Frame: Instantiable, @unchecked Sendable", members: [reads]) : "",
			declaration(
				"final class \(prefix)Passage: Instantiable, \(prefix)Hall, @unchecked Sendable",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Hall).self])",
				isReversed: draw.isReversed[1],
				members: [draw.isReadBeneathFill ? (attribute: "@Instantiated", label: "frame", type: "\(prefix)Frame") : reads, clock],
			),
			draw.opener == .room ? "" : declaration(
				"\(draw.opener == .libraryActor ? "actor" : "final class") \(prefix)Vault: Instantiable\(draw.opener == .libraryActor ? "" : ", Sendable")",
				macro: "@Instantiable(generateDependencyTree: true)",
				isolation: draw.opener == .libraryActor ? "nonisolated " : "",
				members: [(attribute: "@Instantiated", label: "door", type: "\(prefix)Door")],
			),
			room("Room", makesLamp: true),
			draw.secondRoom == .none ? "" : room("Shed", makesLamp: draw.secondRoom == .withLamp),
		].filter { !$0.isEmpty }.joined(separator: "\n")
		let nameInShades = if draw.hasNamesake {
			switch draw.standing {
			case .byItself: "Lamp"
			case .inExtension: "Palette"
			}
		} else {
			"Unused"
		}
		let app = """
		import Doors
		import SafeDI
		import Shades
		import Social


		""" + declaration(
			"final class \(prefix)Root: Instantiable",
			macro: "@Instantiable(isRoot: true)",
			isReversed: draw.isReversed[2],
			members: [(attribute: "@Instantiated", label: "room", type: "\(prefix)Room")] + (draw.secondRoom == .none ? [] : [(attribute: "@Instantiated", label: "shed", type: "\(prefix)Shed")]),
		)
		return [
			ModuleFixture(name: "Doors", packageName: "shop", swiftFileContent: [doors]),
			ModuleFixture(name: "Paint", packageName: "shop", swiftFileContent: ["public enum \(prefix)Palette {}\n"]),
			ModuleFixture(name: "Shades", packageName: "shop", swiftFileContent: ["public struct \(prefix)\(nameInShades) {}\n"]),
			ModuleFixture(name: "Social", packageName: "shop", swiftFileContent: [social], dependencies: ["Doors", "Paint"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [app], dependencies: ["Doors", "Paint", "Shades", "Social"]),
		]
	}

	/// The probe of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let held = draw.opener == .room ? "door" : "vault"
		let opener = switch draw.doorHolding {
		case .value: held
		case .lazy: "\(held).instance"
		case .builder: "\(held).instantiate()"
		}
		let door = draw.opener == .room ? opener : "\(opener).door"
		func readsLamp(of room: String) -> String {
			let reader = "(root.\(room).\(door).hall as! \(prefix)Passage)\(draw.isReadBeneathFill ? ".frame" : "")"
			let lamp = "\(reader).lamp\(draw.isReadOnlyIfAvailable && draw.lampHolding != .value ? "?" : "")"
			// A builder makes a lamp for each call, so the probe asks for the type alone.
			return switch draw.lampHolding {
			case .value: #""\(\#(lamp) === root.\#(room).lamp)""#
			case .lazy: #""\(\#(lamp).instance === root.\#(room).lamp.instance)""#
			case .builder: #""\(\#(lamp).instantiate().module == "Social")""#
			}
		}
		let readsNoLamp = #"(root.shed.\#(door).hall as! \#(prefix)Passage)\#(draw.isReadBeneathFill ? ".frame" : "").lamp == nil ? "none" : "filled""#
		let secondRoom: (expression: String, expected: String)? = switch draw.secondRoom {
		case .none: nil
		case .withLamp: (readsLamp(of: "shed"), "true")
		case .withoutLamp: (readsNoLamp, "none")
		}
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "lamps",
			expression: """
			{ () -> String in
			    let root = \(prefix)Root()
			    var read = [String]()
			    read.append(\(readsLamp(of: "room")))
			    \(secondRoom.map { "read.append(\($0.expression))" } ?? "")
			    return read.joined(separator: " ")
			}()
			""",
			expected: (["true"] + (secondRoom.map { [$0.expected] } ?? [])).joined(separator: " "),
		)]
	}
}
