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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type with two places of one type, each read beneath by
/// its own label: the shape of faults where a read was judged by its type alone, so that one label's reader got the other's
/// value, or none.
///
/// `Page`, in `Library`, has a dependency tree of its own and the places `left: Tool`, `right: Tool` and `route: Route`, which
/// the app fills, and holds a `Shelf` of the library's own. `Shelf`, and `PageRoute`, which fills `route`, each read both
/// labels; `PageRoute` can open `Page` again. `Root`, in `App`, can declare `left` too, which no reader beneath `Page` gets.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that, in each round that a walk opens, each reader holds for each label the instance `Page` holds
/// under it, and that the two labels hold two instances.
///
/// The axes of the shape matrix the draw draws:
/// - Each label's place (by value, only if available, lazy) and how it is read (in the place's form, or the instance of a lazy
///   one): drawn for each label.
/// - How `Page` holds `Shelf` (by value or in either builder): drawn.
/// - `Page` in a loop through the app, opened by either builder, and without a loop: drawn.
/// - A declaration of one of the labels further out: drawn.
/// - Declaration order: drawn as each permutation of `Page`'s properties that the tool accepts, with `route` beneath both
///   labels, the others' as listed or reversed.
/// - Integrations: both are drawn.
/// - A type under two parents: `Page`, which `Root` holds and `PageRoute` builds, in each loop.
///
/// Cells not drawn, each with its reason:
/// - Two builders of one type: the root's two builders of one type are drawn by the cross-module matrix.
/// - A library between: `GraphFuzzerPlaceBeingBuiltDraw` draws it.
/// - A mock: `mock()` takes both places as parameters named after their labels.
/// - Other spellings of the received type: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerTwoLabelsOfOneTypeDrawTests`), with its other tests
/// about 45 s of processor time in a debug build.
enum GraphFuzzerTwoLabelsOfOneTypeDraw {
	/// "TwoLabel" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F4C6162656C

