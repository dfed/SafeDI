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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a type whose `mockAttributes` isolate it to the main actor, and
/// of the closure a caller on no actor passes a mock to build it, the shape of the fix that types a builder with its type's
/// `mockAttributes` again where another mock of the module only receives the type: that mock, without `mockAttributes` of
/// its own, took them off the type's builder in every mock of the module.
///
/// `Leaf` spells `mockAttributes: "@MainActor"` and `generateMock: true`. `Panel`, a main-actor class with a mock, receives
/// `Leaf`, which nothing provides, itself or through a `Row` it builds (`panelBuildsRow`), under its own label or another
/// one (`receiveRenamed`), and holds it by value, through an instantiator or lazily (`receiveWrapper`). In most graphs
/// `Screen`, whose mock spells `Leaf`'s `mockAttributes`, builds `Leaf` by value, through an instantiator or lazily
/// (`screenWrapper`). `Leaf` lives in the feature module or beside the others in the app module. Every type's name starts
/// with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: `Panel`'s mock, and `Screen`'s, are each made twice, with no overrides, whose `Leaf` says it was
/// built, and with a closure for `Leaf`'s builder, whose `Leaf` says it was replaced. A function on no actor makes the
/// overrides. Its closure calls `Leaf`'s main-actor `mock()`, which compiles only where the builder's type is isolated to
/// the main actor: a closure written in a main-actor function would take that function's isolation instead, and compile
/// whatever the builder's type. So a builder that loses its isolation fails its graph as `probesDoNotRun`.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn (`panelIsDeclaredFirst`), `Panel` before or after `Screen`.
/// - Integrations: both are drawn, `.moduleInfo` as Bazel and Tuist run the tool in half the graphs and
///   `.swiftPackagePlugin` in the rest.
/// - Module boundary: drawn (`leafIsInFeatureModule`).
/// - A type reached under two parents: drawn. `Panel`'s mock and `Screen`'s both build `Leaf`.
/// - The wrapper of the receive, and of the property that builds `Leaf`: drawn, by value, through an instantiator and lazily.
/// - The fixed shape's neighbouring cases, which were right without the fix, are drawn beside the rest (`isTheFixShape`): a
///   `Panel` that spells `mockAttributes` itself, and a `Leaf` whose initializer spells `@MainActor`.
///
/// Cells not drawn, each with its reason:
/// - A `Panel` that is on no actor and spells no `mockAttributes`: its mock cannot call the main-actor builder, so its code
///   does not compile, and the Manual tells such a type to spell the same `mockAttributes`.
/// - A type that builds `Leaf` and spells no `mockAttributes`, or builds it through a `Sendable` wrapper, a public mock or a
///   seam: the builder then keeps no attributes by the Manual's rule, unless `Leaf`'s initializer spells them;
///   `SafeDIToolMockBuilderIsolationTests` pins both.
/// - A position inside a fill: a fill is built by a public mock or a seam, which the line above covers.
/// - The type's own property versus the tree's: no type both builds and receives `Leaf`; the fix decides how a builder is
///   typed, never which value a receive reads.
/// - Other global actors, and attributes a closure type cannot take: they pass through the same code as `@MainActor`, which
///   reads an attribute's spelling and never its meaning.
/// - Production: only a mock has builders that a caller replaces.
/// - A `Leaf` received only if available: a builder's type takes its attributes from `Leaf`, never from the receive;
///   `GraphFuzzerMockValueInTwoFormsDraw` draws a mock's value that is only if available.
/// - `Leaf` by an existential, a type alias, or as a nested or generic type: `GraphFuzzerSpellingDraw` writes a property in
///   each spelling it lists at every place, and says where the others are drawn, though none beneath a main-actor mock.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerMockBuilderIsolationDrawTests`), with its other
/// tests about 30 s of processor time in a debug build.
enum GraphFuzzerMockBuilderIsolationDraw {
	/// "MockIsol" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D6F636B49736F6C

	/// How a property holds `Leaf`.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case lazy

