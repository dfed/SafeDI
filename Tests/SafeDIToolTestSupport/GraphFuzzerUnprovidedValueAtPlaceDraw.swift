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
import Testing

/// The draw of a value that nothing builds, read at a place of another module's public mock beneath a declaration of its
/// label. `Kit`'s `Shelf` has a public mock and an initializer that isn't `public`, so `App`'s mock of `House` calls it.
/// `Shelf` builds `Panel` through a builder, and `Panel` has the place `lamp: any Lamp`, which `App`'s `Desk` fills. `Panel`
/// is forwarded a `bulb: Bulb`, or `Shelf` is and `Panel` receives it. `Desk`, or the `Cord` it builds, instantiates `bulb`
/// only if available. Nothing builds a `Bulb`, so that type gets `nil`, as in an app, and so does what it builds. A type
/// with none between it and `Panel` that receives `bulb` gets the one forwarded.
///
/// The first probe reads the names of the bulbs that `Desk` and `Cord` hold, in the second round where `Panel` builds
/// `Shelf` again. In half the graphs `House` also builds a `Side` that instantiates `bulb` only if available, so the mock
/// offers an override for it. The second probe sets that, and each type that instantiates `bulb` must hold it. SafeDI 2.4.6
/// gives the names of the first probe in all 48 cells, and leaves `nil` in the place in the second.
///
/// Every type's name starts with `C<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Two parents: drawn, `Shelf` beneath `House` and `Panel` (seeds 1, 2 and 3), and `Bulb` beneath `Desk` and `Side` (seeds 2, 6
///   and 14).
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A graph where nothing instantiates `bulb`: the calling-mock draw (`GraphFuzzerCallingMockDraw`) holds a filling type
///   that receives what the library forwards.
/// - The same graph as an app: production code writes `nil` for such a value without asking what is above it.
/// - The integrations apart: `Kit` is a module without a dependency tree, so both integrations write `App` alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerUnprovidedValueAtPlaceDraw {
	/// "AtPlaces" in ASCII.
	static let randomSeedMask: UInt64 = 0x4174506C61636573

	/// How a type in the place declares the bulb.
	enum Reading: String, CaseIterable, Equatable {
		case instantiates
		case receives
		/// It receives the bulb as `spare`.
		case renames

		func declaration(of bulb: String) -> (attribute: String, label: String, type: String) {
			switch self {
			case .instantiates:
				("@Instantiated(onlyIfAvailable: true)", "bulb", "\(bulb)?")
			case .receives:
				("@Received(onlyIfAvailable: true)", "bulb", "\(bulb)?")
			case .renames:
				("@Received(fulfilledByDependencyNamed: \"bulb\", ofType: \(bulb).self, onlyIfAvailable: true)", "spare", "\(bulb)?")
			}
		}
	}

	/// What the filling type `Desk` and the `Cord` it builds declare. `nil` where `Desk` declares no bulb, or builds no `Cord`.
	struct Readers: Equatable {
		let desk: Reading?
		let cord: Reading?
	}

	/// Every pair of which one instantiates the bulb. `Desk` never renames it, as `Cord` does so.
	static let readers: [Readers] = [
		.init(desk: .instantiates, cord: nil),
		.init(desk: .instantiates, cord: .instantiates),
		.init(desk: .instantiates, cord: .receives),
		.init(desk: .instantiates, cord: .renames),
		.init(desk: .receives, cord: .instantiates),
		.init(desk: nil, cord: .instantiates),
	]

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Shelf` is forwarded the bulb and `Panel` receives it, or `Panel` is forwarded it.
		let isForwardedToShelf: Bool
		let readers: Readers
		/// Whether `House` builds a `Side`, which the mock offers an override of the bulb for.
		let buildsSide: Bool
		/// Whether `Panel` builds `Shelf` again.
		let isLoop: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			isForwardedToShelf: random.percentChance(50),
			readers: random.element(of: readers),
			buildsSide: random.percentChance(50),
			isLoop: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The modules of `draw`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let bulb = "\(prefix)Bulb"
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", initializerAccess: String = "public ", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformance), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let shelfBuilder = (attribute: "@Instantiated", label: "shelfBuilder", type: "Instantiator<\(prefix)Shelf>")
		let kit = """
		import SafeDI

		public final class \(bulb): Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		public protocol \(prefix)Lamp {}

		\(type("Shelf", attribute: "@Instantiable(generateMock: .public)", initializerAccess: "", (draw.isForwardedToShelf ? [("@Forwarded", "bulb", bulb)] : []) + [
			("@Instantiated", "panelBuilder", "Instantiator<\(prefix)Panel>"),
		]))
		\(type("Panel", [
			(draw.isForwardedToShelf ? "@Received" : "@Forwarded", "bulb", bulb),
			("@Instantiated", "lamp", "any \(prefix)Lamp"),
		] + (draw.isLoop ? [shelfBuilder] : [])))
		"""
		let instantiated = Reading.instantiates.declaration(of: bulb)
		let declarations = [
			type("Desk", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Lamp.self])", conformance: ", \(prefix)Lamp", (draw.readers.desk.map { [$0.declaration(of: bulb)] } ?? []) + (draw.readers.cord == nil ? [] : [
				("@Instantiated", "cord", "\(prefix)Cord"),
			])),
			draw.readers.cord.map { type("Cord", [$0.declaration(of: bulb)]) },
			draw.buildsSide ? type("Side", [instantiated]) : nil,
			type("House", attribute: "@Instantiable(generateMock: true)", [shelfBuilder] + (draw.buildsSide ? [("@Instantiated", "side", "\(prefix)Side")] : [])),
		].compactMap(\.self)
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": kit]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + declarations.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probes of `draw`'s graph, each reading the names of the bulbs that `Desk`, `Cord` and `Side` hold.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let rounds = draw.isLoop ? 0..<2 : 0..<1
		let lastForwarded = "round\(rounds.upperBound - 1)"
		func probe(_ name: String, arguments: String, instantiated: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			var reads = [(expression: String, expected: String)]()
			/// The name `reading` finds, where the type above it that declares the bulb holds `above`.
			func bulbName(readBy reading: Reading, beneath above: String) -> String {
				switch reading {
				case .instantiates: instantiated
				case .receives, .renames: above
				}
			}
			let deskHolds = draw.readers.desk.map { bulbName(readBy: $0, beneath: lastForwarded) }
			if let deskHolds {
				reads.append(("desk.bulb", deskHolds))
			}
			if let cord = draw.readers.cord {
				reads.append(("desk.cord.\(cord == .renames ? "spare" : "bulb")", bulbName(readBy: cord, beneath: deskHolds ?? lastForwarded)))
			}
			if draw.buildsSide {
				reads.append(("house.side.bulb", instantiated))
			}
			let statements = ["let house = \(prefix)House.mock(\(arguments))"]
				+ rounds.map { round in
					let forwarded = "\(prefix)Bulb(\"round\(round)\")"
					let shelf = (round == 0 ? "house" : "panel\(round - 1)") + ".shelfBuilder.instantiate(\(draw.isForwardedToShelf ? forwarded : ""))"
					return "let panel\(round) = \(shelf).panelBuilder.instantiate(\(draw.isForwardedToShelf ? "" : forwarded))"
				}
				+ ["let desk = panel\(rounds.upperBound - 1).lamp as! \(prefix)Desk"]
				+ reads.enumerated().map { "let name\($0.offset): String = \($0.element.expression)?.name ?? \"nil\"" }
				+ ["return [\(reads.indices.map { "name\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: reads.map(\.expected).joined(separator: " "))
		}
		return [probe("unset", arguments: "", instantiated: "nil")]
			+ (draw.buildsSide ? [probe("override", arguments: "safeDIOverrides: .init(bulb: \(prefix)Bulb(\"set\"))", instantiated: "set")] : [])
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "value nothing builds at a public mock's place, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
