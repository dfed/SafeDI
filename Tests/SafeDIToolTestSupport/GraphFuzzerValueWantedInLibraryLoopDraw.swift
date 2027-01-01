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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop in which a type would like a value that isn’t there on every way: one of
/// the loop’s own screens, or a `stamp` that only some screens make. The library’s level of a `@Sendable` function said that such a value was always
/// there where the type receives it under another name, whose type it spells without a `?`. So generated code handed `nil` to a parameter that isn’t
/// optional, and `generate` stopped for a public mock.
///
/// `Screens`’s `Shell` holds `Page`, which leads to `Detail`, that to `Cart`, and that to a `Page` again; one of the three steps at least is a
/// `SendableInstantiator`. One screen holds a `Title`, which would like the value and has the place `banner`. `App`’s `Ribbon` fills the place. Every
/// type’s name starts with `W<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probes read: what the `Title` of each of two rounds holds, and the `Ribbon` in its place, in the finished app and in `Shell`’s public mock.
///
/// The axes of the shape matrix the draw draws:
/// - The value: each screen, the `stamp`, or a `stamp` that nothing makes.
/// - Whether the `Title` receives it under its own name or another, and whether the `Ribbon` receives it.
/// - Which screens make a `stamp`, and which holds the `Title`, beneath or beside the screen it would like.
/// - How each step opens the next screen: as a constant, a builder or a `Sendable` builder.
/// - Which types have public mocks: none, `Shell`, or `Shell` and every screen, which share the functions of the loop.
/// - Declaration order and integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A value received as required: `GraphFuzzerValueRemadeOnLibraryLoopDraw` draws it.
/// - A lazy value: `GraphFuzzerLazyReceiveOnCycleDraw` draws it.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueWantedInLibraryLoopDraw {
	/// "Wanted" in ASCII.
	static let randomSeedMask: UInt64 = 0x57616E746564

	/// The screens of the loop, in the order they open each other.
	enum Screen: Int, CaseIterable, Equatable {
		case page
		case detail
		case cart

		var typeName: String {
			switch self {
			case .page: "Page"
			case .detail: "Detail"
			case .cart: "Cart"
			}
		}

		var label: String {
			typeName.lowercased()
		}

		var next: Screen {
			switch self {
			case .page: .detail
			case .detail: .cart
			case .cart: .page
			}
		}
	}

	/// What the `Title` would like.
	enum Wanted: CaseIterable, Equatable {
		case page
		case detail
		case cart
		case stamp

		var screen: Screen? {
			switch self {
			case .page: .page
			case .detail: .detail
			case .cart: .cart
			case .stamp: nil
			}
		}
	}

	/// How a screen opens the next.
	enum Step: CaseIterable, Equatable {
		case constant
		case builder
		case sendableBuilder
	}

	/// Which types of the library have public mocks.
	enum Mocks: CaseIterable, Equatable {
		case none
		case shell
		case shellAndScreens
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let wanted: Wanted
		let titleRenames: Bool
		let ribbonReceives: Bool
		/// By screen, in the order of `Screen.allCases`.
		let makesStamp: [Bool]
		let steps: [Step]
		let titleHolder: Screen
		let mocks: Mocks
		let reversesDeclarations: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"W\(seed)_"
		}

		var wantedLabel: String {
			wanted.screen?.label ?? "stamp"
		}

		var wantedType: String {
			typePrefix + (wanted.screen?.typeName ?? "Stamp")
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var steps = Screen.allCases.map { _ in random.element(of: Step.allCases) }
		// A loop needs a `Sendable` builder for its types’ functions to be `@Sendable`.
		steps[Int(random.element(of: Screen.allCases).rawValue)] = .sendableBuilder
		return Draw(
			seed: seed,
			wanted: random.element(of: Wanted.allCases),
			titleRenames: random.percentChance(67),
			ribbonReceives: random.percentChance(33),
			makesStamp: Screen.allCases.map { _ in random.percentChance(33) },
			steps: steps,
			titleHolder: random.element(of: Screen.allCases),
			mocks: random.element(of: Mocks.allCases),
			reversesDeclarations: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// Which screen the `Title` of each of two rounds holds, or whose `stamp`, as the number of steps from `Shell`’s `Page` to it, or `nil` for none.
	/// A screen of the loop is there only for a `Title` beside it, which the same screen holds: each way to a `Title` beneath it, in whatever round,
	/// leads through the making of that screen.
	static func stepsToValue(of draw: Draw) -> [Int?] {
		(0..<2).map { round in
			let stepsToHolder = round * Screen.allCases.count + draw.titleHolder.rawValue
			return if let screen = draw.wanted.screen {
				screen == draw.titleHolder.next && draw.steps[draw.titleHolder.rawValue] == .constant ? stepsToHolder + 1 : nil
			} else {
				(0...stepsToHolder).last { draw.makesStamp[$0 % Screen.allCases.count] }
			}
		}
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value wanted in library loop seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let title = [
			Member(attribute: draw.titleRenames ? "@Received(fulfilledByDependencyNamed: \"\(draw.wantedLabel)\", ofType: \(draw.wantedType).self, onlyIfAvailable: true)" : "@Received(onlyIfAvailable: true)", label: draw.titleRenames ? "wanted" : draw.wantedLabel, type: "\(draw.wantedType)?"),
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "banner", type: "(any \(prefix)Banner)?"),
		]
		let screens = Screen.allCases.map { screen in
			let stamp = draw.makesStamp[screen.rawValue] ? [Member(attribute: "@Instantiated", label: "stamp", type: "\(prefix)Stamp")] : []
			let titles = screen == draw.titleHolder ? [Member(attribute: "@Instantiated", label: "title", type: "\(prefix)Title")] : []
			let next = "\(prefix)\(screen.next.typeName)"
			let opened = switch draw.steps[screen.rawValue] {
			case .constant:
				Member(attribute: "@Instantiated", label: screen.next.label, type: next)
			case .builder:
				Member(attribute: "@Instantiated", label: "\(screen.next.label)Builder", type: "Instantiator<\(next)>")
			case .sendableBuilder:
				Member(attribute: "@Instantiated", label: "\(screen.next.label)Builder", type: "SendableInstantiator<\(next)>")
			}
			return declaration(of: "\(prefix)\(screen.typeName)", macro: draw.mocks == .shellAndScreens ? "@Instantiable(generateMock: .public)" : "@Instantiable", members: stamp + titles + [opened], draw: draw)
		}
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Banner: AnyObject, Sendable {}\n",
			declaration(of: "\(prefix)Stamp", macro: "@Instantiable", members: [], draw: draw),
			declaration(of: "\(prefix)Title", macro: "@Instantiable", members: title, draw: draw),
		] + screens + [
			declaration(of: "\(prefix)Shell", macro: "@Instantiable(generateDependencyTree: true\(draw.mocks == .none ? "" : ", generateMock: .public"))", members: [Member(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")], draw: draw),
		]
		let ribbon = draw.ribbonReceives ? [Member(attribute: "@Received(onlyIfAvailable: true)", label: draw.wantedLabel, type: "\(draw.wantedType)?")] : []
		let app = [
			"import SafeDI\nimport Screens\n",
			declaration(of: "\(prefix)Ribbon", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Banner).self])", conformances: ", \(prefix)Banner", members: ribbon, draw: draw),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [Member(attribute: "@Instantiated", label: "shell", type: "\(prefix)Shell")], draw: draw),
		]
		return [
			ModuleFixture(name: "Screens", packageName: "screenspackage", swiftFileContentByFilePath: ["Screens.swift": library.joined(separator: "\n")], dependencies: []),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Screens"]),
		]
	}

	/// The probes of `draw`’s graph: the first `Title` or `Ribbon` of two rounds that holds another value than its round’s, if there is one. A mock of
	/// `Shell` leaves the place empty, since only the app knows a type that fills it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let screenCount = Screen.allCases.count
		func expression(shell: String, isFilled: Bool) -> String {
			var statements = ["let screen0 = shell.page"]
			for index in 1...(2 * screenCount) {
				let opener = Screen.allCases[(index - 1) % screenCount]
				let isConstant = draw.steps[opener.rawValue] == .constant
				statements.append("let screen\(index) = screen\(index - 1).\(opener.next.label)\(isConstant ? "" : "Builder.instantiate()")")
			}
			for (round, steps) in stepsToValue(of: draw).enumerated() {
				let title = "screen\(round * screenCount + draw.titleHolder.rawValue).title"
				let value = steps.map { "screen\($0)\(draw.wanted == .stamp ? ".stamp" : "")" } ?? "nil"
				statements.append("guard \(title).\(draw.titleRenames ? "wanted" : draw.wantedLabel) === \(value) else { return \"the title of round \(round)\" }")
				guard isFilled else {
					statements.append("guard \(title).banner == nil else { return \"the place of round \(round)\" }")
					continue
				}
				statements.append("guard let ribbon\(round) = \(title).banner as? \(prefix)Ribbon else { return \"the place of round \(round)\" }")
				statements.append(draw.ribbonReceives ? "guard ribbon\(round).\(draw.wantedLabel) === \(value) else { return \"the ribbon of round \(round)\" }" : "_ = ribbon\(round)")
			}
			return "{ (shell: \(prefix)Shell) -> String in \(statements.joined(separator: "; ")); return \"the values of their rounds\" }(\(shell))"
		}
		let app = GraphFuzzerTemplateDraw.ProbePath(name: "app", expression: expression(shell: "\(prefix)Root().shell", isFilled: true), expected: "the values of their rounds")
		let mock = GraphFuzzerTemplateDraw.ProbePath(name: "mock", expression: expression(shell: "\(prefix)Shell.mock()", isFilled: false), expected: "the values of their rounds")
		return draw.mocks == .none ? [app] : [app, mock]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String = "", members: [Member], draw: Draw) -> String {
		let members = draw.reversesDeclarations ? members.reversed() : members
		return """
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
