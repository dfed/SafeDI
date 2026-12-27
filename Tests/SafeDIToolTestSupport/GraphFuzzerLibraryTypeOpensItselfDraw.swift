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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop of library types in which one opens itself: the shape of a
/// fault where the type opened itself in a property before the one that opens the type with the app's place, and the place
/// silently got `nil`.
///
/// `Page`, in `Library`, has a dependency tree of its own and opens itself (`next`) and `Screen`. `Screen` holds the place
/// `detail`, which the app fills, and a `Frame`, whose `content` place `Page` fills. `Root`, in `App`, holds a `Frame`.
/// `Page` and `Root` may each name `detail` too: `Page` reads it, `Root` declares it. Every type's name starts with
/// `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads, of the first page, of the two that open it after another, and of the page beneath a screen: the
/// type that fills `detail` on the screen it opens, and whose `detail` the page reads. That is the screen's above it, else
/// `Root`'s, else none.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, `Page`'s properties in every order, `Screen`'s and `Root`'s as listed or reversed.
/// - The wrapper: `Page` opens itself and `Screen` through either builder, drawn apart.
/// - Optional or only if available: the place is required, only if available or lazy, drawn; `Page` reads the label only if
///   available.
/// - The type's own property versus the tree's: `Screen`'s own `detail` beside `Root`'s, where `Root` declares it.
/// - Modules: `Frame` beside `Page` or in a library beneath, drawn.
/// - Integrations: both are drawn.
/// - A type under two parents: `Page` in each graph, which itself and `Frame` build, and `Frame`, which `Root` and `Screen` hold.
///
/// Cells not drawn, each with its reason:
/// - A required read of `detail` on `Page`: whether `Root` declares the label then decides what the tool accepts, which the
///   fault does not touch.
/// - A read beneath a lazy place: the place declares another type under the label than the read names.
/// - `Page` or `Screen` by value or lazily within the loop: the tool refuses a loop that no builder closes.
/// - Spellings of the place's type: `GraphFuzzerSpellingDraw` draws them at a library's place.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 80 seeds (`SafeDIToolGraphFuzzerLibraryTypeOpensItselfDrawTests`), with its other
/// tests in less than 100 s of processor time in a debug build.
enum GraphFuzzerLibraryTypeOpensItselfDraw {
	/// "LibItslf" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C69624974736C66

