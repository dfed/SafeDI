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

/// A draw of a library type that a type in one of its own places builds again, or reads the builder of, where that type leaves a
/// place open for the app: the shape of a fault where the app’s type found `nil` instead of the builder.
///
/// `Library`’s library type `Section` has the place `content`. `Middle`’s library type `Page` declares `theme` and
/// `sectionBuilder`, and `Article` beside it fills `content`: it receives `sectionBuilder` and leaves the place `footer` open,
/// which nothing in `Middle` can fill. The generated code makes `sectionBuilder` again around the call that builds `Section`,
/// so the code `Middle` publishes for `footer` has to hand the builder on too. `App` fills `footer` with `PageFooter`, which
/// receives the builder. Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so
/// that the comparator compiles many seeds’ apps into one batch.
///
/// The probes read whether `PageFooter` holds, in the first round of the loop and in the next one, the builder, `Page`’s
/// `theme` and, where drawn, the builder of `Menu`.
///
/// The axes of the shape matrix the draw draws:
/// - The builder’s wrapper: drawn, `Instantiator` and `SendableInstantiator`.
/// - Whether `Article` builds `Section` itself too: drawn, for the plain builder.
/// - Whether a type stands between `Page` and the builder’s declaration: drawn (`Column`).
/// - Whether a type stands between `Article` and the place: drawn (`Ending`).
/// - How `PageFooter` reads what it receives: drawn, required or only if available.
/// - A second builder, of a type that receives the first: drawn (`Menu`), declared before the first or after it.
/// - Declaration order: each type’s properties as drawn and in reverse.
/// - Two parents: in part of the graphs. Where `Article` builds `Section` itself, `Page` or `Column` builds it too.
///
/// Cells not drawn, each with its reason:
/// - `Article` building `Section` itself where the builder is a `SendableInstantiator`: SafeDI refuses it, as 2.4.6 does.
/// - `PageFooter` reading `theme` behind a `SendableInstantiator`: the `@Sendable` function can’t hand on a plain class.
/// - The SwiftPM plugin’s integration: a library’s stored file is read the same way under both, and other draws run both.
/// - A mock: a public mock makes the call’s builder outside the function that binds the loop’s builder again, so it has
///   no builder of the loop to hand on there.
/// - A place that nothing fills: `GraphFuzzerPlaceNothingCanFillDraw` draws it.
enum GraphFuzzerPlaceInFillReadsLoopBuilderDraw {
	/// "FillLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C4C6F6F70

	/// The second builder that `Page` or `Column` declares, by where it stands beside the first.
	enum MenuBuilder: CaseIterable, Equatable {
		case beforeSectionBuilder
		case afterSectionBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let builderIsSendable: Bool
		let articleBuildsSection: Bool
		let columnHoldsBuilder: Bool
		let endingHoldsPlace: Bool
		let footerReadsOnlyIfAvailable: Bool
		/// `nil` where nothing declares a second builder.
		let menuBuilder: MenuBuilder?

