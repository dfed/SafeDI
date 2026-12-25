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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type whose place is read, by the place's own label, by
/// what the app fills it with, while the place is still being built: the shape of a fault where the reader got the value a type
/// further out declares under that label, of the fault its first repair left, where a read of another label of the same
/// type got nothing, and of a fault in the order `Root` builds in, where its own value of the label got no library type.
///
/// `Page`, in `Library`, has a dependency tree of its own and two places the app fills: `logger: Logger` and `route: Route`.
/// `Root`, in `App`, declares `logger` and `spare`, both a `Logger`, and holds `Page`. `PageLogger` fills `logger` and reads
/// both labels, itself or through an `Inner` it builds; `PageRoute` fills `route` and can open `Page` again. In half the graphs
/// `RootLogger`, which `Root` builds as its `logger`, reads the library type that `Root` holds. In a graph without a
/// loop, `MockRoot` is `Root` with a mock in place of a production tree. Only the libraries can call their types' initializers,
/// so that mock calls their public mocks.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: in each round that a walk opens, the read of `logger` beneath `PageLogger` holds nothing, since the
/// nearest declaration of the label is the place being built, and the read of `spare` holds `Root`'s.
/// `RootLogger` holds the library type that `Root` does.
///
/// The axes of the shape matrix the draw draws:
/// - The place's form (by value, only if available, lazy): drawn.
/// - How deep the reader is, and in what it is held (`PageLogger` itself, or `Inner` by value, in either builder or lazily):
///   drawn.
/// - `Page` in a loop through the app, opened by either builder, and without a loop: drawn.
/// - A library between `Library` and `App`: drawn, with a place of the same label as `Page`'s in half the graphs that have one.
/// - A mock: `MockRoot`'s is judged by the same probes as `Root` in each graph without a loop.
/// - Declaration order: drawn, each type's properties as listed or reversed, `Page`'s apart from the others'.
/// - Integrations: both are drawn.
/// - A type under two parents: `Page`, which `Root` holds and `PageRoute` builds, in each loop.
///
/// Cells not drawn, each with its reason:
/// - A read that is required: the graph is refused, since the place still being built can't give it.
/// - A place that is a builder, read by its own type beneath a root that declares the label: a documented error.
/// - `Root` without the labels: the read finds nothing with the fault too.
/// - `spare` read as required: `spare` is there to be the place’s neighbour, and nothing is being built when it is read.
/// - A mock of a graph with a loop: its code doesn't compile yet, as in 2.4.6, since the call that closes the loop leaves the
///   argument `logger` out.
/// - A library type's own mock: it takes the places as parameters, which are made before any type is.
/// - Other spellings of the received type: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerPlaceBeingBuiltDrawTests`), with its other tests
/// about 50 s of processor time in a debug build.
enum GraphFuzzerPlaceBeingBuiltDraw {
	/// "PlcBeing" in ASCII.
	static let randomSeedMask: UInt64 = 0x506C634265696E67

