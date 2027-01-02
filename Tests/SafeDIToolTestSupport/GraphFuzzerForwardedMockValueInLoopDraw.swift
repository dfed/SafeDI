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

/// The draw of an optional value that a public mock is handed, above a loop one of whose types has an empty place of the
/// value’s label: which rounds of the loop read it. One graph is one mock of one module.
///
/// The mocked type `Screen` is forwarded `lamp: Lamp?` and opens the loop at `Ring1`; each ring opens the next, and the last
/// one opens `Ring1` again. Some rings receive the lamp under the name `mine`, only if available, which gives `mock()` a
/// second parameter for it. In most graphs a later ring instantiates `lamp: Lamp?` only if available, which nothing builds:
/// from there on, and in every later round, the finished app reads `nil`.
///
/// The probes walk four rounds. One hands the mock the forwarded lamp alone, the other sets the second parameter as well, and
/// each names what every reading ring holds. What they expect is what the finished app gives, not what release 2.4.6 gives:
/// its mock leaves out the forwarded lamp, and gives the set one to more rounds than the app.
///
/// Every type’s name starts with `C<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - A mock that is not forwarded the lamp: its place’s own parameter reaches the rings above the place too, as with 2.4.6,
///   where the finished app reads `nil`.
/// - The parameters of the place itself, one for each form of builder that leads to it: which rounds each one reaches is not
///   what the finished app says, since an app has one value there.
/// - A place on `Ring1`: no ring then reads the forwarded lamp, and `mock()` has no second parameter for it.
/// - A ring that both reads the lamp under another name and has the place: SafeDI refuses it.
/// - A module boundary, and a builder that hides the value: `GraphFuzzerPublicMockValueInLoopDraw` and
///   `GraphFuzzerPublicMockPlaceInLoopDraw` draw them.
/// - Declaration order: each type’s order is drawn as written or reversed, not every permutation.
/// - The integrations apart: the graph is one module without a library type, which both write alike.
enum GraphFuzzerForwardedMockValueInLoopDraw {
	/// "RingBack" in ASCII.
	static let randomSeedMask: UInt64 = 0x52696E674261636B

	static let roundCount = 4

	/// How a type opens a ring.
	enum Edge: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .instantiator: "Instantiator<\(type)>"
			case .sendableInstantiator: "SendableInstantiator<\(type)>"
			case .lazy: "LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .instantiator, .sendableInstantiator: ".instantiate()"
			case .lazy: ".instance"
			}
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `Screen` opens `Ring1`.
		let entry: Edge
		/// How the last ring opens `Ring1` again.
		let closing: Edge
		/// Whether the last ring’s property has the label of `Screen`’s.
		let closesUnderTheSameLabel: Bool
		/// Whether each ring reads the lamp, in the order in which they open each other.
		let reads: [Bool]
		/// The index of the ring that has the place.
		let place: Int?
		let isReversed: Bool

		var typePrefix: String {
			"C\(seed)_"
		}

		var closingLabel: String {
			closesUnderTheSameLabel ? "ring1Builder" : "againBuilder"
		}

		/// What the reading rings of four rounds hold in the finished app where the lamp above the loop is `value`.
		func values(whereTheLampIs value: String) -> String {
			var lamp = value
			var values = [String]()
			for _ in 0..<GraphFuzzerForwardedMockValueInLoopDraw.roundCount {
				for (index, reads) in reads.enumerated() {
					if index == place {
						lamp = "nil"
					}
					if reads {
						values.append(lamp)
					}
				}
			}
			return values.joined(separator: " ")
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let ringCount = random.percentChance(50) ? 2 : 3
		let place = random.percentChance(80) ? random.element(of: Array(1..<ringCount)) : nil
		// A ring above the place has to read the lamp, or `mock()` has no second parameter for it.
		let firstReader = random.element(of: Array(0..<(place ?? ringCount)))
		return Draw(
			seed: seed,
			entry: random.element(of: Edge.allCases),
			closing: random.element(of: Edge.allCases),
			closesUnderTheSameLabel: random.percentChance(50),
			reads: (0..<ringCount).map { ring in
				let isDrawn = random.percentChance(50)
				return ring != place && (ring == firstReader || isDrawn)
			},
			place: place,
			isReversed: random.percentChance(50),
		)
	}

	/// `App`, the one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let rings = draw.reads.enumerated().map { index, reads in
			let isLast = index == draw.reads.count - 1
			let next: Property = isLast
				? ("@Instantiated", draw.closingLabel, draw.closing.spelling(of: "\(prefix)Ring1"))
				: ("@Instantiated", "ring\(index + 2)Builder", "Instantiator<\(prefix)Ring\(index + 2)>")
			let lamp: [Property] = if index == draw.place {
				[("@Instantiated(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?")]
			} else if reads {
				[("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(prefix)Lamp.self, onlyIfAvailable: true)", "mine", "\(prefix)Lamp?")]
			} else {
				[]
			}
			return declaration(of: "\(prefix)Ring\(index + 1)", isMocked: false, lamp + [next], isReversed: draw.isReversed)
		}
		let content = [
			"import SafeDI\n",
			"public final class \(prefix)Lamp: Sendable {\n    public init() {}\n}\n",
			declaration(of: "\(prefix)Screen", isMocked: true, [
				("@Forwarded", "lamp", "\(prefix)Lamp?"),
				("@Instantiated", "ring1Builder", draw.entry.spelling(of: "\(prefix)Ring1")),
			], isReversed: draw.isReversed),
		] + rings
		return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": content.joined(separator: "\n")])]
	}

	/// The probes of `draw`’s graph: one hands the mock the forwarded lamp alone, and one sets the lamp of the rings as well.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let round = draw.reads.enumerated().map { index, reads in
			let read = reads ? "lamps.append(ring\(index + 1).mine); " : ""
			return index == draw.reads.count - 1
				? "\(read)ring1 = ring\(index + 1).\(draw.closingLabel)\(draw.closing.step)"
				: "\(read)let ring\(index + 2) = ring\(index + 1).ring\(index + 2)Builder.instantiate()"
		}.joined(separator: "; ")
		return [("the forwarded lamp alone", "", "forwarded"), ("the lamp of the rings set", ", lamp_\(prefix)Lamp: set", "set")].map { name, argument, value in
			GraphFuzzerNilMockArgumentsDraw.ProbePath(
				name: name,
				expression: "{ () -> String in let forwarded = \(prefix)Lamp(); let set = \(prefix)Lamp(); let screen = \(prefix)Screen.mock(lamp: forwarded\(argument)); var lamps = [\(prefix)Lamp?](); var ring1 = screen.ring1Builder\(draw.entry.step); for _ in 0..<\(roundCount) { \(round) }; return lamps.map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : $0 === forwarded ? \"forwarded\" : \"another\" }.joined(separator: \" \") }()",
				expected: draw.values(whereTheLampIs: value),
			)
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "forwarded mock value in a loop seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private typealias Property = (attribute: String, label: String, type: String)

	private static func declaration(of name: String, isMocked: Bool, _ properties: [Property], isReversed: Bool) -> String {
		let properties = isReversed ? properties.reversed() : properties
		return """
		@Instantiable\(isMocked ? "(generateMock: .public)" : "")
		public final class \(name): Instantiable, @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
