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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that forwards a value and also builds a second library
/// type of its module, the shape of a fault where the first type handed the second one's place none of what it forwards: the
/// type that fills the place, chosen by another module, read `nil` or a value from further out.
///
/// `Feature`'s seam `Screen` forwards `user` and builds `Feature`'s seam `Section`, itself or in a `Panel`
/// (`sectionIsInPanel`). `Section` has the place `detail`, which `Reader` fills, in `Middle` or in `App` (`readerIsInMiddle`),
/// and `Reader` receives `user`. `App`'s `Shell` opens screens, itself or through `Middle`'s seam `Outer`
/// (`outerIsBetween`), which fills the place or passes it on. Every type's name starts with `S<seed>_`, so that the
/// comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: whether the `Reader` of a screen holds that very screen's user, in the first screen a builder
/// opens, in the second and, in a loop, in the section the loop builds again.
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: drawn (`panelIsInLoop`), `Panel` and its `Cache` build each other.
/// - Declaration order: drawn, the value before or after `Section`.
/// - How the value is read: drawn, required or only if available.
/// - The same label bound further out: drawn (`shellForwardsUser`), so that a read past the screen finds another user.
/// - How `Section` is held: drawn, by value, through an instantiator and lazily, in `Screen` or in a type beneath it.
/// - The module that fills the place, and a library between: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A value `Screen` builds or receives: SafeDI refuses a fill that reads the one, and the fill reads the other from the
///   scope that hands it to `Screen`.
/// - Spellings of the value's type (a typealias, a generic type, a tuple, a closure): the library hands the value on under
///   the label and the type that it declares itself, so the reader's spelling decides nothing. The closures are
///   in `SafeDIToolLibraryLaterRoundValueTests`, in its sources `panel-that-hands-on-closure` and
///   `panel-that-hands-on-named-closure`.
/// - A lazy value: whether a library takes it `@Sendable` follows from every reader, which the hand-written
///   `SafeDIToolLibraryOwnTreeBlockerTests` hold.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
/// - A type reached under two parents, only one of which provides the label: every way to the place leads through the library
///   type that forwards the value.
/// - A `Sendable` holder: it changes the family of the level that hands the value, not which values are handed.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerValueHandedOnDrawTests`), with its other tests
/// about 40 s of processor time in a debug build.
enum GraphFuzzerValueHandedOnDraw {
	/// "HandedOn" in ASCII.
	static let randomSeedMask: UInt64 = 0x48616E6465644F6E

	/// How a property holds `Section`.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case lazy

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

		/// The step a probe takes from the property to its `Section`.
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
		let userIsDeclaredFirst: Bool
		let readIsOnlyIfAvailable: Bool
		let shellForwardsUser: Bool
		let sectionWrapper: Wrapper
		let sectionIsInPanel: Bool
		/// Whether `Panel` and a `Cache` build each other; `false` without a `Panel`.
		let panelIsInLoop: Bool
		let readerIsInMiddle: Bool
		let outerIsBetween: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let sectionIsInPanel = random.percentChance(50)
		return Draw(
			seed: seed,
			userIsDeclaredFirst: random.percentChance(50),
			readIsOnlyIfAvailable: random.percentChance(50),
			shellForwardsUser: random.percentChance(40),
			sectionWrapper: random.element(of: Wrapper.allCases),
			sectionIsInPanel: sectionIsInPanel,
			panelIsInLoop: random.percentChance(60) && sectionIsInPanel,
			readerIsInMiddle: random.percentChance(50),
			outerIsBetween: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value handed on seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let user = Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User")
		let section = instantiated("section", draw.sectionWrapper.spelling(of: "\(prefix)Section"))
		let held = draw.sectionIsInPanel ? instantiated("panel", "\(prefix)Panel") : section
		// Appended to rather than joined in one expression with ternaries, which Swift 6.2 is slow to type-check.
		var feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Detail {}\n",
			declaration(of: "\(prefix)User"),
			declaration(of: "\(prefix)Section", macro: seam, members: [instantiated("detail", "any \(prefix)Detail")]),
			declaration(of: "\(prefix)Screen", macro: seam, members: draw.userIsDeclaredFirst ? [user, held] : [held, user]),
		]
		if draw.sectionIsInPanel {
			feature.append(declaration(of: "\(prefix)Panel", members: draw.panelIsInLoop ? [section, instantiated("cache", "\(prefix)Cache")] : [section]))
		}
		if draw.panelIsInLoop {
			feature.append(declaration(of: "\(prefix)Cache", members: [instantiated("panelBuilder", "Instantiator<\(prefix)Panel>")]))
		}
		let reader = declaration(
			of: "\(prefix)Reader",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detail).self])",
			conformances: ", \(prefix)Detail",
			members: [draw.readIsOnlyIfAvailable
				? Member(attribute: "@Received(onlyIfAvailable: true)", label: "user", type: "\(prefix)User?")
				: Member(attribute: "@Received", label: "user", type: "\(prefix)User")],
		)
		let screenBuilder = instantiated("screenBuilder", "Instantiator<\(prefix)Screen>")
		// A module holds a declaration in every graph, so that one compile takes the graphs with and without `Outer`.
		var middle = [
			"import Feature\nimport SafeDI\n",
			draw.outerIsBetween ? declaration(of: "\(prefix)Outer", macro: seam, members: [screenBuilder]) : "public enum \(prefix)Middle {}\n",
		]
		var shellMembers = [draw.outerIsBetween ? instantiated("outer", "\(prefix)Outer") : screenBuilder]
		if draw.shellForwardsUser {
			shellMembers.insert(user, at: 0)
		}
		var app = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("shellBuilder", "Instantiator<\(prefix)Shell>")]),
			declaration(of: "\(prefix)Shell", members: shellMembers),
		]
		if draw.readerIsInMiddle {
			middle.append(reader)
		} else {
			app.append(reader)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature", "Middle"]),
		]
	}

	/// The probes of `draw`'s graph: whether the reader of a screen holds the screen's own user.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let shell = "\(prefix)Root().shellBuilder.instantiate(\(draw.shellForwardsUser ? "\(prefix)User()" : ""))"
		let builder = "\(shell)\(draw.outerIsBetween ? ".outer" : "").screenBuilder"
		let open = "builder.instantiate(\(prefix)User())"
		let panel = draw.sectionIsInPanel ? "screen.panel" : "screen"
		func probe(_ name: String, opensOneBefore: Bool = false, sectionHeldIn holder: String) -> GraphFuzzerTemplateDraw.ProbePath {
			let user = "(\(holder).section\(draw.sectionWrapper.step).detail as? \(prefix)Reader)?.user"
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ (builder: Instantiator<\(prefix)Screen>) -> String in \(opensOneBefore ? "_ = \(open); " : "")let screen = \(open); return \(user) === screen.user ? \"its screen’s user\" : \"another user or none\" }(\(builder))",
				expected: "its screen’s user",
			)
		}
		return [
			probe("first screen", sectionHeldIn: panel),
			probe("second screen", opensOneBefore: true, sectionHeldIn: panel),
		] + (draw.panelIsInLoop ? [probe("section built again", sectionHeldIn: "\(panel).cache.panelBuilder.instantiate()")] : [])
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
