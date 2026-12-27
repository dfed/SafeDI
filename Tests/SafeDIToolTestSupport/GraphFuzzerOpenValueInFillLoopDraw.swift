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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library's loop that runs through another library's fill, with a
/// value that only the app declares: the shape of a fault where a run that read the libraries' stored files refused the app,
/// was thrown away, and began again from the sources, which built it.
///
/// `Page`, in `Library`, has a dependency tree of its own, the place `hole` and the value `gone`, which nothing in `Library`
/// or `Middle` builds. `Book`, in `Middle`, has a tree of its own too and opens `Page`, and `Fill` beside it fills `hole` and
/// opens `Page` again. `App` declares `LiveGone`, and `Root` holds `Book`. Every type's name starts with `S<seed>_`, so that the
/// comparator compiles many seeds' graphs into one batch.
///
/// SafeDI builds every graph of the draw, each `Page` with a `LiveGone` of its own, as one module does. Each probe reads
/// whether the page of a round holds one, and whether it is another than the first page's. A run that reads stored files and
/// is thrown away generates the same code in the end, so no probe sees it: the harness reports it
/// (`StoredBlockDecodeChecks.expectNoDiscardedRun`) wherever a graph is run as Bazel runs it.
///
/// The axes of the shape matrix the draw draws:
/// - The wrapper: `hole` held by value, or through either erased builder; `Fill` opens `Page` through either builder. The fault
///   needs a `Sendable` builder on one of the ways around.
/// - How `Book` enters the loop: drawn, by value, through either builder, or through a builder of `Fill`. The fault needs a
///   builder.
/// - Optional or only if available: `gone`, drawn, required or only if available. The fault needs the second.
/// - A second way around: a second place whose fill opens `Page` again, and a loop within `Library`, drawn apart.
/// - Declaration order: drawn, every type's properties as listed or reversed.
/// - The setting `generatePlainDependencyTreeInitializers` in both libraries: drawn, on in half the seeds.
/// - Integrations: both are drawn, Bazel's three times as often, since only its runs read stored files.
/// - The module boundary: each library in a module of its own beneath the app. In fewer modules no run reads both a stored
///   place and the loop through its fill.
///
/// Cells not drawn, each with its reason:
/// - A `gone` that a `@Sendable` function can't build: SafeDI's error is right there.
/// - A value that a type on the loop makes for a later round: `GraphFuzzerLoopInsideLoopDraw` draws it.
/// - A lazy value on the way around: the tool refuses a loop that no builder closes.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 40 seeds (`SafeDIToolGraphFuzzerOpenValueInFillLoopDrawTests`), with its other
/// tests in less than 60 s of processor time in a debug build.
enum GraphFuzzerOpenValueInFillLoopDraw {
	/// "OpenLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F70656E4C6F6F70

	/// How `Page` holds a place.
	enum PlaceForm: CaseIterable, Equatable {
		case value
		case builder
		case sendableBuilder

		/// The property of the place `label` of the protocol `type`, which `fill` fills.
		func property(_ label: String, _ type: String, fill: String) -> GraphFuzzerDrawnType.Property {
			let attribute = "@Instantiated(fulfilledByType: \"\(fill)\")"
			return switch self {
			case .value:
				GraphFuzzerDrawnType.Property(attribute: attribute, label: label, type: "any \(type)")
			case .builder:
				GraphFuzzerDrawnType.Property(attribute: attribute, label: "\(label)Builder", type: "ErasedInstantiator<(), any \(type)>")
			case .sendableBuilder:
				GraphFuzzerDrawnType.Property(attribute: attribute, label: "\(label)Builder", type: "SendableErasedInstantiator<(), any \(type)>")
			}
		}

		/// What follows the page's expression to open the place.
		func step(_ label: String) -> String {
			switch self {
			case .value:
				".\(label)"
			case .builder, .sendableBuilder:
				".\(label)Builder.instantiate()"
			}
		}
	}

