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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that binds more than eight values before its places.
/// It hands them on in structs, each holding the one before it. A library between fills most of the places, so the app’s module is
/// told only of the few that are left, and can’t work out from them where the structs end.
///
/// `Rooms` declares the seam `Room`, which receives `lamp` and `badge` and opens a door for each of its places. `Doors` holds
/// a seam for each door, and those that stay open have a `window` that only the app’s `Pane` fills. `Houses` declares the seam
/// `House`, which opens `Room`, sees `Doors` and so fills every door. With `hasStreet` the seam `Street` of `Streets` opens
/// `House`, and fills the porches that `House` leaves open, some with a `window` too. Every type’s name starts with
/// `D<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whose `lamp` and whose `badge` the `Pane` behind an open door or porch holds. Both are the root’s,
/// the only ones there are above it.
///
/// The axes of the shape matrix the draw draws:
/// - How many doors `Room` has: drawn, 7 to 14, so with its other values 9 or more.
/// - Which doors stay open: drawn, one to three.
/// - How each door is held: drawn (`Builder`), one to three kinds in turn.
/// - How many libraries lie between: drawn (`hasStreet`), one or two.
/// - Whether the first of them hands on more than eight values itself: drawn (`porchCount`).
/// - Declaration order and integration: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A mock: a public mock’s levels take their values one by one, in no struct.
/// - An actor, and a value that isn’t `Sendable`: Swift refuses the value in a `@Sendable` function, and no value is read.
/// - A `badge` that `Room` makes: the type behind a door doesn’t receive it, so SafeDI refuses the app.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerManyDoorsDraw {
	/// "ManyDoor" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D616E79446F6F72

	/// How `Room` holds a door.
	enum Builder: CaseIterable, Equatable {
		case value
		case lazy
		case erased
		case sendable
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let doorCount: Int
		/// The doors and porches behind which a `window` stays open for the app.
		let openIndices: [Int]
		/// The kinds of the doors, in turn.
		let builders: [Builder]
		let hasStreet: Bool
		/// How many porches `House` leaves to `Street`: none, or more than eight.
		let porchCount: Int
		let declaresDoorsFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		func builder(ofDoor index: Int) -> Builder {
			builders[index % builders.count]
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let doorCount = random.element(of: Array(7...14))
		let openIndices = Set((0..<random.element(of: [1, 1, 2, 3])).map { _ in random.element(of: Array(0..<doorCount)) }).sorted()
		let hasStreet = random.percentChance(50)
		return Draw(
			seed: seed,
			doorCount: doorCount,
			openIndices: openIndices,
			builders: (0..<random.element(of: [1, 2, 3])).map { _ in random.element(of: Builder.allCases) },
			hasStreet: hasStreet,
			// Only `Street` can fill a porch.
			porchCount: random.percentChance(50) && hasStreet ? random.element(of: Array(9...12)) : 0,
			declaresDoorsFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "many doors seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "D\(draw.seed)_"
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, _ members: [Member] = []) -> String {
			"""
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func libraryType(fulfilling existential: String? = nil) -> String {
			"@Instantiable(generateDependencyTree: true\(existential.map { ", fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]" } ?? ""))"
		}
		/// The library types behind the doors or porches of `kind`.
		func typesBehind(_ kind: String, count: Int) -> [String] {
			(0..<count).map { index in
				declaration(of: "\(kind)Type\(index)", macro: libraryType(fulfilling: "\(kind)\(index)"), conformance: "\(kind)\(index)", draw.openIndices.contains(index) ? [Member(attribute: "@Instantiated", label: "window", type: "any \(prefix)Window")] : [])
			}
		}
		let doors = (0..<draw.doorCount).map { index in
			let door = "any \(prefix)Door\(index)"
			let filled = "@Instantiated(fulfilledByType: \"\(prefix)DoorType\(index)\")"
			return switch draw.builder(ofDoor: index) {
			case .value: Member(attribute: "@Instantiated", label: "door\(index)", type: door)
			case .lazy: Member(attribute: "@Instantiated", label: "door\(index)", type: "LazilyInstantiated<\(door)>")
			case .erased: Member(attribute: filled, label: "door\(index)", type: "ErasedInstantiator<(), \(door)>")
			case .sendable: Member(attribute: filled, label: "door\(index)", type: "SendableErasedInstantiator<(), \(door)>")
			}
		}
		let lamp = Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		let badge = Member(attribute: "@Received", label: "badge", type: "\(prefix)Badge")
		let room = draw.declaresDoorsFirst ? doors + [lamp, badge] : [lamp, badge] + doors
		let porches = (0..<draw.porchCount).map { Member(attribute: "@Instantiated", label: "porch\($0)", type: "any \(prefix)Porch\($0)") }
		let protocols = ["Window"] + doors.indices.map { "Door\($0)" } + porches.indices.map { "Porch\($0)" }
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Plans", protocols.map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" } + [declaration(of: "Lamp"), declaration(of: "Badge")], dependencies: []),
			module("Rooms", [declaration(of: "Room", macro: libraryType(), room)], dependencies: ["Plans"]),
			module("Doors", typesBehind("Door", count: draw.doorCount), dependencies: ["Plans"]),
			module("Porches", typesBehind("Porch", count: draw.porchCount), dependencies: ["Plans"]),
			module("Houses", [declaration(of: "House", macro: libraryType(), porches + [Member(attribute: "@Instantiated", label: "room", type: "\(prefix)Room")])], dependencies: ["Doors", "Plans", "Rooms"]),
			module("Streets", draw.hasStreet ? [declaration(of: "Street", macro: libraryType(), [Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House")])] : [], dependencies: ["Doors", "Houses", "Plans", "Porches", "Rooms"]),
			module("App", [
				declaration(of: "Pane", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformance: "Window", [lamp, badge]),
				declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [
					Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp"),
					Member(attribute: "@Instantiated", label: "badge", type: "\(prefix)Badge"),
					draw.hasStreet
						? Member(attribute: "@Instantiated", label: "street", type: "\(prefix)Street")
						: Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House"),
				]),
			], dependencies: ["Doors", "Houses", "Plans", "Porches", "Rooms", "Streets"]),
		]
	}

	/// The probes of `draw`’s graph: the `Pane` behind each open door, and behind each open porch.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "D\(draw.seed)_"
		let house = draw.hasStreet ? "root.street.house" : "root.house"
		func probe(_ kind: String, _ index: Int, opened: String) -> GraphFuzzerTemplateDraw.ProbePath {
			GraphFuzzerTemplateDraw.ProbePath(
				name: "the pane behind `\(kind.lowercased())\(index)`",
				expression: "{ (root: \(prefix)Root) -> String in let house = \(house); let pane = (\(opened) as! \(prefix)\(kind)Type\(index)).window as! \(prefix)Pane; return (pane.lamp === root.lamp ? \"the root’s lamp\" : \"another lamp\") + \" and \" + (pane.badge === root.badge ? \"the root’s badge\" : \"another badge\") }(\(prefix)Root())",
				expected: "the root’s lamp and the root’s badge",
			)
		}
		return draw.openIndices.map { index in
			let door = "house.room.door\(index)"
			let opened = switch draw.builder(ofDoor: index) {
			case .value: door
			case .lazy: "\(door).instance"
			case .erased, .sendable: "\(door).instantiate()"
			}
			return probe("Door", index, opened: opened)
		} + draw.openIndices.filter { $0 < draw.porchCount }.map { index in
			probe("Porch", index, opened: "house.porch\(index)")
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
