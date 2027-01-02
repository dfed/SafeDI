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

/// The small finished apps in which one fill closes a loop through two public mocks of another module, and a test passes the
/// `Sendable` builder of the place that the loop runs through. They are listed cell by cell rather than drawn by seed.
///
/// `Kit`'s `Bulb` and `Lamp` have public mocks and hold a `Shading`, which `Kit` can't build; `Lamp` also builds a `Bulb`.
/// `App`'s `Cover` fills `Shading` and builds a `Lamp`, and `House`, whose mock a test calls, holds a `Bulb` or a `Lamp`.
/// Every cell has a `Sendable` way round. In some it's `Lamp`'s own builder, which no property of `App` shows.
///
/// The rule the probes follow: a test that passes the `Sendable` builder alone gets its shade at every place beneath a
/// `SendableInstantiator`, and at every place of the loop's later rounds, those beneath a `Cover`. A place there that takes
/// another shade reads as `lost`. Before the first `Cover`, a place outside every `SendableInstantiator` isn't judged: which
/// of those the `Sendable` builder replaces, the manual leaves open. Where a test passes the plain builder too, each of those
/// gets the plain one's shade.
///
/// Every type's name starts with `C<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A loop with no `Sendable` way round: its mock takes no `Sendable` builder.
/// - `Lamp` with a shade of its own where `Cover` holds a `Lamp` by value: that loop is of values alone, which SafeDI refuses.
/// - `Kit`'s types in a loop of their own: `GraphFuzzerPublicMockPlaceOnBothWaysDraw` lists it.
/// - Two fills that call one public mock each: `GraphFuzzerPublicMockBuildersInLoopDraw` draws them.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerFillLoopThroughCalledMockDraw {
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

		/// The step a probe takes across this edge, after the property's label.
		var step: String {
			switch self {
			case .value: ""
			case .instantiator, .sendableInstantiator: ".instantiate()"
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		/// How `Lamp` builds its `Bulb`.
		let bulbEdge: Edge
		/// How `Cover` builds its `Lamp`.
		let lampEdge: Edge
		/// Whether `Lamp` holds a `Shading` itself, besides its bulb's.
		let lampHoldsShade: Bool
		/// Whether `House` holds a `Lamp`, and not a `Bulb`.
		let houseHoldsLamp: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(number)_"
		}
	}

	static let cells: [Cell] = Edge.allCases.flatMap { bulbEdge in
		Edge.allCases.filter { [bulbEdge, $0].contains(.sendableInstantiator) }.flatMap { lampEdge in
			(lampEdge == .value ? [false] : [false, true]).flatMap { lampHoldsShade in
				[false, true].flatMap { houseHoldsLamp in
					[false, true].map { isReversed in
						(bulbEdge: bulbEdge, lampEdge: lampEdge, lampHoldsShade: lampHoldsShade, houseHoldsLamp: houseHoldsLamp, isReversed: isReversed)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, bulbEdge: choices.bulbEdge, lampEdge: choices.lampEdge, lampHoldsShade: choices.lampHoldsShade, houseHoldsLamp: choices.houseHoldsLamp, isReversed: choices.isReversed)
	}

	/// The modules of `cell`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String, conformance: String = "", initializer: String = "public init", _ properties: [(label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformance), @unchecked Sendable {
			    \(initializer)(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let shade = (label: "shade", type: "any \(prefix)Shading")
		let kit = [
			"""
			public protocol \(prefix)Shading: Sendable {}

			public final class \(prefix)Note: \(prefix)Shading {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
			type("Bulb", attribute: "@Instantiable(generateMock: .public)", initializer: "init", [shade]),
			type("Lamp", attribute: "@Instantiable(generateMock: .public)", initializer: "init", (cell.lampHoldsShade ? [shade] : []) + [("bulb", cell.bulbEdge.spelling(of: "\(prefix)Bulb"))]),
		]
		let app = [
			type("Cover", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Shading.self])", conformance: ", \(prefix)Shading", [("lamp", cell.lampEdge.spelling(of: "\(prefix)Lamp"))]),
			type("House", attribute: "@Instantiable(generateMock: true)", [cell.houseHoldsLamp ? ("lamp", "\(prefix)Lamp") : ("bulb", "\(prefix)Bulb")]),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + app.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// How many covers the probe opens on one way.
	private static let depth = 4

	/// Reads the different names of the shades that a test's builders make, on every way from `House` to the first of them.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		func inside(_ edge: Edge) -> String {
			edge == .sendableInstantiator ? "true" : "isInside"
		}
		let bulbOfLamp = "names(of: lamp.bulb\(cell.bulbEdge.step).shade, isInside: \(inside(cell.bulbEdge)), depth: depth)"
		let functions = [
			"""
			func names(of shade: any \(prefix)Shading, isInside: Bool, depth: Int) -> Set<String> { \
			if let note = shade as? \(prefix)Note { return [note.name] }; \
			if isInside || depth < \(depth) { return ["lost"] }; \
			guard depth > 0, let cover = shade as? \(prefix)Cover else { return ["none"] }; \
			return names(ofLamp: cover.lamp\(cell.lampEdge.step), isInside: \(inside(cell.lampEdge)), depth: depth - 1) }
			""",
			"""
			func names(ofLamp lamp: \(prefix)Lamp, isInside: Bool, depth: Int) -> Set<String> { \
			\(cell.lampHoldsShade ? "names(of: lamp.shade, isInside: isInside, depth: depth).union(\(bulbOfLamp))" : bulbOfLamp) }
			""",
		]
		func probe(name: String, builders: [(label: String, name: String)], expected: Set<String>) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let arguments = builders.map { "c\(cell.number)_Shading\($0.label): { \(prefix)Note(\"\($0.name)\") }" }
			let statements = functions + [
				"let house = \(prefix)House.mock(\(arguments.joined(separator: ", ")))",
				"let names = names(\(cell.houseHoldsLamp ? "ofLamp: house.lamp" : "of: house.bulb.shade"), isInside: false, depth: \(depth))",
				"return names.sorted().joined(separator: \" \")",
			]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: expected.sorted().joined(separator: " "))
		}
		let plain = (label: "Builder", name: "plain")
		let sendable = (label: "SendableBuilder", name: "sendable")
		// The first places that `House` leads to.
		let isInsideByFirstPlace = cell.houseHoldsLamp ? (cell.lampHoldsShade ? [false] : []) + [cell.bulbEdge == .sendableInstantiator] : [false]
		let sendableProbe = probe(name: "sendable builder", builders: [sendable], expected: ["sendable"])
		// Where every place stands beneath a `SendableInstantiator`, the mock takes no plain builder.
		guard isInsideByFirstPlace.contains(false) else { return [sendableProbe] }
		return [
			sendableProbe,
			probe(name: "both builders", builders: [plain, sendable], expected: Set(isInsideByFirstPlace.map { $0 ? "sendable" : "plain" })),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "loop of one fill through two called mocks, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