	/// How `Book` enters the loop.
	enum Entry: CaseIterable, Equatable {
		case page
		case pageBuilder
		case sendablePageBuilder
		case fillBuilder
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let hole: PlaceForm
		let fillsPage: GraphFuzzerDrawnType.Opening
		let entry: Entry
		let goneIsRequired: Bool
		/// How the fill of a second place opens `Page` again, or `nil` where `Page` has one place.
		let secondFillsPage: GraphFuzzerDrawnType.Opening?
		/// How a type of `Library` that `Page` holds opens `Page` again, or `nil` where none does.
		let librarysOwnLoop: GraphFuzzerDrawnType.Opening?
		var propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Library` and `Middle` ask for initializers with readable labels.
		let librariesHaveReadableInitializers: Bool

		/// Whether a builder on one of the ways around is `Sendable`.
		var aWayAroundIsSendable: Bool {
			hole == .sendableBuilder || [fillsPage, secondFillsPage, librarysOwnLoop].contains(.sendableBuilder)
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let openings = GraphFuzzerDrawnType.Opening.endingALoop
		return Draw(
			seed: seed,
			hole: random.element(of: PlaceForm.allCases),
			fillsPage: random.element(of: openings),
			entry: random.element(of: Entry.allCases),
			goneIsRequired: random.percentChance(30),
			secondFillsPage: random.percentChance(30) ? random.element(of: openings) : nil,
			librarysOwnLoop: random.percentChance(30) ? random.element(of: openings) : nil,
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(75) ? .moduleInfo : .swiftPackagePlugin,
			librariesHaveReadableInitializers: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "open value in a fill's loop seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func source(_ name: String, role: GraphFuzzerDrawnType.Role = .plain, fulfilled: String? = nil, _ properties: [GraphFuzzerDrawnType.Property?]) -> String {
			let declared = properties.compactMap(\.self)
			return GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? declared.reversed() : declared).source
		}
		let page = "\(prefix)Page"
		let gone = "any \(prefix)Gone"
		let entry: GraphFuzzerDrawnType.Property = switch draw.entry {
		case .page:
			.instantiated("page", page)
		case .pageBuilder:
			GraphFuzzerDrawnType.Opening.builder.property("page", page)
		case .sendablePageBuilder:
			GraphFuzzerDrawnType.Opening.sendableBuilder.property("page", page)
		case .fillBuilder:
			GraphFuzzerDrawnType.Opening.builder.property("fill", "\(prefix)Fill")
		}
		let configuration = draw.librariesHaveReadableInitializers ? GraphFuzzerDrawnType.readableInitializersConfiguration : nil
		return [
			GraphFuzzerDrawnType.module("Library", [
				"public protocol \(prefix)Gone: AnyObject, Sendable {}\n",
				"public protocol \(prefix)Hole: AnyObject, Sendable {}\n",
				draw.secondFillsPage == nil ? nil : "public protocol \(prefix)Second: AnyObject, Sendable {}\n",
				source("Page", role: .library, [
					draw.hole.property("hole", "\(prefix)Hole", fill: "\(prefix)Fill"),
					draw.goneIsRequired ? .instantiated("gone", gone) : .instantiatedOnlyIfAvailable("gone", "(\(gone))?"),
					draw.secondFillsPage == nil ? nil : PlaceForm.builder.property("second", "\(prefix)Second", fill: "\(prefix)SecondFill"),
					draw.librarysOwnLoop == nil ? nil : .instantiated("margin", "\(prefix)Margin"),
				]),
				draw.librarysOwnLoop.map { source("Margin", [$0.property("page", page)]) },
				configuration,
			].compactMap(\.self)),
			GraphFuzzerDrawnType.module("Middle", [
				source("Book", role: .library, [entry]),
				source("Fill", fulfilled: "Hole", [draw.fillsPage.property("page", page)]),
				draw.secondFillsPage.map { source("SecondFill", fulfilled: "Second", [$0.property("page", page)]) },
				configuration,
			].compactMap(\.self), dependencies: ["Library"]),
			GraphFuzzerDrawnType.module("App", [
				source("LiveGone", fulfilled: "Gone", []),
				source("Root", role: .root, [.instantiated("book", "\(prefix)Book")]),
			], dependencies: ["Library", "Middle"]),
		]
	}

	/// The probes of `draw`'s graph: the first page, the two that `Fill` opens after it, and the one each other way around opens.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let first = switch draw.entry {
		case .page:
			"root.book.page"
		case .pageBuilder, .sendablePageBuilder:
			"root.book.pageBuilder.instantiate()"
		case .fillBuilder:
			"root.book.fillBuilder.instantiate()\(draw.fillsPage.step("page"))"
		}
		func afterFill(of page: String) -> String {
			"(\(page)\(draw.hole.step("hole")) as! \(prefix)Fill)\(draw.fillsPage.step("page"))"
		}
		let later: [(name: String, page: String)?] = [
			("second page", afterFill(of: "first")),
			("third page", afterFill(of: afterFill(of: "first"))),
			draw.secondFillsPage.map { ("page of the second place", "(first\(PlaceForm.builder.step("second")) as! \(prefix)SecondFill)\($0.step("page"))") },
			draw.librarysOwnLoop.map { ("page of the library's own loop", "first.margin\($0.step("page"))") },
			draw.librarysOwnLoop.map { ("page after both loops", afterFill(of: "first.margin\($0.step("page"))")) },
		]
		func probe(_ name: String, page: String, _ judgement: String, expected: String) -> GraphFuzzerTemplateDraw.ProbePath {
			GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ () -> String in let root = \(prefix)Root(); let first = \(first); let page = \(page); let firsts: (any \(prefix)Gone)? = first.gone; let gone: (any \(prefix)Gone)? = page.gone; return withExtendedLifetime((root, first, page)) { gone.map { gone in String(describing: type(of: gone)) + (\(judgement)) } ?? \"nil\" } }()",
				expected: expected,
			)
		}
		return [probe("first page", page: "first", "gone === firsts ? \"\" : \" of another page\"", expected: "\(prefix)LiveGone")]
			+ later.compactMap(\.self).map { probe($0.name, page: $0.page, "gone === firsts ? \" of the first page\" : \"\"", expected: "\(prefix)LiveGone") }
	}
}
