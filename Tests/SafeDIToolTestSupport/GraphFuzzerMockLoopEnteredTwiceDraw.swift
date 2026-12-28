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

/// The draw of a dependency loop that a mock enters at two of its types. `Screen` (`generateMock: true`) builds `Door` and
/// `Hall`, each in one of five wrappers, and `Lantern`, which stands on no loop. `Hall` builds `Door` by value, lazily or by a
/// plain builder, in half the graphs under a second label in another of these, and `Door` makes `Hall` again through a
/// thread-safe builder. `Door` and `Lantern` instantiate `lamp: Lamp?` only if available, which nothing builds, so the mock
/// takes an override of it.
///
/// The probes read `lamp` in every type of the first round and of the next, with nothing set and with `lamp` set. A `Door` of
/// the first round gets the override that a test sets, unless a thread-safe wrapper built it. One of a later round gets
/// `nil`, which a thread-safe builder makes.
///
/// SafeDI 2.4.6 hands the override to later rounds as sparingly, but it gives `nil` to a part of the first round too.
///
/// Every type’s name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - A type beneath the loop that receives `lamp`: every `Door` then gets `nil`, since a thread-safe function would capture
///   the override, and `mock_handsNoOverrideToTypeOnLoop_whenThreadSafeBuilderBeneathItWouldCaptureOverride` covers it.
/// - An `actor` that takes `lamp`, or that holds a type which builds `Door`: `Door` gets `nil`, and the tests
///   `mock_handsNoOverrideToTypeOnLoop_whenActor…` cover an `actor` on the loop, above it and beneath it.
/// - A `Lamp` that isn’t `Sendable`: the tests above have one.
/// - No `Lantern`: SafeDI then offers the override in some declaration orders only, in 2.4.6 too.
/// - A loop that plain builders close as well: a type further along it still gets `nil` in the first round, as in 2.4.6.
///   `GraphFuzzerValueInMockLoopDraw` draws a loop with a plain or with a thread-safe way round, never with both.
/// - A second module: `mock_handsOverrideToFirstRoundOnly_whenThreadSafeLoopRunsThroughPlaceOfLibraryType` covers the loop
///   through a library type’s place.
/// - Declaration order: each type’s order is drawn as written or reversed (`isReversed`), not every permutation.
/// - The integrations apart: both write the mocks of a single module alike.
enum GraphFuzzerMockLoopEnteredTwiceDraw {
	/// "LoopTwic" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F7054776963

	typealias Edge = GraphFuzzerSetMockValueDraw.Edge

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `Screen` builds its own `Door`.
		let doorEdge: Edge
		/// How `Screen` builds its own `Hall`.
		let hallEdge: Edge
		/// How `Hall` builds `Door`.
		let innerDoorEdge: Edge
		/// How `Hall` builds a second `Door`, or `nil` where it doesn’t.
		let spareDoorEdge: Edge?
		/// Whether every type’s declaration order is reversed.
		let isReversed: Bool

		/// Whether plain wrappers alone enter the loop, at `Door` and at `Hall`.
		var entersLoopAtBothTypesPlainly: Bool {
			!doorEdge.isThreadSafe && !hallEdge.isThreadSafe
		}

		var typePrefix: String {
			"T\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let inner = [Edge.value, .instantiator, .lazy]
		let innerDoorEdge = random.element(of: inner)
		return Draw(
			seed: seed,
			doorEdge: random.element(of: Edge.allCases + inner),
			hallEdge: random.element(of: Edge.allCases + inner),
			innerDoorEdge: innerDoorEdge,
			spareDoorEdge: random.percentChance(50) ? random.element(of: inner.filter { $0 != innerDoorEdge }) : nil,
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
		func built(_ name: String, _ edge: Edge, label: String? = nil) -> (attribute: String, label: String, type: String) {
			("@Instantiated", label ?? name.lowercased(), edge.spelling(of: prefix + name))
		}
		let lamp = (attribute: "@Instantiated(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
		let declarations = [
			"""
			public final class \(prefix)Lamp: Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
			type("Screen", attribute: "@Instantiable(generateMock: true)", [built("Lantern", .value), built("Door", draw.doorEdge), built("Hall", draw.hallEdge)]),
			type("Hall", [built("Door", draw.innerDoorEdge)] + (draw.spareDoorEdge.map { [built("Door", $0, label: "spare")] } ?? [])),
			type("Door", [lamp, built("Hall", .sendableInstantiator, label: "again")]),
			type("Lantern", [lamp]),
		]
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The probes of `draw`’s graph: two rounds of its loop from each type that `Screen` enters it at, with nothing set and
	/// with `lamp` set.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func probe(_ name: String, arguments: String, value: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			var statements = ["let screen = \(prefix)Screen.mock(\(arguments))"]
			var read = ["screen.lantern.lamp"]
			var expected = [value]
			func readDoors(of hall: String, expecting expectedWord: String) {
				for door in [("door", draw.innerDoorEdge)] + (draw.spareDoorEdge.map { [("spare", $0)] } ?? []) {
					read.append("\(hall).\(door.0)\(door.1.step).lamp")
					expected.append(expectedWord)
				}
			}
			statements.append("let door = screen.door\(draw.doorEdge.step)")
			statements.append("let hall = screen.hall\(draw.hallEdge.step)")
			read.append("door.lamp")
			expected.append(draw.doorEdge.isThreadSafe ? "nil" : value)
			readDoors(of: "hall", expecting: draw.hallEdge.isThreadSafe ? "nil" : value)
			readDoors(of: "door.again.instantiate()", expecting: "nil")
			readDoors(of: "hall.door\(draw.innerDoorEdge.step).again.instantiate()", expecting: "nil")
			return .init(
				name: name,
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return [\(read.joined(separator: ", "))].map { $0?.name ?? \"nil\" }.joined(separator: \" \") }()",
				expected: expected.joined(separator: " "),
			)
		}
		return [
			probe("nothing set", arguments: "", value: "nil"),
			probe("value set", arguments: "safeDIOverrides: .init(lamp: \(prefix)Lamp(\"set\"))", value: "set"),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "a mock’s loop entered at two types, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
