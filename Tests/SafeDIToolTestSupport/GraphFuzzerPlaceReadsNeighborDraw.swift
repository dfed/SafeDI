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

/// A draw of a type that has an open place beside a library type it builds again, where the app’s type at the place receives
/// that library type: the shape of a fault where SafeDI refused the app if the type declared the place before the library type,
/// though it could build the library type first.
///
/// `Base`’s library type `House` builds the library types `Hall`, which has the place `portrait`, and `Room`, which has the place
/// `carpet`. `Middle`’s library type `Street` builds `House` and fills both. Its `Portrait` has the place `lamp` and builds `Room`
/// again, so the call of `Room` comes back into the builder of `carpet`, whose `Rug` has the open place `fringe` in most. `App`
/// fills `lamp` with `Lamp`, which receives the room, or which builds `Reader`, which does. In some, there is a second place
/// beside it, `frame`, whose fill receives the room too. Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the
/// properties are in reverse, so that the comparator compiles many seeds’ apps into one batch.
///
/// The probe reads, in `Root()` or in its mock, whether each fill holds the room of the `Portrait` it stands in, or builds rooms
/// where it receives a builder.
///
/// The axes of the shape matrix the draw draws:
/// - The form of the received value: every one (`Value`), the value, the value only if available, an optional that is itself
///   built only if available, a lazy value, and a plain or a `Sendable` builder.
/// - The form of the place: every one with every form of the value (`Place`), required, only if available, lazy and through a
///   builder.
/// - What stands between the place and its reader: drawn (`Between`), nothing, a type of the app’s and one of `Middle`’s.
/// - What the reader receives: drawn, `Room` itself and a type of `Middle`’s that builds it.
/// - How `Street` holds `House`: drawn, by value and through a plain or a `Sendable` builder.
/// - Production and mock: drawn; the mock is `Root`’s, which calls `Street`’s public one.
/// - Declaration order: each app as drawn and with every type’s properties in reverse, so that the place stands before the
///   value and after it.
///
/// Cells not drawn, each with its reason:
/// - A place held by a library type between `Portrait` and the fill, and a fill of `fringe` that receives the room: SafeDI refuses
///   both, as 2.4.6 does, since a builder passed on from the caller can’t be handed the value.
/// - Loops of builders: `GraphFuzzerPlaceBeneathLoopDraw` and `GraphFuzzerLibraryCycleEntriesDraw` draw fills that read them.
/// - The SwiftPM plugin’s integration: it doesn’t decide in which order a type’s properties are built.
enum GraphFuzzerPlaceReadsNeighborDraw {
	/// "Neighbor" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E65696768626F72

	/// The form `Portrait` declares `Room` in, and the reader receives it in.
	enum Value: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		case optional
		case lazy
		case instantiator
		case sendableInstantiator

		/// `Portrait`’s declaration and the reader’s, of `type`.
		func declarations(of type: String) -> (built: String, received: String) {
			switch self {
			case .required:
				("@Instantiated public let room: \(type)", "@Received public let room: \(type)")
			case .onlyIfAvailable:
				("@Instantiated public let room: \(type)", "@Received(onlyIfAvailable: true) public let room: \(type)?")
			case .optional:
				("@Instantiated(onlyIfAvailable: true) public let room: \(type)?", "@Received(onlyIfAvailable: true) public let room: \(type)?")
			case .lazy:
				("@Instantiated public let lazyRoom: LazilyInstantiated<\(type)>", "@Received public let lazyRoom: LazilyInstantiated<\(type)>")
			case .instantiator:
				("@Instantiated public let roomBuilder: Instantiator<\(type)>", "@Received public let roomBuilder: Instantiator<\(type)>")
			case .sendableInstantiator:
				("@Instantiated public let roomBuilder: SendableInstantiator<\(type)>", "@Received public let roomBuilder: SendableInstantiator<\(type)>")
			}
		}

