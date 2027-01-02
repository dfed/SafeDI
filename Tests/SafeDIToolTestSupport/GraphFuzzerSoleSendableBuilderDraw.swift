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

/// The draw of a public mock that takes two builders for one place, a plain one and a `Sendable` one, where a test passes
/// neither, one alone or both. `House` has the mock and opens `Hall`, whose `lamp` nothing builds, or whose `Room` holds that
/// lamp beside a way back of its own. A `Sendable` builder leads from `Hall` back to `House`, on its own or through `Porch`,
/// so the first `Hall` may stand outside every `@Sendable` function and each later one stands in one. One to three `Wing`s of
/// `House` lead back to it beside `Hall`.
///
/// The probes walk three rounds of the loop and read the name of each round's lamp. The `Sendable` builder fills every
/// round and the plain one none, whichever order the types declare their properties in: a mock keeps what SafeDI 2.4.6's
/// hands its tests. A running app whose types fill both places reads the plain builder in the first round, which plain code
/// builds. Making a mock do so is item 132 of the list of work after SafeDI 2.4.7, which changes what these probes expect.
///
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Two parents: always, `Tour` beneath each `Wing` and beneath `Hall` or its `Porch` (seeds 0, 1 and 2).
/// - Integrations: both are drawn, the module-info one by seed 0 and the SwiftPM plugin's by seed 1.
///
/// Cells not drawn, each with its reason:
/// - A place deeper than a child of `Hall`: a type built by value between the two hands on what `Hall` hands `Room`.
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A required place: a caller has to pass every builder of one, so no test can leave the plain one out.
/// - No `Wing`: without a type that leads back beside `Hall`, `mock()` takes no plain builder in half of the graphs, so there
///   is no choice to judge.
/// - Several modules: `mock()` hands its builders on in the mocked type's own module.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSoleSendableBuilderDraw {
	/// "SoleSend" in ASCII.
	static let randomSeedMask: UInt64 = 0x536F6C6553656E64

	/// How a type builds another.
	typealias Edge = GraphFuzzerUnprovidedMockValueDraw.Edge

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `House` builds `Hall`.
		let hallEdge: Edge
		/// Whether `Hall` leads back through a `Porch` of its own, rather than straight to `Tour`.
		let hasPorch: Bool
		/// How many `Wing`s `House` holds.
		let wingCount: Int
		/// Whether a `Room` that `Hall` builds by value holds the lamp, rather than `Hall` itself.
		let hasRoom: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			hallEdge: random.element(of: [.value, .instantiator]),
			hasPorch: random.percentChance(50),
			wingCount: random.element(of: Array(1...3)),
			hasRoom: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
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
		let tour = Edge.sendableInstantiator.spelling(of: "\(prefix)Tour")
		let wings = (0..<draw.wingCount).map { "Wing\($0)" }
		let lamp = ("@Instantiated(onlyIfAvailable: true)", "lamp", "(any \(prefix)Lamp)?")
		let declarations = [
			type("House", attribute: "@Instantiable(generateMock: .public)", wings.map { ("@Instantiated", $0.lowercased(), "\(prefix)\($0)") } + [
				("@Instantiated", "hall", draw.hallEdge.spelling(of: "\(prefix)Hall")),
			]),
			type("Hall", [
				draw.hasRoom ? ("@Instantiated", "room", "\(prefix)Room") : lamp,
				draw.hasPorch ? ("@Instantiated", "porch", Edge.sendableInstantiator.spelling(of: "\(prefix)Porch")) : ("@Instantiated", "tour", tour),
			]),
			type("Tour", [("@Instantiated", "house", "\(prefix)House")]),
		] + (draw.hasRoom ? [type("Room", [lamp, ("@Instantiated", "tour", tour)])] : [])
			+ (draw.hasPorch ? ["Porch"] : []).map { type($0, [("@Instantiated", "tour", tour)]) }
			+ wings.map { type($0, [("@Instantiated", "tour", tour)]) }
		let source = """
		import SafeDI

		public protocol \(prefix)Lamp: Sendable {}

		public final class \(prefix)PassedLamp: \(prefix)Lamp {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}


		""" + declarations.joined(separator: "\n")
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": source])]
	}

	/// The probes of `draw`'s graph, each reading the name of the lamp of three rounds of the loop.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let rounds = 0..<3
		func probe(_ name: String, plain: String? = nil, sendable: String? = nil) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let arguments = [
				plain.map { "s\(draw.seed)_LampOptionalBuilder: { \(prefix)PassedLamp(\"\($0)\") }" },
				sendable.map { "s\(draw.seed)_LampOptionalSendableBuilder: { \(prefix)PassedLamp(\"\($0)\") }" },
			].compactMap(\.self).joined(separator: ", ")
			// Each name is a typed constant of its own: three `??` in one array literal take the compiler seconds to check.
			let statements = rounds.flatMap { round in
				[
					"let house\(round) = " + (round == 0 ? "\(prefix)House.mock(\(arguments))" : "hall\(round - 1)\(draw.hasPorch ? ".porch.instantiate()" : "").tour.instantiate().house"),
					"let hall\(round) = house\(round).hall\(draw.hallEdge.step)",
					"let lamp\(round): String = (hall\(round)\(draw.hasRoom ? ".room" : "").lamp as? \(prefix)PassedLamp)?.name ?? \"nil\"",
				]
			} + ["return [\(rounds.map { "lamp\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: rounds.map { _ in sendable ?? "nil" }.joined(separator: " "))
		}
		return [
			probe("neither"),
			probe("plain alone", plain: "plain"),
			probe("thread-safe alone", sendable: "thread-safe"),
			probe("both", plain: "plain", sendable: "thread-safe"),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "sole Sendable builder, seed \(draw.seed)", modules: modules(of: draw), integration: draw.seed.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin, probePaths: probePaths(of: draw))
	}
}
