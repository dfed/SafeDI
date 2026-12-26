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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a place that several ways lead to, which bind the labels its fill
/// reads differently, the shape a library's list of places holds as one place and the facts each further way tells of a
/// label (`SeamSignature.Hole.factsOfOtherWays`).
///
/// The draw holds the values of the graphs SafeDI accepts. What a further way tells of a label decides which graphs SafeDI
/// refuses, so a fact lost there fails no seed: the errors in `SafeDIToolSeamPlaceReachedOverSeveralWaysTests` and
/// `SafeDIToolSeamLoopLabelInOneFormTests` hold it.
///
/// `Feature`'s seam `Home` builds two or three screens, and each builds `Panel`, which has the place `detail`. `Reader` fills
/// it, in `Middle` or in `App` (`readerIsInMiddle`), and receives `user` and `theme`. `Home` builds a `theme`, which a
/// screen may build again, and may forward a `user`, which a screen may build or forward again. Every type's name starts with
/// `W<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: whether the `Reader` beneath a screen holds the `user` and the `theme` nearest above it on the way
/// through that screen, and, in a loop, whether the one in the panel the loop builds again does.
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: drawn (`panelIsInLoop`), `Panel` and its `Cache` build each other.
/// - Declaration order: drawn, what a type binds before or after what it leads on through.
/// - How the value is read: drawn, required or only if available, which some way may have none for.
/// - Two parents, or three: the ways that lead to the place, and how each binds a label, drawn for each way (`Way`).
/// - How the screens and `Panel` are held: drawn, by value, through an instantiator and lazily.
/// - The module that fills the place: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A loop that leads through a type that binds a label: `GraphFuzzerPlaceBuiltAgainInLoopDraw` draws it.
/// - A library type between `Home` and `Panel`: `GraphFuzzerValueHandedOnDraw` draws it.
/// - Ways that multiply over layers: the growth tests hold them, and they tell a label in no further form.
/// - A lazy value and a `Sendable` holder: which form a library takes follows from every reader, which the hand-written
///   `SafeDIToolSeamPlaceReachedOverSeveralWaysTests` hold.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerPlaceOverSeveralWaysDrawTests`), with its other
/// tests about 55 s of processor time in a debug build.
enum GraphFuzzerPlaceOverSeveralWaysDraw {
	/// "TwoWays" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F57617973

	typealias Wrapper = GraphFuzzerValueHandedOnDraw.Wrapper

	/// One screen that `Home` builds, on a way of its own to the place.
	struct Way: Equatable {
		/// How the screen binds `user`.
		enum User: CaseIterable, Equatable {
			case ofTheTypeAbove
			case built
			case forwarded
		}