	/// How `Screen` declares the place `detail`.
	enum PlaceForm: CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case lazy
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let placeForm: PlaceForm
		let itself: GraphFuzzerDrawnType.Opening
		let screen: GraphFuzzerDrawnType.Opening
		/// Which of the six orders `Page` declares its properties in.
		let orderOfPagesProperties: Int
		let screensPropertiesAreReversed: Bool
		let rootsPropertiesAreReversed: Bool
		let pageReadsDetail: Bool
		let rootDeclaresDetail: Bool
		let frameIsInALibraryBeneath: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether `Page` declares the property that opens itself before the one that opens `Screen`.
		var opensItselfFirst: Bool {
			GraphFuzzerLibraryTypeOpensItselfDraw.orders[orderOfPagesProperties].prefix { $0 != 1 }.contains(0)
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let placeForm = random.element(of: PlaceForm.allCases)
		return Draw(
			seed: seed,
			placeForm: placeForm,
			itself: random.element(of: GraphFuzzerDrawnType.Opening.endingALoop),
			screen: random.element(of: GraphFuzzerDrawnType.Opening.endingALoop),
			orderOfPagesProperties: random.element(of: Array(orders.indices)),
			screensPropertiesAreReversed: random.percentChance(50),
			rootsPropertiesAreReversed: random.percentChance(50),
			pageReadsDetail: random.percentChance(70) && placeForm != .lazy,
			rootDeclaresDetail: random.percentChance(70),
			frameIsInALibraryBeneath: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library type opens itself seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let detail = "any \(prefix)Detail"
		let place: GraphFuzzerDrawnType.Property = switch draw.placeForm {
		case .value:
			.instantiated("detail", detail)
		case .onlyIfAvailable:
			.instantiatedOnlyIfAvailable("detail", "(\(detail))?")
		case .lazy:
			.instantiated("detail", "LazilyInstantiated<\(detail)>")
		}
		let frame = GraphFuzzerDrawnType.Property.instantiated("frame", "\(prefix)Frame")
		let frameDeclarations = [
			"public protocol \(prefix)Content: AnyObject, Sendable {}\n",
			GraphFuzzerDrawnType(name: "\(prefix)Frame", role: .library, properties: [.instantiated("content", "any \(prefix)Content")]).source,
		]
		let pagesProperties: [GraphFuzzerDrawnType.Property?] = [
			draw.itself.property("next", "\(prefix)Page"),
			draw.screen.property("screen", "\(prefix)Screen"),
			draw.pageReadsDetail ? .receivedOnlyIfAvailable("detail", "(\(detail))?") : nil,
		]
		let screensProperties = [place, frame]
		let libraryDeclarations = [
			"public protocol \(prefix)Detail: AnyObject, Sendable {}\n",
			GraphFuzzerDrawnType(name: "\(prefix)Screen", role: .library, properties: draw.screensPropertiesAreReversed ? screensProperties.reversed() : screensProperties).source,
			GraphFuzzerDrawnType(name: "\(prefix)Page", role: .library, fulfilled: "\(prefix)Content", properties: orders[draw.orderOfPagesProperties].compactMap { pagesProperties[$0] }).source,
		]
		let rootsProperties = [draw.rootDeclaresDetail ? GraphFuzzerDrawnType.Property.instantiated("detail", detail) : nil, frame].compactMap(\.self)
		let appDeclarations = [
			GraphFuzzerDrawnType(name: "\(prefix)LiveDetail", fulfilled: "\(prefix)Detail").source,
			GraphFuzzerDrawnType(name: "\(prefix)Root", role: .root, properties: draw.rootsPropertiesAreReversed ? rootsProperties.reversed() : rootsProperties).source,
		]
		guard draw.frameIsInALibraryBeneath else {
			return [
				GraphFuzzerDrawnType.module("Library", frameDeclarations + libraryDeclarations),
				GraphFuzzerDrawnType.module("App", appDeclarations, dependencies: ["Library"]),
			]
		}
		return [
			GraphFuzzerDrawnType.module("Lower", frameDeclarations),
			GraphFuzzerDrawnType.module("Library", libraryDeclarations, dependencies: ["Lower"]),
			GraphFuzzerDrawnType.module("App", appDeclarations, dependencies: ["Lower", "Library"]),
		]
	}

	/// The probes of `draw`'s graph, one for each page.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let place = switch draw.placeForm {
		case .value, .onlyIfAvailable:
			"detail"
		case .lazy:
			"detail.instance"
		}
		let next = draw.itself.step("next")
		let rootsDetail = draw.rootDeclaresDetail ? "root.detail" : "nil"
		return [
			("first page", "first", rootsDetail, "Root"),
			("second page", "first\(next)", rootsDetail, "Root"),
			("third page", "first\(next)\(next)", rootsDetail, "Root"),
			("page beneath a screen", "above.frame.content as! \(prefix)Page", draw.pageReadsDetail ? "above.detail" : "nil", "Screen"),
		].map { name, page, declared, declaring in
			let isDeclared = draw.pageReadsDetail && declared != "nil"
			let read = draw.pageReadsDetail ? "page.detail.map { read in read === (\(declared) as (any \(prefix)Detail)?) ? \"\(declaring)\" : \"another\" } ?? \"nil\"" : "\"nil\""
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ () -> String in let root = \(prefix)Root(); let first = root.frame.content as! \(prefix)Page; let above = first\(draw.screen.step("screen")); let page = \(page); let screen = page\(draw.screen.step("screen")); let place: (any \(prefix)Detail)? = screen.\(place); return withExtendedLifetime((root, first, above, page)) { (place.map { String(describing: type(of: $0)) } ?? \"nil\") + \" \" + (\(read)) } }()",
				expected: "\(prefix)LiveDetail \(isDeclared ? declaring : "nil")",
			)
		}
	}

	/// Every order of `Page`'s three properties: itself (0), `Screen` (1) and `detail` (2).
	static let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
}
