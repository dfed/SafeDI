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

/// A draw of a library type that enters a dependency cycle as a lazily instantiated property and as its value, under one
/// label, and once more under another: the shape of a fault where a property that leads back around the cycle to a place was
/// taken for one that leads to none, and built before a value beside it that has nothing to do with the place.
///
/// `Library` declares `Door` and `Room`. `Door` holds a builder of `Room`, and `Room` holds a `Door` by value, one to three
/// values without a place, and a place, `shade`, which only `App` can fill. The library type `House` holds a `Hall`, which holds
/// a lazy `door`, and enters the cycle again as `sideDoor`. In some, `Room` also builds a `Closet` that holds a `Door`. Every
/// type records its creation, and its name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so
/// that the comparator compiles many seeds’ apps into one batch.
///
/// The probes open a room behind each entry and read that every value of `Room` without a place was created before its `Door` and
/// before its shade, and that the shade holds the room’s own value where it receives one.
///
/// The axes of the shape matrix the draw draws:
/// - What `Hall` holds its `door` in: drawn, `LazilyInstantiated` and `SendableLazilyInstantiated`.
/// - How `House` enters the cycle under the other label: drawn, lazily, through a builder and by value.
/// - How `Door` builds `Room`: drawn, through a plain and a `Sendable` builder.
/// - How many values without a place `Room` holds, one to three, and where among its properties each stands: drawn.
/// - What fills the place: drawn, a type that takes nothing, and one that receives a value of `Room`.
/// - A second way around, through `Closet`: drawn.
/// - Declaration order: every type’s properties as drawn and in reverse.
/// - Two parents: always, `Door` beneath `Hall`, `House` and `Room`, with `Closet` (seeds 0, 1 and 2) or without it (seeds 4, 7
///   and 9).
/// - A type at the place that receives a value of `Room` only if available: drawn (seeds 22, 27 and 31).
///
/// Cells not drawn, each with its reason:
/// - A shade that receives the `door`: SafeDI refuses it where the door keeps its declared position after the place.
/// - The SwiftPM plugin’s integration: other draws run it, and it doesn’t decide in which order values are created.
/// - A mock: a public mock keeps an order of its own, which the draws of mocks judge.
enum GraphFuzzerLazyCycleEntryDraw {
	/// "SideDoor" in ASCII.
	static let randomSeedMask: UInt64 = 0x53696465446F6F72

	/// How `House` enters the cycle under the label `sideDoor`.
	enum SideDoor: CaseIterable, Equatable {
		case lazy
		case builder
		case byValue
	}

	/// One property of `Room`, in the order it declares them.
	enum RoomProperty: Equatable {
		case door
		case shade
		case closetBuilder
		case value(Int)
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let hallsDoorIsSendable: Bool
		let sideDoor: SideDoor
		let roomBuilderIsSendable: Bool
		let roomProperties: [RoomProperty]
		let shadeReceivesValue: Bool
		/// Whether the shade receives that value only if available.
		let shadeReadsValueOnlyIfAvailable: Bool

		var valueCount: Int {
			roomProperties.count { property in
				if case .value = property {
					true
				} else {
					false
				}
			}
		}