		let user: User
		let buildsTheme: Bool
		let bindsBeforePanel: Bool
		let panelWrapper: Wrapper
		/// How `Home` holds the screen: through an instantiator where the screen forwards a user.
		let wrapper: Wrapper
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let ways: [Way]
		/// Whether `Home` forwards a `user`; `true` where the read is required and some screen binds none.
		let homeForwardsUser: Bool
		let homeBindsBeforeScreens: Bool
		let readIsOnlyIfAvailable: Bool
		let panelIsInLoop: Bool
		let readerIsInMiddle: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"W\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let ways = (0..<(random.percentChance(30) ? 3 : 2)).map { _ in
			let user = random.element(of: Way.User.allCases)
			let drawnWrapper = random.element(of: Wrapper.allCases)
			return Way(
				user: user,
				buildsTheme: random.percentChance(50),
				bindsBeforePanel: random.percentChance(50),
				panelWrapper: random.element(of: Wrapper.allCases),
				wrapper: user == .forwarded ? .instantiator : drawnWrapper,
			)
		}
		let readIsOnlyIfAvailable = random.percentChance(50)
		let homeForwardsUser = random.percentChance(50)
		return Draw(
			seed: seed,
			ways: ways,
			homeForwardsUser: homeForwardsUser || (!readIsOnlyIfAvailable && ways.contains { $0.user == .ofTheTypeAbove }),
			homeBindsBeforeScreens: random.percentChance(50),
			readIsOnlyIfAvailable: readIsOnlyIfAvailable,
			panelIsInLoop: random.percentChance(30),
			readerIsInMiddle: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place over several ways seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func ordered(binding bound: [Member], leadingOn: [Member], bindsFirst: Bool) -> [Member] {
			bindsFirst ? bound + leadingOn : leadingOn + bound
		}
		let forwardedUser = Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User")
		let builtTheme = instantiated("theme", "\(prefix)Theme")
		let screens = draw.ways.enumerated().map { index, way in
			let user: [Member] = switch way.user {
			case .ofTheTypeAbove:
				[]
			case .built:
				[instantiated("user", "\(prefix)User")]
			case .forwarded:
				[forwardedUser]
			}
			return declaration(of: "\(prefix)Screen\(index)", members: ordered(
				binding: user + (way.buildsTheme ? [builtTheme] : []),
				leadingOn: [instantiated("panel", way.panelWrapper.spelling(of: "\(prefix)Panel"))],
				bindsFirst: way.bindsBeforePanel,
			))
		}
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Detail {}\n",
			declaration(of: "\(prefix)User"),
			declaration(of: "\(prefix)Theme"),
			declaration(of: "\(prefix)Home", macro: "@Instantiable(generateDependencyTree: true)", members: ordered(
				binding: (draw.homeForwardsUser ? [forwardedUser] : []) + [builtTheme],
				leadingOn: draw.ways.enumerated().map { instantiated("screen\($0)", $1.wrapper.spelling(of: "\(prefix)Screen\($0)")) },
				bindsFirst: draw.homeBindsBeforeScreens,
			)),
		] + screens + [
			declaration(of: "\(prefix)Panel", members: [instantiated("detail", "any \(prefix)Detail")] + (draw.panelIsInLoop ? [instantiated("cache", "\(prefix)Cache")] : [])),
		] + (draw.panelIsInLoop ? [
			declaration(of: "\(prefix)Cache", members: [instantiated("panelBuilder", "Instantiator<\(prefix)Panel>")]),
		] : [])
		let reader = declaration(
			of: "\(prefix)Reader",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detail).self])",
			conformances: ", \(prefix)Detail",
			members: [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "user", type: "\(prefix)User?")
					: Member(attribute: "@Received", label: "user", type: "\(prefix)User"),
				Member(attribute: "@Received", label: "theme", type: "\(prefix)Theme"),
			],
		)
		// A module holds a declaration in every graph, so that one compile takes the graphs with and without the reader there.
		let middle = [
			"import Feature\nimport SafeDI\n",
			draw.readerIsInMiddle ? reader : "public enum \(prefix)Middle {}\n",
		]
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("homeBuilder", "Instantiator<\(prefix)Home>")]),
		] + (draw.readerIsInMiddle ? [] : [reader])
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature", "Middle"]),
		]
	}

	/// The probes of `draw`'s graph: whether the reader on each way holds that way's own user and theme.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		return draw.ways.enumerated().flatMap { index, way in
			let nearestUser = way.user != .ofTheTypeAbove ? "screen.user" : draw.homeForwardsUser ? "home.user" : nil
			let readsUser = nearestUser.map { "reader.user === \($0)" } ?? "reader.user == nil"
			let readsTheme = "reader.theme === \(way.buildsTheme ? "screen" : "home").theme"
			func probe(_ name: String, panel: String) -> GraphFuzzerTemplateDraw.ProbePath {
				GraphFuzzerTemplateDraw.ProbePath(
					name: name,
					expression: "{ (home: \(prefix)Home) -> String in let screen = home.screen\(index)\(way.user == .forwarded ? ".instantiate(\(prefix)User())" : way.wrapper.step); guard let reader = \(panel).detail as? \(prefix)Reader else { return \"no reader\" }; return \(readsUser) && \(readsTheme) ? \"its way’s values\" : \"other values\" }(\(prefix)Root().homeBuilder.instantiate(\(draw.homeForwardsUser ? "\(prefix)User()" : "")))",
					expected: "its way’s values",
				)
			}
			let panel = "screen.panel\(way.panelWrapper.step)"
			return [probe("screen \(index)", panel: panel)]
				+ (draw.panelIsInLoop ? [probe("panel built again beneath screen \(index)", panel: "\(panel).cache.panelBuilder.instantiate()")] : [])
		}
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
