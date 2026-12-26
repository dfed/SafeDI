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
/// only the `Sendable` one. `House` has the mock and opens `Hall`, whose `lamp` nothing builds. A `Sendable` builder leads
/// from `Hall` back to `House`, on its own or through `Porch`, so the first `Hall` may stand outside every `@Sendable`
/// function and each later one stands in one. Up to three `Wing`s of `House` lead back to it beside `Hall`.
///
/// The probes walk three rounds of the loop and read the name of the lamp in each round's hall: `nil` where the test passes
/// no builder, and the passed lamp in every round where it passes the `Sendable` builder alone, as in SafeDI 2.4.6. The
/// plain builder isn't probed: 2.4.6 reads it in the first round of some of these graphs and in no round of others.
///
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A required place: a caller has to pass every builder of one, so no test can leave the plain one out.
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
			wingCount: random.element(of: Array(0...3)),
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
		let declarations = [
			type("House", attribute: "@Instantiable(generateMock: .public)", wings.map { ("@Instantiated", $0.lowercased(), "\(prefix)\($0)") } + [
				("@Instantiated", "hall", draw.hallEdge.spelling(of: "\(prefix)Hall")),
			]),
			type("Hall", [
				("@Instantiated(onlyIfAvailable: true)", "lamp", "(any \(prefix)Lamp)?"),
				draw.hasPorch ? ("@Instantiated", "porch", Edge.sendableInstantiator.spelling(of: "\(prefix)Porch")) : ("@Instantiated", "tour", tour),
			]),
			type("Tour", [("@Instantiated", "house", "\(prefix)House")]),
		] + (draw.hasPorch ? ["Porch"] : []).map { type($0, [("@Instantiated", "tour", tour)]) }
			+ wings.map { type($0, [("@Instantiated", "tour", tour)]) }
		let source = """
		import SafeDI

		public protocol \(prefix)Lamp: Sendable {}

		public final class \(prefix)PassedLamp: \(prefix)Lamp {
		    public init() {}
		}


		""" + declarations.joined(separator: "\n")
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": source])]
	}

	/// The probes of `draw`'s graph, each reading whether the halls of three rounds of the loop hold a lamp.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let rounds = 0..<3
		func probe(_ name: String, arguments: String, lamp: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			// Each name is a typed constant of its own: three `??` in one array literal take the compiler seconds to check.
			let statements = rounds.flatMap { round in
				[
					"let house\(round) = " + (round == 0 ? "\(prefix)House.mock(\(arguments))" : "hall\(round - 1)\(draw.hasPorch ? ".porch.instantiate()" : "").tour.instantiate().house"),
					"let hall\(round) = house\(round).hall\(draw.hallEdge.step)",
					"let lamp\(round): String = hall\(round).lamp == nil ? \"nil\" : \"passed\"",
				]
			} + ["return [\(rounds.map { "lamp\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: rounds.map { _ in lamp }.joined(separator: " "))
		}
		return [
			probe("neither", arguments: "", lamp: "nil"),
			probe("thread-safe alone", arguments: "s\(draw.seed)_LampOptionalSendableBuilder: { \(prefix)PassedLamp() }", lamp: "passed"),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "sole Sendable builder, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