		/// The label of a property that holds `Leaf` in this wrapper.
		var label: String {
			switch self {
			case .value:
				"leaf"
			case .instantiator:
				"leafBuilder"
			case .lazy:
				"lazyLeaf"
			}
		}

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from the property to its `Leaf`.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Leaf`'s initializer spells `@MainActor`, as its `mockAttributes` do.
		let leafInitializerSpellsMainActor: Bool
		/// Whether `Leaf` lives in the feature module rather than beside the types that hold it.
		let leafIsInFeatureModule: Bool
		/// How `Leaf` is held by the type that receives it.
		let receiveWrapper: Wrapper
		/// Whether that type receives `Leaf` under another label (`current`).
		let receiveRenamed: Bool
		/// Whether that type is a `Row` that `Panel` builds, rather than `Panel`.
		let panelBuildsRow: Bool
		/// Whether `Panel` spells `mockAttributes: "@MainActor"`.
		let panelSpellsMockAttributes: Bool
		/// How `Screen` holds the `Leaf` it builds, or `nil` where the graph has no `Screen`.
		let screenWrapper: Wrapper?
		/// Whether `Panel`, with its `Row`, is declared before `Screen`.
		let panelIsDeclaredFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is the shape of the fix: a mock without `mockAttributes` receives `Leaf`, whose initializer does not
		/// spell the isolation either.
		var isTheFixShape: Bool {
			!panelSpellsMockAttributes && !leafInitializerSpellsMainActor
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			leafInitializerSpellsMainActor: random.percentChance(20),
			leafIsInFeatureModule: random.percentChance(50),
			receiveWrapper: random.element(of: Wrapper.allCases),
			receiveRenamed: random.percentChance(40),
			panelBuildsRow: random.percentChance(40),
			panelSpellsMockAttributes: random.percentChance(20),
			screenWrapper: random.percentChance(75) ? random.element(of: Wrapper.allCases) : nil,
			panelIsDeclaredFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "mock builder isolation seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let leaf = """
		@MainActor
		@Instantiable(mockAttributes: "@MainActor", generateMock: true)
		public final class \(prefix)Leaf: Instantiable {
		    \(draw.leafInitializerSpellsMainActor ? "@MainActor " : "")public init() {}

		    public var origin = "built"
		}

		"""
		let receivedType = draw.receiveWrapper.spelling(of: "\(prefix)Leaf")
		let receive = if draw.receiveRenamed {
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"\(draw.receiveWrapper.label)\", ofType: \(receivedType).self)", label: "current", type: receivedType)
		} else {
			Member(attribute: "@Received", label: draw.receiveWrapper.label, type: receivedType)
		}
		let panelMacro = "@Instantiable(\(draw.panelSpellsMockAttributes ? "mockAttributes: \"@MainActor\", " : "")generateMock: true)"
		let panel = if draw.panelBuildsRow {
			[
				declaration(of: "\(prefix)Panel", macro: panelMacro, member: Member(attribute: "@Instantiated", label: "row", type: "\(prefix)Row")),
				// The macro asks a main-actor type that generated code builds to state its isolation, which `Row`'s initializer does.
				declaration(of: "\(prefix)Row", macro: "@Instantiable", initializerAttribute: "@MainActor ", member: receive),
			]
		} else {
			[declaration(of: "\(prefix)Panel", macro: panelMacro, member: receive)]
		}
		let screen = draw.screenWrapper.map { wrapper in
			[declaration(of: "\(prefix)Screen", macro: "@Instantiable(mockAttributes: \"@MainActor\", generateMock: true)", member: Member(attribute: "@Instantiated", label: wrapper.label, type: wrapper.spelling(of: "\(prefix)Leaf")))]
		} ?? []
		let holders = draw.panelIsDeclaredFirst ? panel + screen : screen + panel
		// A module holds a declaration in every graph, so that one compile takes the graphs of both places of `Leaf`.
		let feature = ["import SafeDI\n", draw.leafIsInFeatureModule ? leaf : "public enum \(prefix)Feature {}\n"]
		let app = ["import Feature\nimport SafeDI\n"] + (draw.leafIsInFeatureModule ? [] : [leaf]) + holders
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: where the `Leaf` of each mock comes from, with no overrides and with a closure that a
	/// function on no actor wrote for its builder.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		var mocks = [(
			type: "Panel",
			label: draw.receiveWrapper.label,
			read: "\(draw.panelBuildsRow ? ".row" : "").\(draw.receiveRenamed ? "current" : draw.receiveWrapper.label)\(draw.receiveWrapper.step)",
		)]
		if let wrapper = draw.screenWrapper {
			mocks.append((type: "Screen", label: wrapper.label, read: ".\(wrapper.label)\(wrapper.step)"))
		}
		return mocks.flatMap { mock in
			let type = prefix + mock.type
			let closure = "{ let leaf = \(prefix)Leaf.mock(); leaf.origin = \"replaced\"; return leaf }"
			return [
				GraphFuzzerTemplateDraw.ProbePath(name: "\(mock.type) leaf", expression: "\(type).mock()\(mock.read).origin", expected: "built"),
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(mock.type) leaf replaced",
					expression: "{ () -> String in nonisolated func overrides() -> \(type).SafeDIOverrides { .init(\(mock.label): \(closure)) }; return \(type).mock(safeDIOverrides: overrides())\(mock.read).origin }()",
					expected: "replaced",
				),
			]
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, initializerAttribute: String = "", member: Member) -> String {
		"""
		@MainActor
		\(macro)
		public final class \(type): Instantiable {
		    \(initializerAttribute)public init(\(member.label): \(member.type)) {
		        self.\(member.label) = \(member.label)
		    }

		    \(member.attribute) public let \(member.label): \(member.type)
		}

		"""
	}
}
