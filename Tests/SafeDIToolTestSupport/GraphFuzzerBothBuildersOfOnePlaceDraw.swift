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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that code people write hands two builders for one
/// place, a plain one and a `@Sendable` one, where the types that lead to the place form a loop. A place takes the
/// `@Sendable` builder where a `Sendable` wrapper is crossed on the way to it, and the plain one everywhere else, whichever
/// property is declared first. A loop that closes behind a `Sendable` wrapper makes functions of its types `@Sendable`, also
/// where the library type enters it by a plain property, which is where SafeDI 2.4.6 hands over the wrong one.
///
/// `Feature`'s seam `House` enters a ring of two to four types at one to three of them. One or two of the ring's types hold a
/// `Lamp`, which has the place `shade`, as does `House` itself, so that it takes the plain builder whatever the ring asks
/// for. Code by hand calls `House`'s plain initializer with a note `plain` and one `sendable`.
/// Every type's name starts with `B<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: the note a `Lamp` holds, on every way of up to six properties from `House`.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, for each type's properties.
/// - Two parents of the type that holds the place: always, `Lamp` beneath `House` and a type of the ring (seeds 0, 3 and 4).
/// - Two ways: drawn, the entries of `House`, and a further way from one type of the ring to another.
/// - Wrappers: drawn for each property, and a `Sendable` one somewhere in most rings.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A fill, or an app that SafeDI writes the call of: such a call hands one closure to both, so nothing tells them apart.
/// - Forwarded and received values, and a place filled only if available: none of them chooses between the two builders.
/// - A mock: a test passes either builder of a place, or both. `GraphFuzzerPublicMockPlaceOnBothWaysDraw` lists both, and
///   `GraphFuzzerSendableFormAloneInMockDraw` the `Sendable` one alone.
/// - A `House` that takes the `@Sendable` builder alone, which is then every place's:
///   `SafeDIToolSeamPlainInitializerTests` holds it.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerBothBuildersOfOnePlaceDraw {
	/// "Both" in ASCII.
	static let randomSeedMask: UInt64 = 0x426F7468

	/// How a type holds another.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from the property to what it holds.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}

		var isBuilder: Bool {
			self == .instantiator || self == .sendableInstantiator
		}
	}

	/// A property of `House` or of a type of the ring: another type of the ring by its index, or a `Lamp`.
	struct Child: Equatable {
		let label: String
		/// The index of the ring's type the property holds, or `nil` for a `Lamp`.
		let target: Int?
		let wrapper: Wrapper
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The properties of `House`, in the order it declares them.
		let entries: [Child]
		/// The properties of each type of the ring, in the order it declares them.
		let ring: [[Child]]
		/// How the tool is run on the module: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"B\(seed)_"
		}
	}

	/// A way from `House` to a `Lamp`.
	struct WayToLamp: Equatable {
		let labels: [String]
		/// The way as the code of a probe spells it after `House`'s value.
		let expression: String
		/// Whether a `Sendable` wrapper is crossed on the way, so that the `Lamp` takes the `@Sendable` builder.
		let crossesSendableWrapper: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let count = random.element(of: [2, 2, 3, 3, 4])
		var wrappers = (0..<count).map { _ in random.element(of: Wrapper.allCases) }
		// A ring no builder is part of never ends, so SafeDI refuses it.
		if !wrappers.contains(where: \.isBuilder) || !wrappers.contains(.sendableInstantiator) && random.percentChance(75) {
			wrappers[random.element(of: Array(0..<count))] = .sendableInstantiator
		}
		var ring = wrappers.enumerated().map { index, wrapper in
			[Child(label: "next\(index)", target: (index + 1) % count, wrapper: wrapper)]
		}
		if random.percentChance(35) {
			let source = random.element(of: Array(0..<count))
			ring[source].append(Child(label: "jump", target: random.element(of: Array(0..<count)), wrapper: random.element(of: [.instantiator, .sendableInstantiator])))
		}
		let holder = random.element(of: Array(0..<count))
		let holders = random.percentChance(30) ? [holder, (holder + 1) % count] : [holder]
		for holder in holders {
			ring[holder].append(Child(label: "lamp", target: nil, wrapper: random.element(of: [.value, .instantiator, .lazy])))
		}
		let firstEntry = random.element(of: Array(0..<count))
		let entries = (0..<min(count, random.element(of: [1, 2, 2, 3]))).map { offset in
			Child(label: "entry\(offset)", target: (firstEntry + offset) % count, wrapper: random.element(of: [.value, .instantiator, .lazy]))
		} + [Child(label: "lamp", target: nil, wrapper: .value)]
		// `reversed` alone would leave two of the three orders of three properties undrawn, so each list is turned as well.
		func ordered(_ children: [Child]) -> [Child] {
			let turned = random.element(of: Array(children.indices))
			let children = Array(children[turned...] + children[..<turned])
			return random.percentChance(50) ? children.reversed() : children
		}
		return Draw(seed: seed, entries: ordered(entries), ring: ring.map(ordered), integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "both builders of one place seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(of child: Child) -> String {
			child.target.map { "\(prefix)Ring\($0)" } ?? "\(prefix)Lamp"
		}
		func declaration(of type: String, macro: String = "@Instantiable", members: [(label: String, type: String)]) -> String {
			"""
			\(macro)
			public final class \(type): Instantiable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    @Instantiated public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func members(_ children: [Child]) -> [(label: String, type: String)] {
			children.map { ($0.label, $0.wrapper.spelling(of: type(of: $0))) }
		}
		let feature = [
			"""
			import SafeDI

			public protocol \(prefix)Shade {
			    var name: String { get }
			}

			public struct \(prefix)Note: \(prefix)Shade {
			    public init(name: String) {
			        self.name = name
			    }

			    public let name: String
			}

			""",
			declaration(of: "\(prefix)Lamp", members: [("shade", "any \(prefix)Shade")]),
		] + draw.ring.enumerated().map { index, children in
			declaration(of: "\(prefix)Ring\(index)", members: members(children))
		} + [
			declaration(of: "\(prefix)House", macro: "@Instantiable(generateDependencyTree: true)", members: members(draw.entries)),
		]
		return [ModuleFixture(name: "Feature", packageName: "shop", swiftFileContentByFilePath: [
			"Feature.swift": feature.joined(separator: "\n"),
			"Configuration.swift": "import SafeDI\n\n#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n",
		])]
	}

	/// The ways of up to six properties from `House` to a `Lamp`, in the order of their labels.
	static func waysToLamps(of draw: Draw) -> [WayToLamp] {
		func ways(through children: [Child], from way: WayToLamp, stepsLeft: Int) -> [WayToLamp] {
			children.sorted { $0.label < $1.label }.flatMap { child -> [WayToLamp] in
				let next = WayToLamp(
					labels: way.labels + [child.label],
					expression: "\(way.expression).\(child.label)\(child.wrapper.step)",
					crossesSendableWrapper: way.crossesSendableWrapper || child.wrapper == .sendableInstantiator,
				)
				guard let target = child.target else { return [next] }
				return stepsLeft > 1 ? ways(through: draw.ring[target], from: next, stepsLeft: stepsLeft - 1) : []
			}
		}
		return ways(through: draw.entries, from: WayToLamp(labels: [], expression: "", crossesSendableWrapper: false), stepsLeft: 6)
	}

	/// Whether a way of any length crosses a `Sendable` wrapper before it reaches a `Lamp`: only then does `House`'s initializer
	/// take the `@Sendable` builder.
	static func needsSendableBuilder(_ draw: Draw) -> Bool {
		var visited = Set<Int>()
		var toVisit = draw.ring.joined().filter { $0.wrapper == .sendableInstantiator }.compactMap(\.target)
		while let index = toVisit.popLast() {
			guard visited.insert(index).inserted else { continue }
			toVisit += draw.ring[index].compactMap(\.target)
		}
		return visited.contains { draw.ring[$0].contains { $0.target == nil } }
	}

	/// The probes of `draw`'s graph: the note each `Lamp` holds.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let label = "b\(prefix.dropFirst())Shade"
		let arguments = [#"\#(label)Builder: { \#(prefix)Note(name: "plain") }"#]
			+ (needsSendableBuilder(draw) ? [#"\#(label)SendableBuilder: { \#(prefix)Note(name: "sendable") }"#] : [])
		return waysToLamps(of: draw).map { way in
			GraphFuzzerTemplateDraw.ProbePath(
				name: way.labels.joined(separator: "."),
				expression: "\(prefix)House(\(arguments.joined(separator: ", ")))\(way.expression).shade.name",
				expected: way.crossesSendableWrapper ? "sendable" : "plain",
			)
		}
	}
}