		var wrapper: String {
			builderIsSendable ? "SendableInstantiator" : "Instantiator"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let builderIsSendable = random.percentChance(30)
		return Draw(
			seed: seed,
			builderIsSendable: builderIsSendable,
			articleBuildsSection: random.percentChance(50) && !builderIsSendable,
			columnHoldsBuilder: random.percentChance(50),
			endingHoldsPlace: random.percentChance(50),
			footerReadsOnlyIfAvailable: random.percentChance(50),
			menuBuilder: random.percentChance(60) ? random.element(of: MenuBuilder.allCases) : nil,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place in a fill reads the loop’s builder seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app: what `PageFooter` holds in the loop’s first round and in the next one.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func footer(of section: String) -> String {
			"((\(section).content as! \(prefix)Article).\(draw.endingHoldsPlace ? "ending." : "")footer as! \(prefix)PageFooter)"
		}
		func builders(_ label: String, of type: String, on footer: String) -> String {
			"([\(footer).\(label)] as [\(draw.wrapper)<\(prefix)\(type)>?]).compactMap { $0 }"
		}
		let firstFooter = footer(of: "\(prefix)Root().page.\(draw.columnHoldsBuilder ? "column." : "")sectionBuilder.instantiate()")
		return (0..<2).flatMap { round -> [GraphFuzzerTemplateDraw.ProbePath] in
			func probe(_ name: String, _ handedOn: (_ footer: String) -> String) -> GraphFuzzerTemplateDraw.ProbePath {
				// The next round’s footer is read only where the first one holds the builder, so that a lost builder reads as
				// missing rather than ending the comparator’s program.
				let isHandedOn = round == 0
					? handedOn(firstFooter)
					: "(\(builders("sectionBuilder", of: "Section", on: firstFooter)).first.map { \(handedOn(footer(of: "$0.instantiate()"))) } ?? false)"
				return GraphFuzzerTemplateDraw.ProbePath(name: "\(name) in round \(round + 1)", expression: "\(isHandedOn) ? \"handed on\" : \"missing\"", expected: "handed on")
			}
			return [probe("section builder") { "!\(builders("sectionBuilder", of: "Section", on: $0)).isEmpty" }]
				+ (draw.builderIsSendable ? [] : [probe("theme") { "([\($0).theme] as [\(prefix)Theme?]).compactMap { $0 }.count == 1" }])
				+ (draw.menuBuilder == nil ? [] : [probe("menu builder") { "!\(builders("menuBuilder", of: "Menu", on: $0)).isEmpty" }])
		}
	}

	/// The modules of `draw`: `Library`, `Middle` above it and `App` above both, with each type’s properties in reverse where
	/// `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations)
		}
		func fill(_ name: String, of place: String, _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", \(prefix)\(place)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(place)).self])\n")
		}
		func builder(_ label: String, of type: String) -> String {
			"public let \(label): \(draw.wrapper)<\(prefix)\(type)>"
		}
		func footerRead(_ property: String) -> String {
			draw.footerReadsOnlyIfAvailable ? "@Received(onlyIfAvailable: true) \(property)?" : "@Received \(property)"
		}
		let sectionBuilder = builder("sectionBuilder", of: "Section")
		let menuBuilder = builder("menuBuilder", of: "Menu")
		let theme = "public let theme: \(prefix)Theme"
		let builders = switch draw.menuBuilder {
		case .none:
			[sectionBuilder]
		case .beforeSectionBuilder:
			[menuBuilder, sectionBuilder]
		case .afterSectionBuilder:
			[sectionBuilder, menuBuilder]
		}
		let held = ["@Instantiated \(theme)"] + builders.map { "@Instantiated \($0)" }
		let footer = "@Instantiated(onlyIfAvailable: true) public let footer: (any \(prefix)Footer)?"
		let library = [
			"import SafeDI",
			"public protocol \(prefix)Content {}",
			type("Section", isSeam: true, ["@Instantiated public let content: any \(prefix)Content"]),
		]
		let middle = [
			"import Library\nimport SafeDI",
			"public protocol \(prefix)Footer {}",
			type("Theme", []),
			type("Page", isSeam: true, draw.columnHoldsBuilder ? ["@Instantiated public let column: \(prefix)Column"] : held),
		]
			+ (draw.columnHoldsBuilder ? [type("Column", held)] : [])
			+ (draw.menuBuilder == nil ? [] : [type("Menu", ["@Received \(sectionBuilder)"])])
			+ (draw.endingHoldsPlace ? [type("Ending", [footer])] : [])
			+ [fill("Article", of: "Content", builders.map { "@Received \($0)" }
					+ (draw.articleBuildsSection ? ["@Instantiated \(builder("nestedSectionBuilder", of: "Section"))"] : [])
					+ [draw.endingHoldsPlace ? "@Instantiated public let ending: \(prefix)Ending" : footer])]
		let app = [
			"import Library\nimport Middle\nimport SafeDI",
			type("Root", isRoot: true, ["@Instantiated public let page: \(prefix)Page"]),
			fill("PageFooter", of: "Footer", (builders + (draw.builderIsSendable ? [] : [theme])).map(footerRead)),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n\n")], dependencies: ["Library"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library", "Middle"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
