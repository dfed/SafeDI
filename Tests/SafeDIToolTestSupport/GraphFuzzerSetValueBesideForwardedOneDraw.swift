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

/// The draw of a mock whose test sets a value beside one that the mocked type is forwarded. `Room` (`generateMock: true`) is
/// forwarded a `lamp: Lamp?`, `Reader` reads it under another name, and `mock()` offers `lamp_Lamp` in front of it. `Vault`
/// instantiates a `lamp` that nothing builds only if available, and builds a `Shelf` that receives it. In half the graphs a
/// loop of `Hall` builds `Vault` again.
///
/// The probe walks three rounds of the loop, once with the value set and once without. With it, `Reader` and each `Shelf` get
/// it, inside a `Sendable` builder too, since a type of the mock reads the label under another name. `Vault` itself gets it
/// where no `Sendable` builder leads to it, and `nil` elsewhere. Without it, `Reader` gets what `Room` is forwarded, and
/// `Vault` and `Shelf` get `nil`, as in an app.
///
/// Every type's name starts with `Z<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A value that isn't `Sendable`: Swift refuses the mock of a `Sendable` builder that captures it, as in 2.4.6.
/// - A module boundary, and with it the two integrations: both write the mocks of a single module alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSetValueBesideForwardedOneDraw {
	/// "SetBeside" cut to eight letters, in ASCII.
	static let randomSeedMask: UInt64 = 0x5365744265736964

	typealias Edge = GraphFuzzerMockValuePastUnbuiltOneDraw.Edge

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `Room` builds the `Reader` that renames the label.
		let readerEdge: Edge
		/// How `Room` builds its `Vault`.
		let vaultEdge: Edge
		/// How `Vault` builds its `Shelf`.
		let shelfEdge: Edge
		/// How `Vault` builds `Hall` and `Hall` builds `Vault` again; `nil` where nothing does.
		let loopEdge: Edge?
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
			readerEdge: random.element(of: Edge.allCases),
			vaultEdge: random.element(of: Edge.allCases),
			shelfEdge: random.element(of: Edge.allCases),
			loopEdge: random.percentChance(50) ? random.element(of: [.instantiator, .sendableInstantiator]) : nil,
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
			type("Room", attribute: "@Instantiable(generateMock: true)", [
				("@Forwarded", "lamp", "\(prefix)Lamp?"),
				(instantiated, "reader", draw.readerEdge.spelling(of: "\(prefix)Reader")),
				(instantiated, "vault", draw.vaultEdge.spelling(of: "\(prefix)Vault")),
			]),
			type("Reader", [("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(prefix)Lamp.self, onlyIfAvailable: true)", "readingLamp", "\(prefix)Lamp?")]),
			type("Vault", [
				("@Instantiated(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?"),
				(instantiated, "shelf", draw.shelfEdge.spelling(of: "\(prefix)Shelf")),
			] + (draw.loopEdge.map { [(instantiated, "hall", $0.spelling(of: "\(prefix)Hall"))] } ?? [])),
			type("Shelf", [("@Received(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?")]),
		]
		if let loopEdge = draw.loopEdge {
			declarations.append(type("Hall", [(instantiated, "again", loopEdge.spelling(of: "\(prefix)Vault"))]))
		}
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The probe of `draw`'s graph with the value set (`setsValue`), or without it.
	static func probePath(of draw: Draw, setsValue: Bool) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
		let prefix = draw.typePrefix
		let rounds = 0..<draw.roundCount
		let override = setsValue ? ", safeDIOverrides: .init(lamp_\(prefix)Lamp: \(prefix)Lamp(\"set\"))" : ""
		let statements = ["let room = \(prefix)Room.mock(lamp: \(prefix)Lamp(\"forwarded\")\(override))"] + rounds.flatMap { round in
			[
				"let vault\(round) = " + (round == 0 ? "room.vault\(draw.vaultEdge.step)" : "vault\(round - 1).hall.instantiate().again.instantiate()"),
				"let word\(round): String = [vault\(round).lamp?.name ?? \"nil\", vault\(round).shelf\(draw.shelfEdge.step).lamp?.name ?? \"nil\"].joined(separator: \" \")",
			]
		} + ["return [room.reader\(draw.readerEdge.step).readingLamp?.name ?? \"nil\", \(rounds.map { "word\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
		let expected = [setsValue ? "set" : "forwarded"] + rounds.flatMap { round in
			let isBehindSendableBuilder = draw.vaultEdge == .sendableInstantiator || round > 0 && draw.loopEdge == .sendableInstantiator
			return [setsValue && !isBehindSendableBuilder ? "set" : "nil", setsValue ? "set" : "nil"]
		}
		return .init(
			name: setsValue ? "set" : "unset",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: expected.joined(separator: " "),
		)
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock value set beside a forwarded one, seed \(draw.seed)", modules: modules(of: draw), probePaths: [true, false].map { probePath(of: draw, setsValue: $0) })
	}
}