		/// Whether `reader`’s value is `portrait`’s, as an expression. Two builders have no identity to compare, so theirs says
		/// that each makes a value of its own.
		func isRight(reader: String, portrait: String) -> String {
			switch self {
			case .required:
				"\(reader).room === \(portrait).room"
			case .onlyIfAvailable, .optional:
				"\(reader).room != nil && \(reader).room === \(portrait).room"
			case .lazy:
				"\(reader).lazyRoom.instance === \(portrait).lazyRoom.instance"
			case .instantiator, .sendableInstantiator:
				"\(reader).roomBuilder.instantiate() !== \(portrait).roomBuilder.instantiate()"
			}
		}
	}

	/// The form of the place `lamp`.
	enum Place: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		case lazy
		case instantiator

		/// The place’s declaration, of `protocolName`, which the type `fill` conforms to.
		func declaration(of protocolName: String, fill: String) -> String {
			switch self {
			case .required:
				"@Instantiated public let lamp: any \(protocolName)"
			case .onlyIfAvailable:
				"@Instantiated(onlyIfAvailable: true) public let lamp: (any \(protocolName))?"
			case .lazy:
				"@Instantiated public let lazyLamp: LazilyInstantiated<any \(protocolName)>"
			case .instantiator:
				"@Instantiated(fulfilledByType: \"\(fill)\") public let lampBuilder: ErasedInstantiator<(), any \(protocolName)>"
			}
		}

		/// The expression of the fill that `holder` holds.
		func fill(of holder: String) -> String {
			switch self {
			case .required, .onlyIfAvailable:
				"\(holder).lamp"
			case .lazy:
				"\(holder).lazyLamp.instance"
			case .instantiator:
				"\(holder).lampBuilder.instantiate()"
			}
		}
	}

	/// What stands between `Portrait`’s place and the type that receives the room.
	enum Between: CaseIterable, Equatable {
		case nothing
		/// `Lamp` builds `Reader`, which receives it.
		case appType
		/// `Portrait` builds `Shelf`, which has the places.
		case middleType
	}

	/// How `Street` holds `House`.
	enum Entry: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let value: Value
		let place: Place
		let between: Between
		let entry: Entry
		/// Whether the reader receives a `Suite`, which builds `Room`, and not `Room` itself.
		let readsSuite: Bool
		let hasFrame: Bool
		let rugHasFringe: Bool
		let isMock: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// Every pair of a value’s form and a place’s form comes once in 24 seeds.
		let value = Value.allCases[Int(seed) % Value.allCases.count]
		let place = Place.allCases[Int(seed) / Value.allCases.count % Place.allCases.count]
		return Draw(
			seed: seed,
			value: value,
			place: place,
			between: random.element(of: Between.allCases),
			entry: random.element(of: Entry.allCases),
			readsSuite: random.percentChance(40),
			hasFrame: random.percentChance(35),
			rugHasFringe: random.percentChance(80),
			isMock: random.percentChance(35),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place reads its neighbor seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probe of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let holder = draw.between == .middleType ? "portrait.shelf" : "portrait"
		let house = switch draw.entry {
		case .value:
			"house"
		case .instantiator, .sendableInstantiator:
			"houseBuilder.instantiate()"
		}
		var statements = [
			"let house = \(prefix)Root\(draw.isMock ? ".mock" : "")().street.\(house)",
			"guard let portrait = house.hall.portrait as? \(prefix)Portrait else { return \"no portrait\" }",
			"guard let lamp = \(draw.place.fill(of: holder)) as? \(prefix)Lamp else { return \"no lamp\" }",
			"guard \(draw.value.isRight(reader: draw.between == .appType ? "lamp.reader" : "lamp", portrait: "portrait")) else { return \"another room at the lamp\" }",
		]
		if draw.hasFrame {
			statements += [
				"guard let frame = \(holder).frame as? \(prefix)Frame else { return \"no frame\" }",
				"guard \(draw.value.isRight(reader: "frame", portrait: "portrait")) else { return \"another room at the frame\" }",
			]
		}
		statements.append("return \"the room of its portrait\"")
		return [GraphFuzzerTemplateDraw.ProbePath(name: "the fills’ room", expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: "the room of its portrait")]
	}

	/// The modules of `draw`: `Base`, `Middle` and `App`, with every type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances + ", @unchecked Sendable")
		}
		func libraryType(_ name: String, _ declarations: [String]) -> String {
			type(name, declarations).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateDependencyTree: true\(draw.isMock ? ", generateMock: .public" : ""))\n")
		}
		func fill(_ name: String, of protocolName: String, _ declarations: [String]) -> String {
			type(name, conformances: ", \(prefix)\(protocolName)", declarations)
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])\n")
		}
		func built(_ label: String, _ type: String) -> String {
			"@Instantiated public let \(label): \(type)"
		}
		func declaration(ofProtocol name: String) -> String {
			"public protocol \(prefix)\(name): AnyObject, Sendable {}"
		}
		let room = draw.value.declarations(of: "\(prefix)\(draw.readsSuite ? "Suite" : "Room")")
		let places = [draw.place.declaration(of: "\(prefix)Lighting", fill: "\(prefix)Lamp")] + (draw.hasFrame ? [built("frame", "any \(prefix)Framing")] : [])
		let house = switch draw.entry {
		case .value:
			built("house", "\(prefix)House")
		case .instantiator:
			built("houseBuilder", "Instantiator<\(prefix)House>")
		case .sendableInstantiator:
			built("houseBuilder", "SendableInstantiator<\(prefix)House>")
		}
		let base = [
			"import SafeDI",
			declaration(ofProtocol: "Portraying"),
			declaration(ofProtocol: "Carpeting"),
			libraryType("Hall", [built("portrait", "any \(prefix)Portraying")]),
			libraryType("Room", [built("carpet", "any \(prefix)Carpeting")]),
			libraryType("House", [built("hall", "\(prefix)Hall"), built("room", "\(prefix)Room")]),
		]
		let middle = [
			"import Base\nimport SafeDI",
			declaration(ofProtocol: "Lighting"),
			declaration(ofProtocol: "Framing"),
			declaration(ofProtocol: "Fringing"),
			libraryType("Street", [house]),
			fill("Portrait", of: "Portraying", (draw.between == .middleType ? [built("shelf", "\(prefix)Shelf")] : places) + [room.built]),
			fill("Rug", of: "Carpeting", draw.rugHasFringe ? [built("fringe", "any \(prefix)Fringing")] : []),
		]
			+ (draw.between == .middleType ? [type("Shelf", places)] : [])
			+ (draw.readsSuite ? [type("Suite", [built("room", "\(prefix)Room")])] : [])
		let app = [
			"import Base\nimport Middle\nimport SafeDI",
			type("Root", isRoot: true, [built("street", "\(prefix)Street")])
				.replacingOccurrences(of: "isRoot: true", with: draw.isMock ? "isRoot: true, generateMock: true" : "isRoot: true"),
			fill("Lamp", of: "Lighting", [draw.between == .appType ? built("reader", "\(prefix)Reader") : room.received]),
		]
			+ (draw.between == .appType ? [type("Reader", [room.received])] : [])
			+ (draw.hasFrame ? [fill("Frame", of: "Framing", [room.received])] : [])
			+ (draw.rugHasFringe ? [fill("Fringe", of: "Fringing", [])] : [])
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContentByFilePath: ["Base.swift": base.joined(separator: "\n\n")]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n\n")], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Base", "Middle"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
