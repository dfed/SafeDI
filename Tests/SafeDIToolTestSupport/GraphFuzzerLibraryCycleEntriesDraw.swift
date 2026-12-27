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

/// A draw of a library type that enters one of its module’s dependency cycles in several ways, beneath which a library’s
/// place stands: the shape of a fault where the types behind a `Sendable` entry were handed the plain builder of the app’s
/// type, inside a `@Sendable` closure, because the entry declared before it was a plain one.
///
/// `Library` declares `Room` and `Hall`, which build one another, with a `Stair` between them in some. `Room` declares a
/// `Note` and holds a `Lamp`, whose place `shade` only `App` can fill. The library type `House` enters the cycle by two to
/// five of the ways there are (`Entry`). `App` fills `shade` with `LiveShade`, which receives `Room`’s note in some. Every
/// type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator compiles
/// many seeds’ apps into one batch.
///
/// The probes read, for the first room beyond each entry and for the one a round further, that its lamp holds the app’s
/// shade, and that the shade holds that room’s own note where it receives one.
///
/// The axes of the shape matrix the draw draws:
/// - How `House` enters the cycle: drawn, each of the two types through a plain and a `Sendable` builder, and `Room` by value
///   as well, in any order.
/// - Which builder leads around the cycle: drawn, `Room`’s builder of the next type is plain or `Sendable`.
/// - How `Room` holds what leads to the place: drawn, by value and through a plain or a `Sendable` builder.
/// - What fills the place: drawn, a type that takes nothing, and one that receives a value of the cycle, required or only if
///   available.
/// - The cycle’s length: drawn, two and three types.
/// - Declaration order: the properties of `House` and `Room` as drawn and in reverse.
/// - Two parents: always. `House` and the type before it in the cycle build the type at which `House` enters.
///
/// Cells not drawn, each with its reason:
/// - A fill that receives the note beneath a `SendableInstantiator` of the `Lamp`: SafeDI refuses it, since that function binds
///   no value declared outside it.
/// - A cycle through what fills another library’s place: `SafeDIToolSeamCallAgainstOneModuleTests` lists such apps.
/// - A cycle entered in one way: the other draws of a library’s cycles do that.
/// - The SwiftPM plugin’s integration and a mock: other draws run them, and neither decides which builder a call is handed.
///
/// Cost: the ordinary suite judges 49 seeds (`SafeDIToolGraphFuzzerLibraryCycleEntriesDrawTests`), with its other tests
/// in less than 80 s of processor time in a debug build.
enum GraphFuzzerLibraryCycleEntriesDraw {
	/// "TwoDoors" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F446F6F7273

	/// From this seed on, a plain builder leads around the cycle, and `Room` holds the `Lamp` by value and through a `Sendable`
	/// builder in turn, which few seeds before draw.
	static let firstSeedLeadingAroundPlainly: UInt64 = 45

	/// A way `House` enters the cycle.
	enum Entry: CaseIterable, Equatable {
		case room
		case roomBuilder
		case sendableRoomBuilder
		case hallBuilder
		case sendableHallBuilder

		var isSendable: Bool {
			switch self {
			case .sendableRoomBuilder, .sendableHallBuilder:
				true
			case .room, .roomBuilder, .hallBuilder:
				false
			}
		}
	}

