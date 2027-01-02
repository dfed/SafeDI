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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop that binds one label twice: `Room` is forwarded a
/// `lamp`, and `Hall`, which it opens and which opens it again, has a place labelled `lamp`. What fills the place takes `Hall`’s
/// builder for `Room`. SafeDI once refused each such graph whose loop the library opens at `Room` and in which a type beneath
/// `Room` reads its lamp, in both property orders: it took that lamp for one that `Hall`’s builder reads from `Hall`, and built
/// that builder after the place.
///
/// `Kit` declares `Room`, `Hall` and `Cabin`, the reader of `Room`’s lamp. `App`’s `Lantern` fills `Hall`’s place. Every type’s
/// name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether each `Room`, opened from outside, by a `Hall` and by a `Lantern` in turn, has the lamp of its
/// own call, and its reader the same one.
///
/// The axes of the shape matrix the draw draws:
/// - Which type of the loop is the library’s: drawn (`libraryOpensHall`).
/// - Who reads `Room`’s lamp: drawn (`Reader`), and how `Room` holds a `Cabin` (`CabinForm`).
/// - Whether each builder of the loop is `Sendable`: drawn.
/// - How a `Lantern` takes the builder: drawn (`LanternForm`), itself, only if available, or beneath it by value or lazily.
/// - Whether a type stands between `Room` and `Hall`: drawn (`hasPorch`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
/// - Two parents: always. `Hall` and the app’s root or `Hall`’s place each open a `Room`.
///
/// Cells not drawn, each with its reason:
/// - A lazy read of the forwarded lamp: a value that is forwarded by itself can’t be received in a wrapper.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerForwardedLabelMadeOnLoopDraw {
	/// "FwdMade!" in ASCII.
	static let randomSeedMask: UInt64 = 0x4677644D61646521

	/// Who reads the lamp that a `Room` is forwarded.
	enum Reader: CaseIterable, Equatable {
		case roomAlone
		case cabin
		case cabinOnlyIfAvailable
		case cabinUnderAnotherName
	}

	/// How a `Room` holds its `Cabin`.
	enum CabinForm: CaseIterable, Equatable {
		case value
		case builder
		case sendableBuilder
	}

	/// How a `Lantern` takes the builder for `Room`.
	enum LanternForm: CaseIterable, Equatable {
		case received
		case receivedOnlyIfAvailable
		case receivedBeneath
		case receivedBeneathLazily
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let libraryOpensHall: Bool
		let reader: Reader
		let cabinForm: CabinForm
		let roomBuilderIsSendable: Bool
		let hallBuilderIsSendable: Bool
		let lanternForm: LanternForm
		let hasPorch: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			libraryOpensHall: random.percentChance(25),
			reader: random.element(of: Reader.allCases),
			cabinForm: random.element(of: CabinForm.allCases),
			roomBuilderIsSendable: random.percentChance(50),
			hallBuilderIsSendable: random.percentChance(50),
			lanternForm: random.element(of: LanternForm.allCases),
			hasPorch: random.percentChance(30),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "forwarded label made on loop seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit` and `App` above it, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			let members = draw.isReversed ? members.reversed() : members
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
		let libraryMacro = isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
		let lamp = "any \(prefix)Lamp"
		let roomBuilder = builder(of: "\(prefix)Room", isSendable: draw.roomBuilderIsSendable)
		let hall = instantiated("hall", builder(of: "\(prefix)Hall", isSendable: draw.hallBuilderIsSendable))
		let cabinType: String = switch draw.cabinForm {
		case .value: "\(prefix)Cabin"
		case .builder: builder(of: "\(prefix)Cabin", isSendable: false)
		case .sendableBuilder: builder(of: "\(prefix)Cabin", isSendable: true)
		}
		let readByCabin: Member? = switch draw.reader {
		case .roomAlone: nil
		case .cabin: Member(attribute: "@Received", label: "lamp", type: lamp)
		case .cabinOnlyIfAvailable: Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "(\(lamp))?")
		case .cabinUnderAnotherName: Member(attribute: "@Received(fulfilledByDependencyNamed: \"lamp\", ofType: (\(lamp)).self)", label: "light", type: lamp)
		}
		let library = [
			"public protocol \(prefix)Lamp: AnyObject, Sendable {}\n",
			"public final class \(prefix)PlainLamp: \(prefix)Lamp {\n    public init() {}\n}\n",
			declaration(of: "Room", macro: draw.libraryOpensHall ? "@Instantiable" : libraryMacro, [
				draw.hasPorch ? instantiated("porch", "\(prefix)Porch") : hall,
				Member(attribute: "@Forwarded", label: "lamp", type: lamp),
			] + (readByCabin == nil ? [] : [instantiated("cabin", cabinType)])),
			declaration(of: "Hall", macro: draw.libraryOpensHall ? libraryMacro : "@Instantiable", [instantiated("room", roomBuilder), instantiated("lamp", lamp)]),
		]
			+ (readByCabin.map { [declaration(of: "Cabin", [$0])] } ?? [])
			+ (draw.hasPorch ? [declaration(of: "Porch", [hall])] : [])
		let received = Member(attribute: "@Received", label: "room", type: roomBuilder)
		let lantern: [String] = switch draw.lanternForm {
		case .received:
			[declaration(of: "Lantern", fulfilling: "Lamp", [received])]
		case .receivedOnlyIfAvailable:
			[declaration(of: "Lantern", fulfilling: "Lamp", [Member(attribute: "@Received(onlyIfAvailable: true)", label: "room", type: "\(roomBuilder)?")])]
		case .receivedBeneath:
			[declaration(of: "Lantern", fulfilling: "Lamp", [instantiated("wick", "\(prefix)Wick")]), declaration(of: "Wick", [received])]
		case .receivedBeneathLazily:
			[declaration(of: "Lantern", fulfilling: "Lamp", [instantiated("wick", "LazilyInstantiated<\(prefix)Wick>")]), declaration(of: "Wick", [received])]
		}
		let app = lantern + [
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [
				draw.libraryOpensHall ? instantiated("hall", "\(prefix)Hall") : instantiated("room", builder(of: "\(prefix)Room", isSendable: false)),
			]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", library + app, dependencies: [])]
			: [module("Kit", library, dependencies: []), module("App", app, dependencies: ["Kit"])]
	}

	/// The probe of `draw`’s graph: three times in turn it opens a `Room` from the `Hall` before it and another from that `Hall`’s
	/// `Lantern`, each with a lamp of its own.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let readLamp: String? = switch draw.reader {
		case .roomAlone: nil
		case .cabin, .cabinOnlyIfAvailable: "lamp"
		case .cabinUnderAnotherName: "light"
		}
		let cabin = draw.cabinForm == .value ? "cabin" : "cabin.instantiate()"
		let roomOfLantern = switch draw.lanternForm {
		case .received: "room"
		case .receivedOnlyIfAvailable: "room!"
		case .receivedBeneath: "wick.room"
		case .receivedBeneathLazily: "wick.instance.room"
		}
		let hallOfRoom = draw.hasPorch ? "porch.hall.instantiate()" : "hall.instantiate()"
		var statements = [
			"var right = 0",
			"func open(_ builder: (any \(prefix)Lamp) -> \(prefix)Room) -> \(prefix)Room { let lamp = \(prefix)PlainLamp(); let room = builder(lamp); if room.lamp === lamp\(readLamp.map { ", room.\(cabin).\($0) === lamp" } ?? "") { right += 1 }; return room }",
			"var hall = \(draw.libraryOpensHall ? "root.hall" : "open { root.room.instantiate($0) }.\(hallOfRoom)")",
		]
		for _ in 0..<3 {
			statements.append("do { let before = hall; _ = open { before.room.instantiate($0) }; let lantern = before.lamp as! \(prefix)Lantern; hall = open { lantern.\(roomOfLantern).instantiate($0) }.\(hallOfRoom) }")
		}
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "lamps of the rooms",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")); return \"\\(right) right\" }(\(prefix)Root())",
				expected: "\(draw.libraryOpensHall ? 6 : 7) right",
			),
		]
	}

	/// What starts the name of each of the graph’s types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	/// A builder, or its `Sendable` twin.
	private static func builder(of type: String, isSendable: Bool) -> String {
		"\(isSendable ? "Sendable" : "")Instantiator<\(type)>"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