	/// How `Page` declares the place that `PageLogger` fills.
	enum PlaceForm: CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case lazy
	}

	/// What reads the two labels, and how `PageLogger` holds it.
	enum Reader: CaseIterable, Equatable {
		case fill
		case inner
		case innerBuilder
		case innerSendableBuilder
		case lazyInner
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
		let placeForm: PlaceForm
		let reader: Reader
		let loop: Loop
		let hasLibraryBetween: Bool
		let pagesPropertiesAreReversed: Bool
		let otherPropertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Root`'s own `logger` reads the library type that `Root` holds.
		let rootLoggerReadsLibraryType: Bool
		/// Whether the library type between has the place `logger` too, which `PageLogger` fills as well.
		let libraryBetweenHasThePlace: Bool

		/// Whether the graph has `MockRoot`.
		var hasMock: Bool {
			switch loop {
			case .absent: true
			case .instantiator, .sendableInstantiator: false
			}
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let placeForm = random.element(of: PlaceForm.allCases)
		let reader = random.element(of: Reader.allCases)
		let loop = random.element(of: Loop.allCases)
		let hasLibraryBetween = random.percentChance(35)
		return Draw(
			seed: seed,
			placeForm: placeForm,
			reader: reader,
			loop: loop,
			hasLibraryBetween: hasLibraryBetween,
			pagesPropertiesAreReversed: random.percentChance(50),
			otherPropertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			rootLoggerReadsLibraryType: random.percentChance(50),
			libraryBetweenHasThePlace: random.percentChance(50) && hasLibraryBetween,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place being built seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let logger = "any \(prefix)Logger"
		let route = "any \(prefix)Route"
		func declaration(of type: String, macro: String = "@Instantiable", conformingTo conformance: String? = nil, isReversed: Bool = draw.otherPropertiesAreReversed, initializerAccess: String = "public ", _ members: [Member]) -> String {
			self.declaration(of: "\(prefix)\(type)", macro: macro, conformance: conformance.map { "\(prefix)\($0)" }, initializerAccess: initializerAccess, members: isReversed ? members.reversed() : members)
		}
		let loggerPlace = switch draw.placeForm {
		case .value:
			Member(attribute: "@Instantiated", label: "logger", type: logger)
		case .onlyIfAvailable:
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "logger", type: "(\(logger))?")
		case .lazy:
			Member(attribute: "@Instantiated", label: "logger", type: "LazilyInstantiated<\(logger)>")
		}
		let libraryTypesMacro = "@Instantiable(generateDependencyTree: true, generateMock: .public)"
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Logger: Sendable {}\n",
			"public protocol \(prefix)Route: Sendable {}\n",
			declaration(of: "Page", macro: libraryTypesMacro, isReversed: draw.pagesPropertiesAreReversed, initializerAccess: "", [loggerPlace, Member(attribute: "@Instantiated", label: "route", type: route)]),
		]
		let page = Member(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")
		let middle = ["import Library\nimport SafeDI\n", declaration(of: "Shell", macro: libraryTypesMacro, initializerAccess: "", draw.libraryBetweenHasThePlace ? [page, loggerPlace] : [page])]
		let heldByRoot = draw.hasLibraryBetween ? Member(attribute: "@Instantiated", label: "shell", type: "\(prefix)Shell") : page
		let rootLoggersMembers = draw.rootLoggerReadsLibraryType
			? [Member(attribute: "@Received(onlyIfAvailable: true)", label: heldByRoot.label, type: "\(heldByRoot.type)?")]
			: []
		let reads = [
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "logger", type: "(\(logger))?"),
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "spare", type: "(\(logger))?"),
		]
		let pageLoggersMembers = switch draw.reader {
		case .fill:
			reads
		case .inner:
			[Member(attribute: "@Instantiated", label: "inner", type: "\(prefix)Inner")]
		case .innerBuilder:
			[Member(attribute: "@Instantiated", label: "innerBuilder", type: "Instantiator<\(prefix)Inner>")]
		case .innerSendableBuilder:
			[Member(attribute: "@Instantiated", label: "innerBuilder", type: "SendableInstantiator<\(prefix)Inner>")]
		case .lazyInner:
			[Member(attribute: "@Instantiated", label: "lazyInner", type: "LazilyInstantiated<\(prefix)Inner>")]
		}
		let pageRoutesMembers = switch draw.loop {
		case .absent:
			[Member]()
		case .instantiator:
			[Member(attribute: "@Instantiated", label: "pageBuilder", type: "Instantiator<\(prefix)Page>")]
		case .sendableInstantiator:
			[Member(attribute: "@Instantiated", label: "pageBuilder", type: "SendableInstantiator<\(prefix)Page>")]
		}
		let rootsMembers = [
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)RootLogger\")", label: "logger", type: logger),
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)SpareLogger\")", label: "spare", type: logger),
			heldByRoot,
		]
		var app = [
			"\(draw.hasLibraryBetween ? "import Middle\n" : "")import Library\nimport SafeDI\n",
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", rootsMembers),
			declaration(of: "RootLogger", conformingTo: "Logger", rootLoggersMembers),
			declaration(of: "SpareLogger", conformingTo: "Logger", []),
			declaration(of: "PageLogger", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Logger.self])", conformingTo: "Logger", pageLoggersMembers),
			declaration(of: "PageRoute", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Route.self])", conformingTo: "Route", pageRoutesMembers),
		]
		if draw.hasMock {
			app.append(declaration(of: "MockRoot", macro: "@Instantiable(generateMock: true)", rootsMembers))
		}
		if draw.reader != .fill {
			app.append(declaration(of: "Inner", reads))
		}
		let libraryModule = ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")])
		let appFiles = ["App.swift": app.joined(separator: "\n")]
		guard draw.hasLibraryBetween else {
			return [libraryModule, ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: appFiles, dependencies: ["Library"])]
		}
		return [
			libraryModule,
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Library"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: appFiles, dependencies: ["Library", "Middle"]),
		]
	}

	/// The probes of `draw`'s graph, for `Root` and for the mock of `MockRoot` where there is one: what the two reads hold in each round of `Page` and
	/// in what fills the place of the library type between, and whether `RootLogger` holds the library type that the root does,
	/// where it reads it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let fill = switch draw.placeForm {
		case .value, .onlyIfAvailable:
			"logger"
		case .lazy:
			"logger.instance"
		}
		let readerStep = switch draw.reader {
		case .fill:
			""
		case .inner:
			".inner"
		case .innerBuilder, .innerSendableBuilder:
			".innerBuilder.instantiate()"
		case .lazyInner:
			".lazyInner.instance"
		}
		return ([("Root", "\(prefix)Root()")] + (draw.hasMock ? [("the mock", "\(prefix)MockRoot.mock()")] : [])).flatMap { rootName, root in
			let heldByRoot = draw.hasLibraryBetween ? "shell" : "page"
			let page = draw.hasLibraryBetween ? "root.shell.page" : "root.page"
			let holders = [("first round", page)]
				+ (draw.loop == .absent ? [] : [("second round", "(\(page).route as! \(prefix)PageRoute).pageBuilder.instantiate()")])
				+ (draw.libraryBetweenHasThePlace ? [("library between", "root.shell")] : [])
			let reads = holders.map { holderName, holder in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(rootName), \(holderName)",
					expression: "{ () -> String in let root = \(root); let holder = \(holder); let reader = (holder.\(fill) as! \(prefix)PageLogger)\(readerStep); return withExtendedLifetime((root, holder)) { [reader.logger, reader.spare].map { (logger: (any \(prefix)Logger)?) in logger.map { String(describing: type(of: $0)) } ?? \"nil\" }.joined(separator: \" \") } }()",
					expected: "nil \(prefix)SpareLogger",
				)
			}
			guard draw.rootLoggerReadsLibraryType else { return reads }
			return reads + [GraphFuzzerTemplateDraw.ProbePath(
				name: "\(rootName), its logger",
				expression: "{ () -> String in let root = \(root); return withExtendedLifetime(root) { (root.logger as! \(prefix)RootLogger).\(heldByRoot).map { $0 === root.\(heldByRoot) ? \"the root’s\" : \"another\" } ?? \"nil\" } }()",
				expected: "the root’s",
			)]
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformance: String?, initializerAccess: String, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    \(initializerAccess)init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
