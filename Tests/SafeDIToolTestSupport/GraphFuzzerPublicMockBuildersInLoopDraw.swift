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

/// The draw of which builder a public mock hands an open place in a dependency loop: the plain one or the `Sendable` one.
/// `Lamp` is a type that nothing builds, so `Fair.mock(…)`, a public mock, takes a builder of it: a plain one for the lamps
/// built outside every `@Sendable` function, a `Sendable` one for those inside, or both.
///
/// The loop is of one of two kinds (`Kind`). Either `Depot`, `Pantry` and `Cellar` hold one another, each through a value, a
/// lazy value or either builder, or not at all. Or `Kiosk` and `Booth`, two public mocks of another module, each have a
/// place that `Fair`’s module fills, with a `Depot` that holds a `Booth` and a `Pantry` that holds a `Kiosk`, so that the
/// loop runs through the fills of both calls. `Fair` enters the loop at one or more of its types, in either property order.
///
/// The rule the expected names follow (`isInside`): a lamp is made by the `Sendable` builder where a `Sendable` builder
/// stands above it, or where the path to it entered a loop that has a `Sendable` builder on some way around. SafeDI 2.4.6
/// follows it in all 480 graphs of the second kind and in 957 of the first. The probe passes only the builders
/// that `mock(…)` takes under that rule. Both are required, so one more or one fewer doesn’t compile.
///
/// Every type's name starts with `C<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Declaration order: every type’s properties as written or in reverse (`isReversed`), not every permutation.
/// - Two parents: drawn, `Lamp` beneath `Depot` and `Pantry` (seeds 0, 2 and 4), `Depot` beneath `Fair` and `Pantry` (seeds 11,
///   12 and 37).
/// - Integrations: both are drawn, the module-info one by seed 0 and the SwiftPM plugin’s by seed 1.
///
/// Cells not drawn, each with its reason:
/// - A mocked type inside the loop: `SafeDIToolMockCallsPublicMockReleasedValueTests` holds it.
/// - An erased builder: it opens the function that the plain or the `Sendable` builder it stands for opens.
/// - A place read only if available: `mock(…)` then takes an optional builder, which can’t show one too many.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockBuildersInLoopDraw {
	/// "BuilLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4275696C4C6F6F70

	/// How a type builds another.
	typealias Edge = GraphFuzzerUnprovidedMockValueDraw.Edge

	enum Kind: String, CaseIterable, Equatable {
		/// The loop's types hold one another.
		case types
		/// The loop runs through the fills of two public mocks of another module.
		case fills
	}

	/// A type of the loop. Of the kind `fills` a graph has the first two alone, each the fill of the place that leads to it.
	enum Member: String, CaseIterable, Equatable {
		case depot = "Depot"
		case pantry = "Pantry"
		case cellar = "Cellar"

		var label: String {
			rawValue.lowercased()
		}
	}

	/// A step from a type to a member of the loop.
	struct Step: Equatable {
		let member: Member
		let edge: Edge
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let kind: Kind
		/// The members that `Fair` holds.
		let entries: [Step]
		/// The members that each member holds.
		let stepsByMember: [Member: [Step]]
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(seed)_"
		}

		func steps(from member: Member) -> [Step] {
			stepsByMember[member] ?? []
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let kind = random.element(of: Kind.allCases)
		func steps(to members: [Member], percentChance: Int) -> [Step] {
			members.compactMap { member in
				let edge = random.element(of: Edge.allCases)
				return random.percentChance(percentChance) ? Step(member: member, edge: edge) : nil
			}
		}
		// Drawn again until something is entered and no way around the loop is of values alone, which no app can build.
		while true {
			let entries: [Step]
			let stepsByMember: [Member: [Step]]
			switch kind {
			case .types:
				entries = steps(to: Member.allCases, percentChance: 60)
				stepsByMember = Dictionary(uniqueKeysWithValues: Member.allCases.map { ($0, steps(to: Member.allCases, percentChance: 60)) })
			case .fills:
				entries = steps(to: [.depot, .pantry], percentChance: 100)
				stepsByMember = [.depot: steps(to: [.pantry], percentChance: 100), .pantry: steps(to: [.depot], percentChance: 100)]
			}
			let draw = Draw(seed: seed, kind: kind, entries: entries, stepsByMember: stepsByMember, isReversed: random.percentChance(50))
			if !entries.isEmpty, !Member.allCases.contains(where: { reachable(from: $0, in: draw, through: { !opensBuilder($0) }).contains($0) }) {
				return draw
			}
		}
	}

	// MARK: The rule

	/// Whether the edge is a builder, which ends a way that builds everything at once.
	private static func opensBuilder(_ edge: Edge) -> Bool {
		switch edge {
		case .instantiator, .sendableInstantiator:
			true
		case .value, .lazy:
			false
		}
	}

	/// The members a walk of one step or more from `member` meets.
	private static func reachable(from member: Member, in draw: Draw, through isWalked: (Edge) -> Bool) -> [Member] {
		var reached = [Member]()
		var pending = [member]
		while let next = pending.popLast() {
			for step in draw.steps(from: next) where isWalked(step.edge) && !reached.contains(step.member) {
				reached.append(step.member)
				pending.append(step.member)
			}
		}
		return reached
	}

	/// A member as a type holds it. A lazy value is made by the same function as a value.
	private struct Declaration: Equatable {
		init(_ step: Step) {
			member = step.member
			edge = switch step.edge {
			case .value, .lazy:
				.value
			case .instantiator, .sendableInstantiator:
				step.edge
			}
		}

		let member: Member
		let edge: Edge
	}

	private static func declarations(reachedFrom declaration: Declaration, in draw: Draw) -> [Declaration] {
		var reached = [Declaration]()
		var pending = [declaration]
		while let next = pending.popLast() {
			for step in draw.steps(from: next.member) where !reached.contains(Declaration(step)) {
				reached.append(Declaration(step))
				pending.append(Declaration(step))
			}
		}
		return reached
	}

	/// Whether what `step` builds is made inside a `@Sendable` function.
	/// - Parameters:
	///   - holder: The step to the type that takes this one; `nil` for one of `Fair`'s.
	///   - holderIsInside: Whether that type is.
	static func isInside(_ step: Step, heldBy holder: Step?, holderIsInside: Bool, in draw: Draw) -> Bool {
		guard !holderIsInside, step.edge != .sendableInstantiator else { return true }
		switch draw.kind {
		case .fills:
			// A place's fill is one function wherever a call passes it, so every type here is on the loop.
			return Member.allCases.contains { draw.steps(from: $0).contains { $0.edge == .sendableInstantiator } }
		case .types:
			let declaration = Declaration(step)
			func isOnLoop(with other: Declaration) -> Bool {
				declarations(reachedFrom: declaration, in: draw).contains(other) && declarations(reachedFrom: other, in: draw).contains(declaration)
			}
			let entersLoop = holder.map { !isOnLoop(with: Declaration($0)) } ?? true
			return entersLoop && declarations(reachedFrom: declaration, in: draw).contains { $0.edge == .sendableInstantiator && isOnLoop(with: $0) }
		}
	}

	/// Whether each kind of builder makes some lamp: the plain one, and the `Sendable` one.
	static func buildersTaken(by draw: Draw) -> (plain: Bool, sendable: Bool) {
		var met = [(step: Step, isInside: Bool)]()
		var pending = draw.entries.map { (step: $0, isInside: isInside($0, heldBy: nil, holderIsInside: false, in: draw)) }
		while let next = pending.popLast() {
			guard !met.contains(where: { $0.step == next.step && $0.isInside == next.isInside }) else { continue }
			met.append(next)
			for step in draw.steps(from: next.step.member) {
				pending.append((step, isInside(step, heldBy: next.step, holderIsInside: next.isInside, in: draw)))
			}
		}
		return (met.contains { !$0.isInside }, met.contains(where: \.isInside))
	}

	// MARK: The graph

	/// The modules of `draw`: `App`, and for the kind `fills` also `Kit`, which `App` depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let lamp = """
		public final class \(prefix)Lamp: Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		"""
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", _ properties: [(label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformance), @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let fair = type("Fair", attribute: "@Instantiable(generateMock: .public)", draw.entries.map { ($0.member.label, $0.edge.spelling(of: prefix + builtType(of: $0.member, in: draw))) })
		func member(_ member: Member, attribute: String = "@Instantiable", conformance: String = "") -> String {
			type(member.rawValue, attribute: attribute, conformance: conformance, [("lamp", "\(prefix)Lamp")] + draw.steps(from: member).map { ($0.member.label, $0.edge.spelling(of: prefix + builtType(of: $0.member, in: draw))) })
		}
		switch draw.kind {
		case .types:
			return [
				ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": (["import SafeDI\n", lamp] + Member.allCases.map { member($0) } + [fair]).joined(separator: "\n")]),
			]
		case .fills:
			let kit = [Member.depot, .pantry].map { member in
				"""
				public protocol \(prefix)\(place(filledBy: member)): Sendable {}

				@Instantiable(generateMock: .public)
				public final class \(prefix)\(builtType(of: member, in: draw)): Instantiable, @unchecked Sendable {
				    init(place: any \(prefix)\(place(filledBy: member))) { self.place = place }

				    @Instantiated public let place: any \(prefix)\(place(filledBy: member))
				}

				"""
			}
			let fills = [Member.depot, .pantry].map { filling in
				member(filling, attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)\(place(filledBy: filling)).self])", conformance: ", \(prefix)\(place(filledBy: filling))")
			}
			return [
				ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": (["import SafeDI\n", lamp] + kit).joined(separator: "\n")]),
				ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": (["import Kit\nimport SafeDI\n"] + fills + [fair]).joined(separator: "\n")], dependencies: ["Kit"]),
			]
		}
	}

	/// The type a step to `member` names: the member, or the public mock's type whose place it fills.
	private static func builtType(of member: Member, in draw: Draw) -> String {
		switch draw.kind {
		case .types:
			member.rawValue
		case .fills:
			switch member {
			case .depot:
				"Kiosk"
			case .pantry, .cellar:
				"Booth"
			}
		}
	}

	private static func place(filledBy member: Member) -> String {
		switch member {
		case .depot:
			"Stock"
		case .pantry, .cellar:
			"Menu"
		}
	}

	// MARK: The probe

	/// How many types deep the probe reads from `Fair`.
	private static let depth = 4

	/// Reads the name of every lamp down to `depth` types from `Fair`, in the order of the declarations as drawn.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func read(_ step: Step, from holder: String, depth: String) -> String {
			let built = "\(holder).\(step.member.label)\(step.edge.step)"
			let member = switch draw.kind {
			case .types:
				built
			case .fills:
				"(\(built).place as! \(prefix)\(step.member.rawValue))"
			}
			return "\(functionName(step.member))(\(member), \(depth))"
		}
		func functionName(_ member: Member) -> String {
			"namesOf\(member.rawValue)"
		}
		func collect(_ steps: [Step], from holder: String, depth: String) -> [String] {
			steps.map { "names.append(contentsOf: \(read($0, from: holder, depth: depth)))" }
		}
		let functions = Member.allCases.filter { draw.kind == .types || $0 != .cellar }.map { member in
			let statements = ["var names = [\(member.label).lamp.name]"]
				+ ["if depth > 1 { \(collect(draw.steps(from: member), from: member.label, depth: "depth - 1").joined(separator: "; ")) }"]
				+ ["return names"]
			return "func \(functionName(member))(_ \(member.label): \(prefix)\(member.rawValue), _ depth: Int) -> [String] { \(statements.joined(separator: "; ")) }"
		}
		let builders = buildersTaken(by: draw)
		let arguments = [("Builder", "plain", builders.plain), ("SendableBuilder", "sendable", builders.sendable)]
			.filter(\.2)
			.map { "c\(draw.seed)_Lamp\($0.0): { \(prefix)Lamp(\"\($0.1)\") }" }
		let statements = functions
			+ ["let fair = \(prefix)Fair.mock(\(arguments.joined(separator: ", ")))", "var names = [String]()"]
			+ collect(draw.entries, from: "fair", depth: "\(depth)")
			+ ["return names.joined(separator: \" \")"]
		func names(_ step: Step, heldBy holder: Step?, holderIsInside: Bool, depth: Int) -> [String] {
			let isInside = isInside(step, heldBy: holder, holderIsInside: holderIsInside, in: draw)
			return [isInside ? "sendable" : "plain"]
				+ (depth > 1 ? draw.steps(from: step.member).flatMap { names($0, heldBy: step, holderIsInside: isInside, depth: depth - 1) } : [])
		}
		return [
			.init(
				name: "builders",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: draw.entries.flatMap { names($0, heldBy: nil, holderIsInside: false, depth: depth) }.joined(separator: " "),
			),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "builders of a public mock over a loop, seed \(draw.seed)", modules: modules(of: draw), integration: draw.seed.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin, probePaths: probePaths(of: draw))
	}
}
