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

/// The draw of a dependency loop whose types call the public mock of another module. `App`'s `Room` builds the next `Room`
/// through a builder, and a `Lamp` of the module `Kit`. `App` can't call `Lamp`'s initializer, which isn't `public`, so every
/// mock of `App` that builds a `Room` calls `Lamp.mock(…)`. `Lamp` receives `bulb: Bulb`, which nothing builds, as required
/// or only if available. The value is the mocked `House`'s own, or `Room` instantiates it, or each `Room` is forwarded one.
/// `House` has a public mock in half the graphs and an internal one in the rest.
///
/// The probes walk three rounds of the loop and read the name of the bulb in each round's lamp. The first hands `mock()` a
/// `Bulb` with a name of its own, or a builder of one, and each round must hold it, or the one it was forwarded. The second
/// also sets the override of the lamp in `Room`'s configuration, which every round must hold instead. SafeDI 2.4.6 gives the
/// same names in all 96 cells.
///
/// Every type's name starts with `C<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Two parents: always, `Room` beneath `House` and itself (seeds 0, 1 and 2).
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - An erased builder, and an `actor` that takes the lamp: `SafeDIToolMockCallsPublicMockReleasedValueTests` holds both.
/// - A place of `Lamp`'s that `App` fills: the calling-mock draw (`GraphFuzzerCallingMockDraw`) holds those calls.
/// - The integrations apart: `Kit` is a module without a dependency tree, so both integrations write `App` alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockCallInLoopDraw {
	/// "CallLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x43616C6C4C6F6F70

	/// How a type builds another.
	typealias Edge = GraphFuzzerUnprovidedMockValueDraw.Edge

	/// Where the bulb that a lamp receives comes from.
	enum BulbSource: String, CaseIterable, Equatable {
		/// `House` receives it, so `mock()` takes it.
		case receivedByHouse
		/// `Room` instantiates it, so `mock()` takes it, or a builder of it, for `Room`.
		case instantiatedByRoom
		/// Whoever builds a `Room` forwards it one.
		case forwardedToRoom
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let houseMockIsPublic: Bool
		let bulbSource: BulbSource
		/// How `Room` builds the next `Room`: `instantiator` or `sendableInstantiator`.
		let loopEdge: Edge
		/// How `Room` builds its `Lamp`.
		let lampEdge: Edge
		let lampReceivesOnlyIfAvailable: Bool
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
			houseMockIsPublic: random.percentChance(50),
			bulbSource: random.element(of: BulbSource.allCases),
			loopEdge: random.element(of: [.instantiator, .sendableInstantiator]),
			lampEdge: random.element(of: Edge.allCases),
			lampReceivesOnlyIfAvailable: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The modules of `draw`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let bulb = "\(prefix)Bulb"
		let received = draw.lampReceivesOnlyIfAvailable ? "\(bulb)?" : bulb
		let kit = """
		import SafeDI

		public final class \(bulb): Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		@Instantiable(generateMock: .public)
		public final class \(prefix)Lamp: Instantiable, @unchecked Sendable {
		    init(bulb: \(received)) { self.bulb = bulb }

		    @Received\(draw.lampReceivesOnlyIfAvailable ? "(onlyIfAvailable: true)" : "") public let bulb: \(received)

		    public static func holding(_ name: String) -> \(prefix)Lamp { \(prefix)Lamp(bulb: \(bulb)(name)) }
		}

		"""
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let room = "\(prefix)Room"
		let (housesBulb, roomsBulb, houseEdge): (String?, String?, Edge) = switch draw.bulbSource {
		case .receivedByHouse:
			("@Received", nil, .value)
		case .instantiatedByRoom:
			(nil, "@Instantiated", .value)
		case .forwardedToRoom:
			(nil, "@Forwarded", draw.loopEdge)
		}
		func bulbProperty(_ attribute: String?) -> [(attribute: String, label: String, type: String)] {
			attribute.map { [(attribute: $0, label: "bulb", type: bulb)] } ?? []
		}
		let declarations = [
			type("Room", bulbProperty(roomsBulb) + [
				("@Instantiated", "next", draw.loopEdge.spelling(of: room)),
				("@Instantiated", "lamp", draw.lampEdge.spelling(of: "\(prefix)Lamp")),
			]),
			type("House", attribute: "@Instantiable(generateMock: \(draw.houseMockIsPublic ? ".public" : "true"))", bulbProperty(housesBulb) + [
				("@Instantiated", "room", houseEdge.spelling(of: room)),
			]),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": kit]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + declarations.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probes of `draw`'s graph, each reading the names of the bulbs in the lamps of three rounds of the loop.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let rounds = 0..<3
		let passed = "\(prefix)Bulb(\"passed\")"
		// A public mock takes a builder of a value that a type instantiates and nothing builds, and a `@Sendable` one for the
		// rounds that a `@Sendable` function builds. Another mock takes the value itself.
		let builderLabel = "c\(draw.seed)_Bulb"
		let arguments: [String] = switch draw.bulbSource {
		case .receivedByHouse:
			["bulb: \(passed)"]
		case .instantiatedByRoom:
			if draw.houseMockIsPublic {
				["\(builderLabel)Builder: { \(passed) }"] + (draw.loopEdge == .sendableInstantiator ? ["\(builderLabel)SendableBuilder: { \(passed) }"] : [])
			} else {
				["bulb: \(passed)"]
			}
		case .forwardedToRoom:
			[]
		}
		let names: [String]
		let build: (Int) -> String
		switch draw.bulbSource {
		case .receivedByHouse, .instantiatedByRoom:
			names = rounds.map { _ in "passed" }
			build = { $0 == 0 ? "house.room" : "round\($0 - 1).next.instantiate()" }
		case .forwardedToRoom:
			names = rounds.map { "round\($0)" }
			build = { ($0 == 0 ? "house.room" : "round\($0 - 1).next") + ".instantiate(\(prefix)Bulb(\"round\($0)\"))" }
		}
		func probe(_ name: String, arguments: [String], names: [String]) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			// Each name is a typed constant of its own: three `??` in one array literal take the compiler seconds to check.
			let statements = ["let house = \(prefix)House.mock(\(arguments.joined(separator: ", ")))"]
				+ rounds.map { "let round\($0) = \(build($0))" }
				+ rounds.map { "let name\($0): String = round\($0).lamp\(draw.lampEdge.step).bulb" + (draw.lampReceivesOnlyIfAvailable ? "?.name ?? \"nil\"" : ".name") }
				+ ["return [\(rounds.map { "name\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: names.joined(separator: " "))
		}
		return [
			probe("passed", arguments: arguments, names: names),
			probe("override", arguments: arguments + ["safeDIOverrides: .init(room: .init(lamp: { _ in .holding(\"set\") }))"], names: rounds.map { _ in "set" }),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "public mock called in a loop, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
