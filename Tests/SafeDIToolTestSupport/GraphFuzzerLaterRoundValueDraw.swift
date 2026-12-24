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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that forwards a value and is opened again and
/// again, the shape of a fault where a later round got the first round's value: a library that built another one in its own
/// code handed on a finished level that the app had made in the first round.
///
/// `Screen` is a library type (a seam) that forwards `user` and has the place `detail`, read inside a `@Sendable` function.
/// `App`'s `Reader` fills it and receives `user`, itself or in a `Holder` beneath it (`holderReads`). What opens the next
/// `Screen` is drawn (`Opener`). Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds'
/// graphs into one batch.
///
/// What each probe reads: whether the reader beneath a screen holds that very screen's user, in the first screen and in the
/// two opened from it, or, without a loop, in the first and the second screen of one builder. Where `Screen` builds itself,
/// also whether the type that fills its plain place `note` in the next screen holds that screen's user and the root's value.
///
/// The axes of the shape matrix the draw draws:
/// - What opens the next screen, in whose code, and an app without a loop: drawn (`Opener`).
/// - How the place is held: drawn, lazily and through an erased instantiator, both `Sendable`.
/// - How the opener holds `Screen`: drawn, through a plain and a `Sendable` instantiator.
/// - How the value is read: drawn, required or only if available, by the type that fills the place or beneath it.
/// - Where the value is declared: drawn, before or after the place.
/// - How many values `Screen` receives beside the one it forwards: drawn without a loop in another type, where `Screen` then
///   builds itself (`valuesBeside`). Declared before the forwarded one, they make what the next screen is handed no longer
///   the first of what `Screen` binds, and more than eight in all make the library hand them on in structs.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A value read only if available from the second round of a loop on: a fill beneath a `Sendable` builder doesn't get it
///   there, with or without the function of the round (`readIsOnlyIfAvailable` is drawn without a loop alone).
/// - A place held plainly where another type opens the next screen: its level is a local function of the round, so no round
///   ever read another's value there.
/// - A value the library builds: SafeDI refuses a fill that reads it.
/// - A mock: it builds the library's types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLaterRoundValueDraw {
	/// "LaterRnd" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C61746572526E64

	/// What opens a `Screen` beside `App`'s root.
	enum Opener: CaseIterable, Equatable {
		/// `Shelf`, which `Screen` builds in its own module.
		case typeOfTheScreensOwnTree
		/// `Shelf`, a library type of `Middle` that `Reader` builds.
		case libraryTypeOfTheReader
		/// `Shelf` builds the library type `Deck`, whose place `Screen` fills.
		case placeThatTheScreenFills
		/// `Shelf`, a library type that only the root builds, so the app has no loop.
		case libraryTypeOfTheRoot

		var closesLoop: Bool {
			switch self {
			case .typeOfTheScreensOwnTree, .libraryTypeOfTheReader, .placeThatTheScreenFills:
				true
			case .libraryTypeOfTheRoot:
				false
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let opener: Opener
		/// Whether `Screen` holds `detail` lazily; `false` for an instantiator.
		let detailIsLazy: Bool
		/// Whether the opener holds `Screen` through a `Sendable` instantiator.
		let openerIsSendable: Bool
		let readIsOnlyIfAvailable: Bool
		let holderReads: Bool
		let userIsDeclaredFirst: Bool
		/// How many values `Screen` receives beside `user` where it builds itself, or `nil` where it doesn't.
		let valuesBeside: Int?
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let opener = random.element(of: Opener.allCases)
		let detailIsLazy = random.percentChance(50)
		let openerIsSendable = random.percentChance(50)
		let readIsOnlyIfAvailable = random.percentChance(50)
		let holderReads = random.percentChance(50)
		let userIsDeclaredFirst = random.percentChance(50)
		let integration = random.percentChance(50) ? MultiModuleIntegration.moduleInfo : .swiftPackagePlugin
		// Drawn last, so that what the seeds drew before stays as it was.
		let buildsItself = random.percentChance(50)
		let valuesBeside = random.element(of: [7, 8, 16])
		return Draw(
			seed: seed,
			opener: opener,
			detailIsLazy: detailIsLazy,
			openerIsSendable: openerIsSendable,
			readIsOnlyIfAvailable: readIsOnlyIfAvailable && !opener.closesLoop,
			holderReads: holderReads,
			userIsDeclaredFirst: userIsDeclaredFirst,
			valuesBeside: buildsItself && !opener.closesLoop ? valuesBeside : nil,
			integration: integration,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "later round value seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		let screenIsInMiddle = draw.opener == .placeThatTheScreenFills
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let user = Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User")
		let detail = draw.detailIsLazy
			? instantiated("detail", "SendableLazilyInstantiated<any \(prefix)Detail>")
			: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Reader\")", label: "detail", type: "SendableErasedInstantiator<(), any \(prefix)Detail>")
		let received = draw.readIsOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "user", type: "\(prefix)User?")
			: Member(attribute: "@Received", label: "user", type: "\(prefix)User")
		let screenBuilder = instantiated("screenBuilder", "\(draw.openerIsSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)Screen>")
		let shelf = instantiated("shelf", "\(prefix)Shelf")
		func values(_ attribute: String) -> [Member] {
			draw.valuesBeside.map { count in (1...count).map { Member(attribute: attribute, label: "value\($0)", type: "\(prefix)Value") } } ?? []
		}
		let nextScreen = draw.valuesBeside == nil ? [] : [instantiated("note", "any \(prefix)Note"), instantiated("nextBuilder", "Instantiator<\(prefix)Screen>")]

		let screen = declaration(
			of: "\(prefix)Screen",
			macro: screenIsInMiddle ? "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Showing).self])" : seam,
			conformances: screenIsInMiddle ? ", \(prefix)Showing" : "",
			members: (draw.userIsDeclaredFirst ? [user, detail] + values("@Received") : [detail] + values("@Received") + [user]) + nextScreen + (draw.opener == .typeOfTheScreensOwnTree ? [shelf] : []),
		)
		let deck = declaration(of: "\(prefix)Deck", macro: seam, members: [Member(
			attribute: "@Instantiated(fulfilledByType: \"\(prefix)Screen\")",
			label: "showingBuilder",
			type: "\(draw.openerIsSendable ? "SendableErasedInstantiator" : "ErasedInstantiator")<\(prefix)User, any \(prefix)Showing>",
		)])
		// A module holds a declaration in every graph, so that one compile takes the graphs of every `Opener`.
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Detail: Sendable {}\n",
			"public protocol \(prefix)Showing {}\n",
			declaration(of: "\(prefix)User"),
		] + (draw.valuesBeside == nil ? [] : [
			"public protocol \(prefix)Note {}\n",
			declaration(of: "\(prefix)Value"),
		]) + (screenIsInMiddle ? [deck] : [screen]) + (draw.opener == .typeOfTheScreensOwnTree ? [
			declaration(of: "\(prefix)Shelf", macro: "@Instantiable", members: [screenBuilder]),
		] : [])
		let middle = [
			"import Feature\nimport SafeDI\n",
			"public enum \(prefix)Middle {}\n",
		] + (screenIsInMiddle ? [screen] : []) + (draw.opener == .typeOfTheScreensOwnTree ? [] : [
			declaration(of: "\(prefix)Shelf", macro: seam, members: [screenIsInMiddle ? instantiated("deck", "\(prefix)Deck") : screenBuilder]),
		])
		let readerBuildsShelf = switch draw.opener {
		case .libraryTypeOfTheReader, .placeThatTheScreenFills:
			true
		case .typeOfTheScreensOwnTree, .libraryTypeOfTheRoot:
			false
		}
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: values("@Instantiated") + [draw.opener.closesLoop ? instantiated("screenBuilder", "Instantiator<\(prefix)Screen>") : shelf]),
			declaration(
				of: "\(prefix)Reader",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detail).self])",
				conformances: ", \(prefix)Detail",
				members: [draw.holderReads ? instantiated("holder", "\(prefix)Holder") : received] + (readerBuildsShelf ? [shelf] : []),
			),
		] + (draw.holderReads ? [declaration(of: "\(prefix)Holder", members: [received])] : []) + (draw.valuesBeside == nil ? [] : [declaration(
			of: "\(prefix)Noter",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Note).self])",
			conformances: ", \(prefix)Note",
			members: [Member(attribute: "@Received", label: "user", type: "\(prefix)User"), Member(attribute: "@Received", label: "value1", type: "\(prefix)Value")],
		)])
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature", "Middle"]),
		]
	}

	/// The probes of `draw`'s graph: whether the reader beneath a screen holds the screen's own user.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let reader = "(screen.detail.\(draw.detailIsLazy ? "instance" : "instantiate()") as! \(prefix)Reader)"
		let nextScreen = switch draw.opener {
		case .typeOfTheScreensOwnTree:
			"screen.shelf.screenBuilder.instantiate(\(prefix)User())"
		case .libraryTypeOfTheReader:
			"\(reader).shelf.screenBuilder.instantiate(\(prefix)User())"
		case .placeThatTheScreenFills:
			"\(reader).shelf.deck.showingBuilder.instantiate(\(prefix)User()) as! \(prefix)Screen"
		case .libraryTypeOfTheRoot:
			"root.shelf.screenBuilder.instantiate(\(prefix)User())"
		}
		let screenOpenedByItself = draw.valuesBeside == nil ? [] : [GraphFuzzerTemplateDraw.ProbePath(
			name: "screen opened by the one before",
			expression: "{ (root: \(prefix)Root) -> String in let screen = \(nextScreen).nextBuilder.instantiate(\(prefix)User()); let noter = screen.note as! \(prefix)Noter; return noter.user === screen.user && noter.value1 === root.value1 ? \"its screen’s user\" : \"another user or none\" }(\(prefix)Root())",
			expected: "its screen’s user",
		)]
		let firstScreen = draw.opener.closesLoop ? "root.screenBuilder.instantiate(\(prefix)User())" : nextScreen
		return (draw.opener.closesLoop ? ["first", "second", "third"] : ["first", "second"]).enumerated().map { screensBefore, name in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "\(name) screen",
				expression: "{ (root: \(prefix)Root) -> String in var screen = \(firstScreen); for _ in 0..<\(screensBefore) { screen = \(nextScreen) }; return \(reader)\(draw.holderReads ? ".holder" : "").user === screen.user ? \"its screen’s user\" : \"another user or none\" }(\(prefix)Root())",
				expected: "its screen’s user",
			)
		} + screenOpenedByItself
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
