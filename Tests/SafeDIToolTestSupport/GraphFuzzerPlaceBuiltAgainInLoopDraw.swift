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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library's place that a loop reaches again and again, and that
/// is also reached outside the loop. The app hands the place one builder for all of that, so SafeDI refuses a fill that
/// reads what a type of the loop declares again, and has to do so whichever way to the place it meets first.
///
/// `Feature`'s `Card` holds the place `detail`, which `Reader` fills, in `Middle` or in `App` (`readerIsInMiddle`). `Page`
/// builds a `Card` and opens `Step`, which opens the next `Page`. What else builds a `Card` is drawn (`Entrance`). `Step`
/// builds a `tag` of its own or receives the one above it, and `Root` builds one. `Reader` receives `tag`. Every type's name
/// starts with `L<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// SafeDI has to refuse a graph exactly where `Step` builds a `tag` that `Card` does not receive (`isRefused`). What each
/// probe of another graph reads: whether the `Reader` of the `Card` outside the loop, and of those on the first three pages,
/// holds the `tag` nearest above it. A graph that should be refused has the same probes, so where SafeDI builds it, it reads
/// other values.
///
/// The axes of the shape matrix the draw draws:
/// - What builds a `Card` outside the loop, and whether `Card` is a library type itself: drawn (`Entrance`, `cardIsSeam`).
/// - Two parents: always, as a fact of the shape, so it isn't drawn. `Card` has a parent in the loop, `Page`, and one outside
///   it; a `Card` with one parent is no place that a loop builds again and that is also reached outside the loop.
/// - Declaration order: drawn, of `Page`'s two properties and of those of the type outside the loop.
/// - How the value is read: drawn, required or only if available.
/// - How the loop's types and the `Card` outside it are held: drawn, plain and `Sendable` builders; the `Card` also by value.
/// - The module that fills the place: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Card` that opens the loop itself and doesn't receive the `tag` the loop builds: every round reads the `tag` outside the
///   loop, as with 2.4.6, until a library's loop hands its places what it declares.
/// - A lazy value, and one label in two forms: `SafeDIToolSeamLoopLabelInOneFormTests` holds the form a loop takes.
/// - A longer loop: the loop's types between `Page` and `Step` tell the label in no further form.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerPlaceBuiltAgainInLoopDrawTests`), with its other
/// tests about 45 s of processor time in a debug build.
enum GraphFuzzerPlaceBuiltAgainInLoopDraw {
	/// "LoopAgai" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F7041676169

	/// What builds a `Card` outside the loop.
	enum Entrance: CaseIterable, Equatable {
		/// `Card` itself opens the loop, so the loop builds the library type again whose own place `detail` is.
		case cardOpensTheLoop
		/// `Home`, the library's type that opens the loop, holds a `Card` beside it.
		case besideTheLoop
		/// `Outer`, a library type of `Middle`, holds a `Card` beside `Home`.
		case besideTheLoopInTheLibraryAbove
	}