	/// How `Page` declares a label's place, and how the types beneath read it.
	enum Form: CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case lazy
		case lazyReadAsInstance
	}

	/// How `Page` holds `Shelf`.
	enum ShelfWrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// How `PageRoute` opens `Page` again.
	enum Loop: CaseIterable, Equatable {
		case absent
		case instantiator
		case sendableInstantiator
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let left: Form
		let right: Form
		let shelfWrapper: ShelfWrapper
		let loop: Loop
		let rootDeclaresLeft: Bool
		/// The order of `Page`'s four properties, each by its index.
		let pagesPropertyOrder: [Int]
		let otherPropertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let left = random.element(of: Form.allCases)
		let right = random.element(of: Form.allCases)
		let shelfWrapper = random.element(of: ShelfWrapper.allCases)
		let loop = random.element(of: Loop.allCases)
		var pagesPropertyOrder = random.element(of: [[0, 1, 3], [0, 3, 1], [1, 0, 3], [1, 3, 0], [3, 0, 1], [3, 1, 0]])
		// The tool rejects a fill that reads what `Page` builds after it, so `route` stands beneath both labels.
		let lastLabelIndex = pagesPropertyOrder.lastIndex { $0 < 2 } ?? 0
		pagesPropertyOrder.insert(2, at: random.element(of: Array((lastLabelIndex + 1)...pagesPropertyOrder.count)))
		return Draw(
			seed: seed,
			left: left,
			right: right,
			shelfWrapper: shelfWrapper,
			loop: loop,
			rootDeclaresLeft: random.percentChance(50),
			pagesPropertyOrder: pagesPropertyOrder,
			otherPropertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "two labels of one type seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Library`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let tool = "any \(prefix)Tool"
		// A `Sendable` builder's closure captures only a `Sendable` lazy wrapper.
		let lazyTool = "\(draw.shelfWrapper == .sendableInstantiator || draw.loop == .sendableInstantiator ? "Sendable" : "")LazilyInstantiated<\(tool)>"
		func place(_ label: String, _ form: Form) -> Member {
			switch form {
			case .value:
				Member(attribute: "@Instantiated", label: label, type: tool)
			case .onlyIfAvailable:
				Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: label, type: "(\(tool))?")
			case .lazy, .lazyReadAsInstance:
				Member(attribute: "@Instantiated", label: label, type: lazyTool)
			}
		}
		func read(_ label: String, _ form: Form) -> Member {
			switch form {
			case .value, .lazyReadAsInstance:
				Member(attribute: "@Received", label: label, type: tool)
			case .onlyIfAvailable:
				Member(attribute: "@Received(onlyIfAvailable: true)", label: label, type: "(\(tool))?")
			case .lazy:
				Member(attribute: "@Received", label: label, type: lazyTool)
			}
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformingTo conformance: String? = nil, _ members: [Member]) -> String {
			self.declaration(of: "\(prefix)\(type)", macro: macro, conformance: conformance.map { "\(prefix)\($0)" }, members: draw.otherPropertiesAreReversed ? members.reversed() : members)
		}
		let shelf = switch draw.shelfWrapper {
		case .value:
			Member(attribute: "@Instantiated", label: "shelf", type: "\(prefix)Shelf")
		case .instantiator:
			Member(attribute: "@Instantiated", label: "shelfBuilder", type: "Instantiator<\(prefix)Shelf>")
		case .sendableInstantiator:
			Member(attribute: "@Instantiated", label: "shelfBuilder", type: "SendableInstantiator<\(prefix)Shelf>")
		}
		let pagesMembers = [place("left", draw.left), place("right", draw.right), Member(attribute: "@Instantiated", label: "route", type: "any \(prefix)Route"), shelf]
		let reads = [read("left", draw.left), read("right", draw.right)]
		let pageBuilder = switch draw.loop {
		case .absent:
			[Member]()
		case .instantiator:
			[Member(attribute: "@Instantiated", label: "pageBuilder", type: "Instantiator<\(prefix)Page>")]
		case .sendableInstantiator:
			[Member(attribute: "@Instantiated", label: "pageBuilder", type: "SendableInstantiator<\(prefix)Page>")]
		}
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Tool: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Route: Sendable {}\n",
			self.declaration(of: "\(prefix)Page", macro: "@Instantiable(generateDependencyTree: true)", conformance: nil, members: draw.pagesPropertyOrder.map { pagesMembers[$0] }),
			declaration(of: "Shelf", reads),
		]
		var rootsMembers = [Member(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")]
		if draw.rootDeclaresLeft {
			rootsMembers.insert(Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)OuterTool\")", label: "left", type: tool), at: 0)
		}
		let app = [
			"import Library\nimport SafeDI\n",
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", rootsMembers),
			declaration(of: "OuterTool", conformingTo: "Tool", []),
			declaration(of: "PageTool", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Tool.self])", conformingTo: "Tool", []),
			declaration(of: "PageRoute", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Route.self])", conformingTo: "Route", reads + pageBuilder),
		]
		return [
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: what each reader holds under each label, in each round of `Page`.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		/// The step from a holder's or a reader's `label` to the instance it stands for.
		func instance(_ label: String, _ form: Form, isRead: Bool) -> String {
			switch form {
			case .value, .onlyIfAvailable:
				label
			case .lazy:
				"\(label).instance"
			case .lazyReadAsInstance:
				isRead ? label : "\(label).instance"
			}
		}
		let shelf = draw.shelfWrapper == .value ? "page.shelf" : "page.shelfBuilder.instantiate()"
		let secondPage = "(root.page.route as! \(prefix)PageRoute).pageBuilder.instantiate()"
		return ([("first", "root.page")] + (draw.loop == .absent ? [] : [("second", secondPage)])).map { round, page in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "\(round) round",
				expression: """
				{ () -> String in let root = \(prefix)Root(); let page = \(page); let shelf = \(shelf); let route = page.route as! \(prefix)PageRoute; \
				let left: (any \(prefix)Tool)? = page.\(instance("left", draw.left, isRead: false)); let right: (any \(prefix)Tool)? = page.\(instance("right", draw.right, isRead: false)); \
				let reads: [(any \(prefix)Tool)?] = [shelf.\(instance("left", draw.left, isRead: true)), shelf.\(instance("right", draw.right, isRead: true)), route.\(instance("left", draw.left, isRead: true)), route.\(instance("right", draw.right, isRead: true))]; \
				return withExtendedLifetime((root, page)) { reads.map { read in read == nil ? "nil" : read === left ? "left" : read === right ? "right" : "another" }.joined(separator: " ") + (left === right ? " shared" : " apart") } }()
				""",
				expected: "left right left right apart",
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformance: String?, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