	/// How `Room` holds its `Lamp`.
	enum LampHeld: CaseIterable, Equatable {
		case byValue
		case inInstantiator
		case inSendableInstantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The entries in the order `House` declares them.
		let entries: [Entry]
		let nextIsSendable: Bool
		let lampHeld: LampHeld
		let shadeReceivesNote: Bool
		let hasStair: Bool
		/// Whether the shade that receives the note reads it only if it is available. It always is.
		let shadeReadsOnlyIfAvailable: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// The first is plain and the second `Sendable`, so that every graph enters the cycle both ways.
		var entries = [random.element(of: Entry.allCases.filter { !$0.isSendable }), random.element(of: Entry.allCases.filter(\.isSendable))]
		for entry in Entry.allCases where !entries.contains(entry) && random.percentChance(20) {
			entries.insert(entry, at: random.element(of: Array(0...entries.count)))
		}
		var lampHeld = random.percentChance(40) ? LampHeld.inInstantiator : random.element(of: LampHeld.allCases)
		let leadsAroundPlainly = seed >= firstSeedLeadingAroundPlainly
		if leadsAroundPlainly {
			lampHeld = seed.isMultiple(of: 2) ? .byValue : .inSendableInstantiator
		}
		return Draw(
			seed: seed,
			entries: random.percentChance(50) ? entries : entries.reversed(),
			nextIsSendable: random.percentChance(70) && !leadsAroundPlainly,
			lampHeld: lampHeld,
			shadeReceivesNote: lampHeld != .inSendableInstantiator && random.percentChance(60),
			hasStair: random.percentChance(30),
			shadeReadsOnlyIfAvailable: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library cycle entries seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let lamp = switch draw.lampHeld {
		case .byValue:
			"room.lamp"
		case .inInstantiator, .inSendableInstantiator:
			"room.lampBuilder.instantiate()"
		}
		let roomBeyondHall = draw.hasStair ? ".stairBuilder.instantiate().roomBuilder.instantiate()" : ".roomBuilder.instantiate()"
		return draw.entries.flatMap { entry in
			let first = switch entry {
			case .room:
				"house.room"
			case .roomBuilder:
				"house.roomBuilder.instantiate()"
			case .sendableRoomBuilder:
				"house.sendableRoomBuilder.instantiate()"
			case .hallBuilder:
				"house.hallBuilder.instantiate()\(roomBeyondHall)"
			case .sendableHallBuilder:
				"house.sendableHallBuilder.instantiate()\(roomBeyondHall)"
			}
			return [("first room", first), ("next room", "\(first).hallBuilder.instantiate()\(roomBeyondHall)")].map { round, room in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(round) beyond \(entry)",
					expression: "{ () -> String in let house = \(prefix)Root().house; let room = \(room); guard let shade = \(lamp).shade as? \(prefix)LiveShade else { return \"another shade\" }; return withExtendedLifetime(shade) { \(draw.shadeReceivesNote ? "shade.note === room.note" : "true") ? \"the app’s shade\" : \"another room’s note\" } }()",
					expected: "the app’s shade",
				)
			}
		}
	}

	/// The modules of `draw`: `Library`, and `App` above it, with the properties of `House` and `Room` in reverse where
	/// `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances)
		}
		func built(_ label: String, _ type: String) -> String {
			"@Instantiated public let \(label): \(type)"
		}
		let lamp = switch draw.lampHeld {
		case .byValue:
			built("lamp", "\(prefix)Lamp")
		case .inInstantiator:
			built("lampBuilder", "Instantiator<\(prefix)Lamp>")
		case .inSendableInstantiator:
			built("lampBuilder", "SendableInstantiator<\(prefix)Lamp>")
		}
		let roomBuilder = built("roomBuilder", "Instantiator<\(prefix)Room>")
		let entries = draw.entries.map { entry in
			switch entry {
			case .room:
				built("room", "\(prefix)Room")
			case .roomBuilder:
				roomBuilder
			case .sendableRoomBuilder:
				built("sendableRoomBuilder", "SendableInstantiator<\(prefix)Room>")
			case .hallBuilder:
				built("hallBuilder", "Instantiator<\(prefix)Hall>")
			case .sendableHallBuilder:
				built("sendableHallBuilder", "SendableInstantiator<\(prefix)Hall>")
			}
		}
		let library = [
			"import SafeDI",
			"public protocol \(prefix)Shading: AnyObject {}",
			type("Note", []),
			type("Lamp", [built("shade", "any \(prefix)Shading")]),
			type("Room", [lamp, built("hallBuilder", "\(draw.nextIsSendable ? "Sendable" : "")Instantiator<\(prefix)Hall>"), built("note", "\(prefix)Note")]),
			type("House", isSeam: true, entries),
		] + (draw.hasStair ? [
			type("Hall", [built("stairBuilder", "Instantiator<\(prefix)Stair>")]),
			type("Stair", [roomBuilder]),
		] : [
			type("Hall", [roomBuilder]),
		])
		let shadeNote = draw.shadeReadsOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let note: \(prefix)Note?" : "@Received public let note: \(prefix)Note"
		let app = [
			"import Library\nimport SafeDI",
			type("LiveShade", conformances: ", \(prefix)Shading", draw.shadeReceivesNote ? [shadeNote] : [])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Shading).self])\n"),
			type("Root", isRoot: true, [built("house", "\(prefix)House")]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
