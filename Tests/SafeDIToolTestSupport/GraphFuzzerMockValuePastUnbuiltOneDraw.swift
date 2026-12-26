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

/// The draw of a mock whose value stops at a type that can't build it. `Hall` (`generateMock: true`) builds `Screen`, which
/// instantiates a `mark: Lamp`, and in half the graphs `Side`, which receives one of its own. Nothing builds a `Lamp`, so
/// `mock()` takes one for each. `Screen` also builds `Vault`, which instantiates `mark: Lamp?` only if available and so has
/// `nil`, and with it `Peek`, the reader that it builds. In most graphs `Screen` builds an `Other`, which makes it again.
///
/// The probes walk three rounds of the loop and read the names of the lamps that `Side`, `Screen`, `Vault` and `Peek` hold.
/// `Peek` holds none, as in an app: neither `Screen`'s, which `Vault` hides, nor `Side`'s.
///
/// Every type's name starts with `Z<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A public mock: it takes a builder of `Vault`'s value apart from the others, which `GraphFuzzerUnprovidedMockValueDraw`
///   draws.
/// - An override set for `Vault`'s value: `SafeDIToolMockValueOfSeveralFormsReleasedValueTests` holds it.
/// - Two parents of `Vault` or `Peek`: what each reads is settled along each way apart, and `Screen` has two ways already.
/// - A module boundary, and with it the two integrations: both write the mocks of a single module alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerMockValuePastUnbuiltOneDraw {
	/// "PastNil?" in ASCII.
	static let randomSeedMask: UInt64 = 0x506173744E696C3F

	/// How a type builds another.
	enum Edge: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		func spelling(of type: String) -> String {
			switch self {
			case .value: type
			case .instantiator: "Instantiator<\(type)>"
			case .sendableInstantiator: "SendableInstantiator<\(type)>"
			}
		}

		/// What follows a property to reach the instance it builds.
		var step: String {
			switch self {
			case .value: ""
			case .instantiator, .sendableInstantiator: ".instantiate()"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let buildsSide: Bool
		/// How `Screen` builds `Other` and `Other` builds `Screen` again; `nil` where nothing does.
		let loopEdge: Edge?
		/// How `Screen` builds its `Vault`.
		let vaultEdge: Edge
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"Z\(seed)_"
		}

		var roundCount: Int {
			loopEdge == nil ? 1 : 3
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			buildsSide: random.percentChance(50),
			loopEdge: random.percentChance(75) ? random.element(of: [.instantiator, .sendableInstantiator]) : nil,
			vaultEdge: random.element(of: Edge.allCases),
			isReversed: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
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
		let instantiated = "@Instantiated"
		var declarations = [
			"""
			public final class \(prefix)Lamp: Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
			type("Hall", attribute: "@Instantiable(generateMock: true)", [(instantiated, "screen", "\(prefix)Screen")] + (draw.buildsSide ? [(instantiated, "side", "\(prefix)Side")] : [])),
			type("Screen", [
				(instantiated, "mark", "\(prefix)Lamp"),
				(instantiated, "vault", draw.vaultEdge.spelling(of: "\(prefix)Vault")),
			] + (draw.loopEdge.map { [(instantiated, "other", $0.spelling(of: "\(prefix)Other"))] } ?? [])),
			type("Vault", [
				("@Instantiated(onlyIfAvailable: true)", "mark", "\(prefix)Lamp?"),
				(instantiated, "peek", "\(prefix)Peek"),
			]),
			type("Peek", [("@Received(onlyIfAvailable: true)", "mark", "\(prefix)Lamp?")]),
		]
		if draw.buildsSide {
			declarations.append(type("Side", [("@Received", "mark", "\(prefix)Lamp")]))
		}
		if let loopEdge = draw.loopEdge {
			declarations.append(type("Other", [(instantiated, "again", loopEdge.spelling(of: "\(prefix)Screen"))]))
		}
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The only probe of `draw`'s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
		let prefix = draw.typePrefix
		let rounds = 0..<draw.roundCount
		// The mock names `Side`'s lamp after its type and leaves `Screen`'s its label.
		let arguments = (draw.buildsSide ? ["mark_\(prefix)Lamp: \(prefix)Lamp(\"side\")"] : []) + ["mark: \(prefix)Lamp(\"own\")"]
		let statements = ["let hall = \(prefix)Hall.mock(\(arguments.joined(separator: ", ")))"] + rounds.flatMap { round in
			[
				"let screen\(round) = " + (round == 0 ? "hall.screen" : "screen\(round - 1).other.instantiate().again.instantiate()"),
				"let vault\(round) = screen\(round).vault\(draw.vaultEdge.step)",
				"let word\(round): String = [screen\(round).mark.name, vault\(round).mark?.name ?? \"nil\", vault\(round).peek.mark?.name ?? \"nil\"].joined(separator: \" \")",
			]
		} + ["return [\(((draw.buildsSide ? ["hall.side.mark.name"] : []) + rounds.map { "word\($0)" }).joined(separator: ", "))].joined(separator: \" \")"]
		return .init(
			name: "values",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: ((draw.buildsSide ? ["side"] : []) + rounds.map { _ in "own nil nil" }).joined(separator: " "),
		)
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock value past a type that can't build it, seed \(draw.seed)", modules: modules(of: draw), probePaths: [probePath(of: draw)])
	}
}