	/// How a property holds a type.
	enum Holder: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			}
		}

		/// The step a probe takes from the property to what it holds.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let entrance: Entrance
		/// Whether `Card` is a library type itself; always where it opens the loop or another module's library type holds it.
		let cardIsSeam: Bool
		/// How the loop's types hold one another: a builder.
		let loopHolder: Holder
		/// How the type outside the loop holds its `Card`.
		let cardHolder: Holder
		let stepBuildsTag: Bool
		private(set) var cardReceivesTag: Bool
		let readIsOnlyIfAvailable: Bool
		let pageBuildsCardFirst: Bool
		let cardOutsideComesFirst: Bool
		let readerIsInMiddle: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"L\(seed)_"
		}

		/// Whether SafeDI has to refuse the graph: the one builder the app hands `Card`'s place can't tell the `tag` of one
		/// page's `Step` from another's.
		var isRefused: Bool {
			stepBuildsTag && !cardReceivesTag
		}

		func receivingTagAtCard() -> Draw {
			var draw = self
			draw.cardReceivesTag = true
			return draw
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let entrance = random.element(of: Entrance.allCases)
		let isDrawnAsSeam = random.percentChance(50)
		let draw = Draw(
			seed: seed,
			entrance: entrance,
			cardIsSeam: entrance != .besideTheLoop || isDrawnAsSeam,
			loopHolder: random.percentChance(50) ? .instantiator : .sendableInstantiator,
			cardHolder: random.element(of: Holder.allCases),
			stepBuildsTag: random.percentChance(75),
			cardReceivesTag: random.percentChance(30),
			readIsOnlyIfAvailable: random.percentChance(50),
			pageBuildsCardFirst: random.percentChance(50),
			cardOutsideComesFirst: random.percentChance(50),
			readerIsInMiddle: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
		guard draw.entrance == .cardOpensTheLoop, draw.isRefused else { return draw }
		return draw.receivingTagAtCard()
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place built again in a loop seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ holder: Holder, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: holder.spelling(of: "\(prefix)\(type)"))
		}
		func ordered(_ first: Member, _ second: Member, firstComesFirst: Bool) -> [Member] {
			firstComesFirst ? [first, second] : [second, first]
		}
		let receivedTag = Member(attribute: "@Received", label: "tag", type: "\(prefix)Tag")
		let cardOutside = instantiated("card", draw.cardHolder, "Card")
		let page = instantiated("page", draw.loopHolder, "Page")
		let place = Member(attribute: "@Instantiated", label: "detail", type: "any \(prefix)Detail")
		let card = declaration(
			of: "\(prefix)Card",
			macro: draw.cardIsSeam ? seam : "@Instantiable",
			members: (draw.cardReceivesTag ? [receivedTag] : [])
				+ (draw.entrance == .cardOpensTheLoop ? ordered(place, instantiated("home", draw.loopHolder, "Home"), firstComesFirst: draw.cardOutsideComesFirst) : [place]),
		)
		let home: [Member] = switch draw.entrance {
		case .besideTheLoop:
			ordered(cardOutside, page, firstComesFirst: draw.cardOutsideComesFirst)
		case .cardOpensTheLoop, .besideTheLoopInTheLibraryAbove:
			[page]
		}
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Detail: Sendable {}\n",
			declaration(of: "\(prefix)Tag"),
			card,
			declaration(of: "\(prefix)Home", macro: seam, members: home),
			declaration(of: "\(prefix)Page", members: ordered(instantiated("card", .value, "Card"), instantiated("step", draw.loopHolder, "Step"), firstComesFirst: draw.pageBuildsCardFirst)),
			declaration(of: "\(prefix)Step", members: [draw.stepBuildsTag ? instantiated("tag", .value, "Tag") : receivedTag, page]),
		]
		let reader = declaration(
			of: "\(prefix)Reader",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detail).self])",
			conformances: ", \(prefix)Detail",
			members: [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "tag", type: "\(prefix)Tag?")
					: receivedTag,
			],
		)
		let outer = draw.entrance == .besideTheLoopInTheLibraryAbove
			? [declaration(of: "\(prefix)Outer", macro: seam, members: ordered(cardOutside, instantiated("home", .value, "Home"), firstComesFirst: draw.cardOutsideComesFirst))]
			: []
		// A module holds a declaration in every graph, so that one compile takes the graphs with and without the reader there.
		let middle = [
			"import Feature\nimport SafeDI\n",
			"public enum \(prefix)Middle {}\n",
		] + outer + (draw.readerIsInMiddle ? [reader] : [])
		let entered = switch draw.entrance {
		case .cardOpensTheLoop:
			instantiated("card", .value, "Card")
		case .besideTheLoop:
			instantiated("home", .value, "Home")
		case .besideTheLoopInTheLibraryAbove:
			instantiated("outer", .value, "Outer")
		}
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("tag", .value, "Tag"), entered]),
		] + (draw.readerIsInMiddle ? [] : [reader])
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature", "Middle"]),
		]
	}

	/// The probes of `draw`'s graph: whether the reader of the `Card` outside the loop, and those of the first three pages, hold
	/// the `tag` nearest above them.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let loopStep = draw.loopHolder.step
		let (outside, home) = switch draw.entrance {
		case .cardOpensTheLoop:
			("root.card", "root.card.home\(loopStep)")
		case .besideTheLoop:
			("root.home.card\(draw.cardHolder.step)", "root.home")
		case .besideTheLoopInTheLibraryAbove:
			("root.outer.card\(draw.cardHolder.step)", "root.outer.home")
		}
		func probe(_ name: String, statements: String, card: String, tag: String) -> GraphFuzzerTemplateDraw.ProbePath {
			GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ (root: \(prefix)Root) -> String in \(statements)guard let reader = \(card).detail as? \(prefix)Reader else { return \"no reader\" }; return reader.tag === \(tag) ? \"the nearest tag\" : \"another tag\" }(\(prefix)Root())",
				expected: "the nearest tag",
			)
		}
		let firstPage = "let page1 = \(home).page\(loopStep); "
		let secondPage = "\(firstPage)let step1 = page1.step\(loopStep); let page2 = step1.page\(loopStep); "
		let thirdPage = "\(secondPage)let step2 = page2.step\(loopStep); let page3 = step2.page\(loopStep); "
		return [
			probe("outside the loop", statements: "", card: outside, tag: "root.tag"),
			probe("first page", statements: firstPage, card: "page1.card", tag: "root.tag"),
			probe("second page", statements: secondPage, card: "page2.card", tag: "step1.tag"),
			probe("third page", statements: thirdPage, card: "page3.card", tag: "step2.tag"),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