		var hasCloset: Bool {
			roomProperties.contains(.closetBuilder)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let sideDoor = random.percentChance(60) ? SideDoor.lazy : random.element(of: SideDoor.allCases)
		var roomProperties = [RoomProperty.door, .shade]
		for value in 0..<random.element(of: [1, 2, 3]) {
			roomProperties.insert(.value(value), at: random.element(of: Array(0...roomProperties.count)))
		}
		if random.percentChance(60) {
			roomProperties.insert(.closetBuilder, at: random.element(of: Array(0...roomProperties.count)))
		}
		return Draw(
			seed: seed,
			hallsDoorIsSendable: random.percentChance(50),
			sideDoor: sideDoor,
			roomBuilderIsSendable: random.percentChance(50),
			roomProperties: random.percentChance(50) ? roomProperties : roomProperties.reversed(),
			shadeReceivesValue: random.percentChance(40),
			shadeReadsValueOnlyIfAvailable: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy cycle entry seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let sideDoor = switch draw.sideDoor {
		case .lazy:
			"house.sideDoor.instance"
		case .builder:
			"house.sideDoor.instantiate()"
		case .byValue:
			"house.sideDoor"
		}
		let values = (0..<draw.valueCount).map { "\"Value\($0)\"" }.joined(separator: ", ")
		return [("hall", "house.hall.door.instance"), ("side door", sideDoor)].flatMap { entry, door in
			[("first room", ""), ("next room", ".roomBuilder.instantiate().door")].map { round, way in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(round) beyond the \(entry)",
					expression: "{ () -> String in let house = \(prefix)Root().house; let door = \(door)\(way); \(prefix)Creations.names = []; let room = door.roomBuilder.instantiate(); let names = \(prefix)Creations.names; guard let firstDoor = names.firstIndex(of: \"Door\"), let shade = names.firstIndex(of: \"LiveShade\") else { return \"no door or no shade\" }; guard [\(values)].allSatisfy({ name in names.firstIndex(of: name).map { $0 < min(firstDoor, shade) } ?? false }) else { return names.joined(separator: \", \") }; return \(draw.shadeReceivesValue ? "(room.shade as? \(prefix)LiveShade)?.value0 === room.value0" : "room.shade is \(prefix)LiveShade") ? \"values first\" : \"another shade\" }()",
					expected: "values first",
				)
			}
		}
	}

	/// The modules of `draw`: `Library`, and `App` above it, with every type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		/// A type that records its creation; each of its properties is its attribute, its label and its type.
		func type(_ name: String, arguments: String = "", conformances: String = "", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = isReversed ? properties.reversed() : properties
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable\(conformances) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\((properties.map { "        self.\($0.label) = \($0.label)" } + ["        \(prefix)Creations.names.append(\"\(name)\")"]).joined(separator: "\n"))
			    }

			\(properties.map { "    @\($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		func built(_ label: String, _ type: String) -> (attribute: String, label: String, type: String) {
			(attribute: "Instantiated", label: label, type: type)
		}
		let sideDoor = switch draw.sideDoor {
		case .lazy:
			"LazilyInstantiated<\(prefix)Door>"
		case .builder:
			"Instantiator<\(prefix)Door>"
		case .byValue:
			"\(prefix)Door"
		}
		let roomProperties = draw.roomProperties.map { property in
			switch property {
			case .door:
				built("door", "\(prefix)Door")
			case .shade:
				built("shade", "any \(prefix)Shading")
			case .closetBuilder:
				built("closetBuilder", "Instantiator<\(prefix)Closet>")
			case let .value(value):
				built("value\(value)", "\(prefix)Value\(value)")
			}
		}
		let library = [
			"import SafeDI",
			"public enum \(prefix)Creations {\n    nonisolated(unsafe) public static var names = [String]()\n}",
			"public protocol \(prefix)Shading: Sendable {}",
			type("Door", [built("roomBuilder", "\(draw.roomBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Room>")]),
			type("Room", roomProperties),
			type("Hall", [built("door", "\(draw.hallsDoorIsSendable ? "Sendable" : "")LazilyInstantiated<\(prefix)Door>")]),
			type("House", arguments: "generateDependencyTree: true", [built("hall", "\(prefix)Hall"), built("sideDoor", sideDoor)]),
		] + (0..<draw.valueCount).map { type("Value\($0)", []) } + (draw.hasCloset ? [type("Closet", [built("door", "\(prefix)Door")])] : [])
		let shadeProperties: [(attribute: String, label: String, type: String)] = if !draw.shadeReceivesValue {
			[]
		} else if draw.shadeReadsValueOnlyIfAvailable {
			[(attribute: "Received(onlyIfAvailable: true)", label: "value0", type: "\(prefix)Value0?")]
		} else {
			[(attribute: "Received", label: "value0", type: "\(prefix)Value0")]
		}
		let app = [
			"import Library\nimport SafeDI",
			type("LiveShade", arguments: "fulfillingAdditionalTypes: [(any \(prefix)Shading).self]", conformances: ", \(prefix)Shading", shadeProperties),
			type("Root", arguments: "isRoot: true", [built("house", "\(prefix)House")]),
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
